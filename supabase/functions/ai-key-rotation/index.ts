// VYOM AI Key Rotation & Health-Check Edge Function
// Authorized strictly via AI_ROTATION_SCHEDULER_SECRET (service-to-service)
// or verified Admin JWT (vyom_is_admin_v1). Never exposed to mobile clients.

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import {
  BodyValidationError,
  buildCorsHeaders,
  readJsonBodyWithLimit,
} from "../_shared/security.ts";
import {
  rotateProviderKeySlot,
  runProviderHealthChecks,
} from "../ai-wingman/rotation.ts";
import { constantTimeEqual } from "../ai-wingman/secrets.ts";
import { SupabaseAiEngineStore } from "../ai-wingman/supabaseStore.ts";
import type { KeySlotId, ProviderId } from "../ai-wingman/types.ts";

serve(async (req) => {
  const corsHeaders = buildCorsHeaders(
    req,
    Deno.env.get("ALLOWED_ORIGINS") ?? Deno.env.get("ALLOWED_ORIGIN"),
  );

  const jsonResponse = (status: number, body: Record<string, unknown>) =>
    new Response(JSON.stringify(body), {
      status,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });

  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse(405, { error: "Method not allowed" });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return jsonResponse(503, { error: "Service not configured" });
  }

  // Authorize via service-to-service scheduler secret OR verified admin JWT
  const schedulerSecret = Deno.env.get("AI_ROTATION_SCHEDULER_SECRET")?.trim();
  const providedSecret = req.headers.get("x-rotation-secret")?.trim() ?? "";

  let actorType: "scheduler" | "admin" = "scheduler";
  let actorId: string | null = null;

  const secretAuthorized =
    Boolean(schedulerSecret) &&
    providedSecret.length > 0 &&
    constantTimeEqual(schedulerSecret!, providedSecret);

  if (!secretAuthorized) {
    const token = req.headers
      .get("Authorization")
      ?.match(/^Bearer\s+(.+)$/i)?.[1];
    if (!token) {
      return jsonResponse(401, { error: "Authorization required" });
    }
    const userClient = createClient(supabaseUrl, anonKey, {
      auth: { autoRefreshToken: false, persistSession: false },
      global: { headers: { Authorization: `Bearer ${token}` } },
    });
    const { data: authData, error: authError } = await userClient.auth.getUser(
      token,
    );
    if (authError || !authData.user) {
      return jsonResponse(401, { error: "Invalid session" });
    }
    const { data: isAdmin, error: roleError } = await userClient.rpc(
      "vyom_is_admin_v1",
    );
    if (roleError || isAdmin !== true) {
      return jsonResponse(403, { error: "Admin access required" });
    }
    actorType = "admin";
    actorId = authData.user.id;
  }

  let body: Record<string, unknown> = {};
  try {
    body = await readJsonBodyWithLimit(req, 4096);
  } catch (err) {
    if (err instanceof BodyValidationError) {
      return jsonResponse(err.status, { error: err.message });
    }
    return jsonResponse(400, { error: "Invalid JSON payload" });
  }

  const action = String(body.action ?? "scheduled_tick");
  const provider =
    body.provider === "gemini" || body.provider === "openai"
      ? (body.provider as ProviderId)
      : undefined;
  const targetSlotId =
    body.targetSlotId === "slot_1" ||
    body.targetSlotId === "slot_2" ||
    body.targetSlotId === "slot_3"
      ? (body.targetSlotId as KeySlotId)
      : undefined;

  const serviceClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const store = new SupabaseAiEngineStore(serviceClient);

  if (action === "health_check") {
    const checks = await runProviderHealthChecks(store, {
      actorType,
      actorId,
      provider,
    });
    return jsonResponse(200, { ok: true, checks });
  }

  if (action === "rotate") {
    const targets: ProviderId[] = provider ? [provider] : ["gemini", "openai"];
    const rotations = [];
    for (const p of targets) {
      rotations.push(
        await rotateProviderKeySlot(store, p, {
          targetSlotId,
          actorType,
          actorId,
        }),
      );
    }
    return jsonResponse(200, { ok: true, rotations });
  }

  if (action === "scheduled_tick") {
    const config = await store.getConfig();
    const checks = await runProviderHealthChecks(store, {
      actorType: "scheduler",
      actorId: null,
    });
    const rotations = [];
    if (config.auto_rotation_enabled) {
      for (const p of ["gemini", "openai"] as ProviderId[]) {
        rotations.push(
          await rotateProviderKeySlot(store, p, {
            actorType: "scheduler",
            actorId: null,
          }),
        );
      }
    }
    return jsonResponse(200, {
      ok: true,
      auto_rotation_enabled: config.auto_rotation_enabled,
      checks,
      rotations,
    });
  }

  return jsonResponse(400, { error: "Unknown rotation action" });
});
