import { geminiAdapter } from "./providers/gemini.ts";
import { openaiAdapter } from "./providers/openai.ts";
import { ProviderAdapterError } from "./providers/base.ts";
import { defaultEnvReader, type EnvReader, resolveSlotSecret } from "./secrets.ts";
import type {
  AiEngineStore,
  KeySlotId,
  KeySlotRecord,
  NormalizedAiResponse,
  ProviderAdapter,
  ProviderConfig,
  ProviderHealthRecord,
  ProviderId,
  QuotaAndBudgetResult,
  TaskCategory,
} from "./types.ts";

const ADAPTERS: Record<ProviderId, ProviderAdapter> = {
  gemini: geminiAdapter,
  openai: openaiAdapter,
};

const CIRCUIT_FAILURE_THRESHOLD = 3;
const CIRCUIT_COOLDOWN_MS = 60_000;
const RATE_LIMIT_QUARANTINE_MS = 5 * 60_000;
const MAX_SAME_KEY_RETRIES = 1;
const MAX_SLOT_SWITCHES_PER_PROVIDER = 2;

export interface RouterExecutionOptions {
  store: AiEngineStore;
  config: ProviderConfig;
  quota: QuotaAndBudgetResult;
  prompt: string;
  systemContext: string;
  taskCategory: TaskCategory;
  envReader?: EnvReader;
  fetchFn?: typeof fetch;
  sleepFn?: (ms: number) => Promise<void>;
  nowFn?: () => number;
}

export interface RouterExecutionResult {
  response: NormalizedAiResponse;
  keySlotId: KeySlotId;
  fallbackUsed: boolean;
  fallbackFromProvider: ProviderId | null;
}

export class AllProvidersUnavailableError extends Error {
  readonly code: string;
  constructor(code: string, message: string) {
    super(message);
    this.name = "AllProvidersUnavailableError";
    this.code = code;
  }
}

