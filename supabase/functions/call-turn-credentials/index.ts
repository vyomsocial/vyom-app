import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  BodyValidationError,
  buildCorsHeaders,
  readJsonBodyWithLimit,
} from "../_shared/security.ts";

let activeCorsHeaders: Record<string, string> = {
  "Access-Control-Allow-Origin": Deno.env.get("ALLOWED_ORIGIN") ?? "https://vyom.app",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
};

const credentialLifetimeSeconds = 48 * 60 * 60;
const propagationDelaySeconds = 2 * 60;
const maximumCallSeconds = 3 * 60 * 60;
const callSafetyMarginSeconds = 15 * 60;
const minimumCredentialLifetimeSeconds =
  maximumCallSeconds + callSafetyMarginSeconds + propagationDelaySeconds;

class HttpError extends Error {
  constructor(
    readonly status: number,
    message: string,
    readonly errorCode = "unknown",
  ) {
    super(message);
  }
}

const jsonResponse = (
  status: number,
  body: Record<string, unknown>,
  extraHeaders: Record<string, string> = {},
) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...activeCorsHeaders, "Content-Type": "application/json", ...extraHeaders },
  });

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === "object" && value !== null && !Array.isArray(value);

function constantTimeEquals(left: string, right: string): boolean {
  const leftBytes = new TextEncoder().encode(left);
  const rightBytes = new TextEncoder().encode(right);
  if (leftBytes.length !== rightBytes.length) return false;
  let difference = 0;
  for (let index = 0; index < leftBytes.length; index++) {
    difference |= leftBytes[index] ^ rightBytes[index];
  }
  return difference === 0;
}

function createServiceClient() {
  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !serviceRoleKey) {
    throw new HttpError(
      503,
      "TURN credential storage is not configured.",
      "configuration_error",
    );
  }
  return createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
}

async function meteredJson(
  url: URL,
  init: RequestInit,
  operation: string,
): Promise<unknown> {
  let response: Response;
  try {
    response = await fetch(url, {
      ...init,
      signal: AbortSignal.timeout(15_000),
    });
  } catch {
    throw new HttpError(
      502,
      `Metered ${operation} request failed.`,
      "metered_api_error",
    );
  }
  if (!response.ok) {
    console.error(`Metered ${operation} API returned HTTP ${response.status}.`);
    await response.body?.cancel();
    throw new HttpError(
      502,
      `Metered ${operation} API failed (HTTP ${response.status}). Check that the Metered plan and API access support expiring TURN credentials.`,
      "metered_api_error",
    );
  }
  try {
    return await response.json();
  } catch {
    throw new HttpError(
      502,
      `Metered ${operation} API returned invalid JSON.`,
      "invalid_response",
    );
  }
}

function extractIceServers(value: unknown): Record<string, unknown>[] {
  if (!Array.isArray(value)) {
    throw new HttpError(
      502,
      "Metered returned an invalid ICE server list.",
      "invalid_response",
    );
  }
  const servers = value.flatMap((item) => {
    if (!isRecord(item)) return [];
    const rawUrls = item.urls;
    const urls = typeof rawUrls === "string"
      ? rawUrls
      : Array.isArray(rawUrls) &&
          rawUrls.every((url) => typeof url === "string")
      ? rawUrls
      : null;
    if (urls === null ||
      (typeof urls === "string" && urls.trim().length === 0) ||
      (Array.isArray(urls) && urls.length === 0)) return [];
    return [{
      urls,
      ...(typeof item.username === "string"
        ? { username: item.username }
        : {}),
      ...(typeof item.credential === "string"
        ? { credential: item.credential }
        : {}),
    }];
  });
  const hasAuthenticatedTurn = servers.some((server) => {
    const urls = Array.isArray(server.urls) ? server.urls : [server.urls];
    return urls.some(
      (url) =>
        typeof url === "string" &&
        (url.startsWith("turn:") || url.startsWith("turns:")),
    ) &&
      typeof server.username === "string" &&
      server.username.length > 0 &&
      typeof server.credential === "string" &&
      server.credential.length > 0;
  });
  if (!hasAuthenticatedTurn) {
    throw new HttpError(
      502,
      "Metered returned no authenticated TURN servers.",
      "invalid_response",
    );
  }
  return servers;
}

