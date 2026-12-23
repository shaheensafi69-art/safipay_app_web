// ==============================================================================
// CLOUDFLARE R2 OBJECT STORAGE: PRESIGNED URL SIGNER (AWS SigV4)
// File: backend/supabase/functions/_shared/r2_signer.ts
// ==============================================================================

export interface R2Config {
  accountId: string;
  accessKeyId: string;
  secretAccessKey: string;
  bucketName: string;
}

export class R2Signer {
  private config: R2Config;

  constructor() {
    this.config = {
      accountId: Deno.env.get("R2_ACCOUNT_ID") || "",
      // Supabase's existing production secrets use the shorter aliases.
      // Keep the *_ID/*_ACCESS_KEY aliases working for local/staging setups.
      accessKeyId: Deno.env.get("R2_ACCESS_KEY_ID") || Deno.env.get("R2_ACCESS_KEY") || "",
      secretAccessKey: Deno.env.get("R2_SECRET_ACCESS_KEY") || Deno.env.get("R2_SECRET") || "",
      bucketName: Deno.env.get("R2_BUCKET_NAME") || "safipay-kyc-private",
    };
  }

  private async hmacSha256(key: Uint8Array | string, data: string): Promise<Uint8Array> {
    const encoder = new TextEncoder();
    const keyData = typeof key === "string" ? encoder.encode(key) : new Uint8Array(key);
    const cryptoKey = await crypto.subtle.importKey(
      "raw",
      keyData,
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["sign"]
    );
    const signature = await crypto.subtle.sign("HMAC", cryptoKey, encoder.encode(data));
    return new Uint8Array(signature);
  }

  private hex(buffer: Uint8Array): string {
    return Array.from(buffer)
      .map(b => b.toString(16).padStart(2, "0"))
      .join("");
  }

  /**
   * Generates a secure Presigned PUT URL for uploading KYC documents directly to Cloudflare R2
   */
  async getPresignedPutUrl(objectKey: string, contentType: string, expiresInSeconds = 900): Promise<string> {
    const { accountId, accessKeyId, secretAccessKey, bucketName } = this.config;
    const missing = [
      !accountId && "R2_ACCOUNT_ID",
      !accessKeyId && "R2_ACCESS_KEY_ID (or R2_ACCESS_KEY)",
      !secretAccessKey && "R2_SECRET_ACCESS_KEY (or R2_SECRET)",
      !bucketName && "R2_BUCKET_NAME",
    ].filter(Boolean);
    if (missing.length > 0) {
      throw new Error(`R2 configuration is incomplete: ${missing.join(", ")}`);
    }
    const host = `${accountId}.r2.cloudflarestorage.com`;
    const region = "auto";
    const service = "s3";

    const now = new Date();
    const dateStamp = now.toISOString().slice(0, 10).replace(/-/g, "");
    const amzDate = now.toISOString().replace(/[:-]|\.\d{3}/g, "");

    const credentialScope = `${dateStamp}/${region}/${service}/aws4_request`;
    const canonicalUri = `/${bucketName}/${objectKey}`;

    const queryParams: Record<string, string> = {
      "X-Amz-Algorithm": "AWS4-HMAC-SHA256",
      "X-Amz-Credential": `${accessKeyId}/${credentialScope}`,
      "X-Amz-Date": amzDate,
      "X-Amz-Expires": expiresInSeconds.toString(),
      "X-Amz-SignedHeaders": "host",
    };

    const canonicalQueryString = Object.keys(queryParams)
      .sort()
      .map(k => `${encodeURIComponent(k)}=${encodeURIComponent(queryParams[k])}`)
      .join("&");

    const canonicalHeaders = `host:${host}\n`;
    const signedHeaders = "host";
    const payloadHash = "UNSIGNED-PAYLOAD";

    const canonicalRequest = [
      "PUT",
      canonicalUri,
      canonicalQueryString,
      canonicalHeaders,
      signedHeaders,
      payloadHash,
    ].join("\n");

    const encoder = new TextEncoder();
    const canonicalRequestHash = this.hex(
      new Uint8Array(await crypto.subtle.digest("SHA-256", encoder.encode(canonicalRequest)))
    );

    const stringToSign = [
      "AWS4-HMAC-SHA256",
      amzDate,
      credentialScope,
      canonicalRequestHash,
    ].join("\n");

    // Signing Key
    const kDate = await this.hmacSha256(`AWS4${secretAccessKey}`, dateStamp);
    const kRegion = await this.hmacSha256(kDate, region);
    const kService = await this.hmacSha256(kRegion, service);
    const kSigning = await this.hmacSha256(kService, "aws4_request");

    const signature = this.hex(await this.hmacSha256(kSigning, stringToSign));

    return `https://${host}${canonicalUri}?${canonicalQueryString}&X-Amz-Signature=${signature}`;
  }
}
