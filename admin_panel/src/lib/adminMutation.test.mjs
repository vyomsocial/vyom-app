import test from "node:test";
import assert from "node:assert/strict";
import { validateAdminMutationResponse } from "./adminMutation.mjs";

test("successful admin mutation is confirmed by status and body", () => {
  assert.equal(
    validateAdminMutationResponse(200, { ok: true }, "Update failed"),
    null,
  );
});

test("failed HTTP status returns a useful error", () => {
  assert.equal(
    validateAdminMutationResponse(403, { error: "Admin access required" }, "Update failed"),
    "Admin access required",
  );
});

test("body without ok is not treated as success", () => {
  assert.equal(
    validateAdminMutationResponse(200, { data: null }, "Save failed"),
    "Save failed (200)",
  );
});
