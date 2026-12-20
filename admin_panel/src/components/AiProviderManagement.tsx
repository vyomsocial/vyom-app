"use client";

import React, { useCallback, useEffect, useState } from "react";
import {
  Activity,
  AlertTriangle,
  CheckCircle2,
  Cpu,
  DollarSign,
  KeyRound,
  RefreshCw,
  RotateCw,
  ShieldAlert,
  ShieldCheck,
  Zap,
} from "lucide-react";
import {
  GEMINI_MODELS,
  OPENAI_MODELS,
  VALID_ROUTING_MODES,
} from "../lib/aiAdminHelpers.mjs";
import { validateAdminMutationResponse } from "../lib/adminMutation.mjs";

type AiConfig = {
  routing_mode: string;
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
  per_user_daily_limit_free: number;
  per_user_daily_limit_plus: number;
  per_user_daily_limit_pro: number;
  per_user_daily_limit_elite: number;
  updated_at?: string;
};

type ProviderHealth = {
  provider: "gemini" | "openai";
  circuit_state: "closed" | "open" | "half_open";
  consecutive_failures: number;
  active_slot_id: string;
  avg_latency_ms: number;
  error_rate_pct: number;
  last_error_code: string | null;
  last_success_at: string | null;
  last_health_check_at: string | null;
  last_health_check_ok: boolean | null;
};

type KeySlot = {
  provider: "gemini" | "openai";
  slot_id: string;
  secret_name: string;
  status: string;
  is_active: boolean;
  consecutive_failures: number;
  quarantined_until: string | null;
  last_error_code: string | null;
  last_validated_at: string | null;
  last_used_at: string | null;
  last_rotated_at: string | null;
  total_requests: number;
  total_failures: number;
};

type AuditLog = {
  id: string;
  actor_type: string;
  actor_id: string | null;
  provider: string;
  action: string;
  from_slot: string | null;
  to_slot: string | null;
  status: string;
  reason: string;
  created_at: string;
};

type AiMetrics = {
  window: string;
  totalRequests: number;
  successRatePct: number;
  avgLatencyMs: number;
  totalInputTokens: number;
  totalOutputTokens: number;
  totalCostUsd: number;
  fallbackCount: number;
};

interface Props {
  adminFetch: (input: string, init?: RequestInit) => Promise<Response>;
}

const DEFAULT_CFG: AiConfig = {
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
};

function fmtTime(iso?: string | null): string {
  if (!iso) return "Never";
  try {
    return new Date(iso).toLocaleString();
  } catch {
    return iso;
  }
}

