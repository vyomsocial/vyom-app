// VYOM Google Play Purchase Verification Edge Function (P0-03)
// Validates authenticated user + purchaseToken against Google Play Developer API
// when GOOGLE_PLAY_SERVICE_ACCOUNT_JSON and ANDROID_PACKAGE_NAME are configured.

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  BodyValidationError,
  readJsonBodyWithLimit,
} from "../_shared/security.ts";

const ALLOWED_ORIGIN = Deno.env.get("ALLOWED_ORIGIN") ?? "https://vyom.app";

const corsHeaders = {
  "Access-Control-Allow-Origin": ALLOWED_ORIGIN,
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const PRODUCT_TIER_MAP: Record<string, string> = {
  vyom_silver_monthly: "silver",
  vyom_gold_monthly: "gold",
  vyom_velvet_black_monthly: "velvet_black",
};

const jsonResponse = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

async function sha256Hex(value: string): Promise<string> {
  const bytes = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse(405, { error: "Method not allowed" });
  }

  const authorization = req.headers.get("Authorization");
  const token = authorization?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) {
    return jsonResponse(401, { error: "Authentication required" });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const playServiceAccountRaw = Deno.env.get("GOOGLE_PLAY_SERVICE_ACCOUNT_JSON");
  const packageName = Deno.env.get("ANDROID_PACKAGE_NAME") ?? "com.connect.vyom";

  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return jsonResponse(503, { error: "Billing backend is not configured" });
  }

  if (!playServiceAccountRaw) {
    return jsonResponse(503, {
      error: "Google Play Developer API credentials are not configured.",
      code: "play_billing_not_configured",
    });
  }

  try {
    const userClient = createClient(supabaseUrl, anonKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    const { data: authData, error: authError } = await userClient.auth.getUser(token);
    if (authError || !authData.user) {
      return jsonResponse(401, { error: "Invalid or expired session" });
    }

    const rateClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    const { data: rateAllowed } = await rateClient.rpc(
      "vyom_check_edge_rate_limit_v1",
      {
        p_user_id: authData.user.id,
        p_endpoint: "verify-play-purchase",
        p_window_seconds: 60,
        p_max_requests: 10,
      },
    );
    if (rateAllowed === false) {
      return new Response(
        JSON.stringify({ error: "Too many purchase verification attempts. Please retry shortly." }),
        {
          status: 429,
          headers: { ...corsHeaders, "Content-Type": "application/json", "Retry-After": "60" },
        },
      );
    }

    let body: Record<string, unknown>;
    try {
      body = await readJsonBodyWithLimit(req, 4096);
    } catch (err) {
      if (err instanceof BodyValidationError) {
        return jsonResponse(err.status, { error: err.message });
      }
      return jsonResponse(400, { error: "Invalid JSON payload" });
    }

    const productId = typeof body?.productId === "string"
      ? body.productId.trim()
      : "";
    const purchaseToken = typeof body?.purchaseToken === "string"
      ? body.purchaseToken.trim()
      : "";

    const tier = PRODUCT_TIER_MAP[productId];
    if (!tier || purchaseToken.length < 16 || purchaseToken.length > 2048) {
      return jsonResponse(400, { error: "Invalid productId or purchaseToken" });
    }

    // Parse service account JSON to verify format before Google Play API call.
    const serviceAccount = JSON.parse(playServiceAccountRaw) as Record<string, unknown>;
    if (
      typeof serviceAccount.client_email !== "string" ||
      typeof serviceAccount.private_key !== "string"
    ) {
      return jsonResponse(503, {
        error: "Google Play service account configuration is invalid.",
      });
    }

    const tokenHash = await sha256Hex(`${packageName}:${productId}:${purchaseToken}`);
    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    // Reject duplicate purchaseToken claimed by another user.
    const { data: existingTokenOwner } = await adminClient
      .from("user_entitlements")
      .select("user_id")
      .eq("purchase_token_hash", tokenHash)
      .maybeSingle();

    if (
      existingTokenOwner &&
      String(existingTokenOwner.user_id) !== authData.user.id
    ) {
      return jsonResponse(409, {
        error: "Purchase token is already associated with another account.",
      });
    }

    // NOTE: Production deployment must exchange the service account JWT for an
    // OAuth access token and verify subscriptionsv2/purchases with Google Play API
    // before activating entitlements.
    return jsonResponse(503, {
      error: "Live Google Play receipt verification requires Play Console OAuth exchange.",
      code: "play_receipt_verification_pending",
    });
  } catch {
    return jsonResponse(500, { error: "Billing verification failed" });
  }
});