async function rotateMeteredCredentials(): Promise<Response> {
  const serviceClient = createServiceClient();
  const leaseId = crypto.randomUUID();
  const configuredDomain = Deno.env.get("METERED_APP_DOMAIN");
  const secretKey = Deno.env.get("METERED_SECRET_KEY");
  if (!configuredDomain || !secretKey) {
    throw new HttpError(
      503,
      "Metered TURN API is not configured.",
      "configuration_error",
    );
  }

  const domain = configuredDomain.replace(/^https:\/\//i, "").replace(/\/+$/, "");
  if (!/^[a-z0-9.-]+(?::\d+)?$/i.test(domain)) {
    throw new HttpError(
      503,
      "METERED_APP_DOMAIN must be a Metered hostname.",
      "configuration_error",
    );
  }

  const { data: leaseAcquired, error: leaseError } = await serviceClient.rpc(
    "vyom_acquire_turn_rotation_lease_v1",
    { p_lease_id: leaseId, p_lease_seconds: 180 },
  );
  if (leaseError) {
    console.error("Could not acquire TURN rotation lease:", leaseError.code);
    throw new HttpError(500, "Could not acquire TURN rotation lease.");
  }
  if (leaseAcquired !== true) {
    throw new HttpError(409, "TURN credential rotation is already in progress.");
  }

  try {
  const baseUrl = new URL(`https://${domain}`);
  const createUrl = new URL("/api/v1/turn/credential", baseUrl);
  createUrl.searchParams.set("secretKey", secretKey);
  const credentialRequestStartedAt = Date.now();
  const created = await meteredJson(
    createUrl,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        expiryInSeconds: credentialLifetimeSeconds,
        label: `vyom-${crypto.randomUUID()}`,
      }),
    },
    "credential creation",
  );
  if (!isRecord(created) ||
      typeof created.apiKey !== "string" ||
      created.apiKey.length === 0 ||
      typeof created.expiryInSeconds !== "number" ||
      !Number.isInteger(created.expiryInSeconds) ||
      created.expiryInSeconds < minimumCredentialLifetimeSeconds) {
    throw new HttpError(
      502,
      "Metered credential response contained an invalid API key or expiry.",
      "invalid_response",
    );
  }

  const credentialsUrl = new URL("/api/v1/turn/credentials", baseUrl);
  credentialsUrl.searchParams.set("apiKey", created.apiKey);
  const iceServers = extractIceServers(
    await meteredJson(credentialsUrl, { method: "GET" }, "ICE server lookup"),
  );
  const usableAt = new Date(
    Date.now() + propagationDelaySeconds * 1000,
  ).toISOString();
  const expiresAt = new Date(
    credentialRequestStartedAt + created.expiryInSeconds * 1000,
  ).toISOString();
  const { error: insertError } = await serviceClient
    .from("turn_credential_cache")
    .insert({
      usable_at: usableAt,
      expires_at: expiresAt,
      ice_servers: iceServers,
    });
  if (insertError) {
    console.error("Could not cache Metered TURN credentials:", insertError.code);
    throw new HttpError(
      500,
      "Could not cache TURN credentials.",
      "cache_write_failed",
    );
  }
  const { error: deleteError } = await serviceClient
    .from("turn_credential_cache")
    .delete()
    .lt("expires_at", new Date().toISOString());
  if (deleteError) {
    console.error("Could not remove expired TURN cache rows:", deleteError.code);
  }

  const { data: recorded, error: recordError } = await serviceClient.rpc(
    "vyom_record_turn_rotation_result_v1",
    { p_lease_id: leaseId, p_succeeded: true, p_error_code: null },
  );
  if (recordError || recorded !== true) {
    console.error("Could not record successful TURN rotation:", recordError?.code);
    throw new HttpError(500, "Could not record TURN rotation status.");
  }

  return jsonResponse(200, {
    ok: true,
    usableAt,
    expiresAt,
  });
  } catch (error) {
    const errorCode = error instanceof HttpError
      ? error.errorCode
      : "unknown";
    const { error: recordError } = await serviceClient.rpc(
      "vyom_record_turn_rotation_result_v1",
      {
        p_lease_id: leaseId,
        p_succeeded: false,
        p_error_code: errorCode,
      },
    );
    if (recordError) {
      console.error("Could not record failed TURN rotation:", recordError.code);
    }
    throw error;
  } finally {
    const { error: releaseError } = await serviceClient.rpc(
      "vyom_release_turn_rotation_lease_v1",
      { p_lease_id: leaseId },
    );
    if (releaseError) {
      console.error("Could not release TURN rotation lease:", releaseError.code);
    }
  }
}