export default function AiProviderManagement({ adminFetch }: Props) {
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [busyAction, setBusyAction] = useState<string | null>(null);
  const [notice, setNotice] = useState<{ type: "ok" | "err"; text: string } | null>(null);

  const [config, setConfig] = useState<AiConfig>(DEFAULT_CFG);
  const [health, setHealth] = useState<ProviderHealth[]>([]);
  const [slots, setSlots] = useState<KeySlot[]>([]);
  const [metrics, setMetrics] = useState<AiMetrics | null>(null);
  const [auditLogs, setAuditLogs] = useState<AuditLog[]>([]);

  const loadAiOverview = useCallback(async () => {
    setLoading(true);
    try {
      const res = await adminFetch("/api/admin?action=ai_overview");
      const json = await res.json();
      if (!res.ok) throw new Error(json.error ?? "Failed to load AI engine status");
      if (json.aiConfig) setConfig((prev) => ({ ...prev, ...json.aiConfig }));
      setHealth(json.aiHealth ?? []);
      setSlots(json.aiKeySlots ?? []);
      setMetrics(json.aiMetrics ?? null);
      setAuditLogs(json.aiAuditLogs ?? []);
    } catch (e) {
      setNotice({
        type: "err",
        text: e instanceof Error ? e.message : "Failed to load AI overview",
      });
    } finally {
      setLoading(false);
    }
  }, [adminFetch]);

  useEffect(() => {
    loadAiOverview();
  }, [loadAiOverview]);

  const saveConfig = async () => {
    if (saving) return;
    setSaving(true);
    setNotice(null);
    try {
      const res = await adminFetch("/api/admin", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action: "update_ai_config", ...config }),
      });
      const json = await res.json().catch(() => ({}));
      const err = validateAdminMutationResponse(res.status, json, "Failed to save AI config");
      if (err) throw new Error(err);
      setNotice({ type: "ok", text: "AI Engine configuration saved." });
      await loadAiOverview();
    } catch (e) {
      setNotice({ type: "err", text: e instanceof Error ? e.message : "Save failed" });
    } finally {
      setSaving(false);
    }
  };

  const runHealthCheck = async (provider?: "gemini" | "openai") => {
    const key = `hc_${provider ?? "all"}`;
    setBusyAction(key);
    setNotice(null);
    try {
      const res = await adminFetch("/api/admin", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action: "ai_health_check", provider }),
      });
      const json = await res.json().catch(() => ({}));
      const err = validateAdminMutationResponse(res.status, json, "Health check failed");
      if (err) throw new Error(err);
      setNotice({
        type: "ok",
        text: `Health check completed (${(json.checks ?? []).filter((c: { ok: boolean }) => c.ok).length} healthy slot(s)).`,
      });
      await loadAiOverview();
    } catch (e) {
      setNotice({ type: "err", text: e instanceof Error ? e.message : "Health check failed" });
    } finally {
      setBusyAction(null);
    }
  };

  const rotateSlot = async (provider: "gemini" | "openai", targetSlotId?: string) => {
    const key = `rot_${provider}_${targetSlotId ?? "next"}`;
    setBusyAction(key);
    setNotice(null);
    try {
      const res = await adminFetch("/api/admin", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action: "ai_rotate_slot", provider, targetSlotId }),
      });
      const json = await res.json().catch(() => ({}));
      const err = validateAdminMutationResponse(res.status, json, "Slot rotation failed");
      if (err) throw new Error(err);
      const first = Array.isArray(json.rotations) ? json.rotations[0] : null;
      setNotice({
        type: first?.rotated ? "ok" : "err",
        text: first?.reason ?? "Rotation finished",
      });
      await loadAiOverview();
    } catch (e) {
      setNotice({ type: "err", text: e instanceof Error ? e.message : "Rotation failed" });
    } finally {
      setBusyAction(null);
    }
  };

  const toggleEmergency = async (provider: "gemini" | "openai", disabled: boolean) => {
    setBusyAction(`em_${provider}`);
    setNotice(null);
    try {
      const res = await adminFetch("/api/admin", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action: "ai_emergency_toggle", provider, disabled }),
      });
      const json = await res.json().catch(() => ({}));
      const err = validateAdminMutationResponse(res.status, json, "Emergency toggle failed");
      if (err) throw new Error(err);
      setNotice({
        type: "ok",
        text: `${provider.toUpperCase()} ${disabled ? "emergency-disabled" : "re-enabled"}.`,
      });
      await loadAiOverview();
    } catch (e) {
      setNotice({ type: "err", text: e instanceof Error ? e.message : "Toggle failed" });
    } finally {
      setBusyAction(null);
    }
  };

  const geminiHealth = health.find((h) => h.provider === "gemini");
  const openaiHealth = health.find((h) => h.provider === "openai");

  return (
    <div className="space-y-6">
      {/* Header Banner */}
      <div
        className="rounded-2xl border p-5 flex flex-wrap items-center justify-between gap-4"
        style={{
          borderColor: "rgba(50, 109, 187, 0.35)",
          background: "linear-gradient(135deg, rgba(50,109,187,0.16), rgba(15,23,42,0.85))",
        }}
      >
        <div className="flex items-center gap-3">
          <div
            className="h-10 w-10 rounded-xl flex items-center justify-center text-white"
            style={{ backgroundColor: "#326DBB" }}
          >
            <Cpu className="h-5 w-5" />
          </div>
          <div>
            <h2 className="text-base font-bold text-white">
              VYOM Smart Multi-Provider AI Engine
            </h2>
            <p className="text-xs text-slate-300">
              Server-side Gemini &amp; OpenAI routing, circuit breakers, key-slot rotation &amp; cost safeguards
            </p>
          </div>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <button
            onClick={() => runHealthCheck()}
            disabled={busyAction !== null}
            className="inline-flex items-center gap-1.5 rounded-xl border border-white/15 bg-slate-800/80 px-3 py-2 text-xs font-semibold text-white hover:bg-slate-700 disabled:opacity-50"
          >
            <RefreshCw className={`h-3.5 w-3.5 ${busyAction === "hc_all" ? "animate-spin" : ""}`} />
            Health Check All
          </button>
          <button
            onClick={saveConfig}
            disabled={saving}
            className="inline-flex items-center gap-1.5 rounded-xl px-4 py-2 text-xs font-bold text-white disabled:opacity-50"
            style={{ backgroundColor: "#326DBB" }}
          >
            {saving ? "Saving..." : "Save Routing & Limits"}
          </button>
        </div>
      </div>

      {notice && (
        <div
          className={`rounded-xl border px-4 py-2.5 text-xs font-medium ${
            notice.type === "ok"
              ? "border-emerald-500/30 bg-emerald-500/10 text-emerald-300"
              : "border-rose-500/30 bg-rose-500/10 text-rose-300"
          }`}
        >
          {notice.text}
        </div>
      )}

      {/* 24h Telemetry KPIs */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-3">
        <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4">
          <div className="flex items-center gap-1.5 text-[11px] text-slate-400">
            <Activity className="h-3.5 w-3.5 text-[#326DBB]" /> 24h Requests
          </div>
          <div className="mt-1 text-xl font-bold text-white">
            {loading ? "—" : metrics?.totalRequests ?? 0}
          </div>
          <div className="text-[11px] text-slate-400">
            Fallbacks: {metrics?.fallbackCount ?? 0}
          </div>
        </div>
        <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4">
          <div className="flex items-center gap-1.5 text-[11px] text-slate-400">
            <ShieldCheck className="h-3.5 w-3.5 text-emerald-400" /> Success Rate
          </div>
          <div className="mt-1 text-xl font-bold text-emerald-400">
            {loading ? "—" : `${metrics?.successRatePct ?? 100}%`}
          </div>
          <div className="text-[11px] text-slate-400">24h window</div>
        </div>
        <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4">
          <div className="flex items-center gap-1.5 text-[11px] text-slate-400">
            <Zap className="h-3.5 w-3.5 text-amber-400" /> Avg Latency
          </div>
          <div className="mt-1 text-xl font-bold text-white">
            {loading ? "—" : `${metrics?.avgLatencyMs ?? 0} ms`}
          </div>
          <div className="text-[11px] text-slate-400">Timeout: {config.request_timeout_ms} ms</div>
        </div>
        <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4">
          <div className="flex items-center gap-1.5 text-[11px] text-slate-400">
            <Cpu className="h-3.5 w-3.5 text-cyan-400" /> 24h Tokens
          </div>
          <div className="mt-1 text-xl font-bold text-white">
            {loading
              ? "—"
              : ((metrics?.totalInputTokens ?? 0) + (metrics?.totalOutputTokens ?? 0)).toLocaleString()}
          </div>
          <div className="text-[11px] text-slate-400">
            In: {(metrics?.totalInputTokens ?? 0).toLocaleString()} · Out:{" "}
            {(metrics?.totalOutputTokens ?? 0).toLocaleString()}
          </div>
        </div>
        <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-4">
          <div className="flex items-center gap-1.5 text-[11px] text-slate-400">
            <DollarSign className="h-3.5 w-3.5 text-emerald-400" /> 24h Est. Cost
          </div>
          <div className="mt-1 text-xl font-bold text-white">
            {loading ? "—" : `$${(metrics?.totalCostUsd ?? 0).toFixed(4)}`}
          </div>
          <div className="text-[11px] text-slate-400">
            Daily cap: ${config.global_daily_budget_usd}
          </div>
        </div>
      </div>

      {/* Provider Health, Circuit Breaker & Emergency Controls */}
      <div className="grid md:grid-cols-2 gap-4">
        {(["gemini", "openai"] as const).map((provider) => {
          const h = provider === "gemini" ? geminiHealth : openaiHealth;
          const isEmergencyDisabled =
            provider === "gemini"
              ? config.emergency_disable_gemini
              : config.emergency_disable_openai;
          const isEnabled =
            provider === "gemini" ? config.gemini_enabled : config.openai_enabled;
          const providerSlots = slots.filter((s) => s.provider === provider);

          return (
            <div
              key={provider}
              className="rounded-2xl border border-white/10 bg-slate-900/70 p-5 space-y-4"
            >
              <div className="flex items-center justify-between">
                <div>
                  <div className="flex items-center gap-2">
                    <span className="text-sm font-bold text-white uppercase">
                      {provider === "gemini" ? "Google Gemini" : "OpenAI"}
                    </span>
                    <span
                      className={`px-2 py-0.5 rounded-full text-[10px] font-bold ${
                        isEmergencyDisabled
                          ? "bg-rose-500/20 text-rose-300"
                          : !isEnabled
                            ? "bg-slate-700 text-slate-300"
                            : h?.circuit_state === "open"
                              ? "bg-amber-500/20 text-amber-300"
                              : "bg-emerald-500/20 text-emerald-300"
                      }`}
                    >
                      {isEmergencyDisabled
                        ? "EMERGENCY DISABLED"
                        : !isEnabled
                          ? "DISABLED"
                          : `CIRCUIT: ${(h?.circuit_state ?? "closed").toUpperCase()}`}
                    </span>
                  </div>
                  <p className="text-[11px] text-slate-400 mt-1">
                    Last health check: {fmtTime(h?.last_health_check_at)} · Avg latency:{" "}
                    {h?.avg_latency_ms ?? 0} ms · Error rate: {h?.error_rate_pct ?? 0}%
                  </p>
                </div>
                <button
                  onClick={() => toggleEmergency(provider, !isEmergencyDisabled)}
                  disabled={busyAction !== null}
                  className={`inline-flex items-center gap-1 px-3 py-1.5 rounded-xl text-xs font-bold ${
                    isEmergencyDisabled
                      ? "bg-emerald-600 text-white hover:bg-emerald-500"
                      : "bg-rose-600/80 text-white hover:bg-rose-600"
                  }`}
                >
                  <ShieldAlert className="h-3.5 w-3.5" />
                  {isEmergencyDisabled ? "Re-enable" : "Emergency Disable"}
                </button>
              </div>

              {/* Model & Enable Controls */}
              <div className="grid grid-cols-2 gap-3 text-xs">
                <div>
                  <label className="block text-[11px] text-slate-400 mb-1">Model</label>
                  <select
                    value={provider === "gemini" ? config.gemini_model : config.openai_model}
                    onChange={(e) =>
                      setConfig((p) =>
                        provider === "gemini"
                          ? { ...p, gemini_model: e.target.value }
                          : { ...p, openai_model: e.target.value },
                      )
                    }
                    className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
                  >
                    {(provider === "gemini" ? GEMINI_MODELS : OPENAI_MODELS).map((m) => (
                      <option key={m} value={m}>
                        {m}
                      </option>
                    ))}
                  </select>
                </div>
                <div>
                  <label className="block text-[11px] text-slate-400 mb-1">Daily Budget (USD)</label>
                  <input
                    type="number"
                    step="0.5"
                    min="0"
                    value={
                      provider === "gemini"
                        ? config.gemini_daily_budget_usd
                        : config.openai_daily_budget_usd
                    }
                    onChange={(e) =>
                      setConfig((p) =>
                        provider === "gemini"
                          ? { ...p, gemini_daily_budget_usd: Number(e.target.value) }
                          : { ...p, openai_daily_budget_usd: Number(e.target.value) },
                      )
                    }
                    className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
                  />
                </div>
              </div>

              {/* Key Slots (Metadata Only — Never Secret Values) */}
              <div className="space-y-2">
                <div className="flex items-center justify-between">
                  <span className="text-xs font-semibold text-slate-300 flex items-center gap-1.5">
                    <KeyRound className="h-3.5 w-3.5 text-[#326DBB]" />
                    Server-Side Key Slots (Secrets Redacted)
                  </span>
                  <div className="flex items-center gap-2">
                    <button
                      onClick={() => runHealthCheck(provider)}
                      disabled={busyAction !== null}
                      className="text-[11px] text-cyan-300 hover:underline disabled:opacity-50"
                    >
                      Check Keys
                    </button>
                    <button
                      onClick={() => rotateSlot(provider)}
                      disabled={busyAction !== null}
                      className="inline-flex items-center gap-1 text-[11px] text-[#6ba4f0] hover:underline disabled:opacity-50"
                    >
                      <RotateCw className="h-3 w-3" /> Rotate Next
                    </button>
                  </div>
                </div>

                <div className="space-y-1.5">
                  {providerSlots.map((slot) => (
                    <div
                      key={slot.slot_id}
                      className="flex items-center justify-between rounded-xl border border-white/10 bg-black/30 px-3 py-2 text-xs"
                    >
                      <div>
                        <div className="flex items-center gap-2">
                          <span className="font-mono font-semibold text-white">
                            {slot.secret_name}
                          </span>
                          {slot.is_active && (
                            <span className="px-1.5 py-0.5 rounded bg-[#326DBB]/30 text-[#8bb9f7] text-[10px] font-bold">
                              ACTIVE
                            </span>
                          )}
                          <span
                            className={`px-1.5 py-0.5 rounded text-[10px] font-bold ${
                              slot.status === "active"
                                ? "bg-emerald-500/20 text-emerald-300"
                                : slot.status === "standby"
                                  ? "bg-slate-700 text-slate-300"
                                  : slot.status === "quarantined"
                                    ? "bg-amber-500/20 text-amber-300"
                                    : "bg-rose-500/20 text-rose-300"
                            }`}
                          >
                            {slot.status.toUpperCase()}
                          </span>
                        </div>
                        <div className="text-[10px] text-slate-400 mt-0.5">
                          Req: {slot.total_requests} · Fail: {slot.total_failures} · Validated:{" "}
                          {fmtTime(slot.last_validated_at)}
                        </div>
                      </div>
                      {!slot.is_active && slot.status !== "unconfigured" && (
                        <button
                          onClick={() => rotateSlot(provider, slot.slot_id)}
                          disabled={busyAction !== null}
                          className="px-2.5 py-1 rounded-lg border border-white/15 bg-slate-800 text-[11px] text-white hover:bg-slate-700"
                        >
                          Activate
                        </button>
                      )}
                    </div>
                  ))}
                </div>
              </div>
            </div>
          );
        })}
      </div>

      {/* Routing Policy, Rotation & Cost/Abuse Safeguards */}
      <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-5 space-y-4">
        <h3 className="text-sm font-bold text-white">
          Smart Routing, Rotation &amp; Usage Safeguards
        </h3>
        <div className="grid md:grid-cols-4 gap-3 text-xs">
          <div>
            <label className="block text-[11px] text-slate-400 mb-1">Routing Mode</label>
            <select
              value={config.routing_mode}
              onChange={(e) => setConfig((p) => ({ ...p, routing_mode: e.target.value }))}
              className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
            >
              {VALID_ROUTING_MODES.map((m) => (
                <option key={m} value={m}>
                  {m.replaceAll("_", " ").toUpperCase()}
                </option>
              ))}
            </select>
          </div>
          <div>
            <label className="block text-[11px] text-slate-400 mb-1">
              Auto Key Rotation
            </label>
            <select
              value={config.auto_rotation_enabled ? "enabled" : "disabled"}
              onChange={(e) =>
                setConfig((p) => ({ ...p, auto_rotation_enabled: e.target.value === "enabled" }))
              }
              className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
            >
              <option value="enabled">Enabled</option>
              <option value="disabled">Disabled</option>
            </select>
          </div>
          <div>
            <label className="block text-[11px] text-slate-400 mb-1">
              Rotation Interval (min)
            </label>
            <input
              type="number"
              min="5"
              max="10080"
              value={config.rotation_interval_minutes}
              onChange={(e) =>
                setConfig((p) => ({ ...p, rotation_interval_minutes: Number(e.target.value) }))
              }
              className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
            />
          </div>
          <div>
            <label className="block text-[11px] text-slate-400 mb-1">
              Request Timeout (ms)
            </label>
            <input
              type="number"
              min="2000"
              max="60000"
              value={config.request_timeout_ms}
              onChange={(e) =>
                setConfig((p) => ({ ...p, request_timeout_ms: Number(e.target.value) }))
              }
              className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
            />
          </div>
        </div>

        <div className="grid grid-cols-2 md:grid-cols-4 gap-3 text-xs">
          <div>
            <label className="block text-[11px] text-slate-400 mb-1">Max Input Tokens</label>
            <input
              type="number"
              value={config.max_input_tokens}
              onChange={(e) =>
                setConfig((p) => ({ ...p, max_input_tokens: Number(e.target.value) }))
              }
              className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
            />
          </div>
          <div>
            <label className="block text-[11px] text-slate-400 mb-1">Max Output Tokens</label>
            <input
              type="number"
              value={config.max_output_tokens}
              onChange={(e) =>
                setConfig((p) => ({ ...p, max_output_tokens: Number(e.target.value) }))
              }
              className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
            />
          </div>
          <div>
            <label className="block text-[11px] text-slate-400 mb-1">Global Daily Budget ($)</label>
            <input
              type="number"
              step="1"
              value={config.global_daily_budget_usd}
              onChange={(e) =>
                setConfig((p) => ({ ...p, global_daily_budget_usd: Number(e.target.value) }))
              }
              className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
            />
          </div>
          <div>
            <label className="block text-[11px] text-slate-400 mb-1">Global Monthly Budget ($)</label>
            <input
              type="number"
              step="5"
              value={config.global_monthly_budget_usd}
              onChange={(e) =>
                setConfig((p) => ({ ...p, global_monthly_budget_usd: Number(e.target.value) }))
              }
              className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
            />
          </div>
        </div>

        <div className="grid grid-cols-2 md:grid-cols-4 gap-3 text-xs">
          <div>
            <label className="block text-[11px] text-slate-400 mb-1">Free Daily Limit</label>
            <input
              type="number"
              value={config.per_user_daily_limit_free}
              onChange={(e) =>
                setConfig((p) => ({ ...p, per_user_daily_limit_free: Number(e.target.value) }))
              }
              className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
            />
          </div>
          <div>
            <label className="block text-[11px] text-slate-400 mb-1">Plus Daily Limit</label>
            <input
              type="number"
              value={config.per_user_daily_limit_plus}
              onChange={(e) =>
                setConfig((p) => ({ ...p, per_user_daily_limit_plus: Number(e.target.value) }))
              }
              className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
            />
          </div>
          <div>
            <label className="block text-[11px] text-slate-400 mb-1">Pro Daily Limit</label>
            <input
              type="number"
              value={config.per_user_daily_limit_pro}
              onChange={(e) =>
                setConfig((p) => ({ ...p, per_user_daily_limit_pro: Number(e.target.value) }))
              }
              className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
            />
          </div>
          <div>
            <label className="block text-[11px] text-slate-400 mb-1">Elite Daily Limit</label>
            <input
              type="number"
              value={config.per_user_daily_limit_elite}
              onChange={(e) =>
                setConfig((p) => ({ ...p, per_user_daily_limit_elite: Number(e.target.value) }))
              }
              className="w-full rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
            />
          </div>
        </div>
      </div>

      {/* Audit History */}
      <div className="rounded-2xl border border-white/10 bg-slate-900/70 p-5 space-y-3">
        <h3 className="text-sm font-bold text-white">
          AI Rotation &amp; Provider Audit History
        </h3>
        {auditLogs.length === 0 ? (
          <p className="text-xs text-slate-400">No rotation or configuration audit events yet.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead className="text-[11px] text-slate-400 border-b border-white/10">
                <tr>
                  <th className="py-2 pr-3">Time</th>
                  <th className="py-2 pr-3">Actor</th>
                  <th className="py-2 pr-3">Provider</th>
                  <th className="py-2 pr-3">Action</th>
                  <th className="py-2 pr-3">Slots</th>
                  <th className="py-2 pr-3">Status</th>
                  <th className="py-2">Reason</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-white/5 text-slate-300">
                {auditLogs.map((log) => (
                  <tr key={log.id}>
                    <td className="py-2 pr-3 whitespace-nowrap text-[11px] text-slate-400">
                      {fmtTime(log.created_at)}
                    </td>
                    <td className="py-2 pr-3">{log.actor_type}</td>
                    <td className="py-2 pr-3 uppercase font-semibold">{log.provider}</td>
                    <td className="py-2 pr-3 font-mono">{log.action}</td>
                    <td className="py-2 pr-3 font-mono">
                      {log.from_slot || log.to_slot
                        ? `${log.from_slot ?? "—"} → ${log.to_slot ?? "—"}`
                        : "—"}
                    </td>
                    <td className="py-2 pr-3">
                      <span
                        className={`inline-flex items-center gap-1 ${
                          log.status === "success"
                            ? "text-emerald-300"
                            : log.status === "rolled_back"
                              ? "text-amber-300"
                              : "text-rose-300"
                        }`}
                      >
                        {log.status === "success" ? (
                          <CheckCircle2 className="h-3 w-3" />
                        ) : (
                          <AlertTriangle className="h-3 w-3" />
                        )}
                        {log.status}
                      </span>
                    </td>
                    <td className="py-2 text-slate-300">{log.reason}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  );
}