function defaultSleep(ms: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function computeBackoffMs(attempt: number): number {
  const base = 200 * Math.pow(2, attempt);
  const jitter = Math.floor(Math.random() * 120);
  return Math.min(1200, base + jitter);
}

function isSlotUsable(slot: KeySlotRecord, nowMs: number): boolean {
  if (slot.status === "invalid" || slot.status === "unconfigured") {
    return false;
  }
  if (slot.status === "quarantined") {
    if (!slot.quarantined_until) return false;
    return Date.parse(slot.quarantined_until) <= nowMs;
  }
  return true;
}

function getConfiguredUsableSlots(
  provider: ProviderId,
  slots: KeySlotRecord[],
  activeSlotId: KeySlotId,
  envReader: EnvReader,
  nowMs: number,
): Array<{ slot: KeySlotRecord; apiKey: string }> {
  const providerSlots = slots.filter((s) => s.provider === provider);
  const usable: Array<{ slot: KeySlotRecord; apiKey: string }> = [];

  for (const slot of providerSlots) {
    if (!isSlotUsable(slot, nowMs)) continue;
    const { apiKey } = resolveSlotSecret(provider, slot.slot_id, envReader);
    if (!apiKey) continue;
    usable.push({ slot, apiKey });
  }

  usable.sort((a, b) => {
    if (a.slot.slot_id === activeSlotId) return -1;
    if (b.slot.slot_id === activeSlotId) return 1;
    if (a.slot.is_active && !b.slot.is_active) return -1;
    if (!a.slot.is_active && b.slot.is_active) return 1;
    if (a.slot.status === "standby" && b.slot.status === "quarantined") return -1;
    if (a.slot.status === "quarantined" && b.slot.status === "standby") return 1;
    return a.slot.slot_id.localeCompare(b.slot.slot_id);
  });

  return usable;
}

export function isProviderCircuitEligible(
  health: ProviderHealthRecord,
  nowMs: number,
): boolean {
  if (health.circuit_state !== "open") return true;
  if (!health.cooldown_until) return false;
  return Date.parse(health.cooldown_until) <= nowMs;
}

export function scoreProviderForTask(
  provider: ProviderId,
  taskCategory: TaskCategory,
  config: ProviderConfig,
  health: ProviderHealthRecord,
  nowMs: number,
): number {
  const adapter = ADAPTERS[provider];
  const configuredModel =
    provider === "gemini" ? config.gemini_model : config.openai_model;
  const model = adapter.getDefaultModel(taskCategory, configuredModel);
  const estCostPer1k = adapter.estimateCostUsd(model, 500, 250);

  let score = 100;

  // Success rate weight
  score -= Math.min(50, Number(health.error_rate_pct ?? 0) * 0.8);

  // Latency penalty (0..25 pts)
  const latency = Math.max(0, Number(health.avg_latency_ms ?? 0));
  score -= Math.min(25, latency / 200);

  // Cost efficiency bonus/penalty (prefer lower cost for routine tasks)
  score -= Math.min(20, estCostPer1k * 1000);

  // Half-open probe penalty so healthy closed circuits win
  if (
    health.circuit_state === "open" &&
    health.cooldown_until &&
    Date.parse(health.cooldown_until) <= nowMs
  ) {
    score -= 15;
  } else if (health.circuit_state === "half_open") {
    score -= 10;
  }

  // Mild task affinity
  if (
    provider === "gemini" &&
    (taskCategory === "wingman_chat" ||
      taskCategory === "icebreaker" ||
      taskCategory === "date_plan")
  ) {
    score += 6;
  } else if (
    provider === "openai" &&
    (taskCategory === "bio_rewrite" || taskCategory === "compatibility_insight")
  ) {
    score += 6;
  }

  return score;
}

export function selectProviderOrder(
  config: ProviderConfig,
  healthMap: Record<ProviderId, ProviderHealthRecord>,
  slots: KeySlotRecord[],
  quota: QuotaAndBudgetResult,
  taskCategory: TaskCategory,
  envReader: EnvReader,
  nowMs: number,
): ProviderId[] {
  const candidates: ProviderId[] = ["gemini", "openai"];
  const eligible = candidates.filter((provider) => {
    const enabled =
      provider === "gemini"
        ? config.gemini_enabled && !config.emergency_disable_gemini
        : config.openai_enabled && !config.emergency_disable_openai;
    if (!enabled) return false;

    const budgetExceeded =
      provider === "gemini"
        ? quota.gemini_budget_exceeded === true
        : quota.openai_budget_exceeded === true;
    if (budgetExceeded) return false;

    const health = healthMap[provider];
    if (!isProviderCircuitEligible(health, nowMs)) return false;

    const usableSlots = getConfiguredUsableSlots(
      provider,
      slots,
      health.active_slot_id,
      envReader,
      nowMs,
    );
    return usableSlots.length > 0;
  });

  if (eligible.length <= 1) return eligible;

  if (config.routing_mode === "gemini_preferred") {
    return eligible.includes("gemini") ? ["gemini", "openai"] : eligible;
  }
  if (config.routing_mode === "openai_preferred") {
    return eligible.includes("openai") ? ["openai", "gemini"] : eligible;
  }
  if (config.routing_mode === "auto_fallback") {
    return eligible.includes("gemini") ? ["gemini", "openai"] : eligible;
  }

  // Smart routing: rank by composite score
  return [...eligible].sort((a, b) => {
    const scoreA = scoreProviderForTask(
      a,
      taskCategory,
      config,
      healthMap[a],
      nowMs,
    );
    const scoreB = scoreProviderForTask(
      b,
      taskCategory,
      config,
      healthMap[b],
      nowMs,
    );
    return scoreB - scoreA;
  });
}

export async function routeAndExecuteAiRequest(
  opts: RouterExecutionOptions,
): Promise<RouterExecutionResult> {
  const envReader = opts.envReader ?? defaultEnvReader;
  const fetchFn = opts.fetchFn ?? fetch;
  const sleepFn = opts.sleepFn ?? defaultSleep;
  const nowFn = opts.nowFn ?? (() => Date.now());
  const nowMs = nowFn();

  const [healthMap, slots] = await Promise.all([
    opts.store.getProviderHealth(),
    opts.store.getKeySlots(),
  ]);

  const orderedProviders = selectProviderOrder(
    opts.config,
    healthMap,
    slots,
    opts.quota,
    opts.taskCategory,
    envReader,
    nowMs,
  );

  if (orderedProviders.length === 0) {
    throw new AllProvidersUnavailableError(
      "all_providers_unavailable",
      "All AI providers are currently unavailable or disabled.",
    );
  }

  const primaryProvider = orderedProviders[0];
  let lastErrorCode = "provider_unavailable";

  for (let pIdx = 0; pIdx < orderedProviders.length; pIdx++) {
    const provider = orderedProviders[pIdx];
    const adapter = ADAPTERS[provider];
    const health = healthMap[provider];
    const configuredModel =
      provider === "gemini"
        ? opts.config.gemini_model
        : opts.config.openai_model;
    const model = adapter.getDefaultModel(opts.taskCategory, configuredModel);

    const usableSlots = getConfiguredUsableSlots(
      provider,
      slots,
      health.active_slot_id,
      envReader,
      nowFn(),
    );

    let providerSucceeded = false;
    let slotAttempts = 0;

    for (const { slot, apiKey } of usableSlots) {
      if (slotAttempts >= MAX_SLOT_SWITCHES_PER_PROVIDER) break;
      slotAttempts++;

      let sameKeyAttempt = 0;
      while (sameKeyAttempt <= MAX_SAME_KEY_RETRIES) {
        try {
          const response = await adapter.generate(
            {
              systemContext: opts.systemContext,
              prompt: opts.prompt,
              taskCategory: opts.taskCategory,
              model,
              maxOutputTokens: opts.config.max_output_tokens,
              temperature: 0.75,
              timeoutMs: opts.config.request_timeout_ms,
            },
            apiKey,
            fetchFn,
          );

          // Record success on slot & provider health
          const prevAvg = health.avg_latency_ms || response.latencyMs;
          const nextAvg = Math.round(prevAvg * 0.7 + response.latencyMs * 0.3);
          const nextErrRate = Math.max(0, Number(health.error_rate_pct ?? 0) * 0.8);

          await Promise.all([
            opts.store.updateProviderHealth(provider, {
              circuit_state: "closed",
              consecutive_failures: 0,
              circuit_opened_at: null,
              cooldown_until: null,
              active_slot_id: slot.slot_id,
              avg_latency_ms: nextAvg,
              error_rate_pct: Number(nextErrRate.toFixed(2)),
              last_error_code: null,
              last_success_at: new Date(nowFn()).toISOString(),
            }),
            opts.store.updateKeySlot(provider, slot.slot_id, {
              status: "active",
              is_active: true,
              consecutive_failures: 0,
              quarantined_until: null,
              last_error_code: null,
              last_used_at: new Date(nowFn()).toISOString(),
              last_validated_at: new Date(nowFn()).toISOString(),
              total_requests: slot.total_requests + 1,
            }),
          ]);

          if (slot.slot_id !== health.active_slot_id) {
            await opts.store.setActiveKeySlot(provider, slot.slot_id);
            await opts.store.logRotationAudit({
              actor_type: "auto_failover",
              provider,
              action: "rotate_slot",
              from_slot: health.active_slot_id,
              to_slot: slot.slot_id,
              status: "success",
              reason: "Auto-rotated to healthy key slot after failure",
            });
          }

          providerSucceeded = true;
          return {
            response,
            keySlotId: slot.slot_id,
            fallbackUsed: pIdx > 0,
            fallbackFromProvider: pIdx > 0 ? primaryProvider : null,
          };
        } catch (err) {
          const detail =
            err instanceof ProviderAdapterError
              ? err.detail
              : {
                  kind: "server_error" as const,
                  code: "unknown_provider_error",
                  message: "Provider error",
                  retryableSameKey: false,
                  quarantineKey: false,
                  permanentInvalidKey: false,
                };
          lastErrorCode = detail.code;

          // Permanent invalid key or rate limit -> quarantine/invalidate slot and rotate
          if (detail.permanentInvalidKey || detail.quarantineKey) {
            const quarantineUntil = detail.permanentInvalidKey
              ? null
              : new Date(nowFn() + RATE_LIMIT_QUARANTINE_MS).toISOString();
            await opts.store.updateKeySlot(provider, slot.slot_id, {
              status: detail.permanentInvalidKey ? "invalid" : "quarantined",
              is_active: false,
              consecutive_failures: slot.consecutive_failures + 1,
              quarantined_until: quarantineUntil,
              last_error_code: detail.code,
              total_requests: slot.total_requests + 1,
              total_failures: slot.total_failures + 1,
            });
            await opts.store.logRotationAudit({
              actor_type: "auto_failover",
              provider,
              action: "quarantine_slot",
              from_slot: slot.slot_id,
              status: "success",
              reason: detail.permanentInvalidKey
                ? `Marked slot invalid (${detail.code})`
                : `Quarantined slot (${detail.code})`,
            });
            break; // try next slot
          }

          // Invalid request (bad params/model) -> do not retry same key
          if (!detail.retryableSameKey || sameKeyAttempt >= MAX_SAME_KEY_RETRIES) {
            await opts.store.updateKeySlot(provider, slot.slot_id, {
              consecutive_failures: slot.consecutive_failures + 1,
              last_error_code: detail.code,
              total_requests: slot.total_requests + 1,
              total_failures: slot.total_failures + 1,
            });
            break;
          }

          // Exponential backoff with jitter before retrying same key (timeout / 5xx)
          await sleepFn(computeBackoffMs(sameKeyAttempt));
          sameKeyAttempt++;
        }
      }
    }

    if (!providerSucceeded) {
      const nextFailures = health.consecutive_failures + 1;
      const shouldOpenCircuit = nextFailures >= CIRCUIT_FAILURE_THRESHOLD;
      const nextErrRate = Math.min(
        100,
        Number(health.error_rate_pct ?? 0) * 0.7 + 30,
      );
      await opts.store.updateProviderHealth(provider, {
        circuit_state: shouldOpenCircuit ? "open" : health.circuit_state,
        consecutive_failures: nextFailures,
        circuit_opened_at: shouldOpenCircuit
          ? new Date(nowFn()).toISOString()
          : health.circuit_opened_at,
        cooldown_until: shouldOpenCircuit
          ? new Date(nowFn() + CIRCUIT_COOLDOWN_MS).toISOString()
          : health.cooldown_until,
        error_rate_pct: Number(nextErrRate.toFixed(2)),
        last_error_code: lastErrorCode,
      });
    }
  }

  throw new AllProvidersUnavailableError(
    lastErrorCode,
    "All eligible AI providers failed to complete the request.",
  );
}
