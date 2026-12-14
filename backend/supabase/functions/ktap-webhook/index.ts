// ==============================================================================
// SAFIPAY EDGE FUNCTION: KTAP WEBHOOK PROCESSOR
// File: backend/supabase/functions/ktap-webhook/index.ts
// ==============================================================================

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";
import { KtapClient } from "../_shared/ktap_client.ts";

serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response("Method not allowed", { status: 405 });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const webhookSecret = Deno.env.get("KTAP_WEBHOOK_SECRET") || "";
    const supabase = createClient(supabaseUrl, supabaseServiceKey);

    const rawBody = await req.text();
    const signature = req.headers.get("X-Ktap-Signature") || "";

    const ktap = new KtapClient();
    const isValid = await ktap.verifyHmacSignature(rawBody, signature, webhookSecret);
    if (!isValid) {
      return new Response(JSON.stringify({ error: "Invalid webhook signature" }), {
        status: 401,
        headers: { "Content-Type": "application/json" },
      });
    }

    const event = JSON.parse(rawBody);
    const { event_type, data } = event;
    const ktapTxId = data.tx_id || data.id;

    // Idempotency check
    const { data: existingTx } = await supabase
      .from("card_transactions")
      .select("id")
      .eq("ktap_tx_id", ktapTxId)
      .maybeSingle();

    if (existingTx) {
      return new Response(JSON.stringify({ status: "already_processed" }), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      });
    }

    // Lookup virtual card
    const { data: card } = await supabase
      .from("virtual_cards")
      .select("id, user_id, cumulative_60d_volume")
      .eq("ktap_card_id", data.card_id)
      .single();

    if (!card) {
      console.warn(`Card not found for Ktap card ID: ${data.card_id}`);
      return new Response(JSON.stringify({ status: "card_not_found" }), { status: 200 });
    }

    const { data: settings } = await supabase.from("platform_settings").select("*").single();

    // --------------------------------------------------------------------------
    // EVENT: AUTHORIZATION OR SETTLEMENT (CARD SPEND)
    // --------------------------------------------------------------------------
    if (event_type === "card.authorization" || event_type === "card.settlement") {
      const amountUsd = Number(data.amount || 0);
      const merchant = data.merchant?.name || data.merchant_name || "Online Merchant";
      const mcc = data.merchant?.mcc || data.mcc || "0000";

      await supabase.from("card_transactions").insert({
        card_id: card.id,
        user_id: card.user_id,
        ktap_tx_id: ktapTxId,
        tx_type: event_type === "card.authorization" ? "AUTHORIZATION" : "SETTLEMENT",
        merchant_name: merchant,
        mcc,
        billing_amount_usd: amountUsd,
        original_amount: data.original_amount || amountUsd,
        original_currency: data.original_currency || "USD",
        status: "COMPLETED",
      });

      // Update 60-day cumulative volume & last activity
      const updatedVol = Number(card.cumulative_60d_volume || 0) + amountUsd;
      await supabase
        .from("virtual_cards")
        .update({
          cumulative_60d_volume: updatedVol,
          last_activity_at: new Date().toISOString(),
        })
        .eq("id", card.id);

      return new Response(JSON.stringify({ status: "success", type: "spend_recorded" }), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      });
    }

    // --------------------------------------------------------------------------
    // EVENT: VISA DIRECT PUSH-TO-CARD DEPOSIT
    // --------------------------------------------------------------------------
    if (event_type === "visadirect.deposit") {
      const grossAmount = Number(data.amount || 0);
      const feePercent = Number(settings?.visa_direct_deposit_fee_percent || 3.50) / 100;
      const feeAmount = Number((grossAmount * feePercent).toFixed(4));
      const netAmount = Number((grossAmount - feeAmount).toFixed(4));

      // Credit net amount to user wallet
      const { data: wallet } = await supabase
        .from("user_wallets")
        .select("available_balance")
        .eq("user_id", card.user_id)
        .single();

      const newBal = Number(wallet?.available_balance || 0) + netAmount;
      await supabase
        .from("user_wallets")
        .update({ available_balance: newBal, updated_at: new Date().toISOString() })
        .eq("user_id", card.user_id);

      // Record transaction
      await supabase.from("card_transactions").insert({
        card_id: card.id,
        user_id: card.user_id,
        ktap_tx_id: ktapTxId,
        tx_type: "VISA_DIRECT_DEPOSIT",
        merchant_name: "Visa Direct Inbound",
        billing_amount_usd: netAmount,
        safipay_fee_usd: feeAmount,
        status: "COMPLETED",
      });

      // Book margin to REVENUE_TOPUP_FEES
      const txGroupId = crypto.randomUUID();
      await supabase.from("ledger_entries").insert({
        tx_group_id: txGroupId,
        account_owner_id: card.user_id,
        account_code: "REVENUE_TOPUP_FEES",
        entry_type: "CREDIT",
        amount: feeAmount,
        category: "VISA_DIRECT_IN",
        idempotency_key: `vdirect_rev_${ktapTxId}`,
      });

      return new Response(JSON.stringify({ status: "success", type: "visadirect_credited" }), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      });
    }

    // --------------------------------------------------------------------------
    // EVENT: TRANSACTION DECLINED (COMPLIANCE DECLINE GUARD)
    // --------------------------------------------------------------------------
    if (event_type === "card.declined") {
      const declineReason = data.decline_reason || "Insufficient funds or merchant policy";

      await supabase.from("card_transactions").insert({
        card_id: card.id,
        user_id: card.user_id,
        ktap_tx_id: ktapTxId,
        tx_type: "DECLINED",
        merchant_name: data.merchant?.name || "Merchant",
        billing_amount_usd: Number(data.amount || 0),
        status: "DECLINED",
        decline_reason: declineReason,
      });

      // Increment profile decline count
      const { data: profile } = await supabase
        .from("users_profile")
        .select("declined_tx_count_30d, total_tx_count_30d")
        .eq("id", card.user_id)
        .single();

      const declCount = (profile?.declined_tx_count_30d || 0) + 1;
      const totCount = (profile?.total_tx_count_30d || 0) + 1;
      const freeDeclines = Number(settings?.free_declines_per_month || 3);
      const penaltyUsd = Number(settings?.decline_penalty_usd || 0.30);

      await supabase
        .from("users_profile")
        .update({ declined_tx_count_30d: declCount, total_tx_count_30d: totCount })
        .eq("id", card.user_id);

      // If declines exceed free quota, penalize or freeze card to keep global rate < 20%
      if (declCount > freeDeclines) {
        const { data: wallet } = await supabase
          .from("user_wallets")
          .select("available_balance")
          .eq("user_id", card.user_id)
          .single();

        const bal = Number(wallet?.available_balance || 0);
        if (bal >= penaltyUsd) {
          await supabase
            .from("user_wallets")
            .update({ available_balance: bal - penaltyUsd })
            .eq("user_id", card.user_id);

          await supabase.from("ledger_entries").insert({
            tx_group_id: crypto.randomUUID(),
            account_owner_id: card.user_id,
            account_code: "REVENUE_DECLINE_PENALTY",
            entry_type: "CREDIT",
            amount: penaltyUsd,
            category: "DECLINE_PENALTY",
            idempotency_key: `decline_pen_${ktapTxId}`,
          });
        } else {
          // Freeze card temporarily to prevent issuer penalties
          await ktap.updateCardState(data.card_id, "FROZEN");
          await supabase.from("virtual_cards").update({ status: "FROZEN" }).eq("id", card.id);
        }
      }

      return new Response(JSON.stringify({ status: "success", type: "decline_handled" }), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      });
    }

    return new Response(JSON.stringify({ status: "unhandled_event_type" }), { status: 200 });
  } catch (err: any) {
    return new Response(JSON.stringify({ error: err.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
