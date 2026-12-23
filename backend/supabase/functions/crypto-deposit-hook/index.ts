// ==============================================================================
// SAFIPAY EDGE FUNCTION: CRYPTO DEPOSIT CONFIRMATION & FEE ENGINE
// File: backend/supabase/functions/crypto-deposit-hook/index.ts
// ==============================================================================

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const reply = (payload: unknown, status: number) => new Response(
    JSON.stringify(payload), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } }
  );
  if (req.method !== "POST") return reply({ error: "POST required" }, 405);
  // This is an internal settlement endpoint, never a public provider webhook.
  // The trusted backend must verify the chain event and beneficiary first.
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!key || req.headers.get("Authorization") !== `Bearer ${key}`) {
    return reply({ error: "Trusted settlement service required" }, 403);
  }
  try {
    const { userId, txHash, network, tokenSymbol, grossAmountUsd } = await req.json();
    if (typeof userId !== "string" || typeof txHash !== "string" ||
        typeof network !== "string" || typeof tokenSymbol !== "string" ||
        typeof grossAmountUsd !== "number" || !Number.isFinite(grossAmountUsd) ||
        grossAmountUsd <= 0) return reply({ error: "Invalid deposit" }, 400);
    const client = createClient(Deno.env.get("SUPABASE_URL")!, key);
    const { data, error } = await client.rpc("post_confirmed_crypto_deposit", {
      p_user: userId, p_hash: txHash, p_network: network.toUpperCase(),
      p_token: tokenSymbol.toUpperCase(), p_amount: grossAmountUsd,
    });
    if (error || data?.success !== true) {
      return reply({ error: "Deposit could not be posted" }, error?.code === "P0001" ? 409 : 500);
    }
    return reply(data, 200);
  } catch {
    return reply({ error: "Unable to process deposit" }, 500);
  }
});
