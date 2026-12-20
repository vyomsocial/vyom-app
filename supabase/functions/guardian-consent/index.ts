import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  buildGuardianConsentUrl,
  createChallengeTokens,
  guardianEmailConfiguration,
  resultHttpStatus,
} from "./guardian_consent_helpers.mjs";

type JsonRecord = Record<string, unknown>;

function json(
  status: number,
  body: JsonRecord,
  origin: string | null,
  allowedOrigin: string | null,
  extraHeaders: Record<string, string> = {},
): Response {
  const headers = new Headers({
    "Content-Type": "application/json",
    "Cache-Control": "no-store",
    "Referrer-Policy": "no-referrer",
    Vary: "Origin",
  });
  if (origin && allowedOrigin && origin === allowedOrigin) {
    headers.set("Access-Control-Allow-Origin", allowedOrigin);
    headers.set("Access-Control-Allow-Headers", "authorization, x-client-info, apikey, content-type");
    headers.set("Access-Control-Allow-Methods", "POST, OPTIONS");
  }
  for (const [name, value] of Object.entries(extraHeaders)) {
    headers.set(name, value);
  }
  return new Response(JSON.stringify(body), { status, headers });
}

function objectBody(value: unknown): JsonRecord | null {
  return value !== null && typeof value === "object" && !Array.isArray(value)
    ? value as JsonRecord
    : null;
}

function bearerToken(request: Request): string | null {
  const match = request.headers.get("Authorization")?.match(/^Bearer\s+(\S+)$/i);
  return match?.[1] ?? null;
}

async function hashToken(token: string): Promise<string> {
  const digest = await crypto.subtle.digest(
    "SHA-256",
    new TextEncoder().encode(token),
  );
  return Array.from(new Uint8Array(digest), (byte) =>
    byte.toString(16).padStart(2, "0")
  ).join("");
}

async function authenticatedUser(
  request: Request,
  supabaseUrl: string,
): Promise<{ id: string } | null> {
  const token = bearerToken(request);
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!token || !anonKey) return null;
  const userClient = createClient(supabaseUrl, anonKey, {
    auth: { autoRefreshToken: false, persistSession: false },
    global: { headers: { Authorization: `Bearer ${token}` } },
  });
  const { data, error } = await userClient.auth.getUser(token);
  if (error || !data.user) return null;
  return { id: data.user.id };
}

function missingEmailConfiguration(): string[] {
  return [
    ["RESEND_API_KEY", Deno.env.get("RESEND_API_KEY")],
    ["GUARDIAN_CONSENT_FROM_EMAIL", Deno.env.get("GUARDIAN_CONSENT_FROM_EMAIL")],
    ["GUARDIAN_CONSENT_APP_URL", Deno.env.get("GUARDIAN_CONSENT_APP_URL")],
  ].filter(([, value]) => !value).map(([name]) => name);
}

async function sendGuardianEmail(input: {
  apiKey: string;
  fromEmail: string;
  to: string;
  verifyUrl: string;
}): Promise<boolean> {
  const response = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${input.apiKey}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from: input.fromEmail,
      to: [input.to],
      subject: "VYOM guardian consent verification",
      text:
        "A VYOM account has requested your guardian consent. Open the secure " +
        "link and explicitly choose to approve or decline. After approval, the " +
        "same link can be used to revoke consent.\n\n" +
        input.verifyUrl +
        "\n\nOpening the link alone does not approve consent.",
    }),
  });
  if (!response.ok) return false;
  const providerResponse = objectBody(await response.json().catch(() => null));
  return typeof providerResponse?.id === "string" &&
    providerResponse.id.length > 0;
}

