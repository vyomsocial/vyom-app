export type ProviderId = "gemini" | "openai";

export type RoutingMode =
  | "smart"
  | "gemini_preferred"
  | "openai_preferred"
  | "auto_fallback";

export type TaskCategory =
  | "wingman_chat"
  | "bio_rewrite"
  | "icebreaker"
  | "date_plan"
  | "compatibility_insight"
  | "general";

export type KeySlotId = "slot_1" | "slot_2" | "slot_3";

export type KeySlotStatus =
  | "active"
  | "standby"
  | "quarantined"
  | "invalid"
  | "unconfigured";

export type CircuitState = "closed" | "open" | "half_open";

export type AiErrorKind =
  | "auth_error"
  | "invalid_request"
  | "rate_limit"
  | "timeout"
  | "server_error"
  | "network_error"
  | "empty_response";

export interface ProviderConfig {
  routing_mode: RoutingMode;
  gemini_model: string;
  openai_model: string;
  gemini_enabled: boolean;
  openai_enabled: boolean;
  emergency_disable_gemini: boolean;
  emergency_disable_openai: boolean;
  auto_rotation_enabled: boolean;
  rotation_interval_minutes: number;
  max_input_tokens: number;
  max_output_tokens: number;
  request_timeout_ms: number;
  global_daily_budget_usd: number;
  global_monthly_budget_usd: number;
  gemini_daily_budget_usd: number;
  openai_daily_budget_usd: number;
}

export interface ProviderHealthRecord {
  provider: ProviderId;
  circuit_state: CircuitState;
  consecutive_failures: number;
  circuit_opened_at: string | null;
  cooldown_until: string | null;
  active_slot_id: KeySlotId;
  avg_latency_ms: number;
  error_rate_pct: number;
  last_error_code: string | null;
  last_success_at: string | null;
  last_health_check_at: string | null;
  last_health_check_ok: boolean | null;
}

export interface KeySlotRecord {
  provider: ProviderId;
  slot_id: KeySlotId;
  secret_name: string;
  status: KeySlotStatus;
  is_active: boolean;
  consecutive_failures: number;
  quarantined_until: string | null;
  last_error_code: string | null;
  last_validated_at: string | null;
  last_used_at: string | null;
  last_rotated_at: string | null;
  total_requests: number;
  total_failures: number;
}

export interface QuotaAndBudgetResult {
  allowed: boolean;
  reason?: string;
  plan?: string;
  user_daily_count?: number;
  user_daily_limit?: number;
  user_monthly_count?: number;
  user_monthly_limit?: number;
  global_daily_spend_usd?: number;
  global_monthly_spend_usd?: number;
  gemini_daily_spend_usd?: number;
  openai_daily_spend_usd?: number;
  gemini_budget_exceeded?: boolean;
  openai_budget_exceeded?: boolean;
}

export interface NormalizedAiRequest {
  systemContext: string;
  prompt: string;
  taskCategory: TaskCategory;
  model: string;
  maxOutputTokens: number;
  temperature: number;
  timeoutMs: number;
}

export interface NormalizedAiResponse {
  provider: ProviderId;
  model: string;
  reply: string;
  inputTokens: number;
  outputTokens: number;
  estimatedCostUsd: number;
  latencyMs: number;
}

export interface ProviderErrorDetail {
  kind: AiErrorKind;
  httpStatus?: number;
  code: string;
  message: string;
  retryableSameKey: boolean;
  quarantineKey: boolean;
  permanentInvalidKey: boolean;
}

export interface ProviderAdapter {
  readonly providerId: ProviderId;
  getDefaultModel(taskCategory: TaskCategory, configuredModel?: string): string;
  estimateCostUsd(model: string, inputTokens: number, outputTokens: number): number;
  generate(
    req: NormalizedAiRequest,
    apiKey: string,
    fetchFn?: typeof fetch,
  ): Promise<NormalizedAiResponse>;
  healthCheck(
    model: string,
    apiKey: string,
    timeoutMs: number,
    fetchFn?: typeof fetch,
  ): Promise<{ ok: boolean; latencyMs: number; errorCode?: string }>;
}

export interface AiRequestLogEntry {
  user_id: string;
  request_id?: string | null;
  task_category: TaskCategory;
  provider: ProviderId | "none";
  model: string;
  key_slot_id?: KeySlotId | null;
  status:
    | "success"
    | "failed"
    | "rate_limited"
    | "budget_exceeded"
    | "duplicate"
    | "unavailable";
  error_code?: string | null;
  fallback_used: boolean;
  fallback_from_provider?: ProviderId | null;
  latency_ms: number;
  input_tokens: number;
  output_tokens: number;
  estimated_cost_usd: number;
}

export interface RotationAuditEntry {
  actor_type: "scheduler" | "admin" | "auto_failover";
  actor_id?: string | null;
  provider: ProviderId | "system";
  action:
    | "rotate_slot"
    | "quarantine_slot"
    | "recover_slot"
    | "health_check"
    | "rollback"
    | "emergency_disable"
    | "emergency_enable"
    | "config_updated";
  from_slot?: string | null;
  to_slot?: string | null;
  status: "success" | "failed" | "rolled_back";
  reason: string;
  metadata?: Record<string, unknown>;
}

export interface AiEngineStore {
  getConfig(): Promise<ProviderConfig>;
  getProviderHealth(): Promise<Record<ProviderId, ProviderHealthRecord>>;
  updateProviderHealth(
    provider: ProviderId,
    patch: Partial<ProviderHealthRecord>,
  ): Promise<void>;
  getKeySlots(provider?: ProviderId): Promise<KeySlotRecord[]>;
  updateKeySlot(
    provider: ProviderId,
    slotId: KeySlotId,
    patch: Partial<KeySlotRecord>,
  ): Promise<void>;
  setActiveKeySlot(provider: ProviderId, slotId: KeySlotId): Promise<void>;
  checkRateLimit(userId: string): Promise<boolean>;
  checkQuotaAndBudget(userId: string): Promise<QuotaAndBudgetResult>;
  findDuplicateRequest(
    userId: string,
    requestId: string,
  ): Promise<{ exists: boolean; status?: string }>;
  logRequest(entry: AiRequestLogEntry): Promise<void>;
  logRotationAudit(entry: RotationAuditEntry): Promise<void>;
  acquireRotationLock(
    lockName: string,
    holder: string,
    ttlSeconds: number,
  ): Promise<boolean>;
  releaseRotationLock(lockName: string, holder: string): Promise<void>;
}
