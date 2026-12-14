// ==============================================================================
// SAFIPAY EDGE FUNCTION: ON-CHAIN CRYPTO WITHDRAWAL (USDT / USDC)
// File: backend/supabase/functions/crypto-withdraw/index.ts
// Uses authenticated Supabase user client to invoke ACID `request_crypto_withdrawal`
// RPC and dispatches real-time Telegram alerts to operations admins.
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
    const supabaseAnonKey =
      Deno.env.get("SUPABASE_ANON_KEY") || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const supabaseServiceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const userClient = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const body = await req.json();
    const {
      assetCode,
      network,
      destinationAddress,
      grossAmountUsd,
      note,
      idempotencyKey,
    } = body;

    const { data, error } = await userClient.rpc("request_crypto_withdrawal", {
      p_asset_code: assetCode,
      p_network: network,
      p_destination_address: destinationAddress,
      p_gross_amount_usd: Number(grossAmountUsd),
      p_note: note ?? null,
      p_idempotency_key: idempotencyKey ?? null,
    });

    if (error) {
      return new Response(
        JSON.stringify({ error: error.message || "Crypto withdrawal failed." }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Best-effort Telegram alert for operations treasury desk
    const tgToken = Deno.env.get("TELEGRAM_BOT_TOKEN");
    if (tgToken && data && !data.idempotent_replay) {
      const adminClient = createClient(supabaseUrl, supabaseServiceKey);
      const { data: recipients } = await adminClient
        .from("telegram_admin_recipients")
        .select("chat_id")
        .eq("is_active", true);

      const text =
        `🪙 New Crypto Withdrawal Request\n` +
        `• Ref: ${data.reference_code}\n` +
        `• Asset: ${data.net_crypto_sent} ${data.asset_code} (${data.network})\n` +
        `• Gross Debit: $${Number(data.gross_amount_usd).toFixed(2)}\n` +
        `• Destination: ${data.destination_address}\n` +
        `• Status: ${data.status}`;

      for (const r of recipients || []) {
        if (!r.chat_id) continue;
        await fetch(`https://api.telegram.org/bot${tgToken}/sendMessage`, {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ chat_id: r.chat_id, text }),
        }).catch(() => {});
      }
    }

    return new Response(JSON.stringify({ ok: true, withdrawal: data }), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (err) {
    return new Response(
      JSON.stringify({
        error: err instanceof Error ? err.message : "Crypto withdrawal error",
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
