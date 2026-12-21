const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export function parseR2Reference(reference) {
  if (typeof reference !== "string") return null;
  const trimmed = reference.trim();
  if (!trimmed.startsWith("r2://")) return null;
  const rest = trimmed.slice(5);
  const parts = rest.split("/");
  if (parts.length !== 2) return null;
  const [ownerId, mediaId] = parts;
  if (!UUID_REGEX.test(ownerId) || !UUID_REGEX.test(mediaId)) return null;
  return { ownerId, mediaId };
}

export async function requestAdminSignedRead({
  token,
  mediaId,
  supabaseUrl,
  anonKey,
  fetchFn = fetch,
}) {
  if (!token || !UUID_REGEX.test(mediaId ?? "")) {
    throw new Error("Invalid admin media preview request.");
  }
  const response = await fetchFn(`${supabaseUrl}/functions/v1/r2-media`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${token}`,
      apikey: anonKey,
    },
    body: JSON.stringify({ action: "admin-sign-read", mediaId }),
  });
  const payload = await response.json().catch(() => ({}));
  if (!response.ok || typeof payload.url !== "string") {
    throw new Error(payload.error || "Could not sign private media URL.");
  }
  return payload.url;
}

export async function requestSuperAdminDeleteKeys({
  token,
  objectKeys,
  bucketName,
  supabaseUrl,
  anonKey,
  fetchFn = fetch,
}) {
  const sanitizedKeys = Array.isArray(objectKeys)
    ? objectKeys
        .filter(
          (k) =>
            typeof k === "string" &&
            k.trim().length > 0 &&
            k.includes("/") &&
            !k.includes("..") &&
            !k.startsWith("/") &&
            !k.includes("\\"),
        )
        .map((k) => k.trim())
    : [];
  if (!token || sanitizedKeys.length === 0) {
    throw new Error("Valid objectKeys and admin token are required.");
  }
  const response = await fetchFn(`${supabaseUrl}/functions/v1/r2-media`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${token}`,
      apikey: anonKey,
    },
    body: JSON.stringify({
      action: "delete-keys",
      objectKeys: sanitizedKeys,
      ...(bucketName ? { bucketName } : {}),
    }),
  });
  const payload = await response.json().catch(() => ({}));
  if (!response.ok || payload.success !== true) {
    throw new Error(payload.error || "Could not delete R2 keys.");
  }
  return payload;
}
