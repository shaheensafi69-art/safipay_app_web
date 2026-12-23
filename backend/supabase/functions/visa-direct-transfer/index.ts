// ==============================================================================
// SAFIPAY EDGE FUNCTION: VISA DIRECT PUSH-TO-CARD TRANSFER
// File: backend/supabase/functions/visa-direct-transfer/index.ts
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
    const { destinationCardNumber, recipientName, amountUsd, currency = "USD" } = body;

    const cleanCard = (typeof destinationCardNumber === "string" ? destinationCardNumber : "").replace(/\s+/g, "");
    const amount = Number(amountUsd);

    if (!/^4[0-9]{15}$/.test(cleanCard) || currency !== "USD" ||
        typeof recipientName !== "string" || !recipientName.trim() ||
        typeof amountUsd !== "number" || !Number.isFinite(amount) || amount < 5 ||
        !Number.isSafeInteger(Math.round(amount * 100)) || Math.round(amount * 100) / 100 !== amount) {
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
    // No push-to-card provider integration is registered here. Never debit
    // a wallet or report completion on the basis of a locally generated ID.
    if (Deno.env.get("SAFIPAY_VISA_SANDBOX") !== "true") {
      return new Response(JSON.stringify({ error: "Visa Direct is unavailable. No funds were debited." }),
        { status: 503, headers: { ...corsHeaders, "Content-Type": "application/json" } });
    }
    const { data: settings } = await supabase.from("platform_settings").select("*").single();
    const feePct = Number(settings?.visa_direct_deposit_fee_percent ?? 3.50);
    if (!Number.isFinite(feePct) || feePct < 0 || feePct > 100) throw new Error("Invalid fee");
    const feeAmount = Number((amount * feePct / 100).toFixed(4));
    const totalDebit = Number((amount + feeAmount).toFixed(4));
    const { data: wallet } = await supabase
      .from("user_wallets")
      .select("available_balance")
      .eq("user_id", user.id)
      .single();

    const available = Number(wallet?.available_balance || 0);
    if (!Number.isFinite(available) || available < totalDebit) {
      return new Response(
        JSON.stringify({
          error: `Insufficient wallet balance. Total required: $${totalDebit.toFixed(2)} (incl. $${feeAmount.toFixed(2)} fee).`,
        }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    return new Response(JSON.stringify({
      success: true, simulationMode: true, status: "SIMULATED",
      providerRef: `test_${crypto.randomUUID()}`, amountUsd: amount,
      feeUsd: feeAmount, estimatedDebit: totalDebit, totalDebited: 0,
      newWalletBalance: available,
    }), { headers: { ...corsHeaders, "Content-Type": "application/json" } });
  } catch {
    return new Response(JSON.stringify({ error: "Visa Direct could not be processed" }), {
      status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
