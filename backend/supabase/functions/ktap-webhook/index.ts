// ==============================================================================
// SAFIPAY EDGE FUNCTION: KTAP WEBHOOK PROCESSOR (RAW HMAC + INBOX + 3DS)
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
    const timestamp = req.headers.get("X-KTAP-Timestamp");
    const signature = req.headers.get("X-KTAP-Signature");
    const deliveryId = req.headers.get("X-KTAP-Delivery");

    const ktap = new KtapClient();
    const isValid = await ktap.verifyHmacSignature(
      rawBody,
      timestamp,
      signature,
      webhookSecret,
      300
    );
    if (!isValid) {
      return new Response(JSON.stringify({ error: "Invalid webhook signature or stale timestamp" }), {
        status: 401,
        headers: { "Content-Type": "application/json" },
      });
    }

    const envelope = JSON.parse(rawBody);
    const eventId = String(envelope.id || deliveryId || "");
    const eventType = String(envelope.type || req.headers.get("X-KTAP-Event") || "unknown");
    const data = envelope.data || {};

    if (!eventId) {
      return new Response(JSON.stringify({ error: "Missing event id" }), { status: 400 });
    }

    // Persist verified delivery into durable webhook_events inbox with unique event_id deduplication
    const { error: inboxErr } = await supabase.from("webhook_events").insert({
      provider: "KTAP",
      event_type: eventType,
      external_event_id: eventId,
      delivery_id: deliveryId || eventId,
      payload: envelope,
      status: "PENDING",
      verification_status: "VERIFIED",
      processing_status: "PENDING",
      raw_timestamp: timestamp ? Number(timestamp) : null,
      event_created_at: envelope.created_at || null,
      received_at: new Date().toISOString(),
    });

    if (inboxErr && (inboxErr.code === "23505" || inboxErr.message.toLowerCase().includes("duplicate"))) {
      return new Response(JSON.stringify({ received: true, duplicate: true, eventId }), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      });
    }

    const ktapCardId = String(data.card_id || "");
    const { data: card } = ktapCardId
      ? await supabase
          .from("virtual_cards")
          .select("id, user_id, cumulative_60d_volume, card_balance_usd")
          .eq("ktap_card_id", ktapCardId)
          .maybeSingle()
      : { data: null };

    // Priority 3DS challenge handling
    if (eventType === "card.3ds_challenge") {
      const autoApproved = Boolean(data.auto_approved);
      await supabase.from("card_3ds_challenges").upsert(
        {
          challenge_code: String(data.code || ""),
          event_id: eventId,
          card_id: card?.id ?? null,
          ktap_card_id: ktapCardId,
          user_id: card?.user_id ?? data.partner_ref ?? null,
          partner_ref: data.partner_ref ?? null,
          merchant: String(data.merchant || "Online Merchant"),
          merchant_country: data.merchant_country ?? null,
          amount: Number(data.amount || 0),
          currency: String(data.currency || "USD"),
          auto_approved: autoApproved,
          decision: autoApproved ? "AUTO_APPROVED" : "PENDING",
          occurred_at: data.occurred_at || new Date().toISOString(),
          expires_at: new Date(Date.now() + 5 * 60 * 1000).toISOString(),
        },
        { onConflict: "event_id" }
      );
    } else if (eventType === "card.authorized" && card) {
      const amountUsd = Number(data.amount_usd || 0);
      await supabase.from("card_transactions").upsert(
        {
          card_id: card.id,
          ktap_card_id: ktapCardId,
          user_id: card.user_id,
          ktap_tx_id: String(data.transaction_id || eventId),
          tx_type: "AUTHORIZATION",
          merchant_name: String(data.merchant || "Online Merchant"),
          mcc: String(data.mcc_code || "0000"),
          mcc_category: data.mcc_category ?? null,
          merchant_country: data.merchant_country ?? null,
          billing_amount_usd: amountUsd,
          original_amount: Number(data.original_amount || amountUsd),
          original_currency: String(data.original_currency || "USD"),
          provider_fee_usd: Number(data.fee_usd || 0),
          safipay_fee_usd: Number(data.fee_usd || 0),
          fee_breakdown: data.fee_breakdown || {},
          status: "PENDING",
          is_pending: true,
          raw_event_id: eventId,
          occurred_at: data.occurred_at || new Date().toISOString(),
        },
        { onConflict: "ktap_tx_id" }
      );
    } else if (eventType === "card.transaction" && card) {
      const txId = String(data.transaction_id || eventId);
      const { data: existing } = await supabase
        .from("card_transactions")
        .select("id, original_amount, billing_amount_usd, provider_fee_usd")
        .eq("ktap_tx_id", txId)
        .maybeSingle();

      const eventKind = String(data.event || "").toLowerCase();
      const txType =
        eventKind === "refund"
          ? "REFUND"
          : eventKind === "reversal"
            ? "REVERSAL"
            : "SETTLEMENT";

      if (existing) {
        const keepAuthFigures =
          txType === "SETTLEMENT" &&
          Number(existing.original_amount || 0) === Number(data.original_amount || 0);
        await supabase
          .from("card_transactions")
          .update({
            tx_type: txType,
            status: txType === "REVERSAL" ? "REVERSED" : txType === "REFUND" ? "REFUNDED" : "SETTLED",
            is_pending: false,
            billing_amount_usd: keepAuthFigures ? existing.billing_amount_usd : Number(data.amount_usd || 0),
            updated_at: new Date().toISOString(),
          })
          .eq("id", existing.id);
      } else {
        await supabase.from("card_transactions").insert({
          card_id: card.id,
          ktap_card_id: ktapCardId,
          user_id: card.user_id,
          ktap_tx_id: txId,
          tx_type: txType,
          merchant_name: String(data.merchant || "Merchant"),
          billing_amount_usd: Number(data.amount_usd || 0),
          original_amount: Number(data.original_amount || 0),
          original_currency: String(data.original_currency || "USD"),
          status: txType === "REVERSAL" ? "REVERSED" : "SETTLED",
          is_pending: false,
          raw_event_id: eventId,
          occurred_at: data.occurred_at || new Date().toISOString(),
        });
      }
    } else if (eventType === "card.declined" && card) {
      const reasonObj = data.decline_reason || {};
      await supabase.from("card_transactions").upsert(
        {
          card_id: card.id,
          ktap_card_id: ktapCardId,
          user_id: card.user_id,
          ktap_tx_id: String(data.transaction_id || eventId),
          tx_type: "DECLINED",
          merchant_name: String(data.merchant || "Merchant"),
          billing_amount_usd: Number(data.amount_usd || 0),
          original_amount: Number(data.original_amount || 0),
          original_currency: String(data.original_currency || "USD"),
          provider_fee_usd: 0,
          safipay_fee_usd: 0,
          status: "DECLINED",
          is_pending: false,
          decline_reason: String(reasonObj.message || reasonObj.code || "Declined"),
          decline_reason_json: reasonObj,
          raw_event_id: eventId,
          occurred_at: data.occurred_at || new Date().toISOString(),
        },
        { onConflict: "ktap_tx_id" }
      );
      if (reasonObj.card_blocked) {
        await supabase
          .from("virtual_cards")
          .update({ status: "BLOCKED", provider_status: "BLOCKED" })
          .eq("id", card.id);
      }
    } else if (
      (eventType === "deposit.credited" ||
        eventType === "card.deposit" ||
        eventType === "card.deposited" ||
        eventType === "card.crypto_deposit") &&
      card
    ) {
      const creditedUsd = Number(data.credited_usd || data.amount_usd || data.amount || 0);
      if (creditedUsd > 0) {
        const nextBalance = Number(card.card_balance_usd || 0) + creditedUsd;
        await supabase
          .from("virtual_cards")
          .update({
            card_balance_usd: nextBalance,
            last_activity_at: new Date().toISOString(),
            updated_at: new Date().toISOString(),
          })
          .eq("id", card.id);

        const token = String(data.token || data.asset || data.currency || "USDC").toUpperCase();
        const network = String(data.network || data.chain || "CRYPTO").toUpperCase();
        const rawRef = String(data.deposit_id || data.transaction_id || data.tx_hash || eventId);
        const depTxId = rawRef.startsWith("dep_") ? rawRef : `dep_${rawRef}`;
        await supabase.from("card_transactions").upsert(
          {
            card_id: card.id,
            ktap_card_id: ktapCardId,
            user_id: card.user_id,
            ktap_tx_id: depTxId,
            tx_type: "DEPOSIT",
            merchant_name: `Direct Crypto Deposit (${token} • ${network})`,
            mcc: "0000",
            billing_amount_usd: creditedUsd,
            original_amount: Number(data.original_amount || creditedUsd),
            original_currency: token,
            provider_fee_usd: Number(data.fee_usd || 0),
            safipay_fee_usd: Number(data.fee_usd || 0),
            status: "SETTLED",
            is_pending: false,
            raw_event_id: eventId,
            occurred_at: data.occurred_at || new Date().toISOString(),
          },
          { onConflict: "ktap_tx_id" }
        );
      }
    } else if (eventType === "card.status_changed" && card && data.status) {
      await supabase
        .from("virtual_cards")
        .update({
          status: String(data.status).toUpperCase(),
          provider_status: String(data.status).toUpperCase(),
        })
        .eq("id", card.id);
    } else if (eventType === "card.closed" && card) {
      await supabase
        .from("virtual_cards")
        .update({ status: "DELETED", provider_status: "DELETED", closed_at: new Date().toISOString() })
        .eq("id", card.id);
    }

    await supabase
      .from("webhook_events")
      .update({
        status: "PROCESSED",
        processing_status: "PROCESSED",
        processed_at: new Date().toISOString(),
      })
      .eq("external_event_id", eventId);

    return new Response(JSON.stringify({ received: true, eventId, eventType }), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    });
  } catch (err: any) {
    return new Response(JSON.stringify({ error: err?.message || "Webhook failure" }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
