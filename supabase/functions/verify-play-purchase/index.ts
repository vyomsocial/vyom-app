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
  PLAY_PACKAGE_NAME,
  playAccountIdHash,
  playPurchaseTokenHash,
} from "../_shared/google_play_billing.ts";

const ALLOWED_ORIGIN = Deno.env.get("ALLOWED_ORIGIN") ?? "https://vyom.app";
const PACKAGE_NAME = Deno.env.get("ANDROID_PACKAGE_NAME") ?? PLAY_PACKAGE_NAME;

const corsHeaders = {
  "Access-Control-Allow-Origin": ALLOWED_ORIGIN,
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const jsonResponse = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

function isRecord(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse(405, { error: "Method not allowed" });
  }

  const authorization = req.headers.get("Authorization");
  const accessToken = authorization?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!accessToken) {
    return jsonResponse(401, { error: "Authentication required" });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const serviceAccountRaw = Deno.env.get("GOOGLE_PLAY_SERVICE_ACCOUNT_JSON");
  if (!supabaseUrl || !anonKey || !serviceRoleKey || !serviceAccountRaw) {
    return jsonResponse(503, {
      error: "Google Play verification is not configured.",
      code: "play_billing_not_configured",
    });
  }

  let body: Record<string, unknown>;
  try {
    const parsed = await readJsonBodyWithLimit(req, 4096);
    if (!isRecord(parsed)) return jsonResponse(400, { error: "Invalid JSON payload" });
    body = parsed;
  } catch (error) {
    if (error instanceof BodyValidationError) {
      return jsonResponse(error.status, { error: error.message });
    }
    return jsonResponse(400, { error: "Invalid JSON payload" });
  }

  const productId = typeof body.productId === "string"
    ? body.productId.trim()
    : "";
  const purchaseToken = typeof body.purchaseToken === "string"
    ? body.purchaseToken.trim()
    : "";
  if (
    !isPlayProductId(productId) ||
    purchaseToken.length < 16 ||
    purchaseToken.length > 2048
  ) {
    return jsonResponse(400, { error: "Invalid productId or purchaseToken" });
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
      return jsonResponse(503, {
        error: "Google Play service account configuration is invalid.",
      });
    }

    const userClient = createClient(supabaseUrl, anonKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    const { data: authData, error: authError } = await userClient.auth.getUser(
      accessToken,
    );
    if (authError || !authData.user) {
      return jsonResponse(401, { error: "Invalid or expired session" });
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    const { data: profile, error: profileError } = await adminClient
      .from("user_profiles")
      .select("account_eligibility,age_tier")
      .eq("user_id", authData.user.id)
      .maybeSingle();
    if (profileError) {
      console.error("Could not check purchase age eligibility:", profileError.message);
      return jsonResponse(503, { error: "Account eligibility could not be verified." });
    }
    if (
      profile?.account_eligibility !== "eligible_adult" ||
      profile?.age_tier !== "adult_18_plus"
    ) {
      return jsonResponse(403, {
        error: "Paid Google Play products are available to adult accounts only.",
      });
    }

    const { data: rateAllowed, error: rateError } = await adminClient.rpc(
      "vyom_check_edge_rate_limit_v1",
      {
        p_user_id: authData.user.id,
        p_endpoint: "verify-play-purchase",
        p_window_seconds: 60,
        p_max_requests: 10,
      },
    );
    if (rateError) {
      console.error("Play purchase rate limit check failed:", rateError.message);
      return jsonResponse(503, { error: "Purchase verification is temporarily unavailable." });
    }
    if (rateAllowed === false) {
      return new Response(
        JSON.stringify({
          error: "Too many purchase verification attempts. Please retry shortly.",
        }),
        {
          status: 429,
          headers: {
            ...corsHeaders,
            "Content-Type": "application/json",
            "Retry-After": "60",
          },
        },
      );
    }

    const tokenHash = await playPurchaseTokenHash(
      PACKAGE_NAME,
      productId,
      purchaseToken,
    );
    const { data: existingPurchase, error: existingPurchaseError } =
      await adminClient
        .from("play_purchase_records")
        .select("user_id,product_id")
        .eq("purchase_token_hash", tokenHash)
        .maybeSingle();
    if (existingPurchaseError) {
      console.error("Could not check Play token ownership:", existingPurchaseError.message);
      return jsonResponse(503, { error: "Purchase ownership could not be verified." });
    }
    if (
      existingPurchase &&
      (existingPurchase.user_id !== authData.user.id ||
        existingPurchase.product_id !== productId)
    ) {
      return jsonResponse(409, {
        error: "Purchase token is already associated with another account or product.",
      });
    }

    const playApi = new GooglePlayDeveloperApi({
      client_email: serviceAccount.client_email,
      private_key: serviceAccount.private_key,
    });
    const catalog = productId === "vyom_premium"
      ? await playApi.getSubscription(PACKAGE_NAME, purchaseToken)
      : await playApi.getProduct(PACKAGE_NAME, productId, purchaseToken);
    const externalAccountIdentifiers = productId === "vyom_premium" &&
        isRecord(catalog.externalAccountIdentifiers)
      ? catalog.externalAccountIdentifiers
      : catalog;
    const expectedAccountHash = await playAccountIdHash(authData.user.id);
    if (
      externalAccountIdentifiers.obfuscatedExternalAccountId !==
        expectedAccountHash
    ) {
      return jsonResponse(409, {
        error: "This Google Play purchase is linked to a different VYOM account.",
      });
    }
    const verifiedPurchase = productId === "vyom_premium"
      ? mapSubscriptionPurchase(catalog, productId)
      : mapOneTimePurchase(catalog, productId);

    if (!verifiedPurchase) {
      return jsonResponse(422, {
        error: "Google Play did not confirm this product purchase.",
      });
    }
    if (verifiedPurchase.status === "pending") {
      return new Response(
        JSON.stringify({
          verified: false,
          status: verifiedPurchase.status,
          error: "Google Play purchase is still pending.",
        }),
        {
          status: 202,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    if (
      verifiedPurchase.type === "subscription" &&
      ["active", "cancelled", "grace_period"].includes(verifiedPurchase.status) &&
      verifiedPurchase.acknowledgementState !==
        "ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED"
    ) {
      await playApi.acknowledgeSubscription(
        PACKAGE_NAME,
        productId,
        purchaseToken,
      );
    }
    if (
      verifiedPurchase.type === "consumable" &&
      verifiedPurchase.status === "active" &&
      verifiedPurchase.consumptionState !== "1"
    ) {
      await playApi.consumeProduct(PACKAGE_NAME, productId, purchaseToken);
    }

    const { data: recordResult, error: recordError } = await adminClient.rpc(
      "vyom_record_play_purchase_v1",
      {
        p_user_id: authData.user.id,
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
    if (recordError) {
      console.error("Could not record verified Play purchase:", recordError.message);
      return jsonResponse(503, {
        error: "Google confirmed the purchase, but its entitlement is not yet available. Retry verification.",
      });
    }

    const result = isRecord(recordResult) ? recordResult : {};
    const active = ["active", "cancelled", "grace_period"].includes(
      verifiedPurchase.status,
    ) &&
      (verifiedPurchase.expiresAt === null ||
        Date.parse(verifiedPurchase.expiresAt) > Date.now());
    return jsonResponse(200, {
      verified: true,
      productId,
      status: verifiedPurchase.status,
      active,
      tier: result.tier ?? "free",
      basePlanId: verifiedPurchase.basePlanId,
      offerId: verifiedPurchase.offerId,
      isTrial: verifiedPurchase.isTrial,
      trialEndsAt: verifiedPurchase.trialEndsAt,
      hasUsedTrial: result.has_used_trial === true,
      expiresAt: verifiedPurchase.expiresAt,
      autoRenewing: verifiedPurchase.autoRenewing,
      granted: result.granted === true,
      duplicate: result.duplicate === true,
    });
  } catch (error) {
    console.error("Play purchase verification failed:", error);
    return jsonResponse(502, {
      error: "Google Play could not verify this purchase. No entitlement was activated.",
    });
  }
});
