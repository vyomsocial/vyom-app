import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const ALLOWED_ORIGIN = Deno.env.get("ALLOWED_ORIGIN") ?? "https://vyom.app";

const corsHeaders = {
  "Access-Control-Allow-Origin": ALLOWED_ORIGIN,
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

class HttpError extends Error {
  constructor(
    readonly status: number,
    message: string,
    readonly errorCode = "unknown",
  ) {
    super(message);
  }
}

const jsonResponse = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null && !Array.isArray(value);

function createUserClient(token: string) {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  if (!supabaseUrl || !anonKey) {
    throw new HttpError(503, "Supabase authentication is not configured.");
  }
  return createClient(supabaseUrl, anonKey, {
    auth: { autoRefreshToken: false, persistSession: false },
    global: { headers: { Authorization: `Bearer ${token}` } },
  });
}

function createServiceClient() {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    throw new HttpError(503, "Call notification storage is not configured.");
  }
  return createClient(supabaseUrl, serviceRoleKey, {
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
  const clientEmail = credentials.client_email;
  const privateKey = credentials.private_key;
  if (typeof clientEmail !== "string" ||
    typeof privateKey !== "string" ||
    typeof credentials.project_id !== "string") {
    throw new HttpError(
      503,
      "Firebase service account configuration is invalid.",
      "firebase_configuration",
    );
  }

  const nowSeconds = Math.floor(Date.now() / 1000);
  const unsignedAssertion = [
    base64UrlEncode(JSON.stringify({ alg: "RS256", typ: "JWT" })),
    base64UrlEncode(JSON.stringify({
      iss: clientEmail,
      scope: "https://www.googleapis.com/auth/firebase.messaging",
      aud: "https://oauth2.googleapis.com/token",
      iat: nowSeconds,
      exp: nowSeconds + 3600,
    })),
  ].join(".");
  const key = await crypto.subtle.importKey(
    "pkcs8",
    decodePrivateKey(privateKey.replace(/\\n/g, "\n")),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsignedAssertion),
  );
  const assertion =
    `${unsignedAssertion}.${base64UrlEncodeBytes(new Uint8Array(signature))}`;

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
    throw new HttpError(
      502,
      "Firebase authorization request failed.",
      "oauth_token_failed",
    );
  }
  if (!response.ok) {
    await response.body?.cancel();
    throw new HttpError(
      502,
      "Firebase authorization failed.",
      "oauth_token_failed",
    );
  }
  let payload: unknown;
  try {
    payload = await response.json();
  } catch {
    throw new HttpError(
      502,
      "Firebase authorization returned invalid JSON.",
      "oauth_token_failed",
    );
  }
  if (!isRecord(payload) || typeof payload.access_token !== "string") {
    throw new HttpError(
      502,
      "Firebase authorization returned no access token.",
      "oauth_token_failed",
    );
  }
  return payload.access_token;
}

async function finishDispatch(
  serviceClient: ReturnType<typeof createServiceClient>,
  callId: string,
  leaseId: string,
  sent: boolean,
  errorCode: string | null,
): Promise<void> {
  const { data, error } = await serviceClient.rpc(
    "vyom_finish_call_push_notification_v1",
    {
      p_call_id: callId,
      p_lease_id: leaseId,
      p_sent: sent,
      p_error_code: errorCode,
    },
  );
  if (error || data !== true) {
    console.error("Could not finalize call notification dispatch:", error?.code);
    throw new HttpError(500, "Could not record call notification delivery.");
  }
}

