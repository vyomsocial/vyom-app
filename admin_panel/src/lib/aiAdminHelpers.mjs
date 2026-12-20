export const VALID_ROUTING_MODES = [
  "smart",
  "gemini_preferred",
  "openai_preferred",
  "auto_fallback",
];

export const GEMINI_MODELS = [
  "gemini-2.5-flash",
  "gemini-2.5-flash-lite",
  "gemini-2.0-flash",
  "gemini-2.5-pro",
];

export const OPENAI_MODELS = [
  "gpt-4o-mini",
  "gpt-4.1-mini",
  "gpt-4.1-nano",
  "gpt-4o",
];

function clampInt(val, fallback, min, max) {
  const n = Number(val);
  if (!Number.isFinite(n)) return fallback;
  return Math.max(min, Math.min(max, Math.round(n)));
}

function clampFloat(val, fallback, min, max) {
  const n = Number(val);
  if (!Number.isFinite(n)) return fallback;
  return Math.max(min, Math.min(max, Number(n.toFixed(4))));
}

/**
 * Sanitizes Admin AI configuration updates.
 * Strictly strips any raw `api_key` or secret fields so keys are never persisted in DB.
 */
export function sanitizeAiConfigPayload(body) {
  const routingMode = VALID_ROUTING_MODES.includes(String(body?.routing_mode ?? ""))
    ? String(body.routing_mode)
    : "smart";

  const geminiModel = GEMINI_MODELS.includes(String(body?.gemini_model ?? ""))
    ? String(body.gemini_model)
    : "gemini-2.5-flash";

  const openaiModel = OPENAI_MODELS.includes(String(body?.openai_model ?? ""))
    ? String(body.openai_model)
    : "gpt-4o-mini";

  return {
    id: "active",
    provider: routingMode === "openai_preferred" ? "openai" : "gemini",
    model: routingMode === "openai_preferred" ? openaiModel : geminiModel,
    base_url: "",
    api_key: "", // Never store raw keys in DB
    routing_mode: routingMode,
    gemini_model: geminiModel,
    openai_model: openaiModel,
    gemini_enabled: body?.gemini_enabled !== false,
    openai_enabled: body?.openai_enabled !== false,
    emergency_disable_gemini: Boolean(body?.emergency_disable_gemini),
    emergency_disable_openai: Boolean(body?.emergency_disable_openai),
    auto_rotation_enabled: body?.auto_rotation_enabled !== false,
    rotation_interval_minutes: clampInt(body?.rotation_interval_minutes, 360, 5, 10080),
    max_input_tokens: clampInt(body?.max_input_tokens, 1500, 100, 16000),
    max_output_tokens: clampInt(body?.max_output_tokens, 400, 50, 4000),
    request_timeout_ms: clampInt(body?.request_timeout_ms, 15000, 2000, 60000),
    global_daily_budget_usd: clampFloat(body?.global_daily_budget_usd, 25, 0, 10000),
    global_monthly_budget_usd: clampFloat(body?.global_monthly_budget_usd, 500, 0, 100000),
    gemini_daily_budget_usd: clampFloat(body?.gemini_daily_budget_usd, 15, 0, 10000),
    openai_daily_budget_usd: clampFloat(body?.openai_daily_budget_usd, 15, 0, 10000),
    per_user_daily_limit_free: clampInt(body?.per_user_daily_limit_free, 15, 0, 10000),
    per_user_daily_limit_plus: clampInt(body?.per_user_daily_limit_plus, 60, 0, 10000),
    per_user_daily_limit_pro: clampInt(body?.per_user_daily_limit_pro, 150, 0, 10000),
    per_user_daily_limit_elite: clampInt(body?.per_user_daily_limit_elite, 500, 0, 10000),
    updated_at: new Date().toISOString(),
  };
}

/**
 * Strips any secret fields from key slot rows before returning to Admin UI.
 */
export function sanitizeKeySlotRows(rows) {
  if (!Array.isArray(rows)) return [];
  return rows.map((row) => ({
    provider: row.provider,
    slot_id: row.slot_id,
    secret_name: row.secret_name,
    status: row.status,
    is_active: Boolean(row.is_active),
    consecutive_failures: Number(row.consecutive_failures ?? 0),
    quarantined_until: row.quarantined_until ?? null,
    last_error_code: row.last_error_code ?? null,
    last_validated_at: row.last_validated_at ?? null,
    last_used_at: row.last_used_at ?? null,
    last_rotated_at: row.last_rotated_at ?? null,
    total_requests: Number(row.total_requests ?? 0),
    total_failures: Number(row.total_failures ?? 0),
  }));
}
