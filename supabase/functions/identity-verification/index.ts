import { createClient } from "npm:@supabase/supabase-js@2";
import { createFaceVerificationProvider } from "./provider.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
  "Cache-Control": "no-store",
};

function json(status: number, body: Record<string, unknown>) {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

function isMissingVerificationSchema(error: { code?: string } | null): boolean {
  return ["42P01", "PGRST202", "PGRST205"].includes(error?.code ?? "");
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return json(405, { error: "POST required" });
  }

  const authorization = request.headers.get("Authorization");
  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (
    !authorization?.startsWith("Bearer ") ||
    !url ||
    !anonKey ||
    !serviceRoleKey
  ) {
    return json(401, { error: "A valid Vyom session is required." });
  }

  const userClient = createClient(url, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: { user }, error: authError } = await userClient.auth.getUser();
  if (authError || !user) {
    return json(401, { error: "Session is invalid or expired." });
  }

  const admin = createClient(url, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  let body: Record<string, unknown>;
  try {
    body = (await request.json()) as Record<string, unknown>;
  } catch {
    return json(400, { error: "Invalid JSON request." });
  }

  const { data: profile, error: profileError } = await admin
    .from("profiles")
    .select("id,age,is_suspended,is_verified,avatar_urls,profile_field_sources")
    .eq("id", user.id)
    .maybeSingle();
  if (profileError) {
    return json(503, { error: "Verification service is not ready." });
  }
  if (!profile || profile.is_suspended) {
    return json(403, { error: "This account is not eligible." });
  }
  if (profile.profile_field_sources?.age !== "USER PROVIDED") {
    return json(403, {
      error:
        "A verified age source is required before identity verification can be offered.",
    });
  }
  if (!Number.isInteger(profile.age) || profile.age < 18) {
    return json(403, {
      error: "Verification is available only to eligible adults.",
    });
  }

  const action = body.action;
  if (action === "status") {
    const [appRes, entRes, legacyRes] = await Promise.all([
      admin
        .from("identity_verification_applications")
        .select(
          "id,status,full_legal_name,document_type,document_country,consent_version,consented_at,membership_tier_at_submission,rejection_reason,requested_info_message,submitted_at,reviewed_at,updated_at",
        )
        .eq("user_id", user.id)
        .order("created_at", { ascending: false })
        .limit(1)
        .maybeSingle(),
      admin
        .from("user_entitlements")
        .select("tier,status,is_active,expires_at")
        .eq("user_id", user.id)
        .maybeSingle(),
      admin
        .from("identity_verifications")
        .select(
          "id,status,consent_version,consented_at,consent_withdrawn_at,created_at,updated_at",
        )
        .eq("user_id", user.id)
        .maybeSingle(),
    ]);

    const ent = entRes.data;
    const entActive = ent?.is_active === true &&
      ["active", "cancelled", "grace_period"].includes(String(ent?.status ?? "")) &&
      (!ent?.expires_at || Date.parse(String(ent.expires_at)) > Date.now());
    const entTier = entActive ? String(ent?.tier ?? "free") : "free";
    const canApplyForVerifiedBadge = ["pro", "elite", "velvet_black"].includes(entTier);

    const app = appRes.error ? null : appRes.data;
    const legacy = legacyRes.error ? null : legacyRes.data;
    return json(200, {
      status: app?.status ??
        legacy?.status ??
        (profile.is_verified === true ? "approved" : "not_applied"),
      is_verified: profile.is_verified === true,
      can_apply_for_verified_badge: canApplyForVerifiedBadge,
      entitlement_tier: entTier,
      application: app ?? null,
      provider_ready: createFaceVerificationProvider() !== null,
      consent_version: app?.consent_version ?? legacy?.consent_version ?? null,
      consent_withdrawn_at: legacy?.consent_withdrawn_at ?? null,
      updated_at: app?.updated_at ?? legacy?.updated_at ?? null,
    });
  }

  if (action === "submit") {
    const { data, error } = await userClient.rpc(
      "vyom_submit_identity_verification_v1",
      {
        p_full_legal_name: body.fullLegalName,
        p_document_type: body.documentType,
        p_document_country: body.documentCountry ?? null,
        p_selfie_storage_ref: body.selfieStorageRef,
        p_id_document_storage_ref: body.idDocumentStorageRef,
        p_consent_accepted: body.consentAccepted === true,
        p_consent_version: body.consentVersion ?? "vyom-verified-consent-v1",
        p_applicant_note: body.applicantNote ?? null,
      },
    );
    if (error) {
      const code = error.code === "42501" ? 403 : 400;
      return json(code, { error: error.message });
    }
    return json(200, (data as Record<string, unknown>) ?? { status: "submitted" });
  }

  if (action === "withdraw") {
    const { data, error } = await userClient.rpc(
      "vyom_withdraw_identity_verification_v1",
      { p_application_id: body.applicationId },
    );
    if (error) {
      return json(400, { error: error.message });
    }
    return json(200, (data as Record<string, unknown>) ?? { status: "withdrawn" });
  }

  if (action === "begin") {
    if (
      body.consentAccepted !== true ||
      body.consentVersion !== "identity-consent-v1"
    ) {
      return json(400, {
        error: "Explicit, current verification consent is required.",
      });
    }
    const provider = createFaceVerificationProvider();
    if (!provider) {
      return json(503, {
        code: "provider_not_configured",
        error:
          "Identity verification is temporarily unavailable. No selfie has been captured or uploaded.",
      });
    }
    return json(503, {
      code: "workflow_not_enabled",
      error: "The configured verification workflow is not enabled.",
    });
  }

  if (action === "withdraw-consent") {
    const { data, error } = await admin.rpc(
      "withdraw_identity_verification_consent",
      {
        p_user_id: user.id,
        p_request_id: crypto.randomUUID(),
      },
    );
    if (error && isMissingVerificationSchema(error)) {
      return json(503, {
        code: "verification_schema_unavailable",
        error: "Verification records are not available for consent withdrawal.",
      });
    }
    if (error) {
      return json(500, {
        error: "Verification consent could not be withdrawn.",
      });
    }
    return json(
      200,
      (data as Record<string, unknown> | null) ?? {
        withdrawn: true,
        badge_removed: false,
      },
    );
  }

  return json(400, { error: "Unknown verification action." });
});
