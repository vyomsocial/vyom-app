import { NextRequest, NextResponse } from "next/server";
import { createClient } from "@supabase/supabase-js";
import { randomUUID } from "crypto";
import { getAdminSupabase } from "../../../lib/supabaseAdmin";
import {
  sanitizeAiConfigPayload,
  sanitizeKeySlotRows,
} from "../../../lib/aiAdminHelpers.mjs";
import {
  requestAdminSignedRead,
  requestSuperAdminDeleteKeys,
} from "../../../lib/r2AdminMedia.mjs";
import {
  normalizePagination,
  sanitizeEntitlementRows,
  sanitizeGuardianConsentRows,
  validateAdminReason,
} from "../../../lib/adminModulesHelpers.mjs";

const privateJson = (
  body: Record<string, unknown>,
  init: ResponseInit = {},
) => {
  const headers = new Headers(init.headers);
  headers.set("Cache-Control", "private, no-store");
  return NextResponse.json(body, { ...init, headers });
};

async function requireAdminUserId(req: NextRequest): Promise<string | NextResponse> {
  const token = req.headers.get("authorization")?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) return privateJson({ error: "Authentication required" }, { status: 401 });

  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const anonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!url || !anonKey) {
    return privateJson({ error: "Admin authentication is not configured" }, { status: 503 });
  }

  const userClient = createClient(url, anonKey, {
    auth: { autoRefreshToken: false, persistSession: false },
    global: { headers: { Authorization: `Bearer ${token}` } },
  });
  const { data: authData, error: authError } = await userClient.auth.getUser(token);
  if (authError || !authData.user) {
    return privateJson({ error: "Invalid or expired session" }, { status: 401 });
  }

  const { data: isAdmin, error: roleError } = await userClient.rpc("vyom_is_admin_v1");
  if (roleError) {
    console.error("Admin role verification failed:", roleError.code);
    return privateJson({ error: "Admin authorization is unavailable" }, { status: 503 });
  }
  if (isAdmin !== true) {
    return privateJson({ error: "Admin access required" }, { status: 403 });
  }
  return authData.user.id;
}

async function requireAdmin(req: NextRequest): Promise<NextResponse | null> {
  const res = await requireAdminUserId(req);
  return typeof res === "string" ? null : res;
}

async function requireSupportPermission(
  req: NextRequest,
  permission: "support.read" | "support.respond",
): Promise<NextResponse | null> {
  const token = req.headers.get("authorization")?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) {
    return privateJson({ error: "Authentication required" }, { status: 401 });
  }

  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const anonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!url || !anonKey) {
    return privateJson(
      { error: "Admin authentication is not configured" },
      { status: 503 },
    );
  }

  const userClient = createClient(url, anonKey, {
    auth: { autoRefreshToken: false, persistSession: false },
    global: { headers: { Authorization: `Bearer ${token}` } },
  });
  const { data: authData, error: authError } =
    await userClient.auth.getUser(token);
  if (authError || !authData.user) {
    return privateJson({ error: "Invalid or expired session" }, { status: 401 });
  }

  const { data: allowed, error } = await getAdminSupabase().rpc(
    "admin_has_permission",
    {
      p_admin_user_id: authData.user.id,
      p_permission: permission,
    },
  );
  if (error) {
    console.error("Support permission verification failed:", error.code);
    return privateJson(
      { error: "Support authorization is unavailable" },
      { status: 503 },
    );
  }
  if (allowed !== true) {
    return privateJson({ error: "Support permission required" }, { status: 403 });
  }
  return null;
}

async function requireAdminPermission(
  adminUserId: string,
  permission: string,
): Promise<NextResponse | null> {
  const { data: allowed, error } = await getAdminSupabase().rpc(
    "admin_has_permission",
    { p_admin_user_id: adminUserId, p_permission: permission },
  );
  if (error) {
    return privateJson(
      { error: "Admin permission verification failed" },
      { status: 503 },
    );
  }
  if (allowed !== true) {
    return privateJson({ error: `Permission required: ${permission}` }, { status: 403 });
  }
  return null;
}

