// ==============================================================================
// SAFIPAY B2B CARD ENGINE: OFFICIAL KTAP KYB PARTNER V1 CLIENT (DENO)
// File: backend/supabase/functions/_shared/ktap_client.ts
// ==============================================================================

export const KTAP_OFFICIAL_BASE_URL = "https://virtual.ktap.io/api/partner/v1";

export interface KtapIssueCardRequest {
  userId: string;
  cardholderName: string;
  phoneCountryCode: number;
  phone: string;
  email: string;
  idempotencyKey: string;
}

export interface KtapCardResponse {
  ktapCardId: string;
  cardLast4: string;
  expiryMonth: string;
  expiryYear: string;
  status: string;
  cardholderName: string;
  createdAt: string;
}

export interface KtapPanTokenResponse {
  url: string;
  expires_in: number;
  single_use: boolean;
}

export function normalizeAndValidateLatinName(input: string): {
  valid: boolean;
  normalized: string;
  reason?: string;
} {
  const trimmed = (input || "").trim().replace(/\s+/g, " ");
  if (!trimmed) return { valid: false, normalized: "", reason: "Cardholder name is required." };
  if (/[ßøØæÆ(]/.test(trimmed)) {
    return { valid: false, normalized: "", reason: "Unsupported character in name." };
  }
  let out = "";
  for (const ch of trimmed) {
    if ("äöüÄÖÜ".includes(ch)) {
      out += ch;
      continue;
    }
    out += ch.normalize("NFKD").replace(/[\u0300-\u036f]/g, "");
  }
  out = out.trim().replace(/\s+/g, " ");
  if (!out || !/^[A-Za-z0-9äöüÄÖÜ /\-^.'\)]+$/.test(out) || out.length > 26) {
    return {
      valid: false,
      normalized: "",
      reason: "Name must be Latin characters (max 26 chars).",
    };
  }
  return { valid: true, normalized: out.toUpperCase() };
}

export class KtapClient {
  private baseUrl: string;
  private apiKey: string;
  private isSimulation: boolean;

  constructor() {
    const rawBase =
      Deno.env.get("KTAP_API_BASE_URL") ||
      Deno.env.get("KTAP_BASE_URL") ||
      KTAP_OFFICIAL_BASE_URL;
    this.baseUrl = rawBase.includes("api.ktap.io/v1")
      ? KTAP_OFFICIAL_BASE_URL
      : rawBase.replace(/\/+$/, "");
    this.apiKey = (Deno.env.get("KTAP_API_KEY") || "PENDING_KTAP_KEY").trim();
    this.isSimulation =
      this.apiKey.startsWith("PENDING_") ||
      this.apiKey.startsWith("REPLACE_") ||
      this.apiKey === "";
  }

  public getSimulationStatus(): boolean {
    return this.isSimulation;
  }

  private getHeaders(idempotencyKey?: string): Record<string, string> {
    const h: Record<string, string> = {
      "Content-Type": "application/json",
      "X-API-Key": this.apiKey,
      Accept: "application/json",
    };
    if (idempotencyKey) {
      h["Idempotency-Key"] = idempotencyKey;
    }
    return h;
  }

  private async callApi<T>(
    method: string,
    path: string,
    opts?: { body?: Record<string, unknown>; idempotencyKey?: string }
  ): Promise<T> {
    const response = await fetch(`${this.baseUrl}${path}`, {
      method,
      headers: this.getHeaders(opts?.idempotencyKey),
      body: opts?.body ? JSON.stringify(opts.body) : undefined,
    });
    const text = await response.text();
    const json = text ? JSON.parse(text) : {};
    if (!response.ok || json.data === undefined) {
      throw new Error(
        `KTAP ${json.code || response.status}: ${json.error || text || "Unknown error"}`
      );
    }
    return json.data as T;
  }

  getMe() {
    return this.callApi<Record<string, unknown>>("GET", "/me");
  }

  async issueVirtualCard(req: KtapIssueCardRequest): Promise<KtapCardResponse> {
    const nameCheck = normalizeAndValidateLatinName(req.cardholderName);
    if (!nameCheck.valid) {
      throw new Error(`INVALID_NAME: ${nameCheck.reason}`);
    }

    if (this.isSimulation) {
      const randomLast4 = Math.floor(1000 + Math.random() * 9000).toString();
      const expiryYear = (new Date().getFullYear() + 3).toString();
      return {
        ktapCardId: `ktap_sim_${crypto.randomUUID().slice(0, 12)}`,
        cardLast4: randomLast4,
        expiryMonth: "12",
        expiryYear,
        status: "ACTIVE",
        cardholderName: nameCheck.normalized,
        createdAt: new Date().toISOString(),
      };
    }

    const res = await this.callApi<{ card: Record<string, unknown> }>("POST", "/cards", {
      idempotencyKey: req.idempotencyKey,
      body: {
        card_holder_name: nameCheck.normalized,
        phone_country_code: Math.trunc(req.phoneCountryCode),
        phone: req.phone,
        email: req.email,
        partner_ref: req.userId,
      },
    });
    const c = res.card;
    return {
      ktapCardId: String(c.id),
      cardLast4: String(c.last4),
      expiryMonth: "12",
      expiryYear: String(new Date().getFullYear() + 3),
      status: String(c.status || "ACTIVE"),
      cardholderName: String(c.card_holder_name || nameCheck.normalized),
      createdAt: String(c.created_at || new Date().toISOString()),
    };
  }

  /**
   * Mints a single-use URL (valid 60s) for the cardholder's device to fetch PAN/CVV directly.
   * SafiPay servers NEVER fetch the URL or touch PAN/CVV.
   */
  async mintPanToken(ktapCardId: string): Promise<KtapPanTokenResponse> {
    if (this.isSimulation) {
      throw new Error("PAN token URL requires live KTAP_API_KEY (cannot expose simulated PAN outside dev fallback).");
    }
    return this.callApi<KtapPanTokenResponse>(
      "POST",
      `/cards/${encodeURIComponent(ktapCardId)}/pan-token`
    );
  }

  async getPanIframe(ktapCardId: string) {
    return this.callApi<Record<string, unknown>>(
      "GET",
      `/cards/${encodeURIComponent(ktapCardId)}/pan`
    );
  }

  async loadCardFromFloat(ktapCardId: string, amountUsd: number, idempotencyKey: string) {
    if (this.isSimulation) return { credited_usd: amountUsd };
    return this.callApi<Record<string, unknown>>(
      "POST",
      `/cards/${encodeURIComponent(ktapCardId)}/topup`,
      { idempotencyKey, body: { amount_usd: Number(amountUsd.toFixed(2)) } }
    );
  }

  async unloadCardToFloat(ktapCardId: string, amountUsd: number, idempotencyKey: string) {
    if (this.isSimulation) return { unloaded_usd: amountUsd };
    return this.callApi<Record<string, unknown>>(
      "POST",
      `/cards/${encodeURIComponent(ktapCardId)}/unload`,
      { idempotencyKey, body: { amount_usd: Number(amountUsd.toFixed(2)) } }
    );
  }

  async freezeCard(ktapCardId: string, frozen: boolean) {
    if (this.isSimulation) return { card_id: ktapCardId, frozen };
    return this.callApi<Record<string, unknown>>(
      "POST",
      `/cards/${encodeURIComponent(ktapCardId)}/freeze`,
      { body: { frozen } }
    );
  }

  async closeCard(ktapCardId: string) {
    if (this.isSimulation) return { card_id: ktapCardId, returned_usd: 0 };
    return this.callApi<Record<string, unknown>>(
      "POST",
      `/cards/${encodeURIComponent(ktapCardId)}/close`
    );
  }

  async respondThreeDs(ktapCardId: string, code: string, approve: boolean) {
    if (this.isSimulation) return { ok: true, code, approve };
    return this.callApi<Record<string, unknown>>(
      "POST",
      `/cards/${encodeURIComponent(ktapCardId)}/3ds/respond`,
      { body: { code, approve: Boolean(approve) } }
    );
  }

  /**
   * Verifies KTAP HMAC-SHA256 webhook signature over "<X-KTAP-Timestamp>.<rawBodyBytes>"
   * with full UTF-8 secret (including whsec_ prefix) and 300s timestamp freshness.
   */
  async verifyHmacSignature(
    rawPayload: string,
    timestampHeader: string | null,
    signatureHeader: string | null,
    secret: string,
    toleranceSeconds = 300
  ): Promise<boolean> {
    if (!secret || secret.startsWith("REPLACE_") || secret.startsWith("PENDING_")) {
      return false;
    }
    if (!timestampHeader || !signatureHeader) return false;
    const ts = Number(timestampHeader.trim());
    if (!Number.isFinite(ts) || Math.abs(Date.now() / 1000 - ts) > toleranceSeconds) {
      return false;
    }

    const encoder = new TextEncoder();
    const key = await crypto.subtle.importKey(
      "raw",
      encoder.encode(secret),
      { name: "HMAC", hash: "SHA-256" },
      false,
      ["sign"]
    );
    const signedBuf = await crypto.subtle.sign(
      "HMAC",
      key,
      encoder.encode(`${timestampHeader.trim()}.${rawPayload}`)
    );
    const expectedHex = Array.from(new Uint8Array(signedBuf))
      .map((b) => b.toString(16).padStart(2, "0"))
      .join("");
    const actualHex = signatureHeader.trim().toLowerCase();
    if (expectedHex.length !== actualHex.length) return false;
    let diff = 0;
    for (let i = 0; i < expectedHex.length; i++) {
      diff |= expectedHex.charCodeAt(i) ^ actualHex.charCodeAt(i);
    }
    return diff === 0;
  }
}