Deno.serve(async (request) => {
  const origin = request.headers.get("Origin");
  let allowedOrigin: string | null = null;
  const configuredAppUrl = Deno.env.get("GUARDIAN_CONSENT_APP_URL");
  if (configuredAppUrl) {
    try {
      allowedOrigin = guardianEmailConfiguration(
        Deno.env.get("GUARDIAN_CONSENT_FROM_EMAIL") ?? "guardian@vyom.app",
        configuredAppUrl,
      ).appOrigin;
    } catch {
      allowedOrigin = null;
    }
  }

  if (request.method === "OPTIONS") {
    if (origin && origin !== allowedOrigin) {
      return json(403, { error: "Origin is not allowed" }, origin, null);
    }
    return new Response(null, {
      status: 204,
      headers: {
        "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
        "Access-Control-Allow-Methods": "POST, OPTIONS",
        ...(origin && allowedOrigin ? { "Access-Control-Allow-Origin": allowedOrigin } : {}),
        "Cache-Control": "no-store",
        Vary: "Origin",
      },
    });
  }
  if (request.method !== "POST") {
    return json(405, { error: "Method not allowed" }, origin, allowedOrigin);
  }

  let body: JsonRecord | null;
  try {
    body = objectBody(await request.json());
  } catch {
    body = null;
  }
  if (!body) {
    return json(400, { error: "Invalid request body" }, origin, allowedOrigin);
  }
  const action = typeof body.action === "string" ? body.action : "";
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    return json(503, { error: "Guardian consent service is not configured" }, origin, allowedOrigin);
  }
  const service = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  if (action === "approve" || action === "decline") {
    const token = typeof body.token === "string" ? body.token.trim() : "";
    if (!/^[0-9a-f]{64}$/i.test(token)) {
      return json(400, { error: "Invalid verification token" }, origin, allowedOrigin);
    }
    const revokeToken = typeof body.revokeToken === "string"
      ? body.revokeToken.trim()
      : "";
    if (action === "approve" && !/^[0-9a-f]{64}$/i.test(revokeToken)) {
      return json(400, { error: "Invalid revocation token" }, origin, allowedOrigin);
    }
    const { data, error } = await service.rpc(
      "vyom_guardian_consent_decide_v1",
      {
        p_token_hash: await hashToken(token),
        p_decision: action,
        p_revocation_token_hash: action === "approve"
          ? await hashToken(revokeToken)
          : null,
      },
    );
    if (error) {
      console.error("guardian_consent_decision_rpc_failed");
      return json(500, { error: "The consent decision could not be saved." }, origin, allowedOrigin);
    }
    const result = objectBody(data);
    if (result?.ok !== true) {
      return json(resultHttpStatus(result), {
        error: "The verification link is invalid, expired, used, or no longer active.",
      }, origin, allowedOrigin);
    }
    return json(200, {
      success: true,
      status: action === "approve" ? "verified" : "declined",
    }, origin, allowedOrigin);
  }

  if (action === "revoke_guardian") {
    const token = typeof body.revokeToken === "string"
      ? body.revokeToken.trim()
      : "";
    if (!/^[0-9a-f]{64}$/i.test(token)) {
      return json(400, { error: "Invalid revocation token" }, origin, allowedOrigin);
    }
    const { data, error } = await service.rpc(
      "vyom_guardian_consent_guardian_revoke_v1",
      { p_revocation_token_hash: await hashToken(token) },
    );
    if (error) {
      console.error("guardian_consent_guardian_revocation_rpc_failed");
      return json(500, { error: "Consent revocation could not be saved." }, origin, allowedOrigin);
    }
    const result = objectBody(data);
    if (result?.ok !== true) {
      return json(resultHttpStatus(result), {
        error: "Consent is not currently active or the revocation link is invalid or expired.",
      }, origin, allowedOrigin);
    }
    return json(200, { success: true, status: "revoked" }, origin, allowedOrigin);
  }

  if (action === "request" || action === "revoke") {
    const user = await authenticatedUser(request, supabaseUrl);
    if (!user) {
      return json(401, { error: "Authentication required" }, origin, allowedOrigin);
    }

    if (action === "revoke") {
      const { data, error } = await service.rpc(
        "vyom_guardian_consent_user_revoke_v1",
        { p_user_id: user.id },
      );
      if (error) {
        console.error("guardian_consent_user_revocation_rpc_failed");
        return json(500, { error: "Guardian consent could not be revoked." }, origin, allowedOrigin);
      }
      const result = objectBody(data);
      if (result?.ok !== true) {
        return json(resultHttpStatus(result), {
          error: "There is no active verified consent to revoke.",
        }, origin, allowedOrigin);
      }
      return json(200, { success: true, status: "revoked" }, origin, allowedOrigin);
    }

    const missing = missingEmailConfiguration();
    if (missing.length > 0) {
      return json(503, {
        error: "Guardian consent email is not configured.",
        missing_configuration: missing,
      }, origin, allowedOrigin);
    }

    let emailConfiguration: { fromEmail: string; appOrigin: string };
    try {
      emailConfiguration = guardianEmailConfiguration(
        Deno.env.get("GUARDIAN_CONSENT_FROM_EMAIL"),
        Deno.env.get("GUARDIAN_CONSENT_APP_URL"),
      );
    } catch (error) {
      return json(503, {
        error: error instanceof Error ? error.message : "Guardian consent email configuration is invalid.",
      }, origin, allowedOrigin);
    }

    const tokens = await createChallengeTokens();
    const { data, error } = await service.rpc(
      "vyom_guardian_consent_prepare_v1",
      {
        p_user_id: user.id,
        p_token_hash: tokens.consentTokenHash,
        p_revocation_token_hash: tokens.revocationTokenHash,
      },
    );
    if (error) {
      console.error("guardian_consent_prepare_rpc_failed");
      return json(500, { error: "Guardian consent request could not be prepared." }, origin, allowedOrigin);
    }
    const prepared = objectBody(data);
    if (prepared?.ok !== true) {
      const rateLimitHeaders = prepared?.reason === "cooldown" &&
          typeof prepared.retry_after_seconds === "number"
        ? { "Retry-After": String(prepared.retry_after_seconds) }
        : {};
      return json(resultHttpStatus(prepared), {
        error: prepared?.reason === "cooldown" || prepared?.reason === "rate_limited"
          ? "Please wait before requesting another guardian email."
          : "Guardian consent is unavailable for this account.",
        ...(typeof prepared?.retry_after_seconds === "number"
          ? { retry_after_seconds: prepared.retry_after_seconds }
          : {}),
      }, origin, allowedOrigin, rateLimitHeaders);
    }

    const verifyUrl = buildGuardianConsentUrl(
      emailConfiguration.appOrigin,
      tokens.consentToken,
      tokens.revocationToken,
    );
    let providerAccepted = false;
    try {
      providerAccepted = await sendGuardianEmail({
        apiKey: Deno.env.get("RESEND_API_KEY")!,
        fromEmail: emailConfiguration.fromEmail,
        to: String(prepared.guardian_email),
        verifyUrl,
      });
    } catch {
      providerAccepted = false;
    }

    const { data: finalized, error: finalizeError } = await service.rpc(
      "vyom_guardian_consent_finalize_delivery_v1",
      {
        p_user_id: user.id,
        p_challenge_id: String(prepared.challenge_id),
        p_provider_accepted: providerAccepted,
      },
    );
    if (finalizeError || objectBody(finalized)?.ok !== true) {
      console.error("guardian_consent_delivery_finalize_failed");
      return json(502, {
        error: "The email request status could not be confirmed. Refresh status before retrying.",
      }, origin, allowedOrigin);
    }
    if (!providerAccepted) {
      return json(502, {
        error: "The email provider did not accept the guardian email request.",
      }, origin, allowedOrigin);
    }

    return json(200, {
      success: true,
      status: "pending",
      email_request: "accepted",
      delivery_confirmed: false,
      expires_at: prepared.expires_at,
    }, origin, allowedOrigin);
  }

  return json(400, { error: "Unknown action" }, origin, allowedOrigin);
});
