import test from "node:test";
import assert from "node:assert/strict";
import {
  sanitizeAiConfigPayload,
  sanitizeKeySlotRows,
} from "./aiAdminHelpers.mjs";

test("sanitizeAiConfigPayload strips raw api_key and clamps bounds", () => {
  const sanitized = sanitizeAiConfigPayload({
    routing_mode: "smart",
    gemini_model: "gemini-2.5-flash",
    openai_model: "gpt-4o-mini",
    api_key: "AIzaShouldNeverBeStoredInDatabase123456789",
    rotation_interval_minutes: 1, // below min 5
    max_input_tokens: 999999, // above max 16000
  });

  assert.equal(sanitized.api_key, "");
  assert.equal(sanitized.rotation_interval_minutes, 5);
  assert.equal(sanitized.max_input_tokens, 16000);
  assert.equal(sanitized.routing_mode, "smart");
});

test("sanitizeKeySlotRows never exposes raw secret values", () => {
  const rows = sanitizeKeySlotRows([
    {
      provider: "gemini",
      slot_id: "slot_1",
      secret_name: "GEMINI_API_KEY",
      status: "active",
      is_active: true,
      api_key: "AIzaSecretLeakAttempt",
      raw_secret: "sk-secret",
    },
  ]);

  assert.equal(rows.length, 1);
  assert.equal(rows[0].secret_name, "GEMINI_API_KEY");
  assert.equal("api_key" in rows[0], false);
  assert.equal("raw_secret" in rows[0], false);
});
