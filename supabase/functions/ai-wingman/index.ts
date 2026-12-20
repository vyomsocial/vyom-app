// VYOM AI Wingman — Smart Multi-Provider Supabase Edge Function
// Deploy with: supabase functions deploy ai-wingman
// Secrets (server-side only):
//   GEMINI_API_KEY, GEMINI_API_KEY_2, GEMINI_API_KEY_3
//   OPENAI_API_KEY, OPENAI_API_KEY_2, OPENAI_API_KEY_3
//   SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  BodyValidationError,
  buildCorsHeaders,
  readJsonBodyWithLimit,
} from "../_shared/security.ts";
import { handleWingmanRequest } from "./engine.ts";
import { SupabaseAiEngineStore } from "./supabaseStore.ts";

const MAX_BODY_BYTES = 16384;

serve(async (req) => {
  const corsHeaders = buildCorsHeaders(
    req,
    Deno.env.get("ALLOWED_ORIGINS") ?? Deno.env.get("ALLOWED_ORIGIN"),
  );

  const jsonResponse = (
    status: number,
    body: Record<string, unknown>,
    extraHeaders: Record<string, string> = {},
  ) =>
    new Response(JSON.stringify(body), {
      status,
      headers: {
        ...corsHeaders,
        ...extraHeaders,
        "Content-Type": "application/json",
      },
    });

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
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return jsonResponse(503, { error: "AI service is not configured" });
  }

  try {
    const userClient = createClient(supabaseUrl, anonKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    const { data: authData, error: authError } = await userClient.auth.getUser(
      token,
    );
    if (authError || !authData.user) {
      return jsonResponse(401, { error: "Invalid or expired session" });
    }

    let body: Record<string, unknown>;
    try {
      body = await readJsonBodyWithLimit(req, MAX_BODY_BYTES);
    } catch (err) {
      if (err instanceof BodyValidationError) {
        return jsonResponse(err.status, { error: err.message });
      }
      return jsonResponse(400, { error: "Invalid JSON payload" });
    }

    const serviceClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });
    const store = new SupabaseAiEngineStore(serviceClient);

    const result = await handleWingmanRequest(store, {
      userId: authData.user.id,
      body,
    });

    return jsonResponse(result.status, result.body, result.headers);
  } catch (error) {
    console.error(
      "AI Wingman request failed:",
      error instanceof Error ? error.name : "unknown",
    );
    return jsonResponse(500, { error: "AI request failed" });
  }
});
