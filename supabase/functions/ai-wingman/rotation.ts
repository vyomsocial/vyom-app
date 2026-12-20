import { geminiAdapter } from "./providers/gemini.ts";
import { openaiAdapter } from "./providers/openai.ts";
import { defaultEnvReader, type EnvReader, resolveSlotSecret } from "./secrets.ts";
import type {
  AiEngineStore,
  KeySlotId,
  KeySlotRecord,
  ProviderAdapter,
  ProviderId,
} from "./types.ts";

const ADAPTERS: Record<ProviderId, ProviderAdapter> = {
  gemini: geminiAdapter,
  openai: openaiAdapter,
};

export interface HealthCheckSummary {
  provider: ProviderId;
  slotId: KeySlotId;
  secretName: string;
  ok: boolean;
  latencyMs: number;
  status: string;
  errorCode?: string;
}

export interface RotationResult {
  provider: ProviderId;
  rotated: boolean;
  rolledBack: boolean;
  fromSlot: KeySlotId | null;
  toSlot: KeySlotId | null;
  reason: string;
}

export async function runProviderHealthChecks(
  store: AiEngineStore,
  opts: {
    actorType?: "scheduler" | "admin";
    actorId?: string | null;
    provider?: ProviderId;
    envReader?: EnvReader;
    fetchFn?: typeof fetch;
    nowFn?: () => number;
  } = {},
): Promise<HealthCheckSummary[]> {
  const envReader = opts.envReader ?? defaultEnvReader;
  const fetchFn = opts.fetchFn ?? fetch;
  const nowFn = opts.nowFn ?? (() => Date.now());
  const config = await store.getConfig();
  const slots = await store.getKeySlots(opts.provider);
  const results: HealthCheckSummary[] = [];

  for (const slot of slots) {
    const adapter = ADAPTERS[slot.provider];
    const model =
      slot.provider === "gemini" ? config.gemini_model : config.openai_model;
    const { secretName, apiKey } = resolveSlotSecret(
      slot.provider,
      slot.slot_id,
      envReader,
    );

    if (!apiKey) {
      await store.updateKeySlot(slot.provider, slot.slot_id, {
        status: "unconfigured",
        is_active: false,
      });
      results.push({
        provider: slot.provider,
        slotId: slot.slot_id,
        secretName,
        ok: false,
        latencyMs: 0,
        status: "unconfigured",
        errorCode: "missing_secret",
      });
      continue;
    }

    const probe = await adapter.healthCheck(
      model,
      apiKey,
      Math.min(config.request_timeout_ms, 10_000),
      fetchFn,
    );
    const nowIso = new Date(nowFn()).toISOString();

    if (probe.ok) {
      const recovered = slot.status === "quarantined" || slot.status === "invalid";
      const nextStatus = slot.is_active ? "active" : "standby";
      await store.updateKeySlot(slot.provider, slot.slot_id, {
        status: nextStatus,
        consecutive_failures: 0,
        quarantined_until: null,
        last_error_code: null,
        last_validated_at: nowIso,
      });
      if (recovered) {
        await store.logRotationAudit({
          actor_type: opts.actorType ?? "scheduler",
          actor_id: opts.actorId ?? null,
          provider: slot.provider,
          action: "recover_slot",
          to_slot: slot.slot_id,
          status: "success",
          reason: "Quarantined slot passed health validation and recovered",
        });
      }
      results.push({
        provider: slot.provider,
        slotId: slot.slot_id,
        secretName,
        ok: true,
        latencyMs: probe.latencyMs,
        status: nextStatus,
      });
    } else {
      const isAuthFailure =
        probe.errorCode === "http_401_auth" ||
        probe.errorCode === "http_403_auth" ||
        probe.errorCode === "http_400_invalid_key";
      const nextStatus = isAuthFailure ? "invalid" : "quarantined";
      await store.updateKeySlot(slot.provider, slot.slot_id, {
        status: nextStatus,
        is_active: false,
        consecutive_failures: slot.consecutive_failures + 1,
        quarantined_until: isAuthFailure
          ? null
          : new Date(nowFn() + 5 * 60_000).toISOString(),
        last_error_code: probe.errorCode ?? "health_check_failed",
      });
      results.push({
        provider: slot.provider,
        slotId: slot.slot_id,
        secretName,
        ok: false,
        latencyMs: probe.latencyMs,
        status: nextStatus,
        errorCode: probe.errorCode,
      });
    }
  }

  // Update provider-level health summary
  const providersToUpdate: ProviderId[] = opts.provider
    ? [opts.provider]
    : ["gemini", "openai"];
  for (const provider of providersToUpdate) {
    const providerResults = results.filter((r) => r.provider === provider);
    const anyOk = providerResults.some((r) => r.ok);
    const avgLatency = providerResults.length
      ? Math.round(
          providerResults.reduce((acc, r) => acc + r.latencyMs, 0) /
            providerResults.length,
        )
      : 0;
    await store.updateProviderHealth(provider, {
      last_health_check_at: new Date(nowFn()).toISOString(),
      last_health_check_ok: anyOk,
      avg_latency_ms: avgLatency || undefined,
      ...(anyOk
        ? {
            circuit_state: "closed",
            consecutive_failures: 0,
            cooldown_until: null,
          }
        : {}),
    });
    await store.logRotationAudit({
      actor_type: opts.actorType ?? "scheduler",
      actor_id: opts.actorId ?? null,
      provider,
      action: "health_check",
      status: anyOk ? "success" : "failed",
      reason: anyOk
        ? "Provider health check passed"
        : "No healthy key slot available during health check",
      metadata: {
        checked_slots: providerResults.map((r) => ({
          slot: r.slotId,
          ok: r.ok,
          status: r.status,
        })),
      },
    });
  }

  return results;
}

