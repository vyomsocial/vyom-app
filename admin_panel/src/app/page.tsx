"use client";

import React, { useCallback, useEffect, useMemo, useState } from "react";
import { AnimatePresence, motion } from "framer-motion";
import { DiscoverCustomizer } from "../components/DiscoverCustomizer";
import {
  Activity,
  CheckCircle2,
  Crown,
  Globe,
  MessageSquare,
  PhoneCall,
  RefreshCw,
  Search,
  ShieldAlert,
  Sliders,
  Smartphone,
  Sparkles,
  Users,
  X,
} from "lucide-react";
import {
  Area,
  AreaChart,
  Bar,
  BarChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { getSupabaseBrowserClient } from "../lib/supabaseBrowser";
import { validateAdminMutationResponse } from "../lib/adminMutation.mjs";

const WINDOWS = [
  { id: "today", label: "Today" },
  { id: "yesterday", label: "Yesterday" },
  { id: "7d", label: "7 Days" },
  { id: "30d", label: "30 Days" },
  { id: "90d", label: "90 Days" },
  { id: "6m", label: "6 Months" },
  { id: "1y", label: "1 Year" },
];

type RemoteConfigRow = {
  key: string;
  enabled: boolean;
  value_text: string;
  description?: string;
};

type UserRow = {
  id: string;
  full_name?: string;
  username?: string;
  email?: string;
  city?: string;
  location?: string;
  gender?: string;
  age?: number;
  is_verified?: boolean;
  is_official?: boolean;
  is_premium?: boolean;
  is_suspended?: boolean;
  created_at?: string;
  last_active_at?: string;
  barg_username?: string;
};

type ClaimRow = {
  id: string;
  claimant_user_id: string;
  target_profile_id?: string;
  barg_username: string;
  verification_method: string;
  verification_handle: string;
  proof_note: string;
  status: string;
  created_at: string;
};

type AiConfigState = {
  provider: string;
  model: string;
  base_url: string;
  has_api_key?: boolean;
  api_key_masked?: string;
};

type SupportTicketRow = {
  id: string;
  ticket_number?: string;
  user_id: string;
  subject: string;
  category: string;
  account_context?: string;
  age_band?: string;
  message?: string;
  priority: string;
  status: string;
  attachment_urls?: string[];
  created_at: string;
  updated_at: string;
};

type SupportMessageRow = {
  id: string;
  sender_id?: string;
  sender_type: "member" | "admin";
  message: string;
  attachment_url?: string;
  is_internal_note: boolean;
  created_at: string;
};

type SupportEventRow = {
  id: string;
  actor_id?: string;
  event_type: string;
  old_value?: string;
  new_value?: string;
  created_at: string;
};

export default function VyomCommandCenter() {
  const [authReady, setAuthReady] = useState(false);
  const [accessToken, setAccessToken] = useState<string | null>(null);
  const [authError, setAuthError] = useState<string | null>(null);
  const [loginEmail, setLoginEmail] = useState("");
  const [loginPassword, setLoginPassword] = useState("");
  const [loginBusy, setLoginBusy] = useState(false);
  const [windowKey, setWindowKey] = useState("7d");
  const [tab, setTab] = useState<"analytics" | "users" | "claims" | "support" | "controls">("analytics");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [analytics, setAnalytics] = useState<Record<string, unknown> | null>(null);
  const [remoteConfig, setRemoteConfig] = useState<RemoteConfigRow[]>([]);
  const [users, setUsers] = useState<UserRow[]>([]);
  const [claims, setClaims] = useState<ClaimRow[]>([]);
  const [aiConfig, setAiConfig] = useState<AiConfigState>({
    provider: "gemini",
    model: "gemini-2.0-flash",
    base_url: "",
  });
  const [aiApiKeyInput, setAiApiKeyInput] = useState("");
  const [savingAi, setSavingAi] = useState(false);
  const [busyConfigKeys, setBusyConfigKeys] = useState<Set<string>>(new Set());
  const [busyUserFlags, setBusyUserFlags] = useState<Set<string>>(new Set());
  const [busyClaimIds, setBusyClaimIds] = useState<Set<string>>(new Set());
  const [search, setSearch] = useState("");
  const [selectedUserId, setSelectedUserId] = useState<string | null>(null);
  const [dossier, setDossier] = useState<Record<string, unknown> | null>(null);
  const [dossierLoading, setDossierLoading] = useState(false);
  const [supportTickets, setSupportTickets] = useState<SupportTicketRow[]>([]);
  const [supportStatusFilter, setSupportStatusFilter] = useState("");
  const [supportSearch, setSupportSearch] = useState("");
  const [supportLoading, setSupportLoading] = useState(false);
  const [selectedTicketId, setSelectedTicketId] = useState<string | null>(null);
  const [selectedTicket, setSelectedTicket] = useState<SupportTicketRow | null>(null);
  const [supportMessages, setSupportMessages] = useState<SupportMessageRow[]>([]);
  const [supportEvents, setSupportEvents] = useState<SupportEventRow[]>([]);
  const [supportReply, setSupportReply] = useState("");
  const [supportNote, setSupportNote] = useState("");

  useEffect(() => {
    let active = true;
    let unsubscribe = () => {};
    try {
      const client = getSupabaseBrowserClient();
      const { data } = client.auth.onAuthStateChange((_event, session) => {
        if (!active) return;
        setAccessToken(session?.access_token ?? null);
        setAuthReady(true);
        if (session) setAuthError(null);
      });
      unsubscribe = () => data.subscription.unsubscribe();
      void client.auth.getSession().then(({ data: sessionData, error: sessionError }) => {
        if (!active) return;
        setAccessToken(sessionData.session?.access_token ?? null);
        setAuthReady(true);
        if (sessionError) setAuthError("Could not restore the admin session. Sign in again.");
      });
    } catch {
      setAuthError("Admin sign-in is not configured.");
      setAuthReady(true);
    }
    return () => {
      active = false;
      unsubscribe();
    };
  }, []);

  const adminFetch = useCallback(
    (input: RequestInfo | URL, init: RequestInit = {}) => {
      const headers = new Headers(init.headers);
      if (accessToken) headers.set("Authorization", `Bearer ${accessToken}`);
      return fetch(input, { ...init, headers, cache: "no-store" });
    },
    [accessToken],
  );

  const signIn = async (event: React.FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    setLoginBusy(true);
    setAuthError(null);
    try {
      const { data, error: signInError } = await getSupabaseBrowserClient().auth
          .signInWithPassword({ email: loginEmail.trim(), password: loginPassword });
      if (signInError || !data.session) {
        setAuthError("Sign-in failed. Check the account and password.");
        return;
      }
      setAccessToken(data.session.access_token);
      setLoginPassword("");
    } catch {
      setAuthError("Could not sign in. Check the admin panel configuration.");
    } finally {
      setLoginBusy(false);
    }
  };

  const signOut = async () => {
    try {
      await getSupabaseBrowserClient().auth.signOut();
    } finally {
      setAccessToken(null);
    }
  };

  const loadData = useCallback(async (w: string) => {
    setLoading(true);
    setError(null);
    try {
      const res = await adminFetch(`/api/admin?action=overview&window=${w}`);
      const json = await res.json();
      if (!res.ok) throw new Error(json.error ?? "Failed to load admin data");
      setAnalytics(json.analytics ?? null);
      setRemoteConfig(json.remoteConfig ?? []);
      setUsers(json.users ?? []);
      setClaims(json.claims ?? []);
      if (json.aiConfig) setAiConfig(json.aiConfig);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to connect");
    } finally {
      setLoading(false);
    }
  }, [adminFetch]);

  useEffect(() => {
    if (authReady && accessToken) void loadData(windowKey);
    else if (authReady) setLoading(false);
  }, [authReady, accessToken, windowKey, loadData]);

  const openDossier = async (userId: string) => {
    setSelectedUserId(userId);
    setDossierLoading(true);
    setDossier(null);
    try {
      const res = await adminFetch(`/api/admin?action=dossier&userId=${encodeURIComponent(userId)}`);
      const json = await res.json();
      if (res.ok) setDossier(json.dossier ?? null);
    } finally {
      setDossierLoading(false);
    }
  };

  const loadSupportTickets = useCallback(async () => {
    setSupportLoading(true);
    setError(null);
    try {
      const params = new URLSearchParams({ action: "support_tickets" });
      if (supportStatusFilter) params.set("status", supportStatusFilter);
      if (supportSearch.trim()) params.set("search", supportSearch.trim());
      const res = await adminFetch(`/api/admin?${params.toString()}`);
      const json = await res.json();
      if (!res.ok) throw new Error(json.error ?? "Could not load support tickets");
      setSupportTickets(json.tickets ?? []);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Could not load support tickets");
    } finally {
      setSupportLoading(false);
    }
  }, [adminFetch, supportStatusFilter, supportSearch]);

  useEffect(() => {
    if (tab === "support" && accessToken) void loadSupportTickets();
  }, [tab, accessToken, loadSupportTickets]);

  const openSupportTicket = async (ticketId: string) => {
    setSelectedTicketId(ticketId);
    setSelectedTicket(null);
    setSupportMessages([]);
    setSupportEvents([]);
    try {
      const res = await adminFetch(
        `/api/admin?action=support_ticket_detail&ticketId=${encodeURIComponent(ticketId)}`,
      );
      const json = await res.json();
      if (!res.ok) throw new Error(json.error ?? "Could not load support ticket");
      setSelectedTicket(json.ticket ?? null);
      setSupportMessages(json.messages ?? []);
      setSupportEvents(json.events ?? []);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Could not load support ticket");
    }
  };

  const sendSupportReply = async () => {
    if (!selectedTicketId) return;
    const res = await adminFetch("/api/admin", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        action: "support_reply",
        ticketId: selectedTicketId,
        message: supportReply,
        status: selectedTicket?.status === "resolved" ? "resolved" : "in_progress",
      }),
    });
    const json = await res.json();
    if (!res.ok) {
      setError(json.error ?? "Could not send support reply");
      return;
    }
    setSupportReply("");
    await openSupportTicket(selectedTicketId);
    await loadSupportTickets();
  };

  const sendSupportNote = async () => {
    if (!selectedTicketId) return;
    const res = await adminFetch("/api/admin", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        action: "support_note",
        ticketId: selectedTicketId,
        message: supportNote,
      }),
    });
    const json = await res.json();
    if (!res.ok) {
      setError(json.error ?? "Could not add internal note");
      return;
    }
    setSupportNote("");
    await openSupportTicket(selectedTicketId);
  };

  const updateSupportStatus = async (status: string) => {
    if (!selectedTicketId) return;
    const res = await adminFetch("/api/admin", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        action: "support_status",
        ticketId: selectedTicketId,
        status,
      }),
    });
    const json = await res.json();
    if (!res.ok) {
      setError(json.error ?? "Could not update support status");
      return;
    }
    await openSupportTicket(selectedTicketId);
    await loadSupportTickets();
  };

  const toggleConfig = async (row: RemoteConfigRow, nextEnabled: boolean, nextText?: string) => {
    if (busyConfigKeys.has(row.key)) return;
    setBusyConfigKeys((prev) => new Set(prev).add(row.key));
    setError(null);
    try {
      const res = await adminFetch("/api/admin", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          action: "update_config",
          key: row.key,
          enabled: nextEnabled,
          value_text: nextText ?? row.value_text,
        }),
      });
      const json = await res.json().catch(() => ({}));
      const mutationError = validateAdminMutationResponse(res.status, json, "Remote config update failed");
      if (mutationError) throw new Error(mutationError);
      await loadData(windowKey);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Remote config update failed");
    } finally {
      setBusyConfigKeys((prev) => {
        const next = new Set(prev);
        next.delete(row.key);
        return next;
      });
    }
  };

  const toggleUserFlag = async (userId: string, field: string, value: boolean) => {
    const busyKey = `${userId}:${field}`;
    if (busyUserFlags.has(busyKey)) return;
    setBusyUserFlags((prev) => new Set(prev).add(busyKey));
    setError(null);
    try {
      const res = await adminFetch("/api/admin", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action: "update_user_flag", userId, field, value }),
      });
      const json = await res.json().catch(() => ({}));
      const mutationError = validateAdminMutationResponse(res.status, json, "User update failed");
      if (mutationError) throw new Error(mutationError);
      await loadData(windowKey);
    } catch (e) {
      setError(e instanceof Error ? e.message : "User update failed");
    } finally {
      setBusyUserFlags((prev) => {
        const next = new Set(prev);
        next.delete(busyKey);
        return next;
      });
    }
  };

  const reviewClaim = async (claimId: string, decision: "approved" | "rejected") => {
    if (busyClaimIds.has(claimId)) return;
    setBusyClaimIds((prev) => new Set(prev).add(claimId));
    setError(null);
    try {
      const res = await adminFetch("/api/admin", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ action: "review_claim", claimId, decision }),
      });
      const json = await res.json().catch(() => ({}));
      const mutationError = validateAdminMutationResponse(res.status, json, "Claim review failed");
      if (mutationError) throw new Error(mutationError);
      await loadData(windowKey);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Claim review failed");
    } finally {
      setBusyClaimIds((prev) => {
        const next = new Set(prev);
        next.delete(claimId);
        return next;
      });
    }
  };

  const saveAiConfig = async () => {
    if (savingAi) return;
    setSavingAi(true);
    setError(null);
    try {
      const res = await adminFetch("/api/admin", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          action: "update_ai_config",
          provider: aiConfig.provider,
          model: aiConfig.model,
          base_url: aiConfig.base_url,
          api_key: aiApiKeyInput,
        }),
      });
      const json = await res.json().catch(() => ({}));
      const mutationError = validateAdminMutationResponse(res.status, json, "AI configuration save failed");
      if (mutationError) throw new Error(mutationError);
      setAiApiKeyInput("");
      await loadData(windowKey);
    } catch (e) {
      setError(e instanceof Error ? e.message : "AI configuration save failed");
    } finally {
      setSavingAi(false);
    }
  };

  const kpis = (analytics?.kpis ?? {}) as Record<string, number>;
  const growth = (analytics?.growth ?? []) as Array<{ bucket: string; signups: number }>;
  const locations = (analytics?.locations ?? []) as Array<{ location: string; users: number }>;
  const devices = (analytics?.devices ?? []) as Array<{
    os_name: string;
    device_model: string;
    app_version: string;
    sessions: number;
  }>;
  const demographics = (analytics?.demographics ?? {}) as Record<
    string,
    Array<{ label: string; count: number }>
  >;

  const filteredUsers = useMemo(() => {
    const q = search.trim().toLowerCase();
    if (!q) return users;
    return users.filter(
      (u) =>
        (u.full_name ?? "").toLowerCase().includes(q) ||
        (u.username ?? "").toLowerCase().includes(q) ||
        (u.email ?? "").toLowerCase().includes(q) ||
        (u.city ?? "").toLowerCase().includes(q),
    );
  }, [users, search]);

  if (!authReady) {
    return (
      <main className="min-h-screen flex items-center justify-center bg-slate-950 text-slate-300">
        Checking admin session…
      </main>
    );
  }

  if (!accessToken) {
    return (
      <main className="min-h-screen flex items-center justify-center bg-slate-950 px-4 text-slate-100">
        <form
          onSubmit={signIn}
          className="w-full max-w-md rounded-3xl border border-white/10 bg-slate-900 p-8 shadow-2xl"
        >
          <h1 className="text-2xl font-bold">VYOM Command Center</h1>
          <p className="mt-2 text-sm text-slate-400">Sign in with an authorized VYOM admin account.</p>
          <label className="mt-6 block text-sm text-slate-300" htmlFor="admin-email">Email</label>
          <input
            id="admin-email"
            type="email"
            autoComplete="username"
            required
            value={loginEmail}
            onChange={(event) => setLoginEmail(event.target.value)}
            className="mt-2 w-full rounded-xl border border-white/10 bg-slate-950 px-4 py-3 text-white outline-none focus:border-violet-400"
          />
          <label className="mt-4 block text-sm text-slate-300" htmlFor="admin-password">Password</label>
          <input
            id="admin-password"
            type="password"
            autoComplete="current-password"
            required
            value={loginPassword}
            onChange={(event) => setLoginPassword(event.target.value)}
            className="mt-2 w-full rounded-xl border border-white/10 bg-slate-950 px-4 py-3 text-white outline-none focus:border-violet-400"
          />
          {authError && <p role="alert" className="mt-4 text-sm text-rose-300">{authError}</p>}
          <button
            type="submit"
            disabled={loginBusy}
            className="mt-6 w-full rounded-xl bg-violet-600 px-4 py-3 font-semibold text-white disabled:opacity-60"
          >
            {loginBusy ? "Signing in…" : "Sign in"}
          </button>
        </form>
      </main>
    );
  }

  return (
    <div className="min-h-screen px-4 py-6 md:px-8 max-w-7xl mx-auto">
      {/* Animated Hero Header */}
      <motion.header
        initial={{ opacity: 0, y: -14 }}
        animate={{ opacity: 1, y: 0 }}
        className="relative overflow-hidden rounded-3xl border border-violet-500/20 bg-slate-900/60 backdrop-blur-xl p-6 mb-6 shadow-2xl"
      >
        <div className="absolute -right-16 -top-16 h-56 w-56 rounded-full bg-violet-600/20 blur-3xl pointer-events-none" />
        <div className="flex flex-col md:flex-row md:items-center md:justify-between gap-4">
          <div className="flex items-center gap-4">
            <div className="h-12 w-12 rounded-2xl bg-gradient-to-br from-indigo-500 via-violet-500 to-amber-400 flex items-center justify-center shadow-lg shadow-violet-500/30">
              <Sparkles className="h-6 w-6 text-white" />
            </div>
            <div>
              <h1 className="text-2xl font-bold tracking-tight text-white">
                VYOM Command Center
              </h1>
              <p className="text-sm text-slate-400">
                Real-Time Analytics, 360° User Dossiers &amp; Live App Control
              </p>
            </div>
          </div>

          <div className="flex flex-wrap items-center gap-2">
            {(["analytics", "users", "claims", "support", "controls"] as const).map((t) => (
              <button
                key={t}
                onClick={() => setTab(t)}
                className={`px-4 py-2 rounded-xl text-sm font-semibold capitalize transition ${
                  tab === t
                    ? "bg-violet-600 text-white shadow-lg shadow-violet-600/30"
                    : "bg-white/5 text-slate-300 hover:bg-white/10"
                }`}
              >
                {t === "controls"
                  ? "Live App Control"
                  : t === "claims"
                    ? "BARG Claims"
                    : t === "support"
                      ? "Support"
                    : t}
              </button>
            ))}
            <button
              onClick={() => loadData(windowKey)}
              className="p-2 rounded-xl bg-white/5 hover:bg-white/10 text-slate-300"
              title="Refresh"
            >
              <RefreshCw className={`h-4 w-4 ${loading ? "animate-spin" : ""}`} />
            </button>
            <button
              onClick={() => void signOut()}
              className="rounded-xl bg-white/5 px-3 py-2 text-sm text-slate-300 hover:bg-white/10"
            >
              Sign out
            </button>
          </div>
        </div>

        {/* 7 Time Windows */}
        <div className="mt-5 flex flex-wrap gap-2">
          {WINDOWS.map((w) => (
            <button
              key={w.id}
              onClick={() => setWindowKey(w.id)}
              className={`px-3 py-1.5 rounded-full text-xs font-semibold transition ${
                windowKey === w.id
                  ? "bg-amber-400 text-slate-950"
                  : "bg-white/5 text-slate-300 hover:bg-white/10"
              }`}
            >
              {w.label}
            </button>
          ))}
        </div>
      </motion.header>

      {error && (
        <div className="mb-6 rounded-2xl border border-rose-500/30 bg-rose-950/40 p-4 text-sm text-rose-200">
          {error} — Configure <code>admin_panel/.env.local</code> with your Supabase keys.
        </div>
      )}

      {tab === "analytics" && (
        <motion.div
          key="analytics"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          className="space-y-6"
        >
          {/* KPI Grid */}
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
            {[
              { label: "Total Users", val: kpis.total_users ?? 0, icon: Users, accent: "text-indigo-400" },
              { label: "New Signups", val: kpis.new_users ?? 0, icon: Sparkles, accent: "text-amber-400" },
              { label: "Active Users", val: kpis.active_users ?? 0, icon: Activity, accent: "text-emerald-400" },
              { label: "Verified", val: kpis.verified_users ?? 0, icon: CheckCircle2, accent: "text-cyan-400" },
              { label: "Messages", val: kpis.messages ?? 0, icon: MessageSquare, accent: "text-violet-400" },
              { label: "Voice/Video Calls", val: kpis.calls ?? 0, icon: PhoneCall, accent: "text-pink-400" },
              { label: "Community Posts", val: kpis.posts ?? 0, icon: Globe, accent: "text-sky-400" },
              { label: "Paid Subscribers", val: kpis.paid_users ?? 0, icon: Crown, accent: "text-yellow-400" },
            ].map((card, i) => (
              <motion.div
                key={card.label}
                initial={{ opacity: 0, y: 12 }}
                animate={{ opacity: 1, y: 0 }}
                transition={{ delay: i * 0.04 }}
                className="rounded-2xl border border-white/10 bg-slate-900/60 backdrop-blur-md p-4"
              >
                <div className="flex items-center justify-between">
                  <span className="text-xs font-medium text-slate-400">{card.label}</span>
                  <card.icon className={`h-4 w-4 ${card.accent}`} />
                </div>
                <div className="mt-2 text-2xl font-bold text-white">
                  {Number(card.val).toLocaleString()}
                </div>
              </motion.div>
            ))}
          </div>

          {/* Growth & Location Charts */}
          <div className="grid md:grid-cols-2 gap-6">
            <div className="rounded-2xl border border-white/10 bg-slate-900/60 p-5">
              <h2 className="text-sm font-semibold text-white mb-4">User Signups Trend</h2>
              <div className="h-64">
                <ResponsiveContainer width="100%" height="100%">
                  <AreaChart data={growth}>
                    <CartesianGrid strokeDasharray="3 3" stroke="#1e293b" />
                    <XAxis dataKey="bucket" stroke="#94a3b8" fontSize={11} />
                    <YAxis stroke="#94a3b8" fontSize={11} />
                    <Tooltip contentStyle={{ backgroundColor: "#0f172a", borderColor: "#334155" }} />
                    <Area type="monotone" dataKey="signups" stroke="#8b5cf6" fill="#8b5cf6" fillOpacity={0.25} />
                  </AreaChart>
                </ResponsiveContainer>
              </div>
            </div>

            <div className="rounded-2xl border border-white/10 bg-slate-900/60 p-5">
              <h2 className="text-sm font-semibold text-white mb-4">Top User Locations</h2>
              <div className="h-64">
                <ResponsiveContainer width="100%" height="100%">
                  <BarChart data={locations}>
                    <CartesianGrid strokeDasharray="3 3" stroke="#1e293b" />
                    <XAxis dataKey="location" stroke="#94a3b8" fontSize={11} />
                    <YAxis stroke="#94a3b8" fontSize={11} />
                    <Tooltip contentStyle={{ backgroundColor: "#0f172a", borderColor: "#334155" }} />
                    <Bar dataKey="users" fill="#38bdf8" radius={[6, 6, 0, 0]} />
                  </BarChart>
                </ResponsiveContainer>
              </div>
            </div>
          </div>

          {/* Devices + Demographics */}
          <div className="grid md:grid-cols-2 gap-6">
            <div className="rounded-2xl border border-white/10 bg-slate-900/60 p-5">
              <div className="flex items-center gap-2 mb-3">
                <Smartphone className="h-4 w-4 text-emerald-400" />
                <h2 className="text-sm font-semibold text-white">Devices &amp; OS</h2>
              </div>
              <div className="space-y-2 text-xs">
                {devices.length === 0 && <p className="text-slate-500">No device telemetry recorded in this window yet.</p>}
                {devices.map((d, idx) => (
                  <div key={idx} className="flex items-center justify-between rounded-xl bg-white/5 px-3 py-2">
                    <span className="text-slate-200">{d.os_name} · {d.device_model} ({d.app_version})</span>
                    <span className="font-semibold text-emerald-400">{d.sessions}</span>
                  </div>
                ))}
              </div>
            </div>

            <div className="rounded-2xl border border-white/10 bg-slate-900/60 p-5">
              <h2 className="text-sm font-semibold text-white mb-3">Marital, Gender &amp; Financial Split</h2>
              <div className="grid grid-cols-3 gap-3 text-xs">
                {(["gender", "marital_status", "income_bracket"] as const).map((group) => (
                  <div key={group} className="rounded-xl bg-white/5 p-3">
                    <div className="font-semibold text-violet-300 capitalize mb-2">
                      {group.replace("_", " ")}
                    </div>
                    {(demographics[group] ?? []).map((item) => (
                      <div key={item.label} className="flex justify-between text-slate-300 py-0.5">
                        <span className="truncate pr-1">{item.label}</span>
                        <span className="font-semibold">{item.count}</span>
                      </div>
                    ))}
                  </div>
                ))}
              </div>
            </div>
          </div>
        </motion.div>
      )}

      {tab === "users" && (
        <motion.div key="users" initial={{ opacity: 0 }} animate={{ opacity: 1 }} className="space-y-4">
          <div className="flex items-center gap-3 rounded-2xl border border-white/10 bg-slate-900/60 px-4 py-3">
            <Search className="h-4 w-4 text-slate-400" />
            <input
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search by name, @username, email, or city..."
              className="w-full bg-transparent text-sm text-white outline-none placeholder:text-slate-500"
            />
          </div>

          <div className="overflow-x-auto rounded-2xl border border-white/10 bg-slate-900/60">
            <table className="w-full text-left text-xs">
              <thead className="border-b border-white/10 text-slate-400">
                <tr>
                  <th className="p-3">User</th>
                  <th className="p-3">Location</th>
                  <th className="p-3">Badges</th>
                  <th className="p-3">Actions</th>
                </tr>
              </thead>
              <tbody>
                {filteredUsers.map((u) => (
                  <tr key={u.id} className="border-b border-white/5 hover:bg-white/5">
                    <td className="p-3 cursor-pointer" onClick={() => openDossier(u.id)}>
                      <div className="font-semibold text-white">{u.full_name || "VYOM Member"}</div>
                      <div className="text-slate-400">@{u.username || u.barg_username || u.id.slice(0, 8)}</div>
                    </td>
                    <td className="p-3 text-slate-300">{u.city || u.location || "—"}</td>
                    <td className="p-3 space-x-1">
                      {u.is_verified && <span className="px-2 py-0.5 rounded-full bg-cyan-500/20 text-cyan-300">Verified</span>}
                      {u.is_official && <span className="px-2 py-0.5 rounded-full bg-amber-500/20 text-amber-300">Official</span>}
                      {u.is_suspended && <span className="px-2 py-0.5 rounded-full bg-rose-500/20 text-rose-300">Suspended</span>}
                    </td>
                    <td className="p-3 space-x-2">
                      <button
                        onClick={() => openDossier(u.id)}
                        className="px-2.5 py-1 rounded-lg bg-violet-600/30 text-violet-200 hover:bg-violet-600/50"
                      >
                        360° Dossier
                      </button>
                      <button
                        onClick={() => toggleUserFlag(u.id, "is_verified", !u.is_verified)}
                        disabled={busyUserFlags.has(`${u.id}:is_verified`)}
                        className="px-2.5 py-1 rounded-lg bg-white/10 text-slate-200 hover:bg-white/20"
                      >
                        {u.is_verified ? "Unverify" : "Verify"}
                      </button>
                      <button
                        onClick={() => toggleUserFlag(u.id, "is_suspended", !u.is_suspended)}
                        disabled={busyUserFlags.has(`${u.id}:is_suspended`)}
                        className="px-2.5 py-1 rounded-lg bg-rose-500/20 text-rose-200 hover:bg-rose-500/30"
                      >
                        {u.is_suspended ? "Unsuspend" : "Suspend"}
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </motion.div>
      )}

      {tab === "claims" && (
        <motion.div key="claims" initial={{ opacity: 0 }} animate={{ opacity: 1 }} className="space-y-4">
          {claims.length === 0 ? (
            <div className="rounded-2xl border border-white/10 bg-slate-900/60 p-8 text-center text-sm text-slate-400">
              No BARG profile claim requests submitted yet.
            </div>
          ) : (
            <div className="grid md:grid-cols-2 gap-4">
              {claims.map((c) => (
                <div key={c.id} className="rounded-2xl border border-white/10 bg-slate-900/60 p-4 space-y-2 text-xs">
                  <div className="flex items-center justify-between">
                    <span className="text-sm font-bold text-white">@{c.barg_username}</span>
                    <span
                      className={`px-2.5 py-0.5 rounded-full font-bold uppercase ${
                        c.status === "approved"
                          ? "bg-emerald-500/20 text-emerald-300"
                          : c.status === "rejected"
                            ? "bg-rose-500/20 text-rose-300"
                            : "bg-amber-500/20 text-amber-300"
                      }`}
                    >
                      {c.status}
                    </span>
                  </div>
                  <div className="text-slate-300">
                    Method: <span className="font-semibold">{c.verification_method}</span> · Handle:{" "}
                    <span className="font-semibold text-cyan-300">{c.verification_handle}</span>
                  </div>
                  {c.proof_note && <p className="text-slate-400">Proof: {c.proof_note}</p>}
                  <div className="text-slate-500">Claimant ID: {c.claimant_user_id}</div>
                  {c.status === "pending" && (
                    <div className="pt-2 flex gap-2">
                      <button
                        onClick={() => reviewClaim(c.id, "approved")}
                        disabled={busyClaimIds.has(c.id)}
                        className="px-3 py-1.5 rounded-xl bg-emerald-500 text-slate-950 font-bold hover:bg-emerald-400"
                      >
                        Approve &amp; Grant Access
                      </button>
                      <button
                        onClick={() => reviewClaim(c.id, "rejected")}
                        disabled={busyClaimIds.has(c.id)}
                        className="px-3 py-1.5 rounded-xl bg-rose-500/20 text-rose-200 font-bold hover:bg-rose-500/30"
                      >
                        Decline
                      </button>
                    </div>
                  )}
                </div>
              ))}
            </div>
          )}
        </motion.div>
      )}

      {tab === "support" && (
        <motion.div key="support" initial={{ opacity: 0 }} animate={{ opacity: 1 }} className="space-y-4">
          <div className="grid md:grid-cols-[360px_1fr] gap-4">
            <div className="rounded-2xl border border-white/10 bg-slate-900/60 p-4 space-y-3">
              <div className="flex gap-2">
                <input
                  value={supportSearch}
                  onChange={(e) => setSupportSearch(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === "Enter") void loadSupportTickets();
                  }}
                  placeholder="Search ticket number or subject"
                  className="min-w-0 flex-1 rounded-xl border border-white/10 bg-black/30 px-3 py-2 text-xs text-white outline-none"
                />
                <select
                  value={supportStatusFilter}
                  onChange={(e) => {
                    setSupportStatusFilter(e.target.value);
                  }}
                  className="rounded-xl border border-white/10 bg-black/30 px-2 py-2 text-xs text-white"
                >
                  <option value="">All</option>
                  <option value="open">Open</option>
                  <option value="in_progress">In progress</option>
                  <option value="waiting_for_user">Waiting</option>
                  <option value="resolved">Resolved</option>
                  <option value="closed">Closed</option>
                </select>
              </div>
              <button
                onClick={() => void loadSupportTickets()}
                className="w-full rounded-xl bg-violet-600 px-3 py-2 text-xs font-bold text-white"
              >
                {supportLoading ? "Loading…" : "Refresh tickets"}
              </button>
              <div className="max-h-[620px] space-y-2 overflow-y-auto">
                {supportTickets.map((ticket) => (
                  <button
                    key={ticket.id}
                    onClick={() => void openSupportTicket(ticket.id)}
                    className={`w-full rounded-xl border p-3 text-left transition ${
                      selectedTicketId === ticket.id
                        ? "border-violet-400 bg-violet-500/15"
                        : "border-white/10 bg-white/[0.03] hover:bg-white/[0.06]"
                    }`}
                  >
                    <div className="flex items-center justify-between gap-2">
                      <span className="text-xs font-bold text-white">
                        {ticket.ticket_number || ticket.id.slice(0, 8)}
                      </span>
                      <span className="text-[10px] uppercase text-violet-300">{ticket.status}</span>
                    </div>
                    <div className="mt-1 truncate text-xs text-slate-300">{ticket.subject}</div>
                    <div className="mt-1 text-[10px] text-slate-500">
                      {ticket.category} · {ticket.priority}
                    </div>
                  </button>
                ))}
                {!supportLoading && supportTickets.length === 0 && (
                  <p className="p-4 text-center text-xs text-slate-500">No support tickets found.</p>
                )}
              </div>
            </div>

            <div className="rounded-2xl border border-white/10 bg-slate-900/60 p-4">
              {!selectedTicket ? (
                <div className="p-10 text-center text-sm text-slate-500">
                  Select a support ticket to view replies and internal notes.
                </div>
              ) : (
                <div className="space-y-4">
                  <div className="flex flex-wrap items-start justify-between gap-3">
                    <div>
                      <h2 className="text-lg font-bold text-white">{selectedTicket.subject}</h2>
                      <p className="text-xs text-slate-400">
                        {selectedTicket.ticket_number} · {selectedTicket.category} · {selectedTicket.priority}
                      </p>
                    </div>
                    <select
                      value={selectedTicket.status}
                      onChange={(e) => void updateSupportStatus(e.target.value)}
                      className="rounded-xl border border-white/10 bg-black/30 px-3 py-2 text-xs text-white"
                    >
                      <option value="open">Open</option>
                      <option value="in_progress">In progress</option>
                      <option value="waiting_for_user">Waiting for user</option>
                      <option value="resolved">Resolved</option>
                      <option value="closed">Closed</option>
                    </select>
                  </div>

                  {selectedTicket.message && (
                    <div className="rounded-xl border border-white/10 bg-white/[0.03] p-3 text-xs text-slate-300">
                      {selectedTicket.message}
                    </div>
                  )}

                  <div className="max-h-[320px] space-y-2 overflow-y-auto">
                    {supportMessages.map((message) => (
                      <div
                        key={message.id}
                        className={`rounded-xl p-3 text-xs ${
                          message.is_internal_note
                            ? "border border-amber-500/30 bg-amber-500/10 text-amber-100"
                            : message.sender_type === "admin"
                              ? "ml-8 border border-violet-500/30 bg-violet-500/10 text-violet-100"
                              : "mr-8 border border-white/10 bg-white/[0.03] text-slate-200"
                        }`}
                      >
                        <div className="mb-1 text-[10px] font-bold uppercase">
                          {message.is_internal_note
                            ? "Internal note"
                            : message.sender_type === "admin"
                              ? "Admin"
                              : "Member"}
                        </div>
                        {message.message}
                      </div>
                    ))}
                  </div>

                  {supportEvents.length > 0 && (
                    <details className="rounded-xl border border-white/10 p-3 text-xs text-slate-400">
                      <summary className="cursor-pointer text-slate-300">Ticket audit events</summary>
                      <div className="mt-2 space-y-1">
                        {supportEvents.map((event) => (
                          <div key={event.id}>
                            {event.event_type}: {event.old_value || "—"} → {event.new_value || "—"}
                          </div>
                        ))}
                      </div>
                    </details>
                  )}

                  <div className="grid md:grid-cols-2 gap-3">
                    <div className="space-y-2">
                      <textarea
                        value={supportReply}
                        onChange={(e) => setSupportReply(e.target.value)}
                        rows={4}
                        maxLength={2000}
                        placeholder="Member-visible reply"
                        className="w-full rounded-xl border border-white/10 bg-black/30 px-3 py-2 text-xs text-white outline-none"
                      />
                      <button
                        onClick={() => void sendSupportReply()}
                        disabled={supportReply.trim().length < 2}
                        className="w-full rounded-xl bg-violet-600 px-3 py-2 text-xs font-bold text-white disabled:opacity-50"
                      >
                        Send member reply
                      </button>
                    </div>
                    <div className="space-y-2">
                      <textarea
                        value={supportNote}
                        onChange={(e) => setSupportNote(e.target.value)}
                        rows={4}
                        maxLength={2000}
                        placeholder="Internal admin note"
                        className="w-full rounded-xl border border-amber-500/20 bg-black/30 px-3 py-2 text-xs text-white outline-none"
                      />
                      <button
                        onClick={() => void sendSupportNote()}
                        disabled={supportNote.trim().length < 2}
                        className="w-full rounded-xl border border-amber-500/30 bg-amber-500/10 px-3 py-2 text-xs font-bold text-amber-200 disabled:opacity-50"
                      >
                        Add internal note
                      </button>
                    </div>
                  </div>
                </div>
              )}
            </div>
          </div>
        </motion.div>
      )}

      {tab === "controls" && (
        <motion.div key="controls" initial={{ opacity: 0 }} animate={{ opacity: 1 }} className="space-y-6">
          {/* VYOM AI Provider & API Key Control */}
          <div className="rounded-2xl border border-violet-500/25 bg-slate-900/70 p-5 space-y-4">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2">
                <Sparkles className="h-4 w-4 text-violet-400" />
                <h3 className="text-sm font-bold text-white">VYOM AI Provider &amp; API Key (Server-Side)</h3>
              </div>
              <button
                onClick={saveAiConfig}
                disabled={savingAi}
                className="px-4 py-1.5 rounded-xl bg-violet-600 text-xs font-bold text-white hover:bg-violet-500 disabled:opacity-50"
              >
                {savingAi ? "Saving..." : "Save AI Config"}
              </button>
            </div>
            <div className="grid md:grid-cols-4 gap-3 text-xs">
              <select
                value={aiConfig.provider}
                onChange={(e) => setAiConfig((p) => ({ ...p, provider: e.target.value }))}
                className="rounded-xl border border-white/10 bg-black/40 px-3 py-2 text-white outline-none"
              >
                <option value="gemini">Google Gemini</option>
                <option value="openai">OpenAI</option>
                <option value="openrouter">OpenRouter</option>
                <option value="groq">Groq</option>
                <option value="anthropic">Anthropic Claude</option>
                <option value="custom_openai">Custom OpenAI-Compatible</option>
              </select>
              <input
                value={aiConfig.model}
                onChange={(e) => setAiConfig((p) => ({ ...p, model: e.target.value }))}
                placeholder="Model (e.g. gemini-2.0-flash, gpt-4o-mini)"
                className="rounded-xl border border-white/10 bg-black/30 px-3 py-2 text-white outline-none"
              />
              <input
                value={aiConfig.base_url}
                onChange={(e) => setAiConfig((p) => ({ ...p, base_url: e.target.value }))}
                placeholder="Custom Base URL (optional)"
                className="rounded-xl border border-white/10 bg-black/30 px-3 py-2 text-cyan-300 outline-none"
              />
              <input
                type="password"
                value={aiApiKeyInput}
                onChange={(e) => setAiApiKeyInput(e.target.value)}
                placeholder={
                  aiConfig.has_api_key
                    ? `Saved (${aiConfig.api_key_masked}) — enter to replace`
                    : "Enter API Key..."
                }
                className="rounded-xl border border-white/10 bg-black/30 px-3 py-2 text-white outline-none"
              />
            </div>
          </div>

          <div className="grid md:grid-cols-2 gap-4">
            {remoteConfig
              .filter(
                (r) =>
                  ![
                    "discover_hero_slides",
                    "discover_sections_config",
                    "discover_feature_overrides",
                  ].includes(r.key),
              )
              .map((row) => (
                <div key={row.key} className="rounded-2xl border border-white/10 bg-slate-900/60 p-4 space-y-2">
                  <div className="flex items-center justify-between">
                    <div className="flex items-center gap-2">
                      <Sliders className="h-4 w-4 text-violet-400" />
                      <span className="font-semibold text-sm text-white">{row.key}</span>
                    </div>
                    <button
                      onClick={() => toggleConfig(row, !row.enabled)}
                      disabled={busyConfigKeys.has(row.key)}
                      className={`px-3 py-1 rounded-full text-xs font-bold ${
                        row.enabled ? "bg-emerald-500 text-slate-950" : "bg-slate-700 text-slate-300"
                      }`}
                    >
                      {row.enabled ? "ENABLED" : "DISABLED"}
                    </button>
                  </div>
                  {row.description && <p className="text-xs text-slate-400">{row.description}</p>}
                  <input
                    defaultValue={row.value_text}
                    onBlur={(e) => toggleConfig(row, row.enabled, e.target.value)}
                    placeholder="Optional config value / banner text..."
                    className="w-full rounded-xl border border-white/10 bg-black/30 px-3 py-1.5 text-xs text-white outline-none"
                  />
                </div>
              ))}
          </div>

          <DiscoverCustomizer
            remoteConfig={remoteConfig}
            onSaveKey={async (key, enabled, valueText) => {
              await toggleConfig({ key, enabled, value_text: valueText }, enabled, valueText);
            }}
          />
        </motion.div>
      )}

      {/* 360° User Dossier Drawer */}
      <AnimatePresence>
        {selectedUserId && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            className="fixed inset-0 z-50 bg-black/70 backdrop-blur-sm flex justify-end"
            onClick={() => setSelectedUserId(null)}
          >
            <motion.div
              initial={{ x: 420 }}
              animate={{ x: 0 }}
              exit={{ x: 420 }}
              onClick={(e) => e.stopPropagation()}
              className="w-full max-w-lg bg-slate-950 border-l border-white/10 p-6 overflow-y-auto space-y-4"
            >
              <div className="flex items-center justify-between">
                <h3 className="text-lg font-bold text-white">360° User Dossier</h3>
                <button onClick={() => setSelectedUserId(null)} className="p-1.5 rounded-lg bg-white/10">
                  <X className="h-4 w-4" />
                </button>
              </div>
              {dossierLoading && <p className="text-sm text-slate-400">Loading full user dossier...</p>}
              {dossier && (
                <pre className="text-xs text-slate-200 bg-white/5 rounded-2xl p-4 overflow-x-auto">
                  {JSON.stringify(dossier, null, 2)}
                </pre>
              )}
            </motion.div>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
}