export async function GET(req: NextRequest) {
  try {
    const adminIdentity = await requireAdminUserId(req);
    if (typeof adminIdentity !== "string") return adminIdentity;
    const adminUserId = adminIdentity;

    const supabase = getAdminSupabase();
    const { searchParams } = new URL(req.url);
    const action = searchParams.get("action") ?? "overview";
    if (action === "support_tickets" || action === "support_ticket_detail") {
      const denied = await requireSupportPermission(req, "support.read");
      if (denied) return denied;
    }

    if (action === "overview") {
      const win = searchParams.get("window") ?? "7d";
      const [analyticsRes, configRes, usersRes, claimsRes, aiCfgRes] = await Promise.all([
        supabase.rpc("admin_get_analytics_v1", { p_window: win }),
        supabase.from("app_remote_config").select("*").order("key"),
        supabase
          .from("profiles")
          .select(
            "id, full_name, username, email, city, location, gender, age, is_verified, is_official, is_premium, is_suspended, created_at, last_active_at, avatar_url, barg_username",
          )
          .order("created_at", { ascending: false })
          .limit(100),
        supabase
          .from("barg_profile_claims")
          .select("*")
          .order("created_at", { ascending: false })
          .limit(100),
        supabase
          .from("admin_ai_provider_config")
          .select(
            "routing_mode, gemini_model, openai_model, gemini_enabled, openai_enabled, emergency_disable_gemini, emergency_disable_openai, auto_rotation_enabled, rotation_interval_minutes, max_input_tokens, max_output_tokens, request_timeout_ms, global_daily_budget_usd, global_monthly_budget_usd, gemini_daily_budget_usd, openai_daily_budget_usd, per_user_daily_limit_free, per_user_daily_limit_plus, per_user_daily_limit_pro, per_user_daily_limit_elite, updated_at",
          )
          .eq("id", "active")
          .maybeSingle(),
      ]);

      if (analyticsRes.error) throw analyticsRes.error;
      if (configRes.error) throw configRes.error;
      if (usersRes.error) throw usersRes.error;
      if (claimsRes.error) throw claimsRes.error;
      if (aiCfgRes.error) throw aiCfgRes.error;
      const aiRow = aiCfgRes.data;
      return privateJson({
        analytics: analyticsRes.data,
        remoteConfig: configRes.data ?? [],
        users: usersRes.data ?? [],
        claims: claimsRes.data ?? [],
        aiConfig: aiRow ?? {
          routing_mode: "smart",
          gemini_model: "gemini-2.5-flash",
          openai_model: "gpt-4o-mini",
          gemini_enabled: true,
          openai_enabled: true,
          emergency_disable_gemini: false,
          emergency_disable_openai: false,
          auto_rotation_enabled: true,
          rotation_interval_minutes: 360,
          max_input_tokens: 1500,
          max_output_tokens: 400,
          request_timeout_ms: 15000,
          global_daily_budget_usd: 25,
          global_monthly_budget_usd: 500,
          gemini_daily_budget_usd: 15,
          openai_daily_budget_usd: 15,
          per_user_daily_limit_free: 15,
          per_user_daily_limit_plus: 60,
          per_user_daily_limit_pro: 150,
          per_user_daily_limit_elite: 500,
        },
      });
    }

    if (action === "ai_overview") {
      const since24h = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
      const [cfgRes, healthRes, slotsRes, logsRes, auditRes] = await Promise.all([
        supabase
          .from("admin_ai_provider_config")
          .select(
            "routing_mode, gemini_model, openai_model, gemini_enabled, openai_enabled, emergency_disable_gemini, emergency_disable_openai, auto_rotation_enabled, rotation_interval_minutes, max_input_tokens, max_output_tokens, request_timeout_ms, global_daily_budget_usd, global_monthly_budget_usd, gemini_daily_budget_usd, openai_daily_budget_usd, per_user_daily_limit_free, per_user_daily_limit_plus, per_user_daily_limit_pro, per_user_daily_limit_elite, updated_at",
          )
          .eq("id", "active")
          .maybeSingle(),
        supabase.from("ai_provider_health").select("*"),
        supabase
          .from("ai_key_slots")
          .select(
            "provider, slot_id, secret_name, status, is_active, consecutive_failures, quarantined_until, last_error_code, last_validated_at, last_used_at, last_rotated_at, total_requests, total_failures",
          )
          .order("provider")
          .order("slot_id"),
        supabase
          .from("ai_request_logs")
          .select(
            "provider, status, latency_ms, input_tokens, output_tokens, estimated_cost_usd, fallback_used, created_at",
          )
          .gte("created_at", since24h)
          .order("created_at", { ascending: false })
          .limit(1000),
        supabase
          .from("ai_rotation_audit_logs")
          .select(
            "id, actor_type, actor_id, provider, action, from_slot, to_slot, status, reason, created_at",
          )
          .order("created_at", { ascending: false })
          .limit(40),
      ]);

      if (cfgRes.error) throw cfgRes.error;
      if (healthRes.error) throw healthRes.error;
      if (slotsRes.error) throw slotsRes.error;
      if (logsRes.error) throw logsRes.error;
      if (auditRes.error) throw auditRes.error;

      const logs = logsRes.data ?? [];
      let totalRequests = 0;
      let successCount = 0;
      let totalLatency = 0;
      let totalInputTokens = 0;
      let totalOutputTokens = 0;
      let totalCostUsd = 0;
      let fallbackCount = 0;
      const byProvider: Record<
        string,
        { requests: number; failures: number; tokens: number; costUsd: number; latencySum: number }
      > = {
        gemini: { requests: 0, failures: 0, tokens: 0, costUsd: 0, latencySum: 0 },
        openai: { requests: 0, failures: 0, tokens: 0, costUsd: 0, latencySum: 0 },
      };

      for (const row of logs) {
        totalRequests++;
        if (row.status === "success") successCount++;
        if (row.fallback_used) fallbackCount++;
        totalLatency += Number(row.latency_ms ?? 0);
        const inTok = Number(row.input_tokens ?? 0);
        const outTok = Number(row.output_tokens ?? 0);
        const cost = Number(row.estimated_cost_usd ?? 0);
        totalInputTokens += inTok;
        totalOutputTokens += outTok;
        totalCostUsd += cost;
        if (row.provider === "gemini" || row.provider === "openai") {
          const p = byProvider[row.provider];
          p.requests++;
          if (row.status !== "success") p.failures++;
          p.tokens += inTok + outTok;
          p.costUsd += cost;
          p.latencySum += Number(row.latency_ms ?? 0);
        }
      }

      return privateJson({
        aiConfig: cfgRes.data,
        aiHealth: healthRes.data ?? [],
        aiKeySlots: sanitizeKeySlotRows(slotsRes.data ?? []),
        aiMetrics: {
          window: "24h",
          totalRequests,
          successRatePct:
            totalRequests > 0 ? Number(((successCount / totalRequests) * 100).toFixed(1)) : 100,
          avgLatencyMs:
            totalRequests > 0 ? Math.round(totalLatency / totalRequests) : 0,
          totalInputTokens,
          totalOutputTokens,
          totalCostUsd: Number(totalCostUsd.toFixed(4)),
          fallbackCount,
          byProvider,
        },
        aiAuditLogs: auditRes.data ?? [],
      });
    }

    if (action === "dossier") {
      const userId = searchParams.get("userId");
      if (!userId) {
        return privateJson({ error: "userId required" }, { status: 400 });
      }
      const { data, error } = await supabase.rpc(
        "admin_get_user_full_dossier_v1",
        { p_user_id: userId },
      );
      if (error) throw error;
      return privateJson({ dossier: data });
    }

    if (action === "support_tickets") {
      const status = searchParams.get("status");
      const search = searchParams.get("search")?.trim();
      let query = supabase
        .from("support_tickets")
        .select(
          "id,ticket_number,user_id,subject,category,account_context,age_band,message,priority,status,assigned_admin_id,attachment_urls,created_at,updated_at,resolved_at,closed_at",
        )
        .order("updated_at", { ascending: false })
        .limit(200);
      if (status) query = query.eq("status", status);
      if (search) {
        if (search.length > 100 || !/^[A-Za-z0-9 _.-]+$/.test(search)) {
          return privateJson(
            { error: "Support search contains unsupported characters" },
            { status: 400 },
          );
        }
        const escapedSearch = search
          .replaceAll("%", "\\%")
          .replaceAll("_", "\\_")
          .replaceAll(",", "\\,");
        query = query.or(
          `ticket_number.ilike.%${escapedSearch}%,subject.ilike.%${escapedSearch}%,category.ilike.%${escapedSearch}%`,
        );
      }
      const { data, error } = await query;
      if (error) throw error;
      return privateJson({ tickets: data ?? [] });
    }

    if (action === "support_ticket_detail") {
      const ticketId = searchParams.get("ticketId");
      if (!ticketId) {
        return privateJson({ error: "ticketId required" }, { status: 400 });
      }
      const [ticketRes, messagesRes, eventsRes] = await Promise.all([
        supabase
          .from("support_tickets")
          .select(
            "id,ticket_number,user_id,subject,category,account_context,age_band,message,priority,status,assigned_admin_id,attachment_urls,created_at,updated_at,resolved_at,closed_at",
          )
          .eq("id", ticketId)
          .maybeSingle(),
        supabase
          .from("support_ticket_messages")
          .select("id,sender_id,sender_type,message,attachment_url,is_internal_note,created_at")
          .eq("ticket_id", ticketId)
          .order("created_at", { ascending: true })
          .order("id", { ascending: true }),
        supabase
          .from("support_ticket_events")
          .select("id,actor_id,event_type,old_value,new_value,created_at")
          .eq("ticket_id", ticketId)
          .order("created_at", { ascending: true }),
      ]);
      if (ticketRes.error) throw ticketRes.error;
      if (messagesRes.error) throw messagesRes.error;
      if (eventsRes.error) throw eventsRes.error;
      if (!ticketRes.data) {
        return privateJson({ error: "Support ticket not found" }, { status: 404 });
      }
      return privateJson({
        ticket: ticketRes.data,
        messages: messagesRes.data ?? [],
        events: eventsRes.data ?? [],
      });
    }

    if (action === "teen_safety_queue") {
      const denied = await requireAdminPermission(adminUserId, "members.read");
      if (denied) return denied;
      const { from, to, page, pageSize } = normalizePagination(
        searchParams.get("page"),
        searchParams.get("pageSize"),
      );
      const tier = searchParams.get("tier")?.trim();
      let query = supabase
        .from("user_profiles")
        .select(
          "user_id, display_name, age_tier, account_eligibility, age_verification_status, teen_mode_enabled, parental_consent_status, parental_consent_verified_at, parental_consent_policy_version, safety_review_status, updated_at",
          { count: "exact" },
        )
        .order("updated_at", { ascending: false })
        .range(from, to);
      if (
        tier &&
        [
          "adult_18_plus",
          "teen_13_17",
          "teen_12_17",
          "under_13_restricted",
          "unknown",
        ].includes(tier)
      ) {
        query = query.eq("age_tier", tier);
      }
      const { data, count, error } = await query;
      if (error) throw error;
      return privateJson({ items: data ?? [], total: count ?? 0, page, pageSize });
    }

    if (action === "identity_verifications_queue") {
      const denied = await requireAdminPermission(adminUserId, "users.moderate");
      if (denied) return denied;
      const { from, to, page, pageSize } = normalizePagination(
        searchParams.get("page"),
        searchParams.get("pageSize"),
      );
      const statusFilter = searchParams.get("status")?.trim();
      const search = searchParams.get("search")?.trim();
      let query = supabase
        .from("identity_verification_applications")
        .select(
          "id, user_id, status, full_legal_name, document_type, document_country, selfie_media_id, id_document_media_id, membership_tier_at_submission, rejection_reason, requested_info_message, submitted_at, reviewed_at, updated_at",
          { count: "exact" },
        )
        .order("submitted_at", { ascending: false, nullsFirst: false })
        .range(from, to);
      if (statusFilter) query = query.eq("status", statusFilter);
      if (search) query = query.ilike("full_legal_name", `%${search}%`);
      const { data, count, error } = await query;
      if (error) throw error;
      return privateJson({ items: data ?? [], total: count ?? 0, page, pageSize });
    }

    if (action === "guardian_consents") {
      const denied = await requireAdminPermission(adminUserId, "members.read");
      if (denied) return denied;
      const { from, to, page, pageSize } = normalizePagination(
        searchParams.get("page"),
        searchParams.get("pageSize"),
      );
      const status = searchParams.get("status")?.trim();
      let query = supabase
        .from("guardian_consent_challenges")
        .select(
          "id, user_id, guardian_email, status, delivery_status, attempt_count, expires_at, verified_at, used_at, created_at",
          { count: "exact" },
        )
        .order("created_at", { ascending: false })
        .range(from, to);
      if (status && ["pending", "verified", "declined", "revoked", "expired"].includes(status)) {
        query = query.eq("status", status);
      }
      const { data, count, error } = await query;
      if (error) throw error;
      return privateJson({
        items: sanitizeGuardianConsentRows(data ?? []),
        total: count ?? 0,
        page,
        pageSize,
      });
    }

    if (action === "reports_queue") {
      const denied = await requireAdminPermission(adminUserId, "reports.read");
      if (denied) return denied;
      const { from, to, page, pageSize } = normalizePagination(
        searchParams.get("page"),
        searchParams.get("pageSize"),
      );
      const status = searchParams.get("status")?.trim();
      let query = supabase
        .from("user_reports")
        .select(
          "id, reporter_id, reported_user_id, category, details, status, created_at, resolved_at",
          { count: "exact" },
        )
        .order("created_at", { ascending: false })
        .range(from, to);
      if (status && ["open", "resolved", "dismissed"].includes(status)) {
        query = query.eq("status", status);
      }
      const { data, count, error } = await query;
      if (error) throw error;
      return privateJson({ items: data ?? [], total: count ?? 0, page, pageSize });
    }

    if (action === "identity_verifications_queue") {
      const denied = await requireAdminPermission(adminUserId, "users.moderate");
      if (denied) return denied;
      const { from, to, page, pageSize } = normalizePagination(
        searchParams.get("page"),
        searchParams.get("pageSize"),
      );
      const statusFilter = searchParams.get("status")?.trim();
      const search = searchParams.get("search")?.trim();
      let query = supabase
        .from("identity_verification_applications")
        .select(
          "id, user_id, status, full_legal_name, document_type, document_country, selfie_media_id, id_document_media_id, membership_tier_at_submission, rejection_reason, requested_info_message, submitted_at, reviewed_at, updated_at",
          { count: "exact" },
        )
        .order("submitted_at", { ascending: false, nullsFirst: false })
        .range(from, to);
      if (statusFilter) query = query.eq("status", statusFilter);
      if (search) query = query.ilike("full_legal_name", `%${search}%`);
      const { data, count, error } = await query;
      if (error) throw error;
      return privateJson({ items: data ?? [], total: count ?? 0, page, pageSize });
    }

    if (action === "media_assets") {
      const denied = await requireAdminPermission(adminUserId, "members.read");
      if (denied) return denied;
      const { from, to, page, pageSize } = normalizePagination(
        searchParams.get("page"),
        searchParams.get("pageSize"),
      );
      const status = searchParams.get("status")?.trim();
      const purpose = searchParams.get("purpose")?.trim();
      let query = supabase
        .from("media_assets")
        .select(
          "id, owner_id, purpose, object_key, content_type, byte_size, status, created_at, updated_at",
          { count: "exact" },
        )
        .order("created_at", { ascending: false })
        .range(from, to);
      if (status && ["pending", "ready", "deleted"].includes(status)) {
        query = query.eq("status", status);
      }
      if (purpose) query = query.eq("purpose", purpose);
      const { data, count, error } = await query;
      if (error) throw error;
      return privateJson({ items: data ?? [], total: count ?? 0, page, pageSize });
    }

    if (action === "identity_verifications_queue") {
      const denied = await requireAdminPermission(adminUserId, "users.moderate");
      if (denied) return denied;
      const { from, to, page, pageSize } = normalizePagination(
        searchParams.get("page"),
        searchParams.get("pageSize"),
      );
      const statusFilter = searchParams.get("status")?.trim();
      const search = searchParams.get("search")?.trim();
      let query = supabase
        .from("identity_verification_applications")
        .select(
          "id, user_id, status, full_legal_name, document_type, document_country, selfie_media_id, id_document_media_id, membership_tier_at_submission, rejection_reason, requested_info_message, submitted_at, reviewed_at, updated_at",
          { count: "exact" },
        )
        .order("submitted_at", { ascending: false, nullsFirst: false })
        .range(from, to);
      if (statusFilter) query = query.eq("status", statusFilter);
      if (search) query = query.ilike("full_legal_name", `%${search}%`);
      const { data, count, error } = await query;
      if (error) throw error;
      return privateJson({ items: data ?? [], total: count ?? 0, page, pageSize });
    }

    if (action === "subscriptions") {
      const denied = await requireAdminPermission(adminUserId, "members.read");
      if (denied) return denied;
      const { from, to, page, pageSize } = normalizePagination(
        searchParams.get("page"),
        searchParams.get("pageSize"),
      );
      const { data: entData, count: entCount, error: entError } = await supabase
        .from("user_entitlements")
        .select("user_id, tier, status, product_id, expires_at, updated_at", { count: "exact" })
        .order("updated_at", { ascending: false })
        .range(from, to);
      if (entError) throw entError;

      const playRes = await supabase
        .from("play_purchase_records")
        .select("id, user_id, product_id, purchase_state, acknowledgement_state, created_at")
        .order("created_at", { ascending: false })
        .limit(50);

      return privateJson({
        entitlements: sanitizeEntitlementRows(entData ?? []),
        total: entCount ?? 0,
        playPurchases: playRes.error ? [] : (playRes.data ?? []),
        playTableReady: !playRes.error,
        page,
        pageSize,
      });
    }

    if (action === "audit_logs") {
      const denied = await requireAdminPermission(adminUserId, "audit.read");
      if (denied) return denied;
      const { from, to, page, pageSize } = normalizePagination(
        searchParams.get("page"),
        searchParams.get("pageSize"),
      );
      const logAction = searchParams.get("logAction")?.trim();
      let query = supabase
        .from("admin_audit_logs")
        .select(
          "id, request_id, admin_user_id, action, target_user_id, target_report_id, previous_state, new_state, result, reason, created_at",
          { count: "exact" },
        )
        .order("created_at", { ascending: false })
        .range(from, to);
      if (logAction) query = query.eq("action", logAction);
      const { data, count, error } = await query;
      if (error) throw error;
      return privateJson({ items: data ?? [], total: count ?? 0, page, pageSize });
    }

    if (action === "identity_verifications_queue") {
      const denied = await requireAdminPermission(adminUserId, "users.moderate");
      if (denied) return denied;
      const { from, to, page, pageSize } = normalizePagination(
        searchParams.get("page"),
        searchParams.get("pageSize"),
      );
      const statusFilter = searchParams.get("status")?.trim();
      const search = searchParams.get("search")?.trim();
      let query = supabase
        .from("identity_verification_applications")
        .select(
          "id, user_id, status, full_legal_name, document_type, document_country, selfie_media_id, id_document_media_id, membership_tier_at_submission, rejection_reason, requested_info_message, submitted_at, reviewed_at, updated_at",
          { count: "exact" },
        )
        .order("submitted_at", { ascending: false, nullsFirst: false })
        .range(from, to);
      if (statusFilter) query = query.eq("status", statusFilter);
      if (search) query = query.ilike("full_legal_name", `%${search}%`);
      const { data, count, error } = await query;
      if (error) throw error;
      return privateJson({ items: data ?? [], total: count ?? 0, page, pageSize });
    }

    return privateJson({ error: "Unknown action" }, { status: 400 });
  } catch (err) {
    console.error("Admin GET failed:", err instanceof Error ? err.name : "unknown");
    return privateJson({ error: "Admin request failed" }, { status: 500 });
  }
}

