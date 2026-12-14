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

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    const body = await req.json();
    const { userId, txHash, network, tokenSymbol, grossAmountUsd } = body;

    if (!userId || !txHash || !grossAmountUsd) {
      return new Response(JSON.stringify({ error: "Missing required deposit fields" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const gross = Number(grossAmountUsd);
    if (gross <= 0) {
      return new Response(JSON.stringify({ error: "Deposit amount must be positive" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Check idempotency by txHash
    const { data: existingEntry } = await supabase
      .from("ledger_entries")
      .select("id")
      .eq("idempotency_key", `crypto_dep_${txHash}`)
      .maybeSingle();

    if (existingEntry) {
      return new Response(JSON.stringify({ status: "already_credited" }), {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Read platform settings fee
    const { data: settings } = await supabase.from("platform_settings").select("*").single();
    const feePct = Number(settings?.crypto_topup_fee_percent || 3.25) / 100;
    const feeAmount = Number((gross * feePct).toFixed(4));
    const netCredit = Number((gross - feeAmount).toFixed(4));

    // Credit user wallet
    const { data: wallet } = await supabase
      .from("user_wallets")
      .select("available_balance")
      .eq("user_id", userId)
      .single();

    const currentBal = Number(wallet?.available_balance || 0);
    const newBal = currentBal + netCredit;

    await supabase
      .from("user_wallets")
      .update({ available_balance: newBal, updated_at: new Date().toISOString() })
      .eq("user_id", userId);

    // Record ledger entries
    const txGroupId = crypto.randomUUID();
    await supabase.from("ledger_entries").insert([
      {
        tx_group_id: txGroupId,
        account_owner_id: userId,
        account_code: "USER_WALLET",
        entry_type: "CREDIT",
        amount: netCredit,
        balance_after: newBal,
        category: "CRYPTO_DEPOSIT",
        idempotency_key: `crypto_dep_${txHash}`,
        metadata: {
          tx_hash: txHash,
          network: network || "TRC20",
          token: tokenSymbol || "USDT",
          gross_amount: gross,
          fee_amount: feeAmount,
        },
      },
      {
        tx_group_id: txGroupId,
        account_owner_id: null,
        account_code: "REVENUE_TOPUP_FEES",
        entry_type: "CREDIT",
        amount: feeAmount,
        category: "CRYPTO_DEPOSIT",
        idempotency_key: `crypto_fee_${txHash}`,
        metadata: { tx_hash: txHash },
      },
    ]);

    return new Response(
      JSON.stringify({
        success: true,
        grossAmount: gross,
        feeAmount,
        netCredit,
        newBalance: newBal,
      }),
      { headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (err: any) {
    return new Response(JSON.stringify({ error: err.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
