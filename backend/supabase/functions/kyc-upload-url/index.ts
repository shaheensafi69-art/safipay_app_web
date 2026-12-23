// ==============================================================================
// SAFIPAY EDGE FUNCTION: KYC & APPEAL PRESIGNED UPLOAD URL (CLOUDFLARE R2)
// File: backend/supabase/functions/kyc-upload-url/index.ts
// ==============================================================================

import { serve } from "https://deno.land/std@0.177.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.0";
import { R2Signer } from "../_shared/r2_signer.ts";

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
      return new Response(JSON.stringify({ error: "Missing Authorization header" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const token = authHeader.replace("Bearer ", "");
    const { data: { user }, error: authError } = await supabase.auth.getUser(token);
    if (authError || !user) {
      return new Response(JSON.stringify({ error: "Unauthorized user" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const body = await req.json().catch(() => ({}));
    const purpose = (body?.purpose as string) || "kyc";

    const r2 = new R2Signer();
    const timestamp = Date.now();

    if (purpose === "address_appeal") {
      const appealKey = `appeals/${user.id}/${timestamp}_address_proof.jpg`;
      const appealUploadUrl = await r2.getPresignedPutUrl(appealKey, "image/jpeg", 1200);
      return new Response(
        JSON.stringify({ appealKey, appealUploadUrl }),
        { headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    if (purpose === "support") {
      const safeExt = String(body?.extension || "jpg").replace(/[^a-zA-Z0-9]/g, "") || "jpg";
      const contentType = String(body?.contentType || "application/octet-stream");
      const supportKey = `support/${user.id}/${timestamp}_attachment.${safeExt}`;
      const supportUploadUrl = await r2.getPresignedPutUrl(supportKey, contentType, 1200);
      return new Response(
        JSON.stringify({ supportKey, supportUploadUrl }),
        { headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const proofTypes: Record<string, { extension: string; contentType: string }> = {
      "application/pdf": { extension: "pdf", contentType: "application/pdf" },
      "image/jpeg": { extension: "jpg", contentType: "image/jpeg" },
      "image/png": { extension: "png", contentType: "image/png" },
      "image/webp": { extension: "webp", contentType: "image/webp" },
    };
    const requestedProofType = String(body?.addressProofContentType || "image/jpeg");
    const proof = proofTypes[requestedProofType] || proofTypes["image/jpeg"];
    const videoTypes: Record<string, { extension: string; contentType: string }> = {
      "video/mp4": { extension: "mp4", contentType: "video/mp4" },
      "video/webm": { extension: "webm", contentType: "video/webm" },
    };
    const requestedVideoType = String(body?.livenessVideoContentType || "video/mp4");
    const video = videoTypes[requestedVideoType] || videoTypes["video/mp4"];
    const frontKey = `kyc/${user.id}/${timestamp}_front.jpg`;
    const backKey = `kyc/${user.id}/${timestamp}_back.jpg`;
    const selfieKey = `kyc/${user.id}/${timestamp}_selfie.jpg`;
    const addressProofKey = `kyc/${user.id}/${timestamp}_address_proof.${proof.extension}`;
    const livenessVideoKey = `kyc/${user.id}/${timestamp}_liveness.${video.extension}`;

    const [frontUploadUrl, backUploadUrl, selfieUploadUrl, addressProofUploadUrl, livenessVideoUploadUrl] = await Promise.all([
      r2.getPresignedPutUrl(frontKey, "image/jpeg", 1200),
      r2.getPresignedPutUrl(backKey, "image/jpeg", 1200),
      r2.getPresignedPutUrl(selfieKey, "image/jpeg", 1200),
      r2.getPresignedPutUrl(addressProofKey, proof.contentType, 1200),
      r2.getPresignedPutUrl(livenessVideoKey, video.contentType, 1200),
    ]);

    return new Response(
      JSON.stringify({
        frontKey,
        backKey,
        selfieKey,
        addressProofKey,
        frontUploadUrl,
        backUploadUrl,
        selfieUploadUrl,
        addressProofUploadUrl,
        livenessVideoKey,
        livenessVideoUploadUrl,
      }),
      { headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "Failed to sign R2 URLs";
    return new Response(JSON.stringify({ error: message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
