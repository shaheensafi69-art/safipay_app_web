// ==============================================================================
// SAFIPAY B2B CARD ENGINE: KTAP CLIENT ADAPTER
// File: backend/supabase/functions/_shared/ktap_client.ts
// ==============================================================================

export interface KtapIssueCardRequest {
  userId: string;
  cardholderName: string;
  label?: string;
}

export interface KtapSensitiveCardData {
  pan: string;
  cvv: string;
  expiryMonth: string;
  expiryYear: string;
}

export interface KtapCardResponse {
  ktapCardId: string;
  cardLast4: string;
  expiryMonth: string;
  expiryYear: string;
  status: 'ACTIVE' | 'FROZEN' | 'CLOSED';
  cardholderName: string;
}

export class KtapClient {
  private baseUrl: string;
  private apiKey: string;
  private isSimulation: boolean;

  constructor() {
    this.baseUrl = Deno.env.get("KTAP_BASE_URL") || "https://api.ktap.io/v1";
    this.apiKey = Deno.env.get("KTAP_API_KEY") || "PENDING_KTAP_KEY";
    this.isSimulation =
      this.apiKey.startsWith("PENDING_") ||
      this.apiKey.startsWith("REPLACE_") ||
      this.apiKey.trim() === "";
  }

  public getSimulationStatus(): boolean {
    return this.isSimulation;
  }

  private getHeaders(): HeadersInit {
    return {
      "Content-Type": "application/json",
      "Authorization": `Bearer ${this.apiKey}`,
      "X-SafiPay-Client": "Mobile-MVP/1.0",
    };
  }

  /**
   * Issues a virtual card via Ktap B2B API (or seamless mock if in simulation mode)
   */
  async issueVirtualCard(req: KtapIssueCardRequest): Promise<KtapCardResponse> {
    if (this.isSimulation) {
      console.log(`[Ktap Simulation] Issuing card for user ${req.userId}`);
      const randomLast4 = Math.floor(1000 + Math.random() * 9000).toString();
      const currentYear = new Date().getFullYear();
      const expiryYear = (currentYear + 3).toString();
      const expiryMonth = "12";
      return {
        ktapCardId: `ktap_sim_${crypto.randomUUID().slice(0, 12)}`,
        cardLast4: randomLast4,
        expiryMonth,
        expiryYear,
        status: "ACTIVE",
        cardholderName: req.cardholderName,
      };
    }

    const response = await fetch(`${this.baseUrl}/cards/virtual`, {
      method: "POST",
      headers: this.getHeaders(),
      body: JSON.stringify({
        user_id: req.userId,
        cardholder_name: req.cardholderName,
        card_label: req.label || "SafiPay Visa Platinum",
        currency: "USD",
      }),
    });

    if (!response.ok) {
      const errorText = await response.text();
      throw new Error(`Ktap API Error (${response.status}): ${errorText}`);
    }

    const data = await response.json();
    return {
      ktapCardId: data.id,
      cardLast4: data.last4,
      expiryMonth: data.expiry_month,
      expiryYear: data.expiry_year,
      status: data.status,
      cardholderName: data.cardholder_name,
    };
  }

  /**
   * Fetches sensitive card data (PAN & CVV) on demand after biometric verification
   */
  async getSensitiveCardData(ktapCardId: string): Promise<KtapSensitiveCardData> {
    if (this.isSimulation) {
      console.log(`[Ktap Simulation] Revealing PAN/CVV for card ${ktapCardId}`);
      return {
        pan: `4532 8901 2345 ${ktapCardId.slice(-4)}`,
        cvv: "892",
        expiryMonth: "12",
        expiryYear: "2029",
      };
    }

    const response = await fetch(`${this.baseUrl}/cards/${ktapCardId}/secure-details`, {
      method: "GET",
      headers: this.getHeaders(),
    });

    if (!response.ok) {
      const errorText = await response.text();
      throw new Error(`Ktap Secure Details Error (${response.status}): ${errorText}`);
    }

    const data = await response.json();
    return {
      pan: data.pan,
      cvv: data.cvv,
      expiryMonth: data.expiry_month,
      expiryYear: data.expiry_year,
    };
  }

  /**
   * Zero-fee instant card load from SafiPay Master Float pool
   */
  async loadCardFromFloat(ktapCardId: string, amountUsd: number, idempotencyKey: string): Promise<boolean> {
    if (this.isSimulation) {
      console.log(`[Ktap Simulation] Loaded $${amountUsd} onto card ${ktapCardId} (Idempotency: ${idempotencyKey})`);
      return true;
    }

    const response = await fetch(`${this.baseUrl}/cards/${ktapCardId}/load`, {
      method: "POST",
      headers: {
        ...this.getHeaders(),
        "Idempotency-Key": idempotencyKey,
      },
      body: JSON.stringify({ amount: amountUsd, currency: "USD" }),
    });

    if (!response.ok) {
      const errorText = await response.text();
      throw new Error(`Ktap Card Load Error (${response.status}): ${errorText}`);
    }

    return true;
  }

  /**
   * Unloads balance from virtual card back to SafiPay Master Float pool
   */
  async unloadCardToFloat(ktapCardId: string, amountUsd: number, idempotencyKey: string): Promise<boolean> {
    if (this.isSimulation) {
      console.log(`[Ktap Simulation] Unloaded $${amountUsd} from card ${ktapCardId} to float`);
      return true;
    }

    const response = await fetch(`${this.baseUrl}/cards/${ktapCardId}/unload`, {
      method: "POST",
      headers: {
        ...this.getHeaders(),
        "Idempotency-Key": idempotencyKey,
      },
      body: JSON.stringify({ amount: amountUsd, currency: "USD" }),
    });

    if (!response.ok) {
      const errorText = await response.text();
      throw new Error(`Ktap Card Unload Error (${response.status}): ${errorText}`);
    }

    return true;
  }

  /**
   * Freezes, unfreezes, or permanently closes a virtual card
   */
  async updateCardState(ktapCardId: string, state: 'ACTIVE' | 'FROZEN' | 'CLOSED'): Promise<boolean> {
    if (this.isSimulation) {
      console.log(`[Ktap Simulation] Card ${ktapCardId} state updated to ${state}`);
      return true;
    }

    const response = await fetch(`${this.baseUrl}/cards/${ktapCardId}/status`, {
      method: "PATCH",
      headers: this.getHeaders(),
      body: JSON.stringify({ status: state }),
    });

    if (!response.ok) {
      const errorText = await response.text();
      throw new Error(`Ktap Card State Error (${response.status}): ${errorText}`);
    }

    return true;
  }

  /**
   * Verifies HMAC SHA-256 signature for incoming webhooks
   */
  async verifyHmacSignature(rawPayload: string, signature: string, secret: string): Promise<boolean> {
    if (this.isSimulation || !secret || secret.startsWith("REPLACE_") || secret.startsWith("PENDING_")) {
      return true;
    }

    try {
      const encoder = new TextEncoder();
      const key = await crypto.subtle.importKey(
        "raw",
        encoder.encode(secret),
        { name: "HMAC", hash: "SHA-256" },
        false,
        ["sign"]
      );
      const signedBuf = await crypto.subtle.sign("HMAC", key, encoder.encode(rawPayload));
      const hashArray = Array.from(new Uint8Array(signedBuf));
      const computedHex = hashArray.map(b => b.toString(16).padStart(2, "0")).join("");
      return computedHex === signature;
    } catch (e) {
      console.error("HMAC verification error:", e);
      return false;
    }
  }
}
