import { NextRequest, NextResponse } from "next/server";
import { createClient } from "@supabase/supabase-js";
import { randomUUID } from "crypto";
import { getAdminSupabase } from "../../../lib/supabaseAdmin";

const privateJson = (
  body: Record<string, unknown>,
  init: ResponseInit = {},
) => {
  const headers = new Headers(init.headers);
  headers.set("Cache-Control", "private, no-store");
  return NextResponse.json(body, { ...init, headers });
};

async function requireAdmin(req: NextRequest): Promise<NextResponse | null> {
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
  return null;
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

export async function GET(req: NextRequest) {
  try {
    const denied = await requireAdmin(req);
    if (denied) return denied;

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
          .select("provider, model, base_url, api_key, updated_at")
          .eq("id", "active")
          .maybeSingle(),
      ]);

      if (analyticsRes.error) throw analyticsRes.error;
      const aiRow = aiCfgRes.data;
      const rawKey = typeof aiRow?.api_key === "string" ? aiRow.api_key : "";
      return privateJson({
        analytics: analyticsRes.data,
        remoteConfig: configRes.data ?? [],
        users: usersRes.data ?? [],
        claims: claimsRes.data ?? [],
        aiConfig: {
          provider: aiRow?.provider ?? "gemini",
          model: aiRow?.model ?? "gemini-2.0-flash",
          base_url: aiRow?.base_url ?? "",
          has_api_key: rawKey.length > 0,
          api_key_masked: rawKey.length > 4 ? `••••••••${rawKey.slice(-4)}` : "",
        },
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

    return privateJson({ error: "Unknown action" }, { status: 400 });
  } catch (err) {
    console.error("Admin GET failed:", err instanceof Error ? err.name : "unknown");
    return privateJson({ error: "Admin request failed" }, { status: 500 });
  }
}

export async function POST(req: NextRequest) {
  try {
    const denied = await requireAdmin(req);
    if (denied) return denied;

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
      if (!["is_verified", "is_official", "is_premium", "is_suspended"].includes(field)) {
        return privateJson({ error: "Invalid field" }, { status: 400 });
      }
      if (!userId) return privateJson({ error: "User id required" }, { status: 400 });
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
      const provider = String(body.provider ?? "gemini");
      const model = String(body.model ?? "gemini-2.0-flash");
      const baseUrl = String(body.base_url ?? "");
      const apiKey = typeof body.api_key === "string" ? body.api_key.trim() : "";
      const payload: Record<string, unknown> = {
        id: "active",
        provider,
        model,
        base_url: baseUrl,
        updated_at: new Date().toISOString(),
      };
      if (apiKey.length > 0) {
        payload.api_key = apiKey;
      }
      const { data, error } = await supabase
        .from("admin_ai_provider_config")
        .upsert(payload, { onConflict: "id" })
        .select("id")
        .maybeSingle();
      if (error) return privateJson({ error: "Could not save AI configuration" }, { status: 500 });
      if (!data) return privateJson({ error: "AI configuration was not saved" }, { status: 500 });
      return privateJson({ ok: true, id: data.id });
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

    return privateJson({ error: "Unknown action" }, { status: 400 });
  } catch (err) {
    console.error("Admin POST failed:", err instanceof Error ? err.name : "unknown");
    return privateJson({ error: "Admin request failed" }, { status: 500 });
  }
}
