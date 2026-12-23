// ==============================================================================
// SAFIPAY EDGE FUNCTION: TATUM SMART WALLETS (MPC), DEPOSITS, WITHDRAW & KTAP BRIDGE
// File: backend/supabase/functions/tatum-wallet/index.ts
// Strictly supports:
//   - USDT on TRON (TRC-20)
//   - USDC on Polygon PoS (Circle Native USDC ONLY — bridged USDC.e explicitly rejected)
// ==============================================================================

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient, type SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";

type EdgeSupabaseClient = SupabaseClient<any, "public", any>;

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, idempotency-key",
};

const TATUM_API_BASE = "https://api.tatum.io";
const PORTAL_API_BASE = "https://api.portalhq.io/api/v3";
const PORTAL_ENCLAVE_BASE = "https://mpc-client.portalhq.io";
const BLOCKED_BRIDGED_USDC_E = "0x2791bca1f2de4661ed88a30c99a7a9449aa84174";
const UNITS_FACTOR = BigInt(1_000_000);

type SafiEnv = "testnet" | "mainnet";
type AssetSymbol = "USDT" | "USDC";
type NetworkKey = "TRON" | "POLYGON";

interface RouteMeta {
  assetSymbol: AssetSymbol;
  networkKey: NetworkKey;
  networkDisplayName: string;
  standard: "TRC-20" | "ERC-20";
  tatumChain: string;
  contractAddress: string;
  requiredConfirmations: number;
  minDeposit: string;
  minWithdrawal: string;
  fixedWithdrawalFeeUnits: bigint;
  explorerAddressBaseUrl: string;
}

const REGISTRY: Record<SafiEnv, Record<AssetSymbol, RouteMeta>> = {
  mainnet: {
    USDT: {
      assetSymbol: "USDT",
      networkKey: "TRON",
      networkDisplayName: "TRON Mainnet (TRC-20)",
      standard: "TRC-20",
      tatumChain: "tron-mainnet",
      contractAddress: "TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t",
      requiredConfirmations: 19,
      minDeposit: "5.000000",
      minWithdrawal: "10.000000",
      fixedWithdrawalFeeUnits: BigInt(1_500_000),
      explorerAddressBaseUrl: "https://tronscan.org/#/address/",
    },
    USDC: {
      assetSymbol: "USDC",
      networkKey: "POLYGON",
      networkDisplayName: "Polygon PoS (Native USDC)",
      standard: "ERC-20",
      tatumChain: "polygon-mainnet",
      contractAddress: "0x3c499c542cef5e3811e1192ce70d8cc03d5c3359",
      requiredConfirmations: 64,
      minDeposit: "5.000000",
      minWithdrawal: "10.000000",
      fixedWithdrawalFeeUnits: BigInt(800_000),
      explorerAddressBaseUrl: "https://polygonscan.com/address/",
    },
  },
  testnet: {
    USDT: {
      assetSymbol: "USDT",
      networkKey: "TRON",
      networkDisplayName: "TRON Nile Testnet (TRC-20)",
      standard: "TRC-20",
      tatumChain: "tron-testnet",
      contractAddress: "TXYZopYRdj2D9XRtbG411XZZ3kM5VkAeBf",
      requiredConfirmations: 10,
      minDeposit: "1.000000",
      minWithdrawal: "2.000000",
      fixedWithdrawalFeeUnits: BigInt(500_000),
      explorerAddressBaseUrl: "https://nile.tronscan.org/#/address/",
    },
    USDC: {
      assetSymbol: "USDC",
      networkKey: "POLYGON",
      networkDisplayName: "Polygon Amoy Testnet (USDC)",
      standard: "ERC-20",
      tatumChain: "polygon-amoy",
      contractAddress: "0x41E94Eb019C0762f9Bfcf9Fb1E58725BfB0e7582",
      requiredConfirmations: 12,
      minDeposit: "1.000000",
      minWithdrawal: "2.000000",
      fixedWithdrawalFeeUnits: BigInt(500_000),
      explorerAddressBaseUrl: "https://amoy.polygonscan.com/address/",
    },
  },
};