serve(async (req) => {
  activeCorsHeaders = buildCorsHeaders(
    req,
    Deno.env.get("ALLOWED_ORIGINS") ?? Deno.env.get("ALLOWED_ORIGIN"),
  );
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: activeCorsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse(405, { error: "Method not allowed" });
  }

  try {
    const rotatorSecret = Deno.env.get("TURN_ROTATOR_SECRET");
    const suppliedRotatorSecret = req.headers.get("x-turn-rotator-secret");
    if (suppliedRotatorSecret !== null) {
      if (!rotatorSecret) {
        throw new HttpError(503, "TURN credential rotation is not configured.");
      }
      if (!constantTimeEquals(suppliedRotatorSecret, rotatorSecret)) {
        throw new HttpError(401, "Invalid TURN rotation authorization.");
      }
      let rotationRequest: Record<string, unknown>;
      try {
        rotationRequest = await readJsonBodyWithLimit(req, 1024);
      } catch (err) {
        if (err instanceof BodyValidationError) {
          throw new HttpError(err.status, err.message);
        }
        throw new HttpError(400, "A rotation action is required.");
      }
      if (rotationRequest.action !== "rotate") {
        throw new HttpError(400, "A rotation action is required.");
      }
      return await rotateMeteredCredentials();
    }

    const token = req.headers
      .get("Authorization")
      ?.match(/^Bearer\s+(.+)$/i)?.[1];
    if (!token) {
      throw new HttpError(401, "Authentication required.");
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    if (!supabaseUrl || !anonKey) {
      throw new HttpError(503, "Supabase authentication is not configured.");
    }
    const userClient = createClient(supabaseUrl, anonKey, {
      auth: { autoRefreshToken: false, persistSession: false },
      global: { headers: { Authorization: `Bearer ${token}` } },
    });
    const { data, error } = await userClient.auth.getUser(token);
    if (error || !data.user) {
      throw new HttpError(401, "Invalid or expired session.");
    }

    const rateServiceClient = createServiceClient();
    const { data: rateAllowed, error: rateLimitError } = await rateServiceClient.rpc(
      "vyom_check_edge_rate_limit_v1",
      {
        p_user_id: data.user.id,
        p_endpoint: "call-turn-credentials",
        p_window_seconds: 60,
        p_max_requests: 20,
      },
    );
    if (rateLimitError) {
      console.error("Could not check TURN credential rate limit:", rateLimitError.code);
      throw new HttpError(503, "Call credentials are temporarily unavailable.");
    }
    if (rateAllowed === false) {
      return jsonResponse(
        429,
        { error: "Too many TURN credential requests. Please retry shortly." },
        { "Retry-After": "60" },
      );
    }
    if (rateAllowed !== true) {
      throw new HttpError(503, "Call credentials are temporarily unavailable.");
    }

    const contentLength = Number(req.headers.get("content-length") ?? "0");
    if (contentLength > 1024) {
      throw new HttpError(413, "Request body is too large.");
    }
    let requestBody: unknown;
    try {
      const requestText = await req.text();
      if (new TextEncoder().encode(requestText).byteLength > 1024) {
        throw new HttpError(413, "Request body is too large.");
      }
      requestBody = JSON.parse(requestText);
    } catch (error) {
      if (error instanceof HttpError) throw error;
      throw new HttpError(400, "Call ID is required.");
    }
    const callId = isRecord(requestBody) ? requestBody.callId : null;
    if (typeof callId !== "string" ||
        !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
          .test(callId)) {
      throw new HttpError(400, "A valid call ID is required.");
    }

    const { data: call, error: callError } = await userClient
      .from("calls")
      .select("id,status,created_at,accepted_at")
      .eq("id", callId)
      .maybeSingle();
    if (callError) {
      console.error("Could not verify active call:", callError.code);
      throw new HttpError(500, "Could not verify call access.");
    }
    if (!call || !["ringing", "accepted"].includes(call.status)) {
      throw new HttpError(403, "Active call access is required.");
    }
    const now = Date.now();
    const callIsExpired = call.status === "ringing"
      ? now - Date.parse(call.created_at) > 45_000
      : call.accepted_at === null ||
        now - Date.parse(call.accepted_at) >= maximumCallSeconds * 1000;
    if (callIsExpired) {
      throw new HttpError(403, "Active call access is required.");
    }

    const serviceClient = createServiceClient();
    const minimumExpiry = new Date(
      Date.now() +
        (maximumCallSeconds + callSafetyMarginSeconds) * 1000,
    ).toISOString();
    const { data: cached, error: cacheError } = await serviceClient
      .from("turn_credential_cache")
      .select("ice_servers,expires_at")
      .lte("usable_at", new Date().toISOString())
      .gt("expires_at", minimumExpiry)
      .order("usable_at", { ascending: false })
      .limit(1)
      .maybeSingle();
    if (cacheError) {
      console.error("Could not read TURN credential cache:", cacheError.code);
      throw new HttpError(500, "Could not load TURN credentials.");
    }
    if (!cached || !Array.isArray(cached.ice_servers)) {
      throw new HttpError(
        503,
        "No sufficiently long-lived TURN credentials are ready. Retry shortly.",
      );
    }

    return jsonResponse(200, {
      iceServers: cached.ice_servers,
      expiresAt: cached.expires_at,
    });
  } catch (error) {
    if (error instanceof HttpError) {
      return jsonResponse(error.status, { error: error.message });
    }
  console.error(
    "Unexpected TURN credential service failure:",
    error instanceof Error ? error.name : "unknown",
  );
    return jsonResponse(500, { error: "TURN credential service failed." });
  }
});
