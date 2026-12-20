import assert from "node:assert/strict";
import { createHash, webcrypto } from "node:crypto";
import test from "node:test";

import {
  buildGuardianConsentUrl,
  createChallengeTokens,
  guardianEmailConfiguration,
  resultHttpStatus,
} from "./guardian_consent_helpers.mjs";

test("challenge tokens are independent random values with SHA-256 hashes", async () => {
  const first = await createChallengeTokens(webcrypto);
  const second = await createChallengeTokens(webcrypto);

  assert.match(first.consentToken, /^[0-9a-f]{64}$/);
  assert.match(first.consentTokenHash, /^[0-9a-f]{64}$/);
  assert.match(first.revocationToken, /^[0-9a-f]{64}$/);
  assert.match(first.revocationTokenHash, /^[0-9a-f]{64}$/);
  assert.equal(
    first.consentTokenHash,
    createHash("sha256").update(first.consentToken).digest("hex"),
  );
  assert.equal(
    first.revocationTokenHash,
    createHash("sha256").update(first.revocationToken).digest("hex"),
  );
  assert.notEqual(first.consentToken, first.revocationToken);
  assert.notEqual(first.consentTokenHash, first.revocationTokenHash);
  assert.notEqual(first.consentToken, second.consentToken);
  assert.notEqual(first.revocationToken, second.revocationToken);
});

test("email configuration permits verified HTTPS origins and local development only", () => {
  assert.deepEqual(
    guardianEmailConfiguration("guardian@example.com", "https://vyom.app/"),
    { fromEmail: "guardian@example.com", appOrigin: "https://vyom.app" },
  );
  assert.equal(
    guardianEmailConfiguration("guardian@example.com", "http://localhost:3000")
      .appOrigin,
    "http://localhost:3000",
  );
  assert.throws(
    () => guardianEmailConfiguration("not-an-email", "https://vyom.app"),
    /FROM_EMAIL/,
  );
  assert.throws(
    () => guardianEmailConfiguration("guardian@example.com", "http://vyom.app"),
    /secure origin/,
  );
  assert.throws(
    () => guardianEmailConfiguration("guardian@example.com", "https://user:pass@vyom.app"),
    /secure origin/,
  );
});

test("guardian link contains explicit consent and revocation tokens", () => {
  const link = new URL(buildGuardianConsentUrl(
    "https://vyom.app",
    "consent-token",
    "revoke-token",
  ));
  assert.equal(link.origin, "https://vyom.app");
  assert.equal(link.pathname, "/guardian-consent/verify");
  assert.equal(link.searchParams.get("token"), "consent-token");
  assert.equal(link.searchParams.get("revoke"), "revoke-token");
});

test("server result codes map to safe client HTTP statuses", () => {
  assert.equal(resultHttpStatus({ reason: "expired" }), 410);
  assert.equal(resultHttpStatus({ reason: "rate_limited" }), 429);
  assert.equal(resultHttpStatus({ reason: "not_eligible" }), 403);
  assert.equal(resultHttpStatus({ reason: "profile_missing" }), 404);
  assert.equal(resultHttpStatus({ reason: "unknown" }), 400);
});