export async function rotateProviderKeySlot(
  store: AiEngineStore,
  provider: ProviderId,
  opts: {
    targetSlotId?: KeySlotId;
    actorType?: "scheduler" | "admin";
    actorId?: string | null;
    holder?: string;
    envReader?: EnvReader;
    fetchFn?: typeof fetch;
    nowFn?: () => number;
  } = {},
): Promise<RotationResult> {
  const envReader = opts.envReader ?? defaultEnvReader;
  const fetchFn = opts.fetchFn ?? fetch;
  const nowFn = opts.nowFn ?? (() => Date.now());
  const holder = opts.holder ?? `rotator-${nowFn()}`;
  const lockName = `ai_rotation_${provider}`;

  const acquired = await store.acquireRotationLock(lockName, holder, 60);
  if (!acquired) {
    return {
      provider,
      rotated: false,
      rolledBack: false,
      fromSlot: null,
      toSlot: null,
      reason: "Concurrent rotation already in progress",
    };
  }

  try {
    const config = await store.getConfig();
    const slots = await store.getKeySlots(provider);
    const currentActive = slots.find((s) => s.is_active) ?? null;

    const candidates: KeySlotRecord[] = opts.targetSlotId
      ? slots.filter((s) => s.slot_id === opts.targetSlotId)
      : slots.filter((s) => s.slot_id !== currentActive?.slot_id);

    // Filter to slots that have a configured secret
    const configuredCandidates = candidates.filter(
      (s) => resolveSlotSecret(provider, s.slot_id, envReader).apiKey !== null,
    );

    if (configuredCandidates.length === 0) {
      return {
        provider,
        rotated: false,
        rolledBack: false,
        fromSlot: currentActive?.slot_id ?? null,
        toSlot: null,
        reason: "No configured replacement key slot available",
      };
    }

    const adapter = ADAPTERS[provider];
    const model =
      provider === "gemini" ? config.gemini_model : config.openai_model;

    for (const candidate of configuredCandidates) {
      const { apiKey } = resolveSlotSecret(
        provider,
        candidate.slot_id,
        envReader,
      );
      if (!apiKey) continue;

      // Health-validate replacement BEFORE switching traffic
      const probe = await adapter.healthCheck(
        model,
        apiKey,
        Math.min(config.request_timeout_ms, 10_000),
        fetchFn,
      );

      if (!probe.ok) {
        await store.updateKeySlot(provider, candidate.slot_id, {
          status:
            probe.errorCode === "http_401_auth" ||
            probe.errorCode === "http_403_auth"
              ? "invalid"
              : "quarantined",
          last_error_code: probe.errorCode ?? "validation_failed",
          quarantined_until: new Date(nowFn() + 5 * 60_000).toISOString(),
        });
        await store.logRotationAudit({
          actor_type: opts.actorType ?? "scheduler",
          actor_id: opts.actorId ?? null,
          provider,
          action: "rollback",
          from_slot: currentActive?.slot_id ?? null,
          to_slot: candidate.slot_id,
          status: "rolled_back",
          reason: `Replacement slot failed health validation (${probe.errorCode ?? "error"}); kept active slot`,
        });
        continue;
      }

      // Validation passed: switch active traffic to candidate
      const nowIso = new Date(nowFn()).toISOString();
      await store.setActiveKeySlot(provider, candidate.slot_id);
      await store.updateKeySlot(provider, candidate.slot_id, {
        status: "active",
        is_active: true,
        consecutive_failures: 0,
        quarantined_until: null,
        last_error_code: null,
        last_validated_at: nowIso,
        last_rotated_at: nowIso,
      });
      await store.updateProviderHealth(provider, {
        active_slot_id: candidate.slot_id,
        last_health_check_at: nowIso,
        last_health_check_ok: true,
      });
      await store.logRotationAudit({
        actor_type: opts.actorType ?? "scheduler",
        actor_id: opts.actorId ?? null,
        provider,
        action: "rotate_slot",
        from_slot: currentActive?.slot_id ?? null,
        to_slot: candidate.slot_id,
        status: "success",
        reason: "Validated replacement slot and rotated active traffic",
      });

      return {
        provider,
        rotated: true,
        rolledBack: false,
        fromSlot: currentActive?.slot_id ?? null,
        toSlot: candidate.slot_id,
        reason: "Rotated to validated key slot",
      };
    }

    return {
      provider,
      rotated: false,
      rolledBack: true,
      fromSlot: currentActive?.slot_id ?? null,
      toSlot: null,
      reason: "Replacement validation failed; rolled back to previous slot",
    };
  } finally {
    await store.releaseRotationLock(lockName, holder);
  }
}
