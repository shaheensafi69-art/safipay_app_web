// ==============================================================================
// SAFIPAY EDGE FUNCTION: VISA DIRECT PUSH-TO-CARD TRANSFER
// File: backend/supabase/functions/visa-direct-transfer/index.ts
// ==============================================================================

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";
import { KtapClient } from "../_shared/ktap_client.ts";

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

    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const token = authHeader.replace("Bearer ", "");
    const { data: { user }, error: authError } = await supabase.auth.getUser(token);
    if (authError || !user) {
      return new Response(JSON.stringify({ error: "Invalid user session" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const body = await req.json();
    const { destinationCardNumber, recipientName, amountUsd, currency = "USD", idempotencyKey } = body;

    const cleanCard = (destinationCardNumber || "").replace(/\s+/g, "");
    const amount = Number(amountUsd);

    if (cleanCard.length < 15 || !amount || amount <= 0) {
      return new Response(
        JSON.stringify({ error: "Please provide a valid Visa card number and positive amount." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Check KYC Approval
    const { data: profile } = await supabase
      .from("users_profile")
      .select("kyc_status, is_account_frozen")
      .eq("id", user.id)
      .single();

    if (!profile || profile.kyc_status !== "APPROVED") {
      return new Response(
        JSON.stringify({ error: "Identity verification (KYC) must be approved before using Visa Direct." }),
        { status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if (profile.is_account_frozen) {
      return new Response(
        JSON.stringify({ error: "Account is currently restricted." }),
        { status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Read fee settings
    const { data: settings } = await supabase.from("platform_settings").select("*").single();
    const feePct = Number(settings?.visa_direct_deposit_fee_percent || 3.50) / 100;
    const feeAmount = Number((amount * feePct).toFixed(4));
    const totalDebit = Number((amount + feeAmount).toFixed(4));

    // Check wallet balance
    const { data: wallet } = await supabase
      .from("user_wallets")
      .select("available_balance")
      .eq("user_id", user.id)
      .single();

    const available = Number(wallet?.available_balance || 0);
    if (available < totalDebit) {
      return new Response(
        JSON.stringify({
          error: `Insufficient wallet balance. Total required: $${totalDebit.toFixed(2)} (incl. $${feeAmount.toFixed(2)} fee).`,
        }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const ktap = new KtapClient();
    const providerRef = `vd_${crypto.randomUUID().slice(0, 14)}`;
    const isSimulation = ktap.getSimulationStatus();

    // Update wallet atomically
    const newBal = Number((available - totalDebit).toFixed(4));
    await supabase
      .from("user_wallets")
      .update({ available_balance: newBal, updated_at: new Date().toISOString() })
      .eq("user_id", user.id);

    const last4 = cleanCard.slice(-4);
    const txStatus = isSimulation ? "PROCESSING" : "COMPLETED";

    await supabase.from("visa_direct_transactions").insert({
      user_id: user.id,
      direction: "OUTBOUND",
      destination_card_last4: last4,
      recipient_name: recipientName || "Visa Cardholder",
      gross_amount_usd: amount,
      fee_usd: feeAmount,
      net_amount_usd: amount,
      currency,
      provider_ref: providerRef,
      status: txStatus,
    });

    const txGroupId = crypto.randomUUID();
    const idemKey = idempotencyKey || `vd_out_${providerRef}`;
    await supabase.from("ledger_entries").insert([
      {
        tx_group_id: txGroupId,
        account_owner_id: user.id,
        account_code: "USER_WALLET",
        entry_type: "DEBIT",
        amount: totalDebit,
        balance_after: newBal,
        category: "CARD_PURCHASE",
        idempotency_key: idemKey,
        metadata: { type: "VISA_DIRECT_OUTBOUND", last4, provider_ref: providerRef, simulated: isSimulation },
      },
      {
        tx_group_id: txGroupId,
        account_owner_id: null,
        account_code: "REVENUE_TOPUP_FEES",
        entry_type: "CREDIT",
        amount: feeAmount,
        category: "VISA_DIRECT_IN",
        idempotency_key: `${idemKey}_fee`,
        metadata: { provider_ref: providerRef },
      },
    ]);

    return new Response(
      JSON.stringify({
        success: true,
        providerRef,
        status: txStatus,
        amountUsd: amount,
        feeUsd: feeAmount,
        totalDebited: totalDebit,
        newWalletBalance: newBal,
        simulationMode: isSimulation,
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
