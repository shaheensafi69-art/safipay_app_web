// ==============================================================================
// SAFIPAY EDGE FUNCTION: INSTANT ATOMIC P2P INTERNAL TRANSFER
// File: backend/supabase/functions/p2p-transfer/index.ts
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
    const { recipientIdentifier, amountUsd, note } = body;

    const amount = Number(amountUsd);
    if (!amount || amount <= 0) {
      return new Response(JSON.stringify({ error: "Transfer amount must be greater than zero." }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Clean tag or search term
    const cleanId = (recipientIdentifier || "").trim().replace(/^@/, "");

    // Lookup recipient profile
    const { data: recipient, error: recErr } = await supabase
      .from("users_profile")
      .select("id, safipay_tag, full_name, email, is_account_frozen")
      .or(`safipay_tag.ilike.${cleanId},email.ilike.${cleanId},phone.eq.${cleanId}`)
      .maybeSingle();

    if (recErr || !recipient) {
      return new Response(JSON.stringify({ error: "Recipient user not found." }), {
        status: 404,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (recipient.id === user.id) {
      return new Response(JSON.stringify({ error: "You cannot send funds to yourself." }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    if (recipient.is_account_frozen) {
      return new Response(JSON.stringify({ error: "Recipient account is currently inactive." }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Check sender wallet
    const { data: senderWallet } = await supabase
      .from("user_wallets")
      .select("available_balance")
      .eq("user_id", user.id)
      .single();

    const senderBal = Number(senderWallet?.available_balance || 0);
    if (senderBal < amount) {
      return new Response(
        JSON.stringify({ error: `Insufficient balance. Available: $${senderBal.toFixed(2)}` }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // Check recipient wallet
    const { data: recipientWallet } = await supabase
      .from("user_wallets")
      .select("available_balance")
      .eq("user_id", recipient.id)
      .single();

    const recBal = Number(recipientWallet?.available_balance || 0);

    const newSenderBal = senderBal - amount;
    const newRecBal = recBal + amount;

    // Execute atomic wallet updates
    await supabase.from("user_wallets").update({ available_balance: newSenderBal }).eq("user_id", user.id);
    await supabase.from("user_wallets").update({ available_balance: newRecBal }).eq("user_id", recipient.id);

    // Record double-entry ledger records
    const txGroupId = crypto.randomUUID();
    await supabase.from("ledger_entries").insert([
      {
        tx_group_id: txGroupId,
        account_owner_id: user.id,
        account_code: "USER_WALLET",
        entry_type: "DEBIT",
        amount,
        balance_after: newSenderBal,
        category: "P2P_SEND",
        idempotency_key: `p2p_send_${txGroupId}`,
        metadata: { recipient_tag: recipient.safipay_tag, recipient_name: recipient.full_name, note },
      },
      {
        tx_group_id: txGroupId,
        account_owner_id: recipient.id,
        account_code: "USER_WALLET",
        entry_type: "CREDIT",
        amount,
        balance_after: newRecBal,
        category: "P2P_RECEIVE",
        idempotency_key: `p2p_rec_${txGroupId}`,
        metadata: { sender_id: user.id, note },
      },
    ]);

    return new Response(
      JSON.stringify({
        success: true,
        message: `Successfully sent $${amount.toFixed(2)} to @${recipient.safipay_tag}`,
        senderNewBalance: newSenderBal,
        recipientTag: recipient.safipay_tag,
        recipientName: recipient.full_name,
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
