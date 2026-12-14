// ==============================================================================
// SAFIPAY EDGE FUNCTION: KTAP CARD ACTIONS
// File: backend/supabase/functions/ktap-card-actions/index.ts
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

    const url = new URL(req.url);
    const action = url.pathname.split("/").pop();
    const body = await req.json().catch(() => ({}));
    const ktap = new KtapClient();

    // --------------------------------------------------------------------------
    // ACTION 1: ISSUE VIRTUAL CARD
    // --------------------------------------------------------------------------
    if (action === "issue") {
      const { initialLoadUsd = 10.00, accepted60DayPolicy = false } = body;

      if (!accepted60DayPolicy) {
        return new Response(
          JSON.stringify({ error: "You must accept the mandatory 60-day / $200 minimum volume policy." }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      // Check KYC status
      const { data: profile, error: profileErr } = await supabase
        .from("users_profile")
        .select("kyc_status, full_name, is_account_frozen")
        .eq("id", user.id)
        .single();

      if (profileErr || !profile) {
        return new Response(JSON.stringify({ error: "User profile not found." }), {
          status: 404,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      if (profile.is_account_frozen) {
        return new Response(JSON.stringify({ error: "Account is frozen. Please contact support." }), {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      // Read platform fee parameters
      const { data: settings } = await supabase.from("platform_settings").select("*").single();
      const issuanceFee = Number(settings?.card_issuance_fee_usd || 8.00);
      const minLoad = Number(settings?.min_initial_card_load_usd || 10.00);

      if (initialLoadUsd < minLoad) {
        return new Response(
          JSON.stringify({ error: `Minimum initial top-up is $${minLoad.toFixed(2)}.` }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      const totalRequired = issuanceFee + initialLoadUsd;

      // Check user wallet balance
      const { data: wallet } = await supabase
        .from("user_wallets")
        .select("available_balance")
        .eq("user_id", user.id)
        .single();

      const availableBalance = Number(wallet?.available_balance || 0);
      if (availableBalance < totalRequired) {
        return new Response(
          JSON.stringify({
            error: `Insufficient wallet balance. Total required: $${totalRequired.toFixed(2)} ($${issuanceFee} fee + $${initialLoadUsd} load). Available: $${availableBalance.toFixed(2)}.`,
          }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      // Deduct from user wallet
      const newWalletBalance = availableBalance - totalRequired;
      await supabase
        .from("user_wallets")
        .update({ available_balance: newWalletBalance, updated_at: new Date().toISOString() })
        .eq("user_id", user.id);

      // Issue Card via Ktap
      const cardholderName = profile.full_name || "SAFIPAY CARDHOLDER";
      const ktapCard = await ktap.issueVirtualCard({
        userId: user.id,
        cardholderName,
        label: "SafiPay Visa Platinum",
      });

      // Load initial funds onto card via float
      const idempotencyKey = `load_${ktapCard.ktapCardId}_initial_${Date.now()}`;
      await ktap.loadCardFromFloat(ktapCard.ktapCardId, initialLoadUsd, idempotencyKey);

      // Insert into virtual_cards table
      const { data: insertedCard, error: cardInsertErr } = await supabase
        .from("virtual_cards")
        .insert({
          user_id: user.id,
          ktap_card_id: ktapCard.ktapCardId,
          card_last4: ktapCard.cardLast4,
          expiry_month: ktapCard.expiryMonth,
          expiry_year: ktapCard.expiryYear,
          card_label: "SafiPay Visa Platinum",
          status: "ACTIVE",
          accepted_60day_policy: true,
          cumulative_60d_volume: 0,
          last_activity_at: new Date().toISOString(),
        })
        .select()
        .single();

      if (cardInsertErr) {
        throw new Error(`Database error creating virtual card: ${cardInsertErr.message}`);
      }

      // Record double-entry ledger entries
      const txGroupId = crypto.randomUUID();
      await supabase.from("ledger_entries").insert([
        {
          tx_group_id: txGroupId,
          account_owner_id: user.id,
          account_code: "USER_WALLET",
          entry_type: "DEBIT",
          amount: totalRequired,
          balance_after: newWalletBalance,
          category: "CARD_ISSUANCE",
          idempotency_key: `debit_issuance_${txGroupId}`,
          metadata: { initial_load: initialLoadUsd, fee: issuanceFee, card_id: insertedCard.id },
        },
        {
          tx_group_id: txGroupId,
          account_owner_id: null,
          account_code: "REVENUE_CARD_ISSUANCE",
          entry_type: "CREDIT",
          amount: issuanceFee,
          balance_after: null,
          category: "CARD_ISSUANCE",
          idempotency_key: `rev_issuance_${txGroupId}`,
          metadata: { card_id: insertedCard.id },
        },
      ]);

      return new Response(
        JSON.stringify({
          success: true,
          message: "Virtual card issued successfully!",
          card: insertedCard,
          newWalletBalance,
        }),
        { headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // --------------------------------------------------------------------------
    // ACTION 2: REVEAL SENSITIVE CARD DATA (PAN & CVV)
    // --------------------------------------------------------------------------
    if (action === "reveal") {
      const { cardId } = body;
      const { data: card, error: cardErr } = await supabase
        .from("virtual_cards")
        .select("ktap_card_id, user_id")
        .eq("id", cardId)
        .eq("user_id", user.id)
        .single();

      if (cardErr || !card) {
        return new Response(JSON.stringify({ error: "Card not found" }), {
          status: 404,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const sensitive = await ktap.getSensitiveCardData(card.ktap_card_id);

      return new Response(JSON.stringify(sensitive), {
        headers: {
          ...corsHeaders,
          "Content-Type": "application/json",
          "Cache-Control": "no-store, no-cache, must-revalidate",
        },
      });
    }

    // --------------------------------------------------------------------------
    // ACTION 3: TOP UP / LOAD CARD FROM WALLET
    // --------------------------------------------------------------------------
    if (action === "load") {
      const { cardId, amountUsd } = body;
      const amount = Number(amountUsd);
      if (!amount || amount <= 0) {
        return new Response(JSON.stringify({ error: "Invalid amount" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const { data: wallet } = await supabase
        .from("user_wallets")
        .select("available_balance")
        .eq("user_id", user.id)
        .single();

      const balance = Number(wallet?.available_balance || 0);
      if (balance < amount) {
        return new Response(JSON.stringify({ error: "Insufficient wallet balance" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const { data: card } = await supabase
        .from("virtual_cards")
        .select("ktap_card_id, status")
        .eq("id", cardId)
        .eq("user_id", user.id)
        .single();

      if (!card || card.status !== "ACTIVE") {
        return new Response(JSON.stringify({ error: "Card is not active" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const newBal = balance - amount;
      await supabase.from("user_wallets").update({ available_balance: newBal }).eq("user_id", user.id);

      const idempotencyKey = `card_load_${cardId}_${Date.now()}`;
      await ktap.loadCardFromFloat(card.ktap_card_id, amount, idempotencyKey);

      return new Response(
        JSON.stringify({ success: true, message: `Loaded $${amount.toFixed(2)} to card`, newWalletBalance: newBal }),
        { headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // --------------------------------------------------------------------------
    // ACTION 4: UNLOAD CARD BACK TO WALLET
    // --------------------------------------------------------------------------
    if (action === "unload") {
      const { cardId, amountUsd } = body;
      const amount = Number(amountUsd);
      if (!amount || amount <= 0) {
        return new Response(JSON.stringify({ error: "Invalid amount" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const { data: card } = await supabase
        .from("virtual_cards")
        .select("ktap_card_id, status")
        .eq("id", cardId)
        .eq("user_id", user.id)
        .single();

      if (!card) {
        return new Response(JSON.stringify({ error: "Card not found" }), {
          status: 404,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const idempotencyKey = `card_unload_${cardId}_${Date.now()}`;
      await ktap.unloadCardToFloat(card.ktap_card_id, amount, idempotencyKey);

      const { data: wallet } = await supabase
        .from("user_wallets")
        .select("available_balance")
        .eq("user_id", user.id)
        .single();

      const newBal = Number(wallet?.available_balance || 0) + amount;
      await supabase.from("user_wallets").update({ available_balance: newBal }).eq("user_id", user.id);

      return new Response(
        JSON.stringify({ success: true, message: `Unloaded $${amount.toFixed(2)} to wallet`, newWalletBalance: newBal }),
        { headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // --------------------------------------------------------------------------
    // ACTION 5: FREEZE / UNFREEZE CARD
    // --------------------------------------------------------------------------
    if (action === "toggle-freeze") {
      const { cardId } = body;
      const { data: card } = await supabase
        .from("virtual_cards")
        .select("ktap_card_id, status")
        .eq("id", cardId)
        .eq("user_id", user.id)
        .single();

      if (!card || card.status === "CLOSED") {
        return new Response(JSON.stringify({ error: "Card cannot be modified" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const nextState = card.status === "ACTIVE" ? "FROZEN" : "ACTIVE";
      await ktap.updateCardState(card.ktap_card_id, nextState);
      await supabase.from("virtual_cards").update({ status: nextState }).eq("id", cardId);

      return new Response(
        JSON.stringify({ success: true, status: nextState }),
        { headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // --------------------------------------------------------------------------
    // ACTION 6: CLOSE CARD PERMANENTLY
    // --------------------------------------------------------------------------
    if (action === "close") {
      const { cardId } = body;
      const { data: card } = await supabase
        .from("virtual_cards")
        .select("ktap_card_id, status")
        .eq("id", cardId)
        .eq("user_id", user.id)
        .single();

      if (!card || card.status === "CLOSED") {
        return new Response(JSON.stringify({ error: "Card is already closed" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      await ktap.updateCardState(card.ktap_card_id, "CLOSED");
      await supabase
        .from("virtual_cards")
        .update({ status: "CLOSED", closed_at: new Date().toISOString() })
        .eq("id", cardId);

      return new Response(
        JSON.stringify({ success: true, message: "Card has been permanently closed." }),
        { headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    return new Response(JSON.stringify({ error: "Unknown action" }), {
      status: 404,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (err: any) {
    return new Response(JSON.stringify({ error: err.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
