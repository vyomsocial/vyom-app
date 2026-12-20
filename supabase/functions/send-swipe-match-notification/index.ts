import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const ALLOWED_ORIGIN = Deno.env.get("ALLOWED_ORIGIN") ?? "https://vyom.app";
const UUID_PATTERN =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const corsHeaders = {
  "Access-Control-Allow-Origin": ALLOWED_ORIGIN,
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

class HttpError extends Error {
  constructor(readonly status: number, message: string) {
    super(message);
  }
}

const jsonResponse = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

function createUserClient(token: string) {
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_ANON_KEY");
  if (!url || !key) throw new HttpError(503, "Authentication is unavailable.");
  return createClient(url, key, {
    auth: { autoRefreshToken: false, persistSession: false },
    global: { headers: { Authorization: `Bearer ${token}` } },
  });
}

function createServiceClient() {
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !key) {
    throw new HttpError(503, "Notification storage is unavailable.");
  }
  return createClient(url, key, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
}

function decodePrivateKey(pem: string): Uint8Array {
  const encoded = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s/g, "");
  const binary = atob(encoded);
  return Uint8Array.from(binary, (character) => character.charCodeAt(0));
}

function base64UrlEncode(value: string): string {
  return btoa(value).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}

function base64UrlEncodeBytes(value: Uint8Array): string {
  return base64UrlEncode(String.fromCharCode(...value));
}

async function getFirebaseAccessToken(
  credentials: Record<string, unknown>,
): Promise<string> {
  if (
    typeof credentials.client_email !== "string" ||
    typeof credentials.private_key !== "string" ||
    typeof credentials.project_id !== "string"
  ) {
    throw new HttpError(503, "Firebase notification configuration is invalid.");
  }
  const nowSeconds = Math.floor(Date.now() / 1000);
  const unsignedAssertion = [
    base64UrlEncode(JSON.stringify({ alg: "RS256", typ: "JWT" })),
    base64UrlEncode(JSON.stringify({
      iss: credentials.client_email,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: nowSeconds,
      exp: nowSeconds + 3600,
    })),
  ].join(".");
  const keyBytes = decodePrivateKey(
    credentials.private_key.replace(/\\n/g, "\n"),
  );
  const keyData = new ArrayBuffer(keyBytes.byteLength);
  new Uint8Array(keyData).set(keyBytes);
  const key = await crypto.subtle.importKey(
    "pkcs8",
    keyData,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsignedAssertion),
  );
  const assertion = `${unsignedAssertion}.${
    base64UrlEncodeBytes(new Uint8Array(signature))
  }`;
  let response: Response;
  try {
    response = await fetch("https://oauth2.googleapis.com/token", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
        assertion,
      }),
      signal: AbortSignal.timeout(15_000),
    });
  } catch {
    throw new HttpError(502, "Firebase authorization request failed.");
  }
  if (!response.ok) {
    await response.body?.cancel();
    throw new HttpError(502, "Firebase authorization failed.");
  }
  const payload: unknown = await response.json();
  if (
    typeof payload !== "object" || payload === null ||
    !("access_token" in payload) ||
    typeof payload.access_token !== "string"
  ) {
    throw new HttpError(
      502,
      "Firebase authorization returned no access token.",
    );
  }
  return payload.access_token;
}

async function finishNotification(
  serviceClient: ReturnType<typeof createServiceClient>,
  matchId: string,
  recipientId: string,
  leaseId: string,
  sent: boolean,
  error: string | null,
): Promise<void> {
  const { data, error: rpcError } = await serviceClient.rpc(
    "vyom_finish_swipe_match_notification_v1",
    {
      p_match_id: matchId,
      p_recipient_id: recipientId,
      p_lease_id: leaseId,
      p_sent: sent,
      p_error: error,
    },
  );
  if (rpcError || data !== true) {
    console.error(
      "Could not finalize Swipe match notification:",
      rpcError?.code,
    );
    throw new HttpError(500, "Could not record notification delivery.");
  }
}

