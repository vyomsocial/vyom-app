import { PROVIDER_SECRET_SLOTS } from "./secrets.ts";
import type {
  AiEngineStore,
  AiRequestLogEntry,
  KeySlotId,
  KeySlotRecord,
  ProviderConfig,
  ProviderHealthRecord,
  ProviderId,
  QuotaAndBudgetResult,
  RotationAuditEntry,
} from "./types.ts";

// Minimal structural type for @supabase/supabase-js client
export interface SupabaseLikeClient {
  from: (table: string) => any;
  rpc: (fn: string, params?: Record<string, unknown>) => Promise<{ data: any; error: any }>;
}

const DEFAULT_CONFIG: ProviderConfig = {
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
};

function defaultKeySlots(provider?: ProviderId): KeySlotRecord[] {
  const providers: ProviderId[] = provider ? [provider] : ["gemini", "openai"];
  const out: KeySlotRecord[] = [];
  for (const p of providers) {
    for (const def of PROVIDER_SECRET_SLOTS[p]) {
      out.push({
        provider: p,
        slot_id: def.slotId,
        secret_name: def.secretName,
        status: def.slotId === "slot_1" ? "active" : "standby",
        is_active: def.slotId === "slot_1",
        consecutive_failures: 0,
        quarantined_until: null,
        last_error_code: null,
        last_validated_at: null,
        last_used_at: null,
        last_rotated_at: null,
        total_requests: 0,
        total_failures: 0,
      });
    }
  }
  return out;
}

function defaultHealth(provider: ProviderId): ProviderHealthRecord {
  return {
    provider,
    circuit_state: "closed",
    consecutive_failures: 0,
    circuit_opened_at: null,
    cooldown_until: null,
    active_slot_id: "slot_1",
    avg_latency_ms: 0,
    error_rate_pct: 0,
    last_error_code: null,
    last_success_at: null,
    last_health_check_at: null,
    last_health_check_ok: null,
  };
}

export class SupabaseAiEngineStore implements AiEngineStore {
  private readonly client: SupabaseLikeClient;

  constructor(client: SupabaseLikeClient) {
    this.client = client;
  }

  async getConfig(): Promise<ProviderConfig> {
    const { data, error } = await this.client
      .from("admin_ai_provider_config")
      .select(
        "routing_mode, gemini_model, openai_model, gemini_enabled, openai_enabled, emergency_disable_gemini, emergency_disable_openai, auto_rotation_enabled, rotation_interval_minutes, max_input_tokens, max_output_tokens, request_timeout_ms, global_daily_budget_usd, global_monthly_budget_usd, gemini_daily_budget_usd, openai_daily_budget_usd",
      )
      .eq("id", "active")
      .maybeSingle();

    if (error || !data) {
      return { ...DEFAULT_CONFIG };
    }

    return {
      routing_mode: data.routing_mode ?? DEFAULT_CONFIG.routing_mode,
      gemini_model: data.gemini_model ?? DEFAULT_CONFIG.gemini_model,
      openai_model: data.openai_model ?? DEFAULT_CONFIG.openai_model,
      gemini_enabled: data.gemini_enabled ?? DEFAULT_CONFIG.gemini_enabled,
      openai_enabled: data.openai_enabled ?? DEFAULT_CONFIG.openai_enabled,
      emergency_disable_gemini: data.emergency_disable_gemini ?? false,
      emergency_disable_openai: data.emergency_disable_openai ?? false,
      auto_rotation_enabled: data.auto_rotation_enabled ?? true,
      rotation_interval_minutes: Number(data.rotation_interval_minutes ?? 360),
      max_input_tokens: Number(data.max_input_tokens ?? 1500),
      max_output_tokens: Number(data.max_output_tokens ?? 400),
      request_timeout_ms: Number(data.request_timeout_ms ?? 15000),
      global_daily_budget_usd: Number(data.global_daily_budget_usd ?? 25),
      global_monthly_budget_usd: Number(data.global_monthly_budget_usd ?? 500),
      gemini_daily_budget_usd: Number(data.gemini_daily_budget_usd ?? 15),
      openai_daily_budget_usd: Number(data.openai_daily_budget_usd ?? 15),
    };
  }

  async getProviderHealth(): Promise<Record<ProviderId, ProviderHealthRecord>> {
    const { data } = await this.client.from("ai_provider_health").select("*");
    const result: Record<ProviderId, ProviderHealthRecord> = {
      gemini: defaultHealth("gemini"),
      openai: defaultHealth("openai"),
    };
    if (Array.isArray(data)) {
      for (const row of data) {
        if (row.provider === "gemini" || row.provider === "openai") {
          result[row.provider as ProviderId] = {
            ...defaultHealth(row.provider),
            ...row,
          };
        }
      }
    }
    return result;
  }

