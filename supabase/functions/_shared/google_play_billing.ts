export const PLAY_PACKAGE_NAME = "com.connect.vyom";
export const GOOGLE_PLAY_SCOPE =
  "https://www.googleapis.com/auth/androidpublisher";

export const PLAY_PRODUCTS = {
  vyom_premium: { type: "subscription", tier: "premium" },
  vyom_profile_boost: { type: "consumable", credit: "profile_boost" },
  vyom_call_credits: { type: "consumable", credit: "call_credits" },
} as const;

export type PlayProductId = keyof typeof PLAY_PRODUCTS;
export type PurchaseStatus =
  | "pending"
  | "active"
  | "cancelled"
  | "grace_period"
  | "on_hold"
  | "paused"
  | "expired"
  | "revoked";

export interface VerifiedPlayPurchase {
  productId: PlayProductId;
  type: "subscription" | "consumable";
  status: PurchaseStatus;
  orderId: string | null;
  expiresAt: string | null;
  autoRenewing: boolean;
  quantity: number;
  acknowledgementState: string;
  consumptionState: string | null;
}

interface GoogleServiceAccount {
  client_email: string;
  private_key: string;
}

const GOOGLE_TOKEN_URL = "https://oauth2.googleapis.com/token";
const GOOGLE_API_ROOT =
  "https://androidpublisher.googleapis.com/androidpublisher/v3";

function base64UrlEncode(value: Uint8Array): string {
  let binary = "";
  for (const byte of value) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}

function encodeJson(value: unknown): string {
  return base64UrlEncode(new TextEncoder().encode(JSON.stringify(value)));
}

function decodePem(pem: string): Uint8Array {
  const contents = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\\n/g, "\n")
    .replace(/\s/g, "");
  const binary = atob(contents);
  return Uint8Array.from(binary, (character) => character.charCodeAt(0));
}

function asRecord(value: unknown): Record<string, unknown> {
  return value !== null && typeof value === "object"
    ? value as Record<string, unknown>
    : {};
}

function parseExpiry(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const timestamp = Date.parse(value);
  return Number.isFinite(timestamp) ? new Date(timestamp).toISOString() : null;
}

function isFuture(value: string | null, now: Date): boolean {
  return value !== null && Date.parse(value) > now.getTime();
}

export function isPlayProductId(value: string): value is PlayProductId {
  return Object.prototype.hasOwnProperty.call(PLAY_PRODUCTS, value);
}

export function mapSubscriptionPurchase(
  purchaseValue: unknown,
  productId: PlayProductId,
  now = new Date(),
  revoked = false,
): VerifiedPlayPurchase | null {
  const purchase = asRecord(purchaseValue);
  const state = purchase.subscriptionState;
  const lineItems = Array.isArray(purchase.lineItems) ? purchase.lineItems : [];
  const item = lineItems.map(asRecord).find(
    (line) => line.productId === productId,
  );
  if (!item) return null;

  const expiresAt = parseExpiry(item.expiryTime);
  const expiryIsFuture = isFuture(expiresAt, now);
  let status: PurchaseStatus;
  if (revoked) {
    status = "revoked";
  } else {
    switch (state) {
      case "SUBSCRIPTION_STATE_ACTIVE":
        status = expiryIsFuture ? "active" : "expired";
        break;
      case "SUBSCRIPTION_STATE_IN_GRACE_PERIOD":
        status = expiryIsFuture ? "grace_period" : "expired";
        break;
      case "SUBSCRIPTION_STATE_CANCELED":
        status = expiryIsFuture ? "cancelled" : "expired";
        break;
      case "SUBSCRIPTION_STATE_ON_HOLD":
        status = "on_hold";
        break;
      case "SUBSCRIPTION_STATE_PAUSED":
        status = "paused";
        break;
      case "SUBSCRIPTION_STATE_PENDING":
        status = "pending";
        break;
      case "SUBSCRIPTION_STATE_PENDING_PURCHASE_CANCELED":
        status = "revoked";
        break;
      case "SUBSCRIPTION_STATE_EXPIRED":
        status = "expired";
        break;
      default:
        return null;
    }
  }

  const autoRenewingPlan = asRecord(item.autoRenewingPlan);
  return {
    productId,
    type: "subscription",
    status,
    orderId: typeof purchase.latestOrderId === "string"
      ? purchase.latestOrderId
      : null,
    expiresAt,
    autoRenewing: status === "active" &&
      autoRenewingPlan.autoRenewEnabled === true,
    quantity: 1,
    acknowledgementState: String(
      purchase.acknowledgementState ?? "ACKNOWLEDGEMENT_STATE_UNSPECIFIED",
    ),
    consumptionState: null,
  };
}