function jsonRes(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      "Content-Type": "application/json",
      "Cache-Control": "no-store",
    },
  });
}

function redactSecrets(text: string): string {
  return (text || "")
    .replace(/t-[A-Za-z0-9-]+/g, "t-[REDACTED]")
    .replace(/v1:[A-Za-z0-9+/=]+:[A-Za-z0-9+/=]+:[A-Za-z0-9+/=]+/g, "[MPC_SHARE_REDACTED]");
}

function getEnv(): SafiEnv {
  return (Deno.env.get("TATUM_ENVIRONMENT") || "mainnet").trim().toLowerCase() === "mainnet"
    ? "mainnet"
    : "testnet";
}

function getTatumKey(env: SafiEnv): string {
  const k =
    env === "mainnet"
      ? Deno.env.get("TATUM_MAINNET_API_KEY")
      : Deno.env.get("TATUM_TESTNET_API_KEY");
  return (k || Deno.env.get("TATUM_API_KEY") || "").trim();
}

function parseUnits6(value: unknown): bigint {
  const str = String(value ?? "").trim();
  if (!/^\d+(\.\d{1,6})?$/.test(str)) {
    throw new Error(`Invalid 6-decimal amount: ${str}`);
  }
  const [i, f = ""] = str.split(".");
  return BigInt(i) * UNITS_FACTOR + BigInt((f + "000000").slice(0, 6));
}

function formatUnits6(units: bigint): string {
  const neg = units < BigInt(0);
  const abs = neg ? -units : units;
  const i = abs / UNITS_FACTOR;
  const f = (abs % UNITS_FACTOR).toString().padStart(6, "0");
  return `${neg ? "-" : ""}${i.toString()}.${f}`;
}

function toB64(bytes: Uint8Array): string {
  let s = "";
  for (let i = 0; i < bytes.length; i++) s += String.fromCharCode(bytes[i]);
  return btoa(s);
}

async function encryptServerSecret(plaintext: string): Promise<string> {
  const rawKey =
    Deno.env.get("TATUM_SHARE_ENCRYPTION_KEY") ||
    Deno.env.get("ADMIN_SESSION_SECRET") ||
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ||
    "safipay-tatum-share-dev-key";
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(rawKey));
  const key = await crypto.subtle.importKey("raw", digest, "AES-GCM", false, ["encrypt"]);
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const encryptedBuf = await crypto.subtle.encrypt(
    { name: "AES-GCM", iv },
    key,
    new TextEncoder().encode(plaintext)
  );
  const all = new Uint8Array(encryptedBuf);
  const ct = all.slice(0, all.length - 16);
  const tag = all.slice(all.length - 16);
  return `v1:${toB64(iv)}:${toB64(tag)}:${toB64(ct)}`;
}

async function httpJson<T>(
  url: string,
  method: string,
  headers: Record<string, string>,
  body?: unknown
): Promise<T> {
  const res = await fetch(url, {
    method,
    headers: {
      ...headers,
      ...(body !== undefined ? { "Content-Type": "application/json" } : {}),
      Accept: "application/json",
    },
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });
  const txt = await res.text();
  let json: Record<string, unknown> = {};
  try {
    json = txt ? JSON.parse(txt) : {};
  } catch {
    json = { message: txt };
  }
  if (!res.ok) {
    const msg =
      typeof json?.message === "string"
        ? json.message
        : `HTTP ${res.status} (${url})`;
    throw new Error(redactSecrets(msg));
  }
  return json as T;
}

const BASE58 = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz";
async function isValidTronAddress(addr: string): Promise<boolean> {
  const c = addr.trim();
  if (!c.startsWith("T") || c.length !== 34) return false;
  let num = BigInt(0);
  for (const ch of c) {
    const idx = BASE58.indexOf(ch);
    if (idx < 0) return false;
    num = num * BigInt(58) + BigInt(idx);
  }
  const bytes: number[] = [];
  while (num > BigInt(0)) {
    bytes.push(Number(num % BigInt(256)));
    num /= BigInt(256);
  }
  bytes.reverse();
  let zeros = 0;
  for (const ch of c) {
    if (ch === "1") zeros++;
    else break;
  }
  const out = new Uint8Array(zeros + bytes.length);
  out.set(bytes, zeros);
  if (out.length !== 25 || out[0] !== 0x41) return false;
  const h1 = await crypto.subtle.digest("SHA-256", out.slice(0, 21));
  const h2 = new Uint8Array(await crypto.subtle.digest("SHA-256", h1));
  return h2[0] === out[21] && h2[1] === out[22] && h2[2] === out[23] && h2[3] === out[24];
}

