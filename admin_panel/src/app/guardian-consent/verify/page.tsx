"use client";

import { useSearchParams } from "next/navigation";
import { Suspense, useMemo, useState } from "react";

function GuardianConsentVerifyForm() {
  const searchParams = useSearchParams();
  const token = useMemo(() => (searchParams.get("token") ?? "").trim(), [searchParams]);
  const revokeToken = useMemo(() => (searchParams.get("revoke") ?? "").trim(), [searchParams]);
  const [status, setStatus] = useState<
    "idle" | "working" | "verified" | "declined" | "revoked" | "error"
  >("idle");
  const [message, setMessage] = useState("");

  async function submit(action: "approve" | "decline" | "revoke_guardian") {
    if ((action !== "revoke_guardian" && !token) ||
      (action !== "decline" && !revokeToken)) {
      setStatus("error");
      setMessage("This guardian verification link is invalid.");
      return;
    }
    setStatus("working");
    setMessage("");
    try {
      const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
      const anonKey = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
      if (!supabaseUrl || !anonKey) {
        throw new Error("Verification service is not configured.");
      }
      const response = await fetch(`${supabaseUrl}/functions/v1/guardian-consent`, {
        method: "POST",
        headers: {
          apikey: anonKey,
          "content-type": "application/json",
        },
        referrerPolicy: "no-referrer",
        body: JSON.stringify({ action, token, revokeToken }),
      });
      const body = await response.json().catch(() => ({}));
      if (!response.ok) {
        throw new Error(String(body.error ?? "Verification could not be completed."));
      }
      if (body.status === "declined") {
        setStatus("declined");
        setMessage("The guardian consent request was declined.");
      } else if (body.status === "revoked") {
        setStatus("revoked");
        setMessage("Guardian consent was revoked. Teen access is now restricted.");
      } else {
        setStatus("verified");
        setMessage("Guardian consent was verified successfully. You can revoke it below.");
      }
    } catch (error) {
      setStatus("error");
      setMessage(error instanceof Error ? error.message : "Verification could not be completed.");
    }
  }

  return (
    <main className="min-h-screen bg-[#326DBB] px-6 py-12 text-slate-900">
      <section className="mx-auto max-w-lg rounded-2xl bg-white p-8 shadow-xl">
        <h1 className="text-2xl font-bold">VYOM guardian consent</h1>
        <p className="mt-3 text-sm text-slate-600">
          Confirm whether you approve this teenager&apos;s VYOM social account. Declining or
          leaving this page has no effect.
        </p>
        {status === "verified" && (
          <p className="mt-6 rounded-lg bg-emerald-50 p-4 font-medium text-emerald-800">{message}</p>
        )}
        {status === "declined" && (
          <p className="mt-6 rounded-lg bg-amber-50 p-4 font-medium text-amber-900">{message}</p>
        )}
        {status === "revoked" && (
          <p className="mt-6 rounded-lg bg-amber-50 p-4 font-medium text-amber-900">{message}</p>
        )}
        {status === "error" && (
          <p className="mt-6 rounded-lg bg-red-50 p-4 font-medium text-red-800">{message}</p>
        )}
        {(status === "idle" || status === "working" || status === "error") && (
          <div className="mt-6 flex flex-col gap-3 sm:flex-row">
            <button
              type="button"
              disabled={status === "working" || !token || !revokeToken}
              onClick={() => void submit("approve")}
              className="flex-1 rounded-lg bg-[#326DBB] px-4 py-3 font-semibold text-white disabled:opacity-60"
            >
              Approve consent
            </button>
            <button
              type="button"
              disabled={status === "working" || !token}
              onClick={() => void submit("decline")}
              className="flex-1 rounded-lg border border-slate-300 px-4 py-3 font-semibold text-slate-700 disabled:opacity-60"
            >
              Decline
            </button>
            <button
              type="button"
              disabled={status === "working" || !revokeToken}
              onClick={() => void submit("revoke_guardian")}
              className="flex-1 rounded-lg border border-amber-300 px-4 py-3 font-semibold text-amber-900 disabled:opacity-60"
            >
              Revoke consent
            </button>
          </div>
        )}
        {status === "verified" && revokeToken && (
          <button
            type="button"
            onClick={() => void submit("revoke_guardian")}
            className="mt-6 w-full rounded-lg border border-amber-300 px-4 py-3 font-semibold text-amber-900 disabled:opacity-60"
          >
            Revoke consent
          </button>
        )}
      </section>
    </main>
  );
}

export default function GuardianConsentVerifyPage() {
  return (
    <Suspense
      fallback={
        <main className="min-h-screen bg-[#326DBB] px-6 py-12 text-white">
          Loading guardian consent verification...
        </main>
      }
    >
      <GuardianConsentVerifyForm />
    </Suspense>
  );
}