export function mapOneTimePurchase(
  purchaseValue: unknown,
  productId: PlayProductId,
  revoked = false,
): VerifiedPlayPurchase | null {
  const purchase = asRecord(purchaseValue);
  if (purchase.productId !== productId) return null;

  const quantity = Number(purchase.quantity ?? 1);
  if (!Number.isInteger(quantity) || quantity < 1 || quantity > 100) {
    return null;
  }

  const purchaseState = Number(purchase.purchaseState);
  let status: PurchaseStatus;
  if (revoked || purchaseState === 1) {
    status = "revoked";
  } else if (purchaseState === 0) {
    status = "active";
  } else if (purchaseState === 2) {
    status = "pending";
  } else {
    return null;
  }

  return {
    productId,
    type: "consumable",
    status,
    orderId: typeof purchase.orderId === "string" ? purchase.orderId : null,
    expiresAt: null,
    autoRenewing: false,
    quantity,
    acknowledgementState: String(
      purchase.acknowledgementState ?? "ACKNOWLEDGEMENT_STATE_UNSPECIFIED",
    ),
    consumptionState: String(purchase.consumptionState ?? "0"),
  };
}

export async function playPurchaseTokenHash(
  packageName: string,
  productId: string,
  purchaseToken: string,
): Promise<string> {
  const data = new TextEncoder().encode(
    `${packageName}:${productId}:${purchaseToken}`,
  );
  const digest = await crypto.subtle.digest("SHA-256", data);
  return Array.from(new Uint8Array(digest))
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

export async function playAccountIdHash(userId: string): Promise<string> {
  const data = new TextEncoder().encode(`vyom-play-account:${userId}`);
  const digest = await crypto.subtle.digest("SHA-256", data);
  return Array.from(new Uint8Array(digest))
    .map((byte) => byte.toString(16).padStart(2, "0"))
    .join("");
}

export class GooglePlayDeveloperApi {
  private accessToken: string | null = null;
  private accessTokenExpiresAt = 0;

  constructor(
    private readonly serviceAccount: GoogleServiceAccount,
    private readonly fetcher: typeof fetch = fetch,
  ) {}

  async getSubscription(
    packageName: string,
    purchaseToken: string,
  ): Promise<Record<string, unknown>> {
    return await this.request(
      `/applications/${encodeURIComponent(packageName)}/purchases/subscriptionsv2/tokens/${encodeURIComponent(purchaseToken)}`,
    );
  }

  async getProduct(
    packageName: string,
    productId: string,
    purchaseToken: string,
  ): Promise<Record<string, unknown>> {
    return await this.request(
      `/applications/${encodeURIComponent(packageName)}/purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}`,
    );
  }

  async acknowledgeSubscription(
    packageName: string,
    productId: string,
    purchaseToken: string,
  ): Promise<void> {
    await this.request(
      `/applications/${encodeURIComponent(packageName)}/purchases/subscriptions/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}:acknowledge`,
      { method: "POST", body: "{}" },
    );
  }

  async consumeProduct(
    packageName: string,
    productId: string,
    purchaseToken: string,
  ): Promise<void> {
    await this.request(
      `/applications/${encodeURIComponent(packageName)}/purchases/products/${encodeURIComponent(productId)}/tokens/${encodeURIComponent(purchaseToken)}:consume`,
      { method: "POST", body: "{}" },
    );
  }

  private async request(
    path: string,
    init: RequestInit = {},
  ): Promise<Record<string, unknown>> {
    const response = await this.fetcher(`${GOOGLE_API_ROOT}${path}`, {
      ...init,
      headers: {
        Authorization: `Bearer ${await this.getAccessToken()}`,
        "Content-Type": "application/json",
        ...init.headers,
      },
    });
    if (!response.ok) {
      const body = await response.text();
      throw new Error(
        `Google Play Developer API returned ${response.status}: ${body.slice(0, 500)}`,
      );
    }
    if (response.status === 204) return {};
    return asRecord(await response.json());
  }

  private async getAccessToken(): Promise<string> {
    if (this.accessToken && Date.now() < this.accessTokenExpiresAt - 60_000) {
      return this.accessToken;
    }
    const issuedAt = Math.floor(Date.now() / 1000);
    const signingInput = [
      encodeJson({ alg: "RS256", typ: "JWT" }),
      encodeJson({
        iss: this.serviceAccount.client_email,
        scope: GOOGLE_PLAY_SCOPE,
        aud: GOOGLE_TOKEN_URL,
        iat: issuedAt,
        exp: issuedAt + 3600,
      }),
    ].join(".");
    const keyBytes = decodePem(this.serviceAccount.private_key);
    const keyData = new ArrayBuffer(keyBytes.byteLength);
    new Uint8Array(keyData).set(keyBytes);
    const privateKey = await crypto.subtle.importKey(
      "pkcs8",
      keyData,
      { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
      false,
      ["sign"],
    );
    const signature = await crypto.subtle.sign(
      "RSASSA-PKCS1-v1_5",
      privateKey,
      new TextEncoder().encode(signingInput),
    );
    const assertion = `${signingInput}.${base64UrlEncode(
      new Uint8Array(signature),
    )}`;
    const tokenResponse = await this.fetcher(GOOGLE_TOKEN_URL, {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
        assertion,
      }),
    });
    const tokenBody = asRecord(await tokenResponse.json());
    if (
      !tokenResponse.ok ||
      typeof tokenBody.access_token !== "string" ||
      typeof tokenBody.expires_in !== "number"
    ) {
      throw new Error("Google OAuth service-account exchange failed.");
    }
    this.accessToken = tokenBody.access_token;
    this.accessTokenExpiresAt = Date.now() + tokenBody.expires_in * 1000;
    return this.accessToken;
  }
}
