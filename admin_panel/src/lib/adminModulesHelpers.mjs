export function maskEmail(email) {
  if (typeof email !== "string") return "";
  const trimmed = email.trim();
  const atIdx = trimmed.indexOf("@");
  if (atIdx <= 0) return "***";
  const local = trimmed.slice(0, atIdx);
  const domain = trimmed.slice(atIdx + 1);
  return `${local[0]}***@${domain}`;
}

export function sanitizeGuardianConsentRows(rows) {
  if (!Array.isArray(rows)) return [];
  return rows.map((row) => ({
    id: row.id,
    user_id: row.user_id,
    guardian_email_masked: maskEmail(row.guardian_email),
    status: row.status,
    delivery_status: row.delivery_status ?? null,
    attempt_count: Number(row.attempt_count ?? 0),
    expires_at: row.expires_at ?? null,
    verified_at: row.verified_at ?? null,
    used_at: row.used_at ?? null,
    created_at: row.created_at ?? null,
  }));
}

export function sanitizeEntitlementRows(rows) {
  if (!Array.isArray(rows)) return [];
  return rows.map((row) => ({
    user_id: row.user_id,
    tier: row.tier ?? "free",
    status: row.status ?? "inactive",
    product_id: row.product_id ?? null,
    expires_at: row.expires_at ?? null,
    updated_at: row.updated_at ?? null,
  }));
}

export function normalizePagination(pageRaw, pageSizeRaw) {
  const page = Math.max(1, Number.parseInt(String(pageRaw ?? "1"), 10) || 1);
  const pageSize = Math.min(
    100,
    Math.max(1, Number.parseInt(String(pageSizeRaw ?? "25"), 10) || 25),
  );
  const from = (page - 1) * pageSize;
  const to = from + pageSize - 1;
  return { page, pageSize, from, to };
}

export function validateAdminReason(reason) {
  const trimmed = typeof reason === "string" ? reason.trim() : "";
  if (trimmed.length < 8 || trimmed.length > 500) {
    return {
      ok: false,
      error: "A valid administrative reason (8–500 characters) is required.",
    };
  }
  return { ok: true, reason: trimmed };
}