function isValidPolygonAddress(addr: string): boolean {
  return /^0x[0-9a-fA-F]{40}$/.test(addr.trim());
}

async function ensureSubscription(
  apiKey: string,
  chain: string,
  address: string,
  webhookUrl: string
): Promise<string | null> {
  try {
    const res = await httpJson<{ id?: string }>(
      `${TATUM_API_BASE}/v4/subscription`,
      "POST",
      { "x-api-key": apiKey },
      {
        type: "ADDRESS_EVENT",
        attr: { address, chain, url: webhookUrl },
      }
    );
    return res.id ? String(res.id) : null;
  } catch {
    return null;
  }
}

async function ensureAssetRow(
  supabase: EdgeSupabaseClient,
  userId: string,
  assetSymbol: AssetSymbol,
  env: SafiEnv
) {
  const networkKey = assetSymbol === "USDT" ? "TRON" : "POLYGON";
  const { data } = await supabase
    .from("wallet_assets")
    .select("*")
    .eq("user_id", userId)
    .eq("environment", env)
    .eq("asset_symbol", assetSymbol)
    .maybeSingle();
  if (data) return data;
  const { data: inserted } = await supabase
    .from("wallet_assets")
    .upsert(
      { user_id: userId, environment: env, asset_symbol: assetSymbol, network_key: networkKey },
      { onConflict: "user_id,environment,asset_symbol" }
    )
    .select()
    .single();
  return inserted;
}

