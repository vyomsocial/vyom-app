import { NextRequest, NextResponse } from "next/server";
import { createClient } from "@supabase/supabase-js";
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

export async function GET(req: NextRequest) {
  try {
    const denied = await requireAdmin(req);
    if (denied) return denied;

    const supabase = getAdminSupabase();
    const { searchParams } = new URL(req.url);
    const action = searchParams.get("action") ?? "overview";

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

    if (action === "update_config") {
      const key = String(body.key ?? "");
      const enabled = Boolean(body.enabled);
      const valueText = String(body.value_text ?? "");
      const { error } = await supabase
        .from("app_remote_config")
        .update({ enabled, value_text: valueText, updated_at: new Date().toISOString() })
        .eq("key", key);
      if (error) throw error;
      return privateJson({ ok: true });
    }

    if (action === "update_user_flag") {
      const userId = String(body.userId ?? "");
      const field = String(body.field ?? "");
      const value = Boolean(body.value);
      if (!["is_verified", "is_official", "is_premium", "is_suspended"].includes(field)) {
        return privateJson({ error: "Invalid field" }, { status: 400 });
      }
      const { error } = await supabase
        .from("profiles")
        .update({ [field]: value, updated_at: new Date().toISOString() })
        .eq("id", userId);
      if (error) throw error;
      return privateJson({ ok: true });
    }

    if (action === "review_claim") {
      const claimId = String(body.claimId ?? "");
      const decision = String(body.decision ?? "");
      const adminNote = String(body.adminNote ?? "");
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
      const { error } = await supabase
        .from("admin_ai_provider_config")
        .upsert(payload, { onConflict: "id" });
      if (error) throw error;
      return privateJson({ ok: true });
    }

    return privateJson({ error: "Unknown action" }, { status: 400 });
  } catch (err) {
    console.error("Admin POST failed:", err instanceof Error ? err.name : "unknown");
    return privateJson({ error: "Admin request failed" }, { status: 500 });
  }
}
