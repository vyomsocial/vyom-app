"use client";

import React, { useCallback, useEffect, useState } from "react";
import { validateAdminMutationResponse } from "../lib/adminMutation.mjs";

type SectionKey =
  | "teen_safety"
  | "guardian_consent"
  | "identity_verifications"
  | "reports"
  | "r2_media"
  | "subscriptions"
  | "audit_logs";

interface Props {
  accessToken: string;
}

export default function AdminModulesWorkspace({ accessToken }: Props) {
  const [section, setSection] = useState<SectionKey>("teen_safety");
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [page, setPage] = useState(1);
  const [total, setTotal] = useState(0);
  const [filter, setFilter] = useState("");
  const [items, setItems] = useState<Array<Record<string, unknown>>>([]);
  const [playPurchases, setPlayPurchases] = useState<Array<Record<string, unknown>>>([]);
  const [playTableReady, setPlayTableReady] = useState(true);
  const [reasonInput, setReasonInput] = useState("");
  const [signedPreviewUrl, setSignedPreviewUrl] = useState<string | null>(null);

  const authHeaders = useCallback(
    () => ({
      Authorization: `Bearer ${accessToken}`,
      "Content-Type": "application/json",
    }),
    [accessToken],
  );

  const loadSection = useCallback(async () => {
    setLoading(true);
    setError(null);
    setSignedPreviewUrl(null);
    try {
      const params = new URLSearchParams({
        page: String(page),
        pageSize: "20",
      });
      let action = "";
      switch (section) {
        case "teen_safety":
          action = "teen_safety_queue";
          if (filter) params.set("tier", filter);
          break;
        case "guardian_consent":
          action = "guardian_consents";
          if (filter) params.set("status", filter);
          break;
        case "identity_verifications":
          action = "identity_verifications_queue";
          if (filter) params.set("status", filter);
          break;
        case "reports":
          action = "reports_queue";
          if (filter) params.set("status", filter);
          break;
        case "r2_media":
          action = "media_assets";
          if (filter) params.set("status", filter);
          break;
        case "subscriptions":
          action = "subscriptions";
          break;
        case "audit_logs":
          action = "audit_logs";
          if (filter) params.set("logAction", filter);
          break;
      }
      params.set("action", action);

      const res = await fetch(`/api/admin?${params.toString()}`, {
        headers: { Authorization: `Bearer ${accessToken}` },
      });
      const data = (await res.json().catch(() => ({}))) as Record<string, unknown>;
      if (!res.ok) {
        throw new Error(String(data.error ?? "Failed to load admin module"));
      }
      if (section === "subscriptions") {
        setItems((data.entitlements as Array<Record<string, unknown>>) ?? []);
        setPlayPurchases((data.playPurchases as Array<Record<string, unknown>>) ?? []);
        setPlayTableReady(Boolean(data.playTableReady));
      } else {
        setItems((data.items as Array<Record<string, unknown>>) ?? []);
      }
      setTotal(Number(data.total ?? 0));
    } catch (e) {
      setError(e instanceof Error ? e.message : "Failed to load module");
      setItems([]);
    } finally {
      setLoading(false);
    }
  }, [accessToken, filter, page, section]);

  useEffect(() => {
    void loadSection();
  }, [loadSection]);

  const runPostAction = async (payload: Record<string, unknown>, okMessage: string) => {
    setError(null);
    setNotice(null);
    try {
      const res = await fetch("/api/admin", {
        method: "POST",
        headers: authHeaders(),
        body: JSON.stringify(payload),
      });
      const json = (await res.json().catch(() => ({}))) as Record<string, unknown>;
      const mutationError = validateAdminMutationResponse(res.status, json, "Action failed");
      if (mutationError) throw new Error(mutationError);
      setNotice(okMessage);
      setReasonInput("");
      await loadSection();
    } catch (e) {
      setError(e instanceof Error ? e.message : "Action failed");
    }
  };

  const previewR2Media = async (mediaId: string) => {
    setError(null);
    try {
      const res = await fetch("/api/admin", {
        method: "POST",
        headers: authHeaders(),
        body: JSON.stringify({ action: "media_sign_read", mediaId }),
      });
      const json = (await res.json().catch(() => ({}))) as Record<string, unknown>;
      if (!res.ok || typeof json.url !== "string") {
        throw new Error(String(json.error ?? "Could not sign media URL"));
      }
      setSignedPreviewUrl(json.url);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Preview failed");
    }
  };

  const tabs: Array<{ id: SectionKey; label: string }> = [
    { id: "teen_safety", label: "Teen Safety & Age" },
    { id: "guardian_consent", label: "Guardian Consent" },
    { id: "identity_verifications", label: "Verified Badges" },
    { id: "reports", label: "Reports Queue" },
    { id: "r2_media", label: "R2 Media" },
    { id: "subscriptions", label: "Subscriptions & Play" },
    { id: "audit_logs", label: "Audit Logs" },
  ];

  return (
    <section className="mt-8 rounded-3xl border border-white/10 bg-slate-900/70 p-6">
      <div className="flex flex-wrap items-center justify-between gap-4 border-b border-white/10 pb-4">
        <div>
          <h2 className="text-lg font-bold text-white">Safety, Media, Billing &amp; Governance</h2>
          <p className="text-xs text-slate-400">
            Live server-authorized workflows backed by Supabase RPCs and append-only audit logs
          </p>
        </div>
        <div className="flex flex-wrap gap-2">
          {tabs.map((tab) => (
            <button
              key={tab.id}
              type="button"
              onClick={() => {
                setSection(tab.id);
                setFilter("");
                setPage(1);
                setNotice(null);
              }}
              className={`rounded-xl px-3 py-1.5 text-xs font-semibold transition ${
                section === tab.id
                  ? "bg-violet-600 text-white"
                  : "bg-slate-800 text-slate-300 hover:bg-slate-700"
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>
      </div>

      <div className="mt-4 flex flex-wrap items-center gap-3">
        <input
          type="text"
          value={reasonInput}
          onChange={(e) => setReasonInput(e.target.value)}
          placeholder="Admin reason (min 8 chars, required for age/report actions)"
          className="min-w-[280px] flex-1 rounded-xl border border-white/10 bg-slate-950 px-3 py-2 text-xs text-white"
        />
        <select
          value={filter}
          onChange={(e) => {
            setFilter(e.target.value);
            setPage(1);
          }}
          className="rounded-xl border border-white/10 bg-slate-950 px-3 py-2 text-xs text-white"
        >
          <option value="">All records</option>
          {section === "teen_safety" && (
            <>
              <option value="unknown">Unknown age</option>
              <option value="teen_13_17">Teen (13-17)</option>
              <option value="under_13_restricted">Under-13 Restricted</option>
              <option value="teen_12_17">Legacy Teen (12-17)</option>
              <option value="adult_18_plus">Adult (18+)</option>
            </>
          )}
          {section === "guardian_consent" && (
            <>
              <option value="pending">Pending</option>
              <option value="verified">Verified</option>
              <option value="declined">Declined</option>
              <option value="revoked">Revoked</option>
              <option value="expired">Expired</option>
            </>
          )}
          {section === "reports" && (
            <>
              <option value="open">Open</option>
              <option value="resolved">Resolved</option>
              <option value="dismissed">Dismissed</option>
            </>
          )}
          {section === "r2_media" && (
            <>
              <option value="ready">Ready</option>
              <option value="pending">Pending</option>
              <option value="deleted">Deleted</option>
            </>
          )}
        </select>
        <button
          type="button"
          onClick={() => void loadSection()}
          className="rounded-xl bg-slate-800 px-3 py-2 text-xs font-semibold text-slate-200 hover:bg-slate-700"
        >
          Refresh
        </button>
      </div>

      {error && (
        <div role="alert" className="mt-4 flex items-center justify-between rounded-xl border border-rose-500/30 bg-rose-500/10 px-4 py-2 text-xs text-rose-200">
          <span>{error}</span>
          <button type="button" onClick={() => void loadSection()} className="underline">Retry</button>
        </div>
      )}
      {notice && (
        <div className="mt-4 rounded-xl border border-emerald-500/30 bg-emerald-500/10 px-4 py-2 text-xs text-emerald-200">
          {notice}
        </div>
      )}
      {signedPreviewUrl && (
        <div className="mt-4 rounded-xl border border-violet-500/30 bg-slate-950 p-3 text-xs text-slate-200">
          <div className="flex items-center justify-between">
            <span>Signed R2 preview (60s TTL):</span>
            <a href={signedPreviewUrl} target="_blank" rel="noreferrer" className="text-violet-300 underline">
              Open signed object
            </a>
          </div>
        </div>
      )}

      {loading ? (
        <div className="py-10 text-center text-sm text-slate-400">Loading module data…</div>
      ) : items.length === 0 ? (
        <div className="py-10 text-center text-sm text-slate-400">No records found for this filter.</div>
      ) : (
        <div className="mt-4 overflow-x-auto">
          <table className="w-full text-left text-xs text-slate-300">
            <thead className="border-b border-white/10 text-slate-400">
              {section === "teen_safety" && (
                <tr>
                  <th className="py-2 pr-3">User</th>
                  <th className="py-2 pr-3">Age Tier</th>
                  <th className="py-2 pr-3">Eligibility</th>
                  <th className="py-2 pr-3">Teen Mode</th>
                  <th className="py-2 pr-3">Consent</th>
                  <th className="py-2">Actions</th>
                </tr>
              )}
              {section === "guardian_consent" && (
                <tr>
                  <th className="py-2 pr-3">User ID</th>
                  <th className="py-2 pr-3">Guardian (Masked)</th>
                  <th className="py-2 pr-3">Status</th>
                  <th className="py-2 pr-3">Delivery</th>
                  <th className="py-2">Expires</th>
                </tr>
              )}
              {section === "identity_verifications" && (
                <tr>
                  <th className="py-2 pr-3">Applicant</th>
                  <th className="py-2 pr-3">Document</th>
                  <th className="py-2 pr-3">Tier</th>
                  <th className="py-2 pr-3">Status</th>
                  <th className="py-2">Actions</th>
                </tr>
              )}
              {section === "reports" && (
                <tr>
                  <th className="py-2 pr-3">Category</th>
                  <th className="py-2 pr-3">Reported User</th>
                  <th className="py-2 pr-3">Details</th>
                  <th className="py-2 pr-3">Status</th>
                  <th className="py-2">Actions</th>
                </tr>
              )}
              {section === "r2_media" && (
                <tr>
                  <th className="py-2 pr-3">Purpose</th>
                  <th className="py-2 pr-3">Object Key</th>
                  <th className="py-2 pr-3">Size / Type</th>
                  <th className="py-2 pr-3">Status</th>
                  <th className="py-2">Actions</th>
                </tr>
              )}
              {section === "subscriptions" && (
                <tr>
                  <th className="py-2 pr-3">User ID</th>
                  <th className="py-2 pr-3">Tier</th>
                  <th className="py-2 pr-3">Status</th>
                  <th className="py-2 pr-3">Product</th>
                  <th className="py-2">Expires</th>
                </tr>
              )}
              {section === "audit_logs" && (
                <tr>
                  <th className="py-2 pr-3">Action</th>
                  <th className="py-2 pr-3">Admin</th>
                  <th className="py-2 pr-3">Result</th>
                  <th className="py-2 pr-3">Reason</th>
                  <th className="py-2">Timestamp</th>
                </tr>
              )}
            </thead>
            <tbody className="divide-y divide-white/5">
              {items.map((row, idx) => (
                <tr key={String(row.id ?? row.user_id ?? idx)}>
                  {section === "teen_safety" && (
                    <>
                      <td className="py-2 pr-3 font-mono">{String(row.display_name ?? row.user_id)}</td>
                      <td className="py-2 pr-3">{String(row.age_tier ?? "")}</td>
                      <td className="py-2 pr-3">{String(row.account_eligibility ?? "")}</td>
                      <td className="py-2 pr-3">{row.teen_mode_enabled ? "Enabled" : "Off"}</td>
                      <td className="py-2 pr-3">{String(row.parental_consent_status ?? "")}</td>
                      <td className="py-2 flex flex-wrap gap-1">
                        <button
                          type="button"
                          onClick={() =>
                            void runPostAction(
                              {
                                action: "review_age_restriction",
                                userId: row.user_id,
                                decision: "require_verification",
                                reason: reasonInput || "Admin requested age verification review",
                              },
                              "Marked user for age verification",
                            )
                          }
                          className="rounded bg-amber-600/80 px-2 py-1 text-[11px] text-white"
                        >
                          Require Verify
                        </button>
                        <button
                          type="button"
                          onClick={() =>
                            void runPostAction(
                              {
                                action: "review_age_restriction",
                                userId: row.user_id,
                                decision: "restrict_minor",
                                reason: reasonInput || "Admin enforced minor restriction",
                              },
                              "Restricted as minor",
                            )
                          }
                          className="rounded bg-rose-600/80 px-2 py-1 text-[11px] text-white"
                        >
                          Restrict Minor
                        </button>
                      </td>
                    </>
                  )}
                  {section === "guardian_consent" && (
                    <>
                      <td className="py-2 pr-3 font-mono">{String(row.user_id)}</td>
                      <td className="py-2 pr-3">{String(row.guardian_email_masked ?? "")}</td>
                      <td className="py-2 pr-3">{String(row.status ?? "")}</td>
                      <td className="py-2 pr-3">{String(row.delivery_status ?? "n/a")}</td>
                      <td className="py-2">{String(row.expires_at ?? "")}</td>
                    </>
                  )}
                  {section === "reports" && (
                    <>
                      <td className="py-2 pr-3">{String(row.category ?? "")}</td>
                      <td className="py-2 pr-3 font-mono">{String(row.reported_user_id ?? "")}</td>
                      <td className="py-2 pr-3 max-w-xs truncate">{String(row.details ?? "")}</td>
                      <td className="py-2 pr-3">{String(row.status ?? "")}</td>
                      <td className="py-2 flex gap-1">
                        {row.status === "open" && (
                          <>
                            <button
                              type="button"
                              onClick={() =>
                                void runPostAction(
                                  {
                                    action: "set_report_status",
                                    reportId: row.id,
                                    status: "resolved",
                                    reason: reasonInput || "Resolved via Admin moderation queue",
                                  },
                                  "Report marked resolved",
                                )
                              }
                              className="rounded bg-emerald-600/80 px-2 py-1 text-[11px] text-white"
                            >
                              Resolve
                            </button>
                            <button
                              type="button"
                              onClick={() =>
                                void runPostAction(
                                  {
                                    action: "set_report_status",
                                    reportId: row.id,
                                    status: "dismissed",
                                    reason: reasonInput || "Dismissed via Admin moderation queue",
                                  },
                                  "Report dismissed",
                                )
                              }
                              className="rounded bg-slate-700 px-2 py-1 text-[11px] text-white"
                            >
                              Dismiss
                            </button>
                          </>
                        )}
                      </td>
                    </>
                  )}
                  {section === "r2_media" && (
                    <>
                      <td className="py-2 pr-3">{String(row.purpose ?? "")}</td>
                      <td className="py-2 pr-3 font-mono max-w-xs truncate">{String(row.object_key ?? "")}</td>
                      <td className="py-2 pr-3">
                        {String(row.byte_size ?? 0)} B · {String(row.content_type ?? "")}
                      </td>
                      <td className="py-2 pr-3">{String(row.status ?? "")}</td>
                      <td className="py-2 flex gap-1">
                        {row.status === "ready" && (
                          <button
                            type="button"
                            onClick={() => void previewR2Media(String(row.id))}
                            className="rounded bg-violet-600/80 px-2 py-1 text-[11px] text-white"
                          >
                            Signed Preview
                          </button>
                        )}
                      </td>
                    </>
                  )}
                  {section === "subscriptions" && (
                    <>
                      <td className="py-2 pr-3 font-mono">{String(row.user_id ?? "")}</td>
                      <td className="py-2 pr-3">{String(row.tier ?? "")}</td>
                      <td className="py-2 pr-3">{String(row.status ?? "")}</td>
                      <td className="py-2 pr-3">{String(row.product_id ?? "none")}</td>
                      <td className="py-2">{String(row.expires_at ?? "—")}</td>
                    </>
                  )}
                  {section === "audit_logs" && (
                    <>
                      <td className="py-2 pr-3">{String(row.action ?? "")}</td>
                      <td className="py-2 pr-3 font-mono">{String(row.admin_user_id ?? "")}</td>
                      <td className="py-2 pr-3">{String(row.result ?? "")}</td>
                      <td className="py-2 pr-3 max-w-xs truncate">{String(row.reason ?? "")}</td>
                      <td className="py-2">{String(row.created_at ?? "")}</td>
                    </>
                  )}
                  {section === "identity_verifications" && (
                    <>
                      <td className="py-2 pr-3">
                        <div className="font-semibold text-white">{String(row.full_legal_name ?? "—")}</div>
                        <div className="font-mono text-[10px] text-slate-400">{String(row.user_id ?? "")}</div>
                      </td>
                      <td className="py-2 pr-3">
                        <div>{String(row.document_type ?? "")} ({String(row.document_country ?? "—")})</div>
                        <div className="mt-1 flex gap-2">
                          {Boolean(row.selfie_media_id) && (
                            <button
                              type="button"
                              onClick={() => void previewR2Media(String(row.selfie_media_id))}
                              className="text-violet-300 underline"
                            >
                              Selfie
                            </button>
                          )}
                          {Boolean(row.id_document_media_id) && (
                            <button
                              type="button"
                              onClick={() => void previewR2Media(String(row.id_document_media_id))}
                              className="text-violet-300 underline"
                            >
                              Gov ID
                            </button>
                          )}
                        </div>
                      </td>
                      <td className="py-2 pr-3">{String(row.membership_tier_at_submission ?? "—")}</td>
                      <td className="py-2 pr-3">{String(row.status ?? "")}</td>
                      <td className="py-2">
                        <div className="flex flex-wrap gap-1">
                          <button
                            type="button"
                            onClick={() =>
                              void runPostAction(
                                {
                                  action: "review_identity_verification",
                                  applicationId: row.id,
                                  decision: "approved",
                                  reviewerNotes: reasonInput || "Approved after selfie & ID review",
                                },
                                "Identity verification approved",
                              )
                            }
                            className="rounded bg-emerald-600/80 px-2 py-1 text-[11px] text-white"
                          >
                            Approve
                          </button>
                          <button
                            type="button"
                            onClick={() =>
                              void runPostAction(
                                {
                                  action: "review_identity_verification",
                                  applicationId: row.id,
                                  decision: "additional_information_required",
                                  reason: reasonInput || "Please upload a clearer selfie and government ID",
                                },
                                "Requested additional verification info",
                              )
                            }
                            className="rounded bg-amber-600/80 px-2 py-1 text-[11px] text-white"
                          >
                            Request Info
                          </button>
                          <button
                            type="button"
                            onClick={() =>
                              void runPostAction(
                                {
                                  action: "review_identity_verification",
                                  applicationId: row.id,
                                  decision: "rejected",
                                  reason: reasonInput || "Submitted document could not be verified",
                                },
                                "Identity verification rejected",
                              )
                            }
                            className="rounded bg-rose-600/80 px-2 py-1 text-[11px] text-white"
                          >
                            Reject
                          </button>
                        </div>
                      </td>
                    </>
                  )}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}

      {section === "subscriptions" && (
        <div className="mt-4 rounded-xl border border-white/10 bg-slate-950/60 p-3 text-xs text-slate-400">
          {playTableReady
            ? `Google Play purchase records loaded: ${playPurchases.length}`
            : "Google Play Billing table (play_purchase_records) is pending migration deployment; showing live user_entitlements only."}
        </div>
      )}

      <div className="mt-4 flex items-center justify-between text-xs text-slate-400">
        <span>
          Page {page} · Total records: {total}
        </span>
        <div className="flex gap-2">
          <button
            type="button"
            disabled={page <= 1}
            onClick={() => setPage((p) => Math.max(1, p - 1))}
            className="rounded-lg bg-slate-800 px-3 py-1 disabled:opacity-40"
          >
            Previous
          </button>
          <button
            type="button"
            disabled={page * 20 >= total}
            onClick={() => setPage((p) => p + 1)}
            className="rounded-lg bg-slate-800 px-3 py-1 disabled:opacity-40"
          >
            Next
          </button>
        </div>
      </div>
    </section>
  );
}
