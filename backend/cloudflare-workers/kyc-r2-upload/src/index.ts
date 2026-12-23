interface Env {
  KYC_BUCKET: R2Bucket;
  SUPABASE_URL: string;
  SUPABASE_PUBLISHABLE_KEY: string;
  UPLOAD_SIGNING_SECRET: string;
}

type UploadGrant = { uid: string; key: string; type: string; exp: number };

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "GET, POST, PUT, DELETE, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

function base64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}

function decodeBase64Url(value: string): Uint8Array {
  const padding = (4 - (value.length % 4)) % 4;
  const padded = value.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat(padding);
  return Uint8Array.from(atob(padded), (char) => char.charCodeAt(0));
}

async function hmac(secret: string, value: string): Promise<Uint8Array> {
  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  return new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(value)));
}

async function issueGrant(env: Env, uid: string, key: string, type: string): Promise<string> {
  const payload: UploadGrant = { uid, key, type, exp: Math.floor(Date.now() / 1000) + 1200 };
  const encoded = base64Url(new TextEncoder().encode(JSON.stringify(payload)));
  return `${encoded}.${base64Url(await hmac(env.UPLOAD_SIGNING_SECRET, encoded))}`;
}

async function readGrant(env: Env, token: string): Promise<UploadGrant | null> {
  const [encoded, suppliedSignature] = token.split(".");
  if (!encoded || !suppliedSignature) return null;
  const expected = await hmac(env.UPLOAD_SIGNING_SECRET, encoded);
  const supplied = decodeBase64Url(suppliedSignature);
  if (expected.length !== supplied.length) return null;
  let mismatch = 0;
  for (let i = 0; i < expected.length; i++) mismatch |= expected[i] ^ supplied[i];
  if (mismatch !== 0) return null;
  try {
    const grant = JSON.parse(new TextDecoder().decode(decodeBase64Url(encoded))) as UploadGrant;
    if (grant.exp < Math.floor(Date.now() / 1000)) return null;
    return grant;
  } catch (_) {
    return null;
  }
}

async function authenticatedUser(request: Request, env: Env): Promise<string | null> {
  const authorization = request.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) return null;
  const response = await fetch(`${env.SUPABASE_URL}/auth/v1/user`, {
    headers: {
      apikey: env.SUPABASE_PUBLISHABLE_KEY,
      Authorization: authorization,
    },
  });
  if (!response.ok) return null;
  const user = await response.json() as { id?: string };
  return user.id ?? null;
}

function uploadUrl(request: Request, token: string): string {
  const url = new URL("/v1/object", request.url);
  url.searchParams.set("grant", token);
  return url.toString();
}