async function sendIncomingCallNotification(
  req: Request,
): Promise<Response> {
  const token = req.headers
    .get("Authorization")
    ?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) {
    throw new HttpError(401, "Authentication required.");
  }

  const userClient = createUserClient(token);
  const { data: userData, error: userError } = await userClient.auth.getUser(token);
  if (userError || !userData.user) {
    throw new HttpError(401, "Invalid or expired session.");
  }

  const contentLength = Number(req.headers.get("content-length") ?? "0");
  if (contentLength > 2048) {
    throw new HttpError(413, "Request body is too large.");
  }
  let body: unknown;
  try {
    const requestText = await req.text();
    if (new TextEncoder().encode(requestText).byteLength > 2048) {
      throw new HttpError(413, "Request body is too large.");
    }
    body = JSON.parse(requestText);
  } catch (error) {
    if (error instanceof HttpError) throw error;
    throw new HttpError(400, "A valid call ID is required.");
  }
  const callId = isRecord(body) ? body.callId : null;
  const action = isRecord(body) ? body.action ?? "notify" : null;
  if (typeof callId !== "string" ||
    !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
      .test(callId) ||
    (action !== "notify" && action !== "dismiss")) {
    throw new HttpError(400, "A valid call ID is required.");
  }

  const { data: call, error: callError } = await userClient
    .from("calls")
    .select("id,caller_id,receiver_id,call_type,status,created_at")
    .eq("id", callId)
    .maybeSingle();
  if (callError) {
    console.error("Could not verify notification call:", callError.code);
    throw new HttpError(500, "Could not verify call access.");
  }
  if (!call || call.caller_id !== userData.user.id) {
    throw new HttpError(403, "Only the caller may notify this recipient.");
  }
  let remainingSeconds = 60;
  if (action === "notify") {
    if (call.status !== "ringing") {
      throw new HttpError(409, "The incoming call is no longer active.");
    }
    const createdAt = Date.parse(call.created_at);
    remainingSeconds = Math.floor(
      (createdAt + 45_000 - Date.now()) / 1000,
    );
    if (!Number.isFinite(createdAt) || remainingSeconds <= 0) {
      throw new HttpError(409, "The incoming call has expired.");
    }
  } else if (!["cancelled", "missed", "failed"].includes(call.status)) {
    throw new HttpError(403, "This call cannot dismiss an incoming notification.");
  }

  const serviceClient = createServiceClient();
  const leaseId = crypto.randomUUID();
  if (action === "notify") {
    const { data: claimed, error: claimError } = await serviceClient.rpc(
      "vyom_claim_call_push_notification_v1",
      { p_call_id: callId, p_lease_id: leaseId },
    );
    if (claimError) {
      console.error("Could not claim call notification:", claimError.code);
      throw new HttpError(500, "Could not claim call notification.");
    }
    if (claimed !== true) {
      return jsonResponse(409, {
        error: "Call notification was already sent or is being delivered.",
      });
    }
  } else {
    const { data: dismissAllowed, error: rateLimitError } = await serviceClient.rpc(
      "vyom_check_edge_rate_limit_v1",
      {
        p_user_id: userData.user.id,
        p_endpoint: "send-incoming-call-notification:dismiss",
        p_window_seconds: 60,
        p_max_requests: 10,
      },
    );
    if (rateLimitError) {
      console.error("Could not check call notification rate limit:", rateLimitError.code);
      throw new HttpError(503, "Call notifications are temporarily unavailable.");
    }
    if (dismissAllowed === false) {
      throw new HttpError(429, "Too many dismiss requests. Please retry shortly.");
    }
    if (dismissAllowed !== true) {
      throw new HttpError(503, "Call notifications are temporarily unavailable.");
    }
  }

  let dispatchFinished = action === "dismiss";
  try {
    const { data: currentCall, error: currentCallError } = await serviceClient
      .from("calls")
      .select("receiver_id,status,created_at")
      .eq("id", callId)
      .maybeSingle();
    if (currentCallError) {
      console.error("Could not recheck notification call:", currentCallError.code);
      throw new HttpError(500, "Could not recheck call status.");
    }
    const currentCallIsValid = currentCall &&
      currentCall.receiver_id === call.receiver_id &&
      (action === "notify"
        ? currentCall.status === "ringing" &&
          Date.parse(currentCall.created_at) + 45_000 > Date.now()
        : ["cancelled", "missed", "failed"].includes(currentCall.status));
    if (!currentCallIsValid) {
      if (action === "notify") {
        await finishDispatch(serviceClient, callId, leaseId, false, "unknown");
        dispatchFinished = true;
      }
      throw new HttpError(409, "The incoming call is no longer active.");
    }

    const { data: devices, error: devicesError } = await serviceClient
      .from("call_push_tokens")
      .select("token")
      .eq("user_id", call.receiver_id)
      .eq("platform", "android");
    if (devicesError) {
      console.error("Could not load call notification devices:", devicesError.code);
      throw new HttpError(500, "Could not load recipient notification devices.");
    }
    const tokens = (devices ?? [])
      .map((device) => device.token)
      .filter((deviceToken): deviceToken is string =>
        typeof deviceToken === "string" && deviceToken.length > 0
      );
    if (tokens.length === 0) {
      if (action === "notify") {
        await finishDispatch(
          serviceClient,
          callId,
          leaseId,
          false,
          "no_device_tokens",
        );
        dispatchFinished = true;
      }
      throw new HttpError(409, "Recipient has no registered notification device.");
    }

    const accountValue = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
    if (!accountValue) {
      if (action === "notify") {
        await finishDispatch(
          serviceClient,
          callId,
          leaseId,
          false,
          "firebase_configuration",
        );
        dispatchFinished = true;
      }
      throw new HttpError(
        503,
        "Firebase call notifications are not configured.",
        "firebase_configuration",
      );
    }
    let account: unknown;
    try {
      account = JSON.parse(accountValue);
    } catch {
      if (action === "notify") {
        await finishDispatch(
          serviceClient,
          callId,
          leaseId,
          false,
          "firebase_configuration",
        );
        dispatchFinished = true;
      }
      throw new HttpError(
        503,
        "Firebase service account configuration is invalid.",
        "firebase_configuration",
      );
    }
    if (!isRecord(account) || typeof account.project_id !== "string") {
      if (action === "notify") {
        await finishDispatch(
          serviceClient,
          callId,
          leaseId,
          false,
          "firebase_configuration",
        );
        dispatchFinished = true;
      }
      throw new HttpError(
        503,
        "Firebase service account configuration is invalid.",
        "firebase_configuration",
      );
    }

    let callerName = "";
    if (action === "notify") {
      const { data: profile, error: profileError } = await serviceClient
        .from("profiles")
        .select("first_name,full_name")
        .eq("id", call.caller_id)
        .maybeSingle();
      if (profileError) {
        console.error("Could not load incoming caller profile:", profileError.code);
        throw new HttpError(500, "Could not load caller information.");
      }
      const firstName = profile?.first_name?.trim();
      const fullName = profile?.full_name?.trim();
      callerName = (firstName || fullName || "VYOM member").slice(0, 80);
    }
    const accessToken = await getFirebaseAccessToken(account);
    const expiresInSeconds = Math.max(
      1,
      Math.min(45, remainingSeconds),
    );
    let delivered = 0;
    let lastSendStatus = 0;
    const endpoint =
      `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(account.project_id)}/messages:send`;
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
              data: action === "notify"
                ? {
                  type: "incoming_call",
                  callId,
                  callerId: call.caller_id,
                  callType: call.call_type,
                  callerName,
                }
                : {
                  type: "incoming_call_cancelled",
                  callId,
                },
              android: {
                priority: "HIGH",
                ttl: `${expiresInSeconds}s`,
              },
            },
          }),
          signal: AbortSignal.timeout(15_000),
        });
      } catch {
        lastSendStatus = 0;
        continue;
      }
      if (response.ok) {
        delivered++;
      } else {
        lastSendStatus = response.status;
        if (response.status === 404) {
          let providerError: unknown;
          try {
            providerError = await response.json();
          } catch {
            providerError = null;
          }
          const providerCode = isRecord(providerError) &&
              isRecord(providerError.error)
            ? providerError.error.status
            : null;
          if (providerCode === "UNREGISTERED") {
            const { error: deleteError } = await serviceClient
              .from("call_push_tokens")
              .delete()
              .eq("token", deviceToken)
              .eq("user_id", call.receiver_id);
            if (deleteError) {
              console.error(
                "Could not remove invalid call notification device:",
                deleteError.code,
              );
            }
          }
        } else {
          await response.body?.cancel();
        }
      }
    }

    if (delivered === 0) {
      if (action === "notify") {
        await finishDispatch(
          serviceClient,
          callId,
          leaseId,
          false,
          "fcm_delivery_failed",
        );
        dispatchFinished = true;
      }
      console.error("FCM did not accept call notification:", lastSendStatus);
      throw new HttpError(502, "Firebase did not accept the call notification.");
    }

    if (action === "notify") {
      await finishDispatch(serviceClient, callId, leaseId, true, null);
      dispatchFinished = true;
    }
    return jsonResponse(200, { sent: delivered });
  } catch (error) {
    if (action === "notify" && !dispatchFinished) {
      await finishDispatch(
        serviceClient,
        callId,
        leaseId,
        false,
        error instanceof HttpError ? error.errorCode : "unknown",
      );
    }
    throw error;
  }
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse(405, { error: "Method not allowed" });
  }

  try {
    return await sendIncomingCallNotification(req);
  } catch (error) {
    if (error instanceof HttpError) {
      return jsonResponse(error.status, { error: error.message });
    }
    console.error(
      "Unexpected incoming-call notification failure:",
      error instanceof Error ? error.name : "unknown",
    );
    return jsonResponse(500, { error: "Call notification delivery failed." });
  }
});
