// ==============================================================================
// SAFIPAY EDGE FUNCTION: KTAP CARD ACTIONS (OFFICIAL PARTNER V1 ENDPOINTS)
// File: backend/supabase/functions/ktap-card-actions/index.ts
// ==============================================================================

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";
import { KtapClient, normalizeAndValidateLatinName } from "../_shared/ktap_client.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, idempotency-key",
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
    if (authErr || !authData.user) return jsonRes({ error: "Invalid user session" }, 401);
    const user = authData.user;
    const { data: restricted, error: restrictionError } = await supabase.rpc("account_is_restricted", { p_user: user.id });
    if (restrictionError || restricted) return jsonRes({ error: "Account is restricted." }, 403);

    const action = new URL(req.url).pathname.split("/").pop();
    const body = await req.json().catch(() => ({}));
    const ktap = new KtapClient();

    if (action === "issue") {
      const {
        initialLoadUsd = 10.0,
        accepted60DayPolicy = false,
        cardHolderName,
        phoneCountryCode,
        phone,
        email,
      } = body;
      if (!accepted60DayPolicy) {
        return jsonRes({ error: "You must accept the 60-day / $200 policy." }, 400);
      }

      const { data: profile } = await supabase
        .from("users_profile")
        .select("kyc_status, full_name, email, phone, is_account_frozen")
        .eq("id", user.id)
        .maybeSingle();

      if (!profile || String(profile.kyc_status).toUpperCase() !== "APPROVED") {
        return jsonRes({ error: "Approved KYC is required to issue a card." }, 403);
      }
      if (profile.is_account_frozen) {
        return jsonRes({ error: "Account is frozen." }, 403);
      }

      const nameCheck = normalizeAndValidateLatinName(
        String(cardHolderName || profile.full_name || "SAFIPAY MEMBER")
      );
      if (!nameCheck.valid) {
        return jsonRes({ error: nameCheck.reason, code: "INVALID_NAME" }, 400);
      }

      const orderKey =
        req.headers.get("Idempotency-Key") ||
        String(body.idempotencyKey || `issue_${user.id.slice(0, 8)}_${Date.now()}`);

      const issued = await ktap.issueVirtualCard({
        userId: user.id,
        cardholderName: nameCheck.normalized,
        phoneCountryCode: Number(phoneCountryCode || 1),
        phone: String(phone || profile.phone || "").replace(/\D+/g, ""),
        email: String(email || profile.email || user.email || ""),
        idempotencyKey: orderKey,
      });

      const { data: insertedCard, error: insertErr } = await supabase
        .from("virtual_cards")
        .insert({
          user_id: user.id,
          ktap_card_id: issued.ktapCardId,
          partner_ref: user.id,
          card_holder_name: issued.cardholderName,
          card_last4: issued.cardLast4,
          expiry_month: issued.expiryMonth,
          expiry_year: issued.expiryYear,
          card_label: "SafiPay Visa Platinum",
          status: "ACTIVE",
          provider_status: issued.status,
          three_ds_method: "webhook",
          accepted_60day_policy: true,
          issuance_idempotency_key: orderKey,
        })
        .select()
        .single();
      if (insertErr) throw new Error(insertErr.message);

      if (Number(initialLoadUsd) > 0) {
        await ktap.loadCardFromFloat(
          issued.ktapCardId,
          Number(initialLoadUsd),
          `${orderKey}_topup`
        );
      }

      return jsonRes({ success: true, card: insertedCard }, 201);
    }

    if (action === "pan-token" || action === "reveal") {
      const cardId = String(body.cardId || "");
      const { data: card } = await supabase
        .from("virtual_cards")
        .select("ktap_card_id, user_id, card_last4, expiry_month, expiry_year")
        .eq("id", cardId)
        .eq("user_id", user.id)
        .maybeSingle();
      if (!card) return jsonRes({ error: "Card not found" }, 404);

      if (!ktap.getSimulationStatus()) {
        // Return single-use 60s URL so the device fetches PAN/CVV directly (never passes through SafiPay backend)
        const tokenData = await ktap.mintPanToken(card.ktap_card_id);
        return jsonRes({ mode: "token", ...tokenData });
      }
      return jsonRes({
        mode: "simulation",
        pan: `453289014402${String(card.card_last4 || "0000")}`,
        cvv: "842",
        expiryMonth: card.expiry_month,
        expiryYear: card.expiry_year,
        simulation: true,
      });
    }

    if (action === "load" || action === "unload") {
      const { cardId, amountUsd } = body;
      const amt = Number(amountUsd);
      if (!Number.isFinite(amt) || amt <= 0) return jsonRes({ error: "Invalid amount" }, 400);
      const { data: card } = await supabase
        .from("virtual_cards")
        .select("ktap_card_id")
        .eq("id", cardId)
        .eq("user_id", user.id)
        .maybeSingle();
      if (!card) return jsonRes({ error: "Card not found" }, 404);

      const key =
        req.headers.get("Idempotency-Key") ||
        String(body.idempotencyKey || `${action}_${cardId}_${Date.now()}`);
      const res =
        action === "load"
          ? await ktap.loadCardFromFloat(card.ktap_card_id, amt, key)
          : await ktap.unloadCardToFloat(card.ktap_card_id, amt, key);
      return jsonRes({ success: true, result: res });
    }

    if (action === "toggle-freeze") {
      const { cardId } = body;
      const { data: card } = await supabase
        .from("virtual_cards")
        .select("ktap_card_id, status")
        .eq("id", cardId)
        .eq("user_id", user.id)
        .maybeSingle();
      if (!card || card.status === "DELETED" || card.status === "CLOSED") {
        return jsonRes({ error: "Card cannot be modified" }, 400);
      }
      const nextFrozen = card.status !== "FROZEN";
      await ktap.freezeCard(card.ktap_card_id, nextFrozen);
      const nextStatus = nextFrozen ? "FROZEN" : "ACTIVE";
      await supabase.from("virtual_cards").update({ status: nextStatus }).eq("id", cardId);
      return jsonRes({ success: true, status: nextStatus });
    }

    if (action === "close") {
      const { cardId } = body;
      const { data: card } = await supabase
        .from("virtual_cards")
        .select("ktap_card_id, status")
        .eq("id", cardId)
        .eq("user_id", user.id)
        .maybeSingle();
      if (!card) return jsonRes({ error: "Card not found" }, 404);
      const res = await ktap.closeCard(card.ktap_card_id);
      await supabase
        .from("virtual_cards")
        .update({ status: "DELETED", closed_at: new Date().toISOString() })
        .eq("id", cardId);
      return jsonRes({ success: true, result: res });
    }

    if (action === "3ds-respond") {
      const { cardId, code, approve } = body;
      const { data: card } = await supabase
        .from("virtual_cards")
        .select("ktap_card_id")
        .eq("id", cardId)
        .eq("user_id", user.id)
        .maybeSingle();
      if (!card) return jsonRes({ error: "Card not found" }, 404);
      const res = await ktap.respondThreeDs(card.ktap_card_id, String(code), Boolean(approve));
      await supabase
        .from("card_3ds_challenges")
        .update({
          decision: Boolean(approve) ? "APPROVED" : "DECLINED",
          responded_at: new Date().toISOString(),
          provider_response: res,
        })
        .eq("ktap_card_id", card.ktap_card_id)
        .eq("challenge_code", String(code));
      return jsonRes({ success: true, decision: Boolean(approve) ? "APPROVED" : "DECLINED" });
    }

    return jsonRes({ error: "Unknown action" }, 404);
  } catch (err: any) {
    return jsonRes({ error: err?.message || "Card action failed" }, 500);
  }
});