async function provisionPermanentWallets(
  supabase: EdgeSupabaseClient,
  userId: string,
  env: SafiEnv,
  apiKey: string
) {
  const { data: existing } = await supabase
    .from("wallet_deposit_addresses")
    .select("*")
    .eq("user_id", userId)
    .eq("environment", env);

  const hasTron = existing?.find((r) => r.network_key === "TRON");
  const hasPoly = existing?.find((r) => r.network_key === "POLYGON");
  if (hasTron && hasPoly) {
    return {
      tronAddress: String(hasTron.address),
      polygonAddress: String(hasPoly.address),
    };
  }

  const opKey = `mpc_provision_${userId}_${env}`;
  await supabase.from("wallet_provider_operations").upsert(
    {
      user_id: userId,
      operation_type: "MPC_WALLET_PROVISION",
      environment: env,
      idempotency_key: opKey,
      status: "STARTED",
    },
    { onConflict: "idempotency_key" }
  );

  try {
    let { data: mpcRow } = await supabase
      .from("user_mpc_wallets")
      .select("*")
      .eq("user_id", userId)
      .eq("environment", env)
      .maybeSingle();

    let tronAddress = hasTron?.address ? String(hasTron.address) : "";
    let polygonAddress = hasPoly?.address ? String(hasPoly.address) : "";
    let tatumClientId = mpcRow?.tatum_client_id ? String(mpcRow.tatum_client_id) : "";

    if (mpcRow && tatumClientId && (!tronAddress || !polygonAddress)) {
      const clientDetails = await httpJson<Record<string, unknown>>(
        `${TATUM_API_BASE}/v4/wallets/clients/${encodeURIComponent(tatumClientId)}`,
        "GET",
        { "x-api-key": apiKey }
      );
      const ns = ((clientDetails.metadata as Record<string, unknown>)?.namespaces ??
        {}) as Record<string, Record<string, unknown>>;
      tronAddress = String(ns.tron?.address || "");
      polygonAddress = String(ns.eip155?.address || "");
    } else if (!mpcRow) {
      // Step 2: Create Portal Client via Tatum Custodian Proxy
      const created = await httpJson<{
        id?: string;
        clientApiKey?: string;
        clientSessionToken?: string;
      }>(
        `${TATUM_API_BASE}/v4/wallets/clients`,
        "POST",
        { "x-api-key": apiKey },
        { isAccountAbstracted: false }
      );
      tatumClientId = String(created.id || "");
      const clientToken = String(created.clientApiKey || created.clientSessionToken || "");
      if (!tatumClientId || !clientToken) {
        throw new Error("Tatum Smart Wallet createClient missing credentials");
      }

      // Step 3: Generate MPC Shares on Portal Enclave
      const shares = await httpJson<{
        SECP256K1: { id: string; share: string };
        ED25519?: { id: string; share: string };
      }>(
        `${PORTAL_ENCLAVE_BASE}/v1/generate`,
        "POST",
        { Authorization: `Bearer ${clientToken}` },
        {}
      );

      // Step 4: Confirm shares stored client-side (STORED_CLIENT)
      const sharePairIds = [shares.SECP256K1?.id, shares.ED25519?.id].filter(Boolean);
      if (sharePairIds.length > 0) {
        await httpJson<void>(
          `${PORTAL_API_BASE}/clients/me/signing-share-pairs`,
          "PATCH",
          { Authorization: `Bearer ${clientToken}` },
          { signingSharePairIds: sharePairIds, status: "STORED_CLIENT" }
        );
      }

      // Fetch derived permanent blockchain addresses (TRON + EVM/Polygon)
      const details = await httpJson<Record<string, unknown>>(
        `${PORTAL_API_BASE}/clients/me`,
        "GET",
        { Authorization: `Bearer ${clientToken}` }
      );
      const wallets = (details.wallets as Array<Record<string, unknown>>) ?? [];
      const secpWallet = wallets.find((w) => w.curve === "SECP256K1") ?? wallets[0];
      const tatumWalletId = String(secpWallet?.id || tatumClientId);
      const ns = ((details.metadata as Record<string, unknown>)?.namespaces ??
        {}) as Record<string, Record<string, unknown>>;
      tronAddress = String(ns.tron?.address || "");
      polygonAddress = String(ns.eip155?.address || "");

      const encryptedShare = await encryptServerSecret(shares.SECP256K1.share);
      const encryptedToken = await encryptServerSecret(clientToken);

      const { data: insertedMpc, error: mpcErr } = await supabase
        .from("user_mpc_wallets")
        .upsert(
          {
            user_id: userId,
            environment: env,
            tatum_client_id: tatumClientId,
            tatum_wallet_id: tatumWalletId,
            curve: "SECP256K1",
            secp256k1_public_key: secpWallet?.publicKey ?? null,
            encrypted_secp256k1_share: encryptedShare,
            encrypted_client_token: encryptedToken,
            provisioning_status: "ACTIVE",
            idempotency_key: opKey,
          },
          { onConflict: "user_id,environment" }
        )
        .select()
        .single();
      if (mpcErr) throw new Error(mpcErr.message);
      mpcRow = insertedMpc;
    }

    if (!(await isValidTronAddress(tronAddress))) {
      throw new Error(`Invalid TRON address returned by Tatum: ${tronAddress}`);
    }
    if (!isValidPolygonAddress(polygonAddress)) {
      throw new Error(`Invalid Polygon address returned by Tatum: ${polygonAddress}`);
    }

    const tronCfg = REGISTRY[env].USDT;
    const polyCfg = REGISTRY[env].USDC;
    const webhookBase = (
      Deno.env.get("SAFIPAY_PUBLIC_WEBHOOK_BASE_URL") ||
      "https://bustling-pink-squid-88.hostingersite.com"
    ).replace(/\/+$/, "");

    const [tronSubId, polySubId] = await Promise.all([
      ensureSubscription(
        apiKey,
        tronCfg.tatumChain,
        tronAddress,
        `${webhookBase}/api/webhooks/tatum/tron`
      ),
      ensureSubscription(
        apiKey,
        polyCfg.tatumChain,
        polygonAddress,
        `${webhookBase}/api/webhooks/tatum/polygon`
      ),
    ]);

    const { data: tronAddrRow } = await supabase
      .from("wallet_addresses")
      .upsert(
        {
          user_id: userId,
          mpc_wallet_id: mpcRow?.id,
          environment: env,
          network_key: "TRON",
          asset_symbol: "USDT",
          address: tronAddress,
          address_role: "DEPOSIT",
          token_contract: tronCfg.contractAddress,
          tatum_subscription_id: tronSubId,
          status: "ACTIVE",
        },
        { onConflict: "user_id,environment,network_key,address_role" }
      )
      .select("id")
      .single();

    const { data: polyAddrRow } = await supabase
      .from("wallet_addresses")
      .upsert(
        {
          user_id: userId,
          mpc_wallet_id: mpcRow?.id,
          environment: env,
          network_key: "POLYGON",
          asset_symbol: "USDC",
          address: polygonAddress,
          address_role: "DEPOSIT",
          token_contract: polyCfg.contractAddress,
          tatum_subscription_id: polySubId,
          status: "ACTIVE",
        },
        { onConflict: "user_id,environment,network_key,address_role" }
      )
      .select("id")
      .single();

    if (tronAddrRow?.id) {
      await supabase.from("wallet_deposit_addresses").upsert(
        {
          user_id: userId,
          wallet_address_id: tronAddrRow.id,
          environment: env,
          asset_symbol: "USDT",
          network_key: "TRON",
          contract_address: tronCfg.contractAddress,
          address: tronAddress,
          tatum_subscription_id: tronSubId,
          is_permanent: true,
        },
        { onConflict: "user_id,environment,asset_symbol,network_key" }
      );
    }

    if (polyAddrRow?.id) {
      await supabase.from("wallet_deposit_addresses").upsert(
        {
          user_id: userId,
          wallet_address_id: polyAddrRow.id,
          environment: env,
          asset_symbol: "USDC",
          network_key: "POLYGON",
          contract_address: polyCfg.contractAddress,
          address: polygonAddress,
          tatum_subscription_id: polySubId,
          is_permanent: true,
        },
        { onConflict: "user_id,environment,asset_symbol,network_key" }
      );
    }

    await Promise.all([
      ensureAssetRow(supabase, userId, "USDT", env),
      ensureAssetRow(supabase, userId, "USDC", env),
    ]);

    await supabase
      .from("wallet_provider_operations")
      .update({
        status: "SUCCEEDED",
        provider_ref: String(mpcRow?.tatum_wallet_id || tatumClientId),
        updated_at: new Date().toISOString(),
      })
      .eq("idempotency_key", opKey);

    await supabase.from("wallet_audit_logs").insert({
      actor_id: userId,
      actor_role: "SYSTEM",
      action: "PERMANENT_WALLET_PROVISIONED",
      target_table: "user_mpc_wallets",
      target_id: mpcRow?.id ?? null,
      details: { environment: env, tronAddress, polygonAddress, via: "edge_function" },
    });

    return { tronAddress, polygonAddress };
  } catch (err) {
    const msg = redactSecrets(err instanceof Error ? err.message : "Provision error");
    await supabase
      .from("wallet_provider_operations")
      .update({ status: "FAILED", error_message: msg, updated_at: new Date().toISOString() })
      .eq("idempotency_key", opKey);
    throw new Error(msg);
  }
}

serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });

  try {
    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
    );
    const token = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "").trim();
    if (!token) return jsonRes({ error: "Unauthorized" }, 401);

    const { data: authData, error: authErr } = await supabase.auth.getUser(token);
    if (authErr || !authData.user) return jsonRes({ error: "Unauthorized" }, 401);
    const userId = authData.user.id;

    const env = getEnv();
    const apiKey = getTatumKey(env);
    const action = new URL(req.url).pathname.split("/").pop() || "overview";

    if (req.method === "GET" || action === "overview") {
      let provisioningNote: string | null = null;
      const { data: existingAddrs } = await supabase
        .from("wallet_deposit_addresses")
        .select("*")
        .eq("user_id", userId)
        .eq("environment", env);

      let addrs = existingAddrs ?? [];
      if (addrs.length < 2 && apiKey && !apiKey.startsWith("PENDING_")) {
        try {
          await provisionPermanentWallets(supabase, userId, env, apiKey);
          const { data: refreshed } = await supabase
            .from("wallet_deposit_addresses")
            .select("*")
            .eq("user_id", userId)
            .eq("environment", env);
          addrs = refreshed ?? [];
        } catch (e) {
          provisioningNote = redactSecrets(e instanceof Error ? e.message : "Provisioning pending");
        }
      } else if (addrs.length < 2) {
        provisioningNote = `Tatum ${env} key not set in backend secrets.`;
      }

      const [usdtAsset, usdcAsset, { data: deposits }, { data: withdrawals }, { data: transactions }] =
        await Promise.all([
          ensureAssetRow(supabase, userId, "USDT", env),
          ensureAssetRow(supabase, userId, "USDC", env),
          supabase
            .from("wallet_deposits")
            .select("*")
            .eq("user_id", userId)
            .eq("environment", env)
            .order("detected_at", { ascending: false })
            .limit(30),
          supabase
            .from("wallet_withdrawals")
            .select("*")
            .eq("user_id", userId)
            .eq("environment", env)
            .order("created_at", { ascending: false })
            .limit(30),
          supabase
            .from("wallet_transactions")
            .select("*")
            .eq("user_id", userId)
            .eq("environment", env)
            .order("created_at", { ascending: false })
            .limit(50),
        ]);

      const reg = REGISTRY[env];
      const usdtAddr = addrs.find((a) => a.asset_symbol === "USDT")?.address ?? null;
      const usdcAddr = addrs.find((a) => a.asset_symbol === "USDC")?.address ?? null;

      return jsonRes({
        environment: env,
        provisioningStatus: addrs.length >= 2 ? "ACTIVE" : "PENDING",
        provisioningNote,
        assets: {
          USDT: {
            symbol: "USDT",
            networkKey: "TRON",
            networkDisplayName: reg.USDT.networkDisplayName,
            standard: reg.USDT.standard,
            contractAddress: reg.USDT.contractAddress,
            decimals: 6,
            requiredConfirmations: reg.USDT.requiredConfirmations,
            minDeposit: reg.USDT.minDeposit,
            minWithdrawal: reg.USDT.minWithdrawal,
            depositAddress: usdtAddr,
            availableBalance: usdtAsset?.available_balance ?? "0.000000",
            pendingBalance: usdtAsset?.pending_balance ?? "0.000000",
            reservedBalance: usdtAsset?.reserved_balance ?? "0.000000",
            explorerAddressUrl: usdtAddr ? `${reg.USDT.explorerAddressBaseUrl}${usdtAddr}` : null,
          },
          USDC: {
            symbol: "USDC",
            networkKey: "POLYGON",
            networkDisplayName: reg.USDC.networkDisplayName,
            standard: reg.USDC.standard,
            contractAddress: reg.USDC.contractAddress,
            decimals: 6,
            requiredConfirmations: reg.USDC.requiredConfirmations,
            minDeposit: reg.USDC.minDeposit,
            minWithdrawal: reg.USDC.minWithdrawal,
            depositAddress: usdcAddr,
            availableBalance: usdcAsset?.available_balance ?? "0.000000",
            pendingBalance: usdcAsset?.pending_balance ?? "0.000000",
            reservedBalance: usdcAsset?.reserved_balance ?? "0.000000",
            explorerAddressUrl: usdcAddr ? `${reg.USDC.explorerAddressBaseUrl}${usdcAddr}` : null,
          },
        },
        deposits: deposits ?? [],
        withdrawals: withdrawals ?? [],
        transactions: transactions ?? [],
      });
    }

    const body = (await req.json().catch(() => ({}))) as Record<string, unknown>;

    if (action === "withdraw" && req.method === "POST") {
      const asset = String(body.asset || "USDT").toUpperCase() as AssetSymbol;
      if (asset !== "USDT" && asset !== "USDC") {
        return jsonRes({ error: "Only USDT and USDC are supported." }, 400);
      }
      const cfg = REGISTRY[env][asset];
      const dest = String(body.destinationAddress || "").trim();
      if (dest.toLowerCase() === BLOCKED_BRIDGED_USDC_E) {
        return jsonRes({ error: "Destination cannot be bridged USDC.e contract." }, 400);
      }
      const validAddr =
        cfg.networkKey === "TRON" ? await isValidTronAddress(dest) : isValidPolygonAddress(dest);
      if (!validAddr) {
        return jsonRes({ error: `Invalid ${cfg.networkKey} destination address.` }, 400);
      }
      const grossUnits = parseUnits6(body.amount);
      const minUnits = parseUnits6(cfg.minWithdrawal);
      if (grossUnits < minUnits) {
        return jsonRes({ error: `Minimum withdrawal is ${cfg.minWithdrawal} ${asset}` }, 400);
      }
      const feeUnits = cfg.fixedWithdrawalFeeUnits;
      if (grossUnits <= feeUnits) {
        return jsonRes({ error: "Amount must exceed network fee." }, 400);
      }
      const netUnits = grossUnits - feeUnits;
      const assetRow = await ensureAssetRow(supabase, userId, asset, env);
      const availUnits = parseUnits6(assetRow?.available_balance ?? "0.000000");
      if (availUnits < grossUnits) {
        return jsonRes({ error: `Insufficient ${asset} available balance.` }, 400);
      }

      if (String(body.mode || "quote").toLowerCase() === "quote") {
        return jsonRes({
          quote: {
            asset,
            networkKey: cfg.networkKey,
            grossAmount: formatUnits6(grossUnits),
            networkFee: formatUnits6(feeUnits),
            netAmount: formatUnits6(netUnits),
            availableBalance: formatUnits6(availUnits),
          },
        });
      }

      const idemKey =
        req.headers.get("Idempotency-Key") ||
        String(body.idempotencyKey || `wd_${userId}_${Date.now()}`);

      const { data: existingWd } = await supabase
        .from("wallet_withdrawals")
        .select("*")
        .eq("idempotency_key", idemKey)
        .maybeSingle();
      if (existingWd) return jsonRes({ withdrawal: existingWd, replayed: true }, 200);

      const newAvail = availUnits - grossUnits;
      const curReserved = parseUnits6(assetRow?.reserved_balance ?? "0.000000");
      const newReserved = curReserved + grossUnits;

      await supabase
        .from("wallet_assets")
        .update({
          available_balance: formatUnits6(newAvail),
          reserved_balance: formatUnits6(newReserved),
          updated_at: new Date().toISOString(),
        })
        .eq("user_id", userId)
        .eq("environment", env)
        .eq("asset_symbol", asset);

      const { data: wdRow, error: wdErr } = await supabase
        .from("wallet_withdrawals")
        .insert({
          user_id: userId,
          environment: env,
          asset_symbol: asset,
          network_key: cfg.networkKey,
          destination_address: dest,
          gross_amount: formatUnits6(grossUnits),
          fee_amount: formatUnits6(feeUnits),
          net_amount: formatUnits6(netUnits),
          status: "RESERVED",
          idempotency_key: idemKey,
        })
        .select()
        .single();
      if (wdErr) return jsonRes({ error: wdErr.message }, 500);

      await supabase.from("wallet_transactions").insert({
        user_id: userId,
        environment: env,
        tx_kind: "WITHDRAWAL",
        asset_symbol: asset,
        network_key: cfg.networkKey,
        amount: formatUnits6(grossUnits),
        fee_amount: formatUnits6(feeUnits),
        status: "RESERVED",
        idempotency_key: `tx_${idemKey}`,
        metadata: { destination: dest },
      });

      return jsonRes({ withdrawal: wdRow, replayed: false }, 201);
    }

    return jsonRes({ error: "Unsupported endpoint action." }, 404);
  } catch (err) {
    return jsonRes(
      { error: redactSecrets(err instanceof Error ? err.message : "Internal error") },
      500
    );
  }
});
