import { NextRequest, NextResponse } from "next/server";
import { getAdminSupabase } from "../../../lib/supabaseAdmin";

export async function GET(req: NextRequest) {
  try {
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
      return NextResponse.json({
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
        return NextResponse.json({ error: "userId required" }, { status: 400 });
      }
      const { data, error } = await supabase.rpc(
        "admin_get_user_full_dossier_v1",
        { p_user_id: userId },
      );
      if (error) throw error;
      return NextResponse.json({ dossier: data });
    }

    return NextResponse.json({ error: "Unknown action" }, { status: 400 });
  } catch (err) {
    const msg = err instanceof Error ? err.message : "Admin API error";
    return NextResponse.json({ error: msg }, { status: 500 });
  }
}

export async function POST(req: NextRequest) {
  try {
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
      return NextResponse.json({ ok: true });
    }

    if (action === "update_user_flag") {
      const userId = String(body.userId ?? "");
      const field = String(body.field ?? "");
      const value = Boolean(body.value);
      if (!["is_verified", "is_official", "is_premium", "is_suspended"].includes(field)) {
        return NextResponse.json({ error: "Invalid field" }, { status: 400 });
      }
      const { error } = await supabase
        .from("profiles")
        .update({ [field]: value, updated_at: new Date().toISOString() })
        .eq("id", userId);
      if (error) throw error;
      return NextResponse.json({ ok: true });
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
      return NextResponse.json({ ok: true, result: data });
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
      return NextResponse.json({ ok: true });
    }

    return NextResponse.json({ error: "Unknown action" }, { status: 400 });
  } catch (err) {
    const msg = err instanceof Error ? err.message : "Admin API error";
    return NextResponse.json({ error: msg }, { status: 500 });
  }
}
