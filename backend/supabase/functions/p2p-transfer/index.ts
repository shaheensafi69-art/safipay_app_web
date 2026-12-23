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
    const { recipientIdentifier, amountUsd, note, recipientId, requestId } = body;
    // Older clients have no retry key. New clients keep one UUID per draft.
    const key = body.idempotencyKey ?? crypto.randomUUID();
    const uuid = /^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$/i;
    const respond = (payload: unknown, status: number) =>
      new Response(JSON.stringify(payload), {
        status, headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    if (typeof recipientIdentifier !== "string" || !recipientIdentifier.trim() ||
        typeof amountUsd !== "number" || !Number.isFinite(amountUsd) ||
        amountUsd <= 0 || !Number.isSafeInteger(Math.round(amountUsd * 100)) ||
        Math.round(amountUsd * 100) / 100 !== amountUsd ||
        (note != null && typeof note !== "string") ||
        typeof key !== "string" || !uuid.test(key) ||
        [recipientId, requestId].some(id => id != null &&
          (typeof id !== "string" || !uuid.test(id)))) {
      return respond({ error: "Invalid transfer details" }, 400);
    }
    const { data, error } = await supabase.rpc("safipay_transfer_usd", {
      p_sender: user.id,
      p_identifier: recipientIdentifier.trim(),
      p_amount: amountUsd,
      p_note: note ?? null,
      p_key: key,
      p_expected: recipientId ?? null,
      p_request: requestId ?? null,
    });
    if (error || data?.success !== true) {
      const known = new Set([
        "Invalid transfer details", "Verify the recipient again",
        "Transfer details changed", "Account is restricted",
        "Payment request is no longer pending", "Recipient wallet unavailable",
        "Insufficient balance or unavailable wallet",
      ]);
      if (error?.code === "P0001" && known.has(error.message)) {
        return respond({ error: error.message }, error.message === "Account is restricted" ? 403 : 400);
      }
      return respond({ error: "Transfer could not be confirmed. Check activity before retrying." }, 500);
    }
    return respond(data, 200);
  } catch {
    return new Response(JSON.stringify({ error: "Unable to confirm transfer. Check activity." }), {
      status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
