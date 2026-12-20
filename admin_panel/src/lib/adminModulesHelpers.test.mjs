import test from "node:test";
import assert from "node:assert/strict";
import {
  maskEmail,
  normalizePagination,
  sanitizeEntitlementRows,
  sanitizeGuardianConsentRows,
  validateAdminReason,
} from "./adminModulesHelpers.mjs";

test("maskEmail hides local-part characters and never leaks raw email", () => {
  assert.equal(maskEmail("parent@example.com"), "p***@example.com");
  assert.equal(maskEmail("invalid"), "***");
  assert.equal(maskEmail(null), "");
});

test("sanitizeGuardianConsentRows strips token_hash and raw guardian_email", () => {
  const rows = sanitizeGuardianConsentRows([
    {
      id: "c1",
      user_id: "u1",
      guardian_email: "guardian@domain.org",
      token_hash: "secret-hash",
      revocation_token_hash: "secret-rev-hash",
      status: "pending",
      attempt_count: 1,
    },
  ]);
  assert.equal(rows[0].guardian_email_masked, "g***@domain.org");
  assert.equal("guardian_email" in rows[0], false);
  assert.equal("token_hash" in rows[0], false);
  assert.equal("revocation_token_hash" in rows[0], false);
});

test("sanitizeEntitlementRows strips purchase_token_hash", () => {
  const rows = sanitizeEntitlementRows([
    {
      user_id: "u1",
      tier: "premium",
      status: "active",
      product_id: "vyom_premium",
      purchase_token_hash: "sha256-secret",
    },
  ]);
  assert.equal("purchase_token_hash" in rows[0], false);
  assert.equal(rows[0].tier, "premium");
});

test("normalizePagination clamps page and pageSize safely", () => {
  assert.deepEqual(normalizePagination("2", "50"), {
    page: 2,
    pageSize: 50,
    from: 50,
    to: 99,
  });
  assert.deepEqual(normalizePagination("-5", "999"), {
    page: 1,
    pageSize: 100,
    from: 0,
    to: 99,
  });
});

test("validateAdminReason enforces 8..500 characters", () => {
  assert.equal(validateAdminReason("short").ok, false);
  assert.equal(validateAdminReason("Verified age documentation").ok, true);
});