  async updateProviderHealth(
    provider: ProviderId,
    patch: Partial<ProviderHealthRecord>,
  ): Promise<void> {
    await this.client
      .from("ai_provider_health")
      .upsert(
        {
          provider,
          ...patch,
          updated_at: new Date().toISOString(),
        },
        { onConflict: "provider" },
      );
  }

  async getKeySlots(provider?: ProviderId): Promise<KeySlotRecord[]> {
    let query = this.client
      .from("ai_key_slots")
      .select("*")
      .order("slot_id", { ascending: true });
    if (provider) {
      query = query.eq("provider", provider);
    }
    const { data, error } = await query;
    if (error || !Array.isArray(data) || data.length === 0) {
      return defaultKeySlots(provider);
    }
    return data as KeySlotRecord[];
  }

  async updateKeySlot(
    provider: ProviderId,
    slotId: KeySlotId,
    patch: Partial<KeySlotRecord>,
  ): Promise<void> {
    await this.client
      .from("ai_key_slots")
      .update({ ...patch, updated_at: new Date().toISOString() })
      .eq("provider", provider)
      .eq("slot_id", slotId);
  }

  async setActiveKeySlot(
    provider: ProviderId,
    slotId: KeySlotId,
  ): Promise<void> {
    await this.client
      .from("ai_key_slots")
      .update({ is_active: false, updated_at: new Date().toISOString() })
      .eq("provider", provider)
      .neq("slot_id", slotId);

    await this.client
      .from("ai_key_slots")
      .update({
        is_active: true,
        status: "active",
        updated_at: new Date().toISOString(),
      })
      .eq("provider", provider)
      .eq("slot_id", slotId);
  }

  async checkRateLimit(userId: string): Promise<boolean> {
    const { data, error } = await this.client.rpc(
      "vyom_check_edge_rate_limit_v1",
      {
        p_user_id: userId,
        p_endpoint: "ai-wingman",
        p_window_seconds: 60,
        p_max_requests: 30,
      },
    );
    if (error) {
      throw new Error(`Rate limit check failed: ${error.code ?? "unknown"}`);
    }
    return data === true;
  }

  async checkQuotaAndBudget(userId: string): Promise<QuotaAndBudgetResult> {
    const { data, error } = await this.client.rpc(
      "vyom_check_ai_quota_and_budget_v1",
      { p_user_id: userId },
    );
    if (error) {
      // Allow graceful fallback only when the quota RPC migration is not yet deployed;
      // vyom_check_edge_rate_limit_v1 still enforces per-user burst rate limits.
      if (error.code === "PGRST202" || error.code === "42883") {
        return { allowed: true, reason: "quota_rpc_not_deployed_fallback" };
      }
      return { allowed: false, reason: "quota_check_unavailable" };
    }
    if (!data) {
      return { allowed: false, reason: "quota_check_unavailable" };
    }
    return data as QuotaAndBudgetResult;
  }

  async findDuplicateRequest(
    userId: string,
    requestId: string,
  ): Promise<{ exists: boolean; status?: string }> {
    const { data } = await this.client
      .from("ai_request_logs")
      .select("id, status")
      .eq("user_id", userId)
      .eq("request_id", requestId)
      .maybeSingle();
    if (data) {
      return { exists: true, status: data.status };
    }
    return { exists: false };
  }

  async logRequest(entry: AiRequestLogEntry): Promise<void> {
    await this.client.from("ai_request_logs").insert(entry);
  }

  async logRotationAudit(entry: RotationAuditEntry): Promise<void> {
    await this.client.from("ai_rotation_audit_logs").insert({
      ...entry,
      metadata: entry.metadata ?? {},
    });
  }

  async acquireRotationLock(
    lockName: string,
    holder: string,
    ttlSeconds: number,
  ): Promise<boolean> {
    const { data, error } = await this.client.rpc(
      "vyom_acquire_ai_rotation_lock_v1",
      {
        p_lock_name: lockName,
        p_holder: holder,
        p_ttl_seconds: ttlSeconds,
      },
    );
    if (error) return false;
    return data === true;
  }

  async releaseRotationLock(lockName: string, holder: string): Promise<void> {
    await this.client.rpc("vyom_release_ai_rotation_lock_v1", {
      p_lock_name: lockName,
      p_holder: holder,
    });
  }
}