export async function POST(req: NextRequest) {
  try {
    const adminIdentity = await requireAdminUserId(req);
    if (typeof adminIdentity !== "string") return adminIdentity;
    const adminUserId = adminIdentity;

    const supabase = getAdminSupabase();
    const body = (await req.json()) as Record<string, unknown>;
    const action = String(body.action ?? "");
    if (
      action === "support_reply" ||
      action === "support_note" ||
      action === "support_status"
    ) {
      const denied = await requireSupportPermission(req, "support.respond");
      if (denied) return denied;
    }

    if (action === "update_config") {
      const key = String(body.key ?? "");
      const enabled = Boolean(body.enabled);
      const valueText = String(body.value_text ?? "");
      if (!key) return privateJson({ error: "Configuration key required" }, { status: 400 });
      const { data, error } = await supabase
        .from("app_remote_config")
        .update({ enabled, value_text: valueText, updated_at: new Date().toISOString() })
        .eq("key", key)
        .select("key")
        .maybeSingle();
      if (error) return privateJson({ error: "Could not save remote configuration" }, { status: 500 });
      if (!data) return privateJson({ error: "Remote configuration not found" }, { status: 404 });
      return privateJson({ ok: true, key: data.key });
    }

    if (action === "update_user_flag") {
      const userId = String(body.userId ?? "");
      const field = String(body.field ?? "");
      const value = Boolean(body.value);
      const rawReason = typeof body.reason === "string" ? body.reason.trim() : "";
      const reason = rawReason.length >= 8
        ? rawReason.slice(0, 500)
        : `Admin panel ${field} updated to ${value}`;
      if (!["is_verified", "is_official", "is_premium", "is_suspended"].includes(field)) {
        return privateJson({ error: "Invalid field" }, { status: 400 });
      }
      if (!userId) return privateJson({ error: "User id required" }, { status: 400 });

      if (field === "is_verified" || field === "is_premium" || field === "is_suspended") {
        const rpcName =
          field === "is_verified"
            ? "admin_set_member_verification"
            : field === "is_premium"
              ? "admin_set_member_premium"
              : "admin_set_member_suspension";
        const paramKey =
          field === "is_verified"
            ? "p_verified"
            : field === "is_premium"
              ? "p_premium"
              : "p_suspended";
        const { data, error } = await supabase.rpc(rpcName, {
          p_user_id: userId,
          [paramKey]: value,
          p_admin_user_id: adminUserId,
          p_request_id: randomUUID(),
          p_reason: reason,
        });
        if (error) {
          return privateJson({ error: "Could not update user" }, { status: 500 });
        }
        const result = Array.isArray(data) ? data[0] : data;
        if (
          result === null ||
          typeof result !== "object" ||
          (result as Record<string, unknown>).ok !== true
        ) {
          return privateJson({ error: "User not found" }, { status: 404 });
        }
        return privateJson({ ok: true, userId, result });
      }

      const { data, error } = await supabase
        .from("profiles")
        .update({ [field]: value, updated_at: new Date().toISOString() })
        .eq("id", userId)
        .select("id")
        .maybeSingle();
      if (error) return privateJson({ error: "Could not update user" }, { status: 500 });
      if (!data) return privateJson({ error: "User not found" }, { status: 404 });
      return privateJson({ ok: true, userId: data.id });
    }

    if (action === "review_claim") {
      const claimId = String(body.claimId ?? "");
      const decision = String(body.decision ?? "");
      const adminNote = String(body.adminNote ?? "");
      if (!claimId || !["approved", "rejected"].includes(decision)) {
        return privateJson({ error: "Invalid claim review request" }, { status: 400 });
      }
      const { data, error } = await supabase.rpc("admin_review_barg_claim_v1", {
        p_claim_id: claimId,
        p_decision: decision,
        p_admin_note: adminNote,
      });
      if (error) throw error;
      return privateJson({ ok: true, result: data });
    }

    if (action === "update_ai_config") {
      const payload = sanitizeAiConfigPayload(body);
      const { data, error } = await supabase
        .from("admin_ai_provider_config")
        .upsert(payload, { onConflict: "id" })
        .select("id")
        .maybeSingle();
      if (error) return privateJson({ error: "Could not save AI configuration" }, { status: 500 });
      if (!data) return privateJson({ error: "AI configuration was not saved" }, { status: 500 });

      await supabase.from("ai_rotation_audit_logs").insert({
        actor_type: "admin",
        actor_id: adminUserId,
        provider: "system",
        action: "config_updated",
        status: "success",
        reason: `Updated AI routing (${payload.routing_mode}) and limits`,
        metadata: {
          routing_mode: payload.routing_mode,
          gemini_model: payload.gemini_model,
          openai_model: payload.openai_model,
          auto_rotation_enabled: payload.auto_rotation_enabled,
        },
      });
      return privateJson({ ok: true, id: data.id });
    }

    if (action === "ai_emergency_toggle") {
      const provider = body.provider === "openai" ? "openai" : "gemini";
      const disabled = Boolean(body.disabled);
      const field =
        provider === "gemini" ? "emergency_disable_gemini" : "emergency_disable_openai";
      const { error } = await supabase
        .from("admin_ai_provider_config")
        .update({ [field]: disabled, updated_at: new Date().toISOString() })
        .eq("id", "active");
      if (error) {
        return privateJson({ error: "Could not update emergency state" }, { status: 500 });
      }
      await supabase.from("ai_rotation_audit_logs").insert({
        actor_type: "admin",
        actor_id: adminUserId,
        provider,
        action: disabled ? "emergency_disable" : "emergency_enable",
        status: "success",
        reason: disabled
          ? `Admin emergency-disabled ${provider}`
          : `Admin re-enabled ${provider}`,
      });
      return privateJson({ ok: true, provider, disabled });
    }

    if (action === "ai_health_check" || action === "ai_rotate_slot") {
      const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
      const token = req.headers.get("authorization")?.match(/^Bearer\s+(.+)$/i)?.[1];
      if (!supabaseUrl || !token) {
        return privateJson({ error: "Edge Function URL or auth unavailable" }, { status: 503 });
      }
      const edgeAction = action === "ai_health_check" ? "health_check" : "rotate";
      const edgeRes = await fetch(`${supabaseUrl}/functions/v1/ai-key-rotation`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify({
          action: edgeAction,
          provider: body.provider,
          targetSlotId: body.targetSlotId,
        }),
      });
      const edgeJson = await edgeRes.json().catch(() => ({}));
      if (!edgeRes.ok) {
        return privateJson(
          { error: String(edgeJson.error ?? "AI rotation action failed") },
          { status: edgeRes.status },
        );
      }
      return privateJson({ ok: true, ...edgeJson });
    }

    if (
      action === "support_reply" ||
      action === "support_note" ||
      action === "support_status"
    ) {
      const token = req.headers.get("authorization")?.match(/^Bearer\s+(.+)$/i)?.[1];
      if (!token) return privateJson({ error: "Authentication required" }, { status: 401 });
      const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
      const anonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
      if (!url || !anonKey) {
        return privateJson({ error: "Admin authentication is not configured" }, { status: 503 });
      }
      const userClient = createClient(url, anonKey, {
        auth: { autoRefreshToken: false, persistSession: false },
        global: { headers: { Authorization: `Bearer ${token}` } },
      });
      const { data: authData, error: authError } = await userClient.auth.getUser(token);
      if (authError || !authData.user) {
        return privateJson({ error: "Invalid or expired session" }, { status: 401 });
      }
      const adminUserId = authData.user.id;
      const ticketId = String(body.ticketId ?? "");
      if (!ticketId) {
        return privateJson({ error: "ticketId required" }, { status: 400 });
      }

      if (action === "support_reply") {
        const message = String(body.message ?? "").trim();
        const status = String(body.status ?? "open");
        if (message.length < 2 || message.length > 2000) {
          return privateJson({ error: "Reply must be 2–2000 characters" }, { status: 400 });
        }
        if (!["open", "in_progress", "resolved"].includes(status)) {
          return privateJson({ error: "Invalid support ticket status" }, { status: 400 });
        }
        const { data, error } = await supabase.rpc("admin_reply_support_ticket_v1", {
          p_ticket_id: ticketId,
          p_admin_user_id: adminUserId,
          p_message: message,
          p_status: status,
          p_request_id: randomUUID(),
        });
        if (error) throw error;
        const result = Array.isArray(data) ? data[0] : data;
        if (
          result === null ||
          typeof result !== "object" ||
          (result as Record<string, unknown>).ok !== true
        ) {
          const reason =
            typeof result === "object" && result !== null
              ? String((result as Record<string, unknown>).reason ?? "not_found")
              : "not_found";
          return privateJson(
            { error: reason === "not_found" ? "Support ticket not found" : "Support reply was not saved", reason },
            { status: reason === "not_found" ? 404 : 409 },
          );
        }
        return privateJson({ ok: true, result });
      }

      if (action === "support_note") {
        const message = String(body.message ?? "").trim();
        if (message.length < 2 || message.length > 2000) {
          return privateJson({ error: "Internal note must be 2–2000 characters" }, { status: 400 });
        }
        const { data, error } = await supabase.rpc("admin_add_support_note_v1", {
          p_ticket_id: ticketId,
          p_admin_user_id: adminUserId,
          p_message: message,
        });
        if (error) throw error;
        const result = Array.isArray(data) ? data[0] : data;
        if (
          result === null ||
          typeof result !== "object" ||
          (result as Record<string, unknown>).ok !== true
        ) {
          return privateJson({ error: "Support ticket not found" }, { status: 404 });
        }
        return privateJson({ ok: true, result });
      }

      const status = String(body.status ?? "");
      if (!["open", "in_progress", "waiting_for_user", "resolved", "closed"].includes(status)) {
        return privateJson({ error: "Invalid support ticket status" }, { status: 400 });
      }
      const { data, error } = await supabase.rpc("admin_update_support_ticket_status_v1", {
        p_ticket_id: ticketId,
        p_admin_user_id: adminUserId,
        p_status: status,
      });
      if (error) throw error;
      const result = Array.isArray(data) ? data[0] : data;
      if (
        result === null ||
        typeof result !== "object" ||
        (result as Record<string, unknown>).ok !== true
      ) {
        return privateJson({ error: "Support ticket not found" }, { status: 404 });
      }
      return privateJson({ ok: true, result });
    }

    if (action === "review_age_restriction") {
      const denied = await requireAdminPermission(adminUserId, "members.manage");
      if (denied) return denied;
      const targetUserId = String(body.userId ?? "").trim();
      const decision = String(body.decision ?? "").trim();
      const reasonCheck = validateAdminReason(body.reason);
      if (!reasonCheck.ok) {
        return privateJson({ error: reasonCheck.error }, { status: 400 });
      }
      if (!targetUserId || !["approve_adult", "restrict_minor", "require_verification"].includes(decision)) {
        return privateJson({ error: "Invalid age review request" }, { status: 400 });
      }
      const { data, error } = await supabase.rpc("admin_review_age_restriction_v1", {
        p_user_id: targetUserId,
        p_action: decision,
        p_reason: reasonCheck.reason,
      });
      if (error) {
        return privateJson({ error: error.message || "Age review failed" }, { status: 403 });
      }
      return privateJson({ ok: true, result: data });
    }

    if (action === "set_report_status") {
      const denied = await requireAdminPermission(adminUserId, "reports.manage");
      if (denied) return denied;
      const reportId = String(body.reportId ?? "").trim();
      const status = String(body.status ?? "").trim();
      const reasonCheck = validateAdminReason(body.reason);
      if (!reasonCheck.ok) {
        return privateJson({ error: reasonCheck.error }, { status: 400 });
      }
      if (!reportId || !["resolved", "dismissed"].includes(status)) {
        return privateJson({ error: "Invalid report moderation request" }, { status: 400 });
      }
      const { data, error } = await supabase.rpc("admin_set_report_status", {
        p_report_id: reportId,
        p_status: status,
        p_admin_user_id: adminUserId,
        p_request_id: randomUUID(),
        p_reason: reasonCheck.reason,
      });
      if (error) {
        return privateJson({ error: error.message || "Report update failed" }, { status: 403 });
      }
      const result = Array.isArray(data) ? data[0] : data;
      if (
        result === null ||
        typeof result !== "object" ||
        (result as Record<string, unknown>).ok !== true
      ) {
        return privateJson({ error: "Report not found or already processed" }, { status: 409 });
      }
      return privateJson({ ok: true, result });
    }

    if (action === "media_sign_read") {
      const token = req.headers.get("authorization")?.match(/^Bearer\s+(.+)$/i)?.[1] ?? "";
      const mediaId = String(body.mediaId ?? "").trim();
      const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL ?? "";
      const anonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? "";
      const url = await requestAdminSignedRead({
        token,
        mediaId,
        supabaseUrl,
        anonKey,
      });
      return privateJson({ ok: true, url });
    }

    if (action === "media_delete_keys") {
      const token = req.headers.get("authorization")?.match(/^Bearer\s+(.+)$/i)?.[1] ?? "";
      const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL ?? "";
      const anonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY ?? "";
      const result = await requestSuperAdminDeleteKeys({
        token,
        objectKeys: body.objectKeys,
        bucketName: typeof body.bucketName === "string" ? body.bucketName : undefined,
        supabaseUrl,
        anonKey,
      });
      return privateJson({ ok: true, ...result });
    }

    if (action === "review_identity_verification") {
      const denied = await requireAdminPermission(adminUserId, "users.moderate");
      if (denied) return denied;
      const applicationId = String(body.applicationId ?? "").trim();
      const decision = String(body.decision ?? "").trim();
      const reviewerNotes = typeof body.reviewerNotes === "string" ? body.reviewerNotes.trim() : null;
      const allowedDecisions = [
        "under_review",
        "approved",
        "rejected",
        "additional_information_required",
      ];
      if (!applicationId || !allowedDecisions.includes(decision)) {
        return privateJson({ error: "Invalid identity verification decision" }, { status: 400 });
      }
      let reason: string | null = null;
      if (decision === "rejected" || decision === "additional_information_required") {
        const reasonCheck = validateAdminReason(body.reason);
        if (!reasonCheck.ok) {
          return privateJson({ error: reasonCheck.error }, { status: 400 });
        }
        reason = reasonCheck.reason ?? null;
      } else if (typeof body.reason === "string" && body.reason.trim()) {
        reason = body.reason.trim();
      }
      const { data, error } = await supabase.rpc(
        "vyom_admin_review_identity_verification_v1",
        {
          p_application_id: applicationId,
          p_decision: decision,
          p_reason: reason,
          p_reviewer_notes: reviewerNotes,
          p_actor_id: adminUserId,
        },
      );
      if (error) {
        return privateJson(
          { error: error.message || "Identity verification review failed" },
          { status: 400 },
        );
      }
      return privateJson({ ok: true, result: data });
    }

    return privateJson({ error: "Unknown action" }, { status: 400 });
  } catch (err) {
    console.error("Admin POST failed:", err instanceof Error ? err.name : "unknown");
    return privateJson({ error: "Admin request failed" }, { status: 500 });
  }
}
