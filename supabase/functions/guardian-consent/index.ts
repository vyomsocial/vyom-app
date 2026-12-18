import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const guardianAppOrigin = (Deno.env.get("GUARDIAN_CONSENT_APP_URL") ?? "").replace(/\/$/, "");
const corsHeaders = {
  "Access-Control-Allow-Origin": guardianAppOrigin || "https://vyom.app",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function json(status: number, body: Record<string, unknown>, extra: Record<string, string> = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json", ...extra },
  });
}

async function sha256(value: string): Promise<string> {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
}

async function resendEmail(payload: {
  apiKey: string;
  from: string;
  to: string;
  verifyUrl: string;
}) {
  const response = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${payload.apiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from: payload.from,
      to: [payload.to],
      subject: "VYOM guardian consent verification",
      text:
        "A VYOM account has requested your guardian consent. " +
        "To review and verify this request, open the secure link: " +
        payload.verifyUrl,
    }),
  });
  if (!response.ok) throw new Error("email_delivery_failed");
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { status: 200, headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return json(405, { error: "Method not allowed" });
  }

  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: "Invalid request body" });
  }
  const action = typeof body.action === "string" ? body.action : "";

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    return json(503, { error: "Guardian consent service is not configured" });
  }
  const service = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  if (action === "verify") {
    const token = typeof body.token === "string" ? body.token.trim() : "";
    if (!/^[A-Za-z0-9_-]{43,128}$/.test(token)) {
      return json(400, { error: "Invalid verification token" });
    }
    const tokenHash = await sha256(token);
    const { data: challenge, error } = await service
      .from("guardian_consent_challenges")
      .select("id,user_id,guardian_email,status,expires_at,attempt_count")
      .eq("token_hash", tokenHash)
      .maybeSingle();
    if (error) return json(500, { error: "Verification could not be completed" });
    if (!challenge) return json(410, { error: "Verification token is invalid or already used" });
    if (challenge.status !== "pending") return json(410, { error: "Verification token is no longer active" });
    if (new Date(challenge.expires_at).getTime() <= Date.now()) {
      await service
        .from("guardian_consent_challenges")
        .update({ status: "expired" })
        .eq("id", challenge.id);
      return json(410, { error: "Verification token has expired" });
    }

    const { data: claimed, error: claimError } = await service
      .from("guardian_consent_challenges")
      .update({
        status: "verified",
        verified_at: new Date().toISOString(),
        used_at: new Date().toISOString(),
      })
      .eq("id", challenge.id)
      .eq("status", "pending")
      .select("id")
      .maybeSingle();
    if (claimError || !claimed) {
      return json(410, { error: "Verification token is no longer active" });
    }
    await service
      .from("user_profiles")
      .update({
        parental_consent_status: "verified",
        parental_consent_verified_at: new Date().toISOString(),
      })
      .eq("user_id", challenge.user_id);
    await service
      .from("guardian_consent_audit")
      .insert({
        challenge_id: challenge.id,
        user_id: challenge.user_id,
        event_type: "guardian_verification_succeeded",
        actor: "guardian",
        metadata: {},
      });
    return json(200, { success: true, status: "verified" });
  }

  if (action === "decline") {
      const token = typeof body.token === "string" ? body.token.trim() : "";
      if (!/^[A-Za-z0-9_-]{43,128}$/.test(token)) {
        return json(400, { error: "Invalid verification token" });
      }
      const tokenHash = await sha256(token);
      const { data: challenge } = await service
        .from("guardian_consent_challenges")
        .select("id,user_id,status,expires_at")
        .eq("token_hash", tokenHash)
        .maybeSingle();
      if (!challenge || challenge.status !== "pending") {
        return json(410, { error: "Verification token is invalid or already used" });
      }
      if (new Date(challenge.expires_at).getTime() <= Date.now()) {
        await service
          .from("guardian_consent_challenges")
          .update({ status: "expired" })
          .eq("id", challenge.id);
        return json(410, { error: "Verification token has expired" });
      }
      const { data: declined, error: declineError } = await service
        .from("guardian_consent_challenges")
        .update({ status: "declined", used_at: new Date().toISOString() })
        .eq("id", challenge.id)
        .eq("status", "pending")
        .select("id")
        .maybeSingle();
      if (declineError || !declined) {
        return json(410, { error: "Verification token is no longer active" });
      }
      await service
        .from("user_profiles")
        .update({
          parental_consent_status: "declined",
          parental_consent_verified_at: null,
        })
        .eq("user_id", challenge.user_id);
      await service
        .from("guardian_consent_audit")
        .insert({
          challenge_id: challenge.id,
          user_id: challenge.user_id,
          event_type: "guardian_verification_declined",
          actor: "guardian",
          metadata: {},
        });
      return json(200, { success: true, status: "declined" });
  }

  if (action === "revoke") {
    const authorization = request.headers.get("Authorization");
    const bearerToken = authorization?.match(/^Bearer\s+(.+)$/i)?.[1];
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    if (!bearerToken || !anonKey) return json(401, { error: "Authentication required" });
    const userClient = createClient(supabaseUrl, anonKey, {
      auth: { autoRefreshToken: false, persistSession: false },
      global: { headers: { Authorization: `Bearer ${bearerToken}` } },
    });
    const { data: auth, error: authError } = await userClient.auth.getUser(bearerToken);
    if (authError || !auth.user) return json(401, { error: "Invalid or expired session" });

    const { data: revoked, error: revokeError } = await service
      .from("guardian_consent_challenges")
      .update({ status: "revoked", used_at: new Date().toISOString() })
      .eq("user_id", auth.user.id)
      .in("status", ["pending", "verified"])
      .select("id")
      .maybeSingle();
    if (revokeError) return json(500, { error: "Guardian consent could not be revoked" });

    await service
      .from("user_profiles")
      .update({
        parental_consent_status: "pending_verification",
        parental_consent_verified_at: null,
      })
      .eq("user_id", auth.user.id);
    await service
      .from("guardian_consent_audit")
      .insert({
        challenge_id: revoked?.id ?? null,
        user_id: auth.user.id,
        event_type: "guardian_verification_revoked",
        actor: "user",
        metadata: {},
      });
    return json(200, { success: true, status: "revoked" });
  }

  if (action !== "request") {
    return json(400, { error: "Unknown action" });
  }

  const authorization = request.headers.get("Authorization");
  const token = authorization?.match(/^Bearer\s+(.+)$/i)?.[1];
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!token || !anonKey) return json(401, { error: "Authentication required" });

  const userClient = createClient(supabaseUrl, anonKey, {
    auth: { autoRefreshToken: false, persistSession: false },
    global: { headers: { Authorization: `Bearer ${token}` } },
  });
  const { data: auth, error: authError } = await userClient.auth.getUser(token);
  if (authError || !auth.user) return json(401, { error: "Invalid or expired session" });

  const { data: profile, error: profileError } = await service
    .from("user_profiles")
    .select("account_eligibility,age_tier,parent_guardian_email,parental_consent_status")
    .eq("user_id", auth.user.id)
    .maybeSingle();
  if (profileError || !profile) return json(403, { error: "Guardian consent is unavailable" });
  if (
    profile.account_eligibility !== "teen_safeguarded" ||
    profile.age_tier !== "teen_12_17" ||
    profile.parental_consent_status !== "pending_verification"
  ) {
    return json(403, { error: "Guardian consent is not pending" });
  }
  const guardianEmail = String(profile.parent_guardian_email ?? "").trim();
  if (!guardianEmail) return json(400, { error: "Guardian email is unavailable" });

  const { data: latest } = await service
    .from("guardian_consent_challenges")
    .select("created_at")
    .eq("user_id", auth.user.id)
    .eq("status", "pending")
    .order("created_at", { ascending: false })
    .limit(1)
    .maybeSingle();
  if (latest && new Date(latest.created_at).getTime() > Date.now() - 60_000) {
    return json(429, { error: "Please wait before resending guardian consent", "retry_after": "60" });
  }

  const resendApiKey = Deno.env.get("RESEND_API_KEY");
  const fromEmail = Deno.env.get("GUARDIAN_CONSENT_FROM_EMAIL");
  const appUrl = Deno.env.get("GUARDIAN_CONSENT_APP_URL");
  if (!resendApiKey || !fromEmail || !appUrl) {
    await service.from("guardian_consent_audit").insert({
      user_id: auth.user.id,
      event_type: "guardian_request_configuration_missing",
      actor: "system",
      metadata: { missing: ["RESEND_API_KEY", "GUARDIAN_CONSENT_FROM_EMAIL", "GUARDIAN_CONSENT_APP_URL"] },
    });
    return json(503, { error: "Guardian consent email service is not configured" });
  }

  await service
    .from("guardian_consent_challenges")
    .update({ status: "expired" })
    .eq("user_id", auth.user.id)
    .eq("status", "pending");

  const rawToken = Array.from(crypto.getRandomValues(new Uint8Array(32)), (b) =>
    b.toString(16).padStart(2, "0")
  ).join("");
  const tokenHash = await sha256(rawToken);
  const expiresAt = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString();
  const { data: challenge, error: insertError } = await service
    .from("guardian_consent_challenges")
    .insert({
      user_id: auth.user.id,
      guardian_email: guardianEmail,
      token_hash: tokenHash,
      status: "pending",
      expires_at: expiresAt,
    })
    .select("id")
    .single();
  if (insertError) return json(500, { error: "Could not create guardian verification" });

  try {
    const verifyUrl = `${appUrl.replace(/\/$/, "")}/guardian-consent/verify?token=${encodeURIComponent(rawToken)}`;
    await resendEmail({
      apiKey: resendApiKey,
      from: fromEmail,
      to: guardianEmail,
      verifyUrl,
    });
  } catch {
    await service
      .from("guardian_consent_challenges")
      .update({ status: "expired" })
      .eq("id", challenge.id);
    await service.from("guardian_consent_audit").insert({
      challenge_id: challenge.id,
      user_id: auth.user.id,
      event_type: "guardian_request_delivery_failed",
      actor: "system",
      metadata: {},
    });
    return json(502, { error: "Guardian consent email could not be delivered" });
  }

  await service.from("guardian_consent_audit").insert({
    challenge_id: challenge.id,
    user_id: auth.user.id,
    event_type: "guardian_request_sent",
    actor: "user",
    metadata: {},
  });
  await service
    .from("guardian_consent_challenges")
    .update({ created_at: new Date().toISOString() })
    .eq("id", challenge.id);
  return json(200, { success: true, status: "pending", expires_at: expiresAt });
});