async function sendMatchNotification(req: Request): Promise<Response> {
  const token = req.headers
    .get("Authorization")
    ?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) throw new HttpError(401, "Authentication required.");
  const userClient = createUserClient(token);
  const { data: authData, error: authError } = await userClient.auth.getUser(
    token,
  );
  if (authError || !authData.user) throw new HttpError(401, "Invalid session.");
  const { error: accessError } = await userClient.rpc(
    "vyom_swipe_ensure_trial_v1",
  );
  if (accessError) {
    console.error(
      "Swipe notification caller is not eligible:",
      accessError.code,
    );
    if (accessError.code === "42501") {
      throw new HttpError(403, "An eligible adult account is required.");
    }
    throw new HttpError(503, "Swipe eligibility could not be verified.");
  }

  const bodyText = await req.text();
  if (new TextEncoder().encode(bodyText).byteLength > 2048) {
    throw new HttpError(413, "Request body is too large.");
  }
  let parsed: unknown;
  try {
    parsed = JSON.parse(bodyText);
  } catch {
    throw new HttpError(400, "A match ID is required.");
  }
  const matchId = typeof parsed === "object" && parsed !== null &&
      "matchId" in parsed
    ? parsed.matchId
    : null;
  if (typeof matchId !== "string" || !UUID_PATTERN.test(matchId)) {
    throw new HttpError(400, "A valid match ID is required.");
  }

  const serviceClient = createServiceClient();
  const { data: match, error: matchError } = await serviceClient
    .from("vyom_swipe_matches")
    .select("id,user_low,user_high,status")
    .eq("id", matchId)
    .maybeSingle();
  if (matchError) {
    console.error("Could not verify Swipe match:", matchError.code);
    throw new HttpError(500, "Could not verify match access.");
  }
  if (
    !match || match.status !== "active" ||
    ![match.user_low, match.user_high].includes(authData.user.id)
  ) {
    throw new HttpError(403, "An active match is required.");
  }

  const accountValue = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
  if (!accountValue) {
    throw new HttpError(
      503,
      "Firebase match notifications are not configured.",
    );
  }
  let account: unknown;
  try {
    account = JSON.parse(accountValue);
  } catch {
    throw new HttpError(503, "Firebase notification configuration is invalid.");
  }
  if (
    typeof account !== "object" || account === null ||
    !("project_id" in account) || typeof account.project_id !== "string"
  ) {
    throw new HttpError(503, "Firebase notification configuration is invalid.");
  }
  const accessToken = await getFirebaseAccessToken(
    account as Record<string, unknown>,
  );
  const endpoint = `https://fcm.googleapis.com/v1/projects/${
    encodeURIComponent(account.project_id)
  }/messages:send`;
  let sentRecipients = 0;
  let pendingRecipients = 0;

  for (const recipientId of [match.user_low, match.user_high]) {
    const leaseId = crypto.randomUUID();
    const { data: claimed, error: claimError } = await serviceClient.rpc(
      "vyom_claim_swipe_match_notification_v1",
      {
        p_match_id: matchId,
        p_recipient_id: recipientId,
        p_lease_id: leaseId,
      },
    );
    if (claimError) {
      console.error("Could not claim Swipe notification:", claimError.code);
      throw new HttpError(500, "Could not claim notification delivery.");
    }
    if (claimed !== true) continue;

    let delivered = false;
    let errorCode = "no_device_tokens";
    try {
      const { data: devices, error: devicesError } = await serviceClient
        .from("call_push_tokens")
        .select("token")
        .eq("user_id", recipientId)
        .eq("platform", "android");
      if (devicesError) {
        throw new HttpError(500, "Could not load notification devices.");
      }
      const tokens = (devices ?? [])
        .map((device) => device.token)
        .filter((deviceToken): deviceToken is string =>
          typeof deviceToken === "string" && deviceToken.length > 0
        );
      for (const deviceToken of tokens) {
        let response: Response;
        try {
          response = await fetch(endpoint, {
            method: "POST",
            headers: {
              Authorization: `Bearer ${accessToken}`,
              "Content-Type": "application/json",
            },
            body: JSON.stringify({
              message: {
                token: deviceToken,
                data: { type: "dating_match", matchId },
                android: { priority: "HIGH", ttl: "86400s" },
              },
            }),
            signal: AbortSignal.timeout(15_000),
          });
        } catch {
          errorCode = "fcm_network_error";
          continue;
        }
        if (response.ok) {
          delivered = true;
          continue;
        }
        errorCode = `fcm_http_${response.status}`;
        if (response.status === 404) {
          let providerError: unknown = null;
          try {
            providerError = await response.json();
          } catch {
            providerError = null;
          }
          const providerCode = typeof providerError === "object" &&
              providerError !== null && "error" in providerError &&
              typeof providerError.error === "object" &&
              providerError.error !== null && "status" in providerError.error
            ? providerError.error.status
            : null;
          if (providerCode === "UNREGISTERED") {
            const { error: deleteError } = await serviceClient
              .from("call_push_tokens")
              .delete()
              .eq("token", deviceToken)
              .eq("user_id", recipientId);
            if (deleteError) {
              console.error(
                "Could not remove invalid FCM token:",
                deleteError.code,
              );
            }
          }
        } else {
          await response.body?.cancel();
        }
      }
    } catch (error) {
      await finishNotification(
        serviceClient,
        matchId,
        recipientId,
        leaseId,
        false,
        error instanceof HttpError ? "device_lookup_failed" : "dispatch_failed",
      );
      pendingRecipients++;
      if (error instanceof HttpError) throw error;
      throw new HttpError(500, "Could not dispatch match notification.");
    }

    await finishNotification(
      serviceClient,
      matchId,
      recipientId,
      leaseId,
      delivered,
      delivered ? null : errorCode,
    );
    if (delivered) sentRecipients++;
    else pendingRecipients++;
  }

  return jsonResponse(200, { sentRecipients, pendingRecipients });
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse(405, { error: "Method not allowed." });
  }
  try {
    return await sendMatchNotification(req);
  } catch (error) {
    if (error instanceof HttpError) {
      return jsonResponse(error.status, { error: error.message });
    }
    console.error("Swipe match notification dispatch failed:", error);
    return jsonResponse(500, {
      error: "Could not dispatch match notification.",
    });
  }
});
