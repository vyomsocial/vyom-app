import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  BodyValidationError,
  readJsonBodyWithLimit,
} from "../_shared/security.ts";
import {
  GooglePlayDeveloperApi,
  isPlayProductId,
  mapOneTimePurchase,
  mapSubscriptionPurchase,
  playAccountIdHash,
  PLAY_PACKAGE_NAME,
  playPurchaseTokenHash,
} from "../_shared/google_play_billing.ts";

const PACKAGE_NAME = Deno.env.get("ANDROID_PACKAGE_NAME") ?? PLAY_PACKAGE_NAME;

function isRecord(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

function constantTimeEqual(left: string, right: string): boolean {
  let mismatch = left.length ^ right.length;
  const length = Math.max(left.length, right.length);
  for (let index = 0; index < length; index++) {
    mismatch |= (left.charCodeAt(index) || 0) ^
      (right.charCodeAt(index) || 0);
  }
  return mismatch === 0;
}

function decodePubSubData(value: unknown): Record<string, unknown> | null {
  if (typeof value !== "string" || value.length > 12_000) return null;
  try {
    const parsed: unknown = JSON.parse(atob(value));
    return isRecord(parsed) ? parsed : null;
  } catch {
    return null;
  }
}

function response(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

serve(async (req) => {
  if (req.method !== "POST") return response(405, { error: "Method not allowed" });

  const configuredSecret = Deno.env.get("GOOGLE_PLAY_RTDN_SECRET");
  const suppliedSecret = new URL(req.url).searchParams.get("key") ?? "";
  if (
    !configuredSecret ||
    !constantTimeEqual(suppliedSecret, configuredSecret)
  ) {
    return response(401, { error: "Notification authentication failed" });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const serviceAccountRaw = Deno.env.get("GOOGLE_PLAY_SERVICE_ACCOUNT_JSON");
  if (!supabaseUrl || !serviceRoleKey || !serviceAccountRaw) {
    return response(503, { error: "Google Play notifications are not configured" });
  }

  let envelope: Record<string, unknown>;
  try {
    const parsed = await readJsonBodyWithLimit(req, 16_384);
    if (!isRecord(parsed)) return response(400, { error: "Invalid Pub/Sub message" });
    envelope = parsed;
  } catch (error) {
    if (error instanceof BodyValidationError) {
      return response(error.status, { error: error.message });
    }
    return response(400, { error: "Invalid Pub/Sub message" });
  }

  const message = isRecord(envelope.message) ? envelope.message : null;
  const notification = decodePubSubData(message?.data);
  if (!notification) return response(400, { error: "Invalid notification data" });
  if (isRecord(notification.testNotification)) {
    return response(200, { received: true, testNotification: true });
  }
  if (notification.packageName !== PACKAGE_NAME) {
    return response(400, { error: "Notification package does not match this app" });
  }

  const subscription = isRecord(notification.subscriptionNotification)
    ? notification.subscriptionNotification
    : null;
  const oneTime = isRecord(notification.oneTimeProductNotification)
    ? notification.oneTimeProductNotification
    : null;
  const productId = subscription
    ? String(subscription.subscriptionId ?? "")
    : String(oneTime?.sku ?? "");
  const purchaseToken = String(
    subscription?.purchaseToken ?? oneTime?.purchaseToken ?? "",
  );
  if (
    !purchaseToken ||
    !isPlayProductId(productId) ||
    (subscription && productId !== "vyom_premium") ||
    (oneTime && productId === "vyom_premium")
  ) {
    return response(400, { error: "Unsupported Google Play notification" });
  }

  try {
    const serviceAccount = JSON.parse(serviceAccountRaw) as Record<
      string,
      unknown
    >;
    if (
      typeof serviceAccount.client_email !== "string" ||
      typeof serviceAccount.private_key !== "string"
    ) {
      return response(503, { error: "Google Play service account is invalid" });
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    const tokenHash = await playPurchaseTokenHash(
      PACKAGE_NAME,
      productId,
      purchaseToken,
    );
    const { data: existing, error: existingError } = await adminClient
      .from("play_purchase_records")
      .select("user_id")
      .eq("purchase_token_hash", tokenHash)
      .maybeSingle();
    if (existingError) throw existingError;
    if (!existing) {
      return response(200, { received: true, reconciled: false });
    }

    const playApi = new GooglePlayDeveloperApi({
      client_email: serviceAccount.client_email,
      private_key: serviceAccount.private_key,
    });
    const catalog = subscription
      ? await playApi.getSubscription(PACKAGE_NAME, purchaseToken)
      : await playApi.getProduct(PACKAGE_NAME, productId, purchaseToken);
    const externalAccountIdentifiers = subscription &&
        isRecord(catalog.externalAccountIdentifiers)
      ? catalog.externalAccountIdentifiers
      : catalog;
    if (
      externalAccountIdentifiers.obfuscatedExternalAccountId !==
        await playAccountIdHash(String(existing.user_id))
    ) {
      return response(422, { error: "Purchase account binding does not match" });
    }
    const revoked = subscription
      ? Number(subscription.notificationType) === 12
      : Number(oneTime?.notificationType) === 2;
    const verifiedPurchase = subscription
      ? mapSubscriptionPurchase(catalog, productId, new Date(), revoked)
      : mapOneTimePurchase(catalog, productId, revoked);
    if (!verifiedPurchase) {
      return response(422, { error: "Google Play notification did not match a valid purchase" });
    }

    const { error: updateError } = await adminClient.rpc(
      "vyom_record_play_purchase_v1",
      {
        p_user_id: existing.user_id,
        p_product_id: productId,
        p_purchase_token_hash: tokenHash,
        p_status: verifiedPurchase.status,
        p_order_id: verifiedPurchase.orderId,
        p_expires_at: verifiedPurchase.expiresAt,
        p_auto_renewing: verifiedPurchase.autoRenewing,
        p_quantity: verifiedPurchase.quantity,
        p_base_plan_id: verifiedPurchase.basePlanId,
        p_offer_id: verifiedPurchase.offerId,
        p_is_trial: verifiedPurchase.isTrial,
        p_trial_started_at: verifiedPurchase.trialStartedAt,
        p_trial_ends_at: verifiedPurchase.trialEndsAt,
      },
    );
    if (updateError) throw updateError;

    return response(200, { received: true, reconciled: true });
  } catch (error) {
    console.error("Google Play RTDN reconciliation failed:", error);
    return response(502, { error: "Notification reconciliation will be retried" });
  }
});
