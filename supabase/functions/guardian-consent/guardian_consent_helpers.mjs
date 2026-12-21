function toHex(bytes) {
  return Array.from(bytes, (byte) => byte.toString(16).padStart(2, "0")).join("");
}

export async function createChallengeTokens(cryptoApi = globalThis.crypto) {
  if (!cryptoApi?.getRandomValues || !cryptoApi?.subtle) {
    throw new Error("Secure cryptography is unavailable");
  }

  const consentBytes = cryptoApi.getRandomValues(new Uint8Array(32));
  const revocationBytes = cryptoApi.getRandomValues(new Uint8Array(32));
  const consentToken = toHex(consentBytes);
  const revocationToken = toHex(revocationBytes);
  const encoder = new TextEncoder();
  const [consentDigest, revocationDigest] = await Promise.all([
    cryptoApi.subtle.digest("SHA-256", encoder.encode(consentToken)),
    cryptoApi.subtle.digest("SHA-256", encoder.encode(revocationToken)),
  ]);

  return {
    consentToken,
    consentTokenHash: toHex(new Uint8Array(consentDigest)),
    revocationToken,
    revocationTokenHash: toHex(new Uint8Array(revocationDigest)),
  };
}

export function guardianEmailConfiguration(fromEmail, appUrl) {
  const sender = typeof fromEmail === "string" ? fromEmail.trim() : "";
  const configuredUrl = typeof appUrl === "string" ? appUrl.trim() : "";
  const emailPattern = /^[A-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Z0-9](?:[A-Z0-9-]{0,61}[A-Z0-9])?(?:\.[A-Z0-9](?:[A-Z0-9-]{0,61}[A-Z0-9])?)+$/i;

  if (sender.length > 254 || !emailPattern.test(sender)) {
    throw new Error("GUARDIAN_CONSENT_FROM_EMAIL is invalid");
  }

  let url;
  try {
    url = new URL(configuredUrl);
  } catch {
    throw new Error("GUARDIAN_CONSENT_APP_URL is invalid");
  }
  const localHttp = url.protocol === "http:" &&
    (url.hostname === "localhost" || url.hostname === "127.0.0.1");
  if (
    (url.protocol !== "https:" && !localHttp) ||
    url.username ||
    url.password ||
    url.search ||
    url.hash ||
    url.pathname !== "/"
  ) {
    throw new Error("GUARDIAN_CONSENT_APP_URL must be a secure origin");
  }

  return { fromEmail: sender, appOrigin: url.origin };
}

export function buildGuardianConsentUrl(appOrigin, consentToken, revocationToken) {
  const url = new URL("/guardian-consent/verify", appOrigin);
  url.searchParams.set("token", consentToken);
  url.searchParams.set("revoke", revocationToken);
  return url.toString();
}

export function resultHttpStatus(result) {
  switch (result?.reason) {
    case "expired":
    case "already_used":
    case "superseded":
    case "guardian_email_changed":
    case "revocation_unavailable":
      return 410;
    case "cooldown":
    case "rate_limited":
      return 429;
    case "not_eligible":
    case "not_verified":
      return 403;
    case "profile_missing":
      return 404;
    default:
      return 400;
  }
}