function extensionFor(type: string): string {
  const known: Record<string, string> = {
    "image/jpeg": "jpg",
    "image/png": "png",
    "image/webp": "webp",
    "application/pdf": "pdf",
    "video/mp4": "mp4",
    "video/webm": "webm",
  };
  return known[type] ?? "jpg";
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === "OPTIONS") return new Response(null, { headers: corsHeaders });
    const url = new URL(request.url);

    if (request.method === "GET" && url.pathname === "/health") {
      return json({ status: "ok", storage: "cloudflare-r2" });
    }

    // Only explicitly public avatar objects can be read through this endpoint.
    const avatarPath = /^\/v1\/avatar\/([0-9a-f-]{36})\/([0-9a-f-]{36})\.(jpg|png|webp)$/i.exec(url.pathname);
    if (request.method === "DELETE" && avatarPath) {
      const uid = await authenticatedUser(request, env);
      if (!uid || uid !== avatarPath[1]) return json({ error: "Forbidden" }, 403);
      await env.KYC_BUCKET.delete(`avatars/${avatarPath[1]}/${avatarPath[2]}.${avatarPath[3]}`);
      return new Response(null, { status: 204, headers: corsHeaders });
    }
    if (request.method === "GET" && avatarPath) {
      const object = await env.KYC_BUCKET.get(`avatars/${avatarPath[1]}/${avatarPath[2]}.${avatarPath[3]}`);
      if (!object) return json({ error: "Avatar not found" }, 404);
      return new Response(object.body, { headers: {
        ...corsHeaders,
        "Content-Type": object.httpMetadata?.contentType ?? "image/jpeg",
        "X-Content-Type-Options": "nosniff",
        "Cache-Control": "public, max-age=3600",
      } });
    }

    if (request.method === "PUT" && url.pathname === "/v1/object") {
      const grant = await readGrant(env, url.searchParams.get("grant") ?? "");
      if (!grant || request.headers.get("Content-Type") !== grant.type) {
        return json({ error: "Invalid or expired upload grant" }, 401);
      }
      const limit = grant.key.startsWith("avatars/") ? 5 * 1024 * 1024 : grant.type.startsWith("video/") ? 25 * 1024 * 1024 : 15 * 1024 * 1024;
      const declaredLength = Number(request.headers.get("Content-Length") ?? 0);
      if (declaredLength > limit) return json({ error: "File exceeds the upload size limit" }, 413);
      if (!request.body) return json({ error: "Missing upload body" }, 400);
      const bytes = await request.arrayBuffer();
      if (bytes.byteLength === 0 || bytes.byteLength > limit) {
        return json({ error: "Invalid file size" }, 413);
      }
      if (grant.key.startsWith("avatars/")) {
        const b = new Uint8Array(bytes);
        const jpeg = b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff;
        const png = b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47;
        const webp = String.fromCharCode(...b.slice(0, 4)) === "RIFF" && String.fromCharCode(...b.slice(8, 12)) === "WEBP";
        if (!(grant.type === "image/jpeg" && jpeg || grant.type === "image/png" && png || grant.type === "image/webp" && webp)) {
          return json({ error: "Invalid image format" }, 400);
        }
      }
      await env.KYC_BUCKET.put(grant.key, bytes, {
        httpMetadata: { contentType: grant.type },
        customMetadata: {
          userId: grant.uid,
          purpose: grant.key.split("/")[0] ?? "kyc",
        },
      });
      return new Response(null, { status: 204, headers: corsHeaders });
    }

    if (request.method !== "POST" || url.pathname !== "/v1/upload-urls") {
      return json({ error: "Not found" }, 404);
    }
    const uid = await authenticatedUser(request, env);
    if (!uid) return json({ error: "Unauthorized" }, 401);

    const body = await request.json().catch(() => ({})) as Record<string, unknown>;
    const purpose = String(body.purpose ?? "kyc");
    const now = Date.now();
    const safeExtension = (value: unknown) => String(value ?? "jpg").replace(/[^a-zA-Z0-9]/g, "").slice(0, 8) || "jpg";

    if (purpose === "avatar") {
      const type = String(body.contentType ?? "");
      const extensions: Record<string, string> = { "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp" };
      if (!extensions[type]) return json({ error: "Unsupported image type" }, 400);
      const name = `${crypto.randomUUID()}.${extensions[type]}`;
      const key = `avatars/${uid}/${name}`;
      const grant = await issueGrant(env, uid, key, type);
      return json({ uploadUrl: uploadUrl(request, grant), avatarUrl: new URL(`/v1/avatar/${uid}/${name}`, request.url).toString() });
    }

    if (purpose === "transaction_proof") {
      const requestId = String(body.requestId ?? "");
      const type = String(body.contentType ?? "");
      const extensions: Record<string, string> = {
        "application/pdf": "pdf", "image/jpeg": "jpg", "image/png": "png", "image/webp": "webp",
      };
      if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(requestId) || !extensions[type]) {
        return json({ error: "Invalid request or file type" }, 400);
      }
      const lookup = await fetch(`${env.SUPABASE_URL}/rest/v1/account_proof_requests?id=eq.${requestId}&user_id=eq.${uid}&status=eq.REQUESTED&select=id`, {
        headers: { apikey: env.SUPABASE_PUBLISHABLE_KEY, Authorization: request.headers.get("Authorization")! },
      });
      if (!lookup.ok || !(await lookup.json() as unknown[]).length) return json({ error: "Request unavailable" }, 403);
      const key = `transaction-proofs/${uid}/${requestId}/${crypto.randomUUID()}.${extensions[type]}`;
      const grant = await issueGrant(env, uid, key, type);
      return json({ proofKey: key, proofUploadUrl: uploadUrl(request, grant) });
    }

    if (purpose === "support") {
      const requestedType = String(body.contentType ?? "image/jpeg");
      const type = new Set([
        "image/jpeg", "image/png", "image/webp", "application/pdf",
      ]).has(requestedType) ? requestedType : "image/jpeg";
      const key = `support/${uid}/${now}_${crypto.randomUUID()}.${safeExtension(body.extension)}`;
      const grant = await issueGrant(env, uid, key, type);
      return json({ supportKey: key, supportUploadUrl: uploadUrl(request, grant) });
    }

    if (purpose === "address_appeal") {
      const key = `appeals/${uid}/${now}_${crypto.randomUUID()}_address_proof.jpg`;
      const grant = await issueGrant(env, uid, key, "image/jpeg");
      return json({ appealKey: key, appealUploadUrl: uploadUrl(request, grant) });
    }

    const allowedProofTypes = new Set(["application/pdf", "image/jpeg", "image/png", "image/webp"]);
    const allowedVideoTypes = new Set(["video/mp4", "video/webm"]);
    const proofType = String(body.addressProofContentType ?? "image/jpeg");
    const videoType = String(body.livenessVideoContentType ?? "video/mp4");
    const proofMime = allowedProofTypes.has(proofType) ? proofType : "image/jpeg";
    const videoMime = allowedVideoTypes.has(videoType) ? videoType : "video/mp4";
    const base = `kyc/${uid}/${now}_${crypto.randomUUID()}`;
    const keys = {
      frontKey: `${base}_front.jpg`,
      backKey: `${base}_back.jpg`,
      selfieKey: `${base}_selfie.jpg`,
      addressProofKey: `${base}_address_proof.${extensionFor(proofMime)}`,
      livenessVideoKey: `${base}_liveness.${extensionFor(videoMime)}`,
    };
    const grants = await Promise.all([
      issueGrant(env, uid, keys.frontKey, "image/jpeg"),
      issueGrant(env, uid, keys.backKey, "image/jpeg"),
      issueGrant(env, uid, keys.selfieKey, "image/jpeg"),
      issueGrant(env, uid, keys.addressProofKey, proofMime),
      issueGrant(env, uid, keys.livenessVideoKey, videoMime),
    ]);
    return json({
      ...keys,
      frontUploadUrl: uploadUrl(request, grants[0]),
      backUploadUrl: uploadUrl(request, grants[1]),
      selfieUploadUrl: uploadUrl(request, grants[2]),
      addressProofUploadUrl: uploadUrl(request, grants[3]),
      livenessVideoUploadUrl: uploadUrl(request, grants[4]),
    });
  },
} satisfies ExportedHandler<Env>;
