import test from "node:test";
import assert from "node:assert/strict";
import { handleWingmanRequest } from "./engine.ts";
import { rotateProviderKeySlot } from "./rotation.ts";
import { redactSecrets, type EnvReader } from "./secrets.ts";
import { SupabaseAiEngineStore, type SupabaseLikeClient } from "./supabaseStore.ts";
import type {
  AiEngineStore,
  AiRequestLogEntry,
  KeySlotId,
  KeySlotRecord,
  ProviderConfig,
  ProviderHealthRecord,
  ProviderId,
  QuotaAndBudgetResult,
  RotationAuditEntry,
} from "./types.ts";

class InMemoryAiEngineStore implements AiEngineStore {
  config: ProviderConfig = {
    routing_mode: "smart",
    gemini_model: "gemini-2.5-flash",
    openai_model: "gpt-4o-mini",
    gemini_enabled: true,
    openai_enabled: true,
    emergency_disable_gemini: false,
    emergency_disable_openai: false,
    auto_rotation_enabled: true,
    rotation_interval_minutes: 360,
    max_input_tokens: 1500,
    max_output_tokens: 400,
    request_timeout_ms: 5000,
    global_daily_budget_usd: 25,
    global_monthly_budget_usd: 500,
    gemini_daily_budget_usd: 15,
    openai_daily_budget_usd: 15,
  };

  health: Record<ProviderId, ProviderHealthRecord> = {
    gemini: {
      provider: "gemini",
      circuit_state: "closed",
      consecutive_failures: 0,
      circuit_opened_at: null,
      cooldown_until: null,
      active_slot_id: "slot_1",
      avg_latency_ms: 120,
      error_rate_pct: 0,
      last_error_code: null,
      last_success_at: null,
      last_health_check_at: null,
      last_health_check_ok: null,
    },
    openai: {
      provider: "openai",
      circuit_state: "closed",
      consecutive_failures: 0,
      circuit_opened_at: null,
      cooldown_until: null,
      active_slot_id: "slot_1",
      avg_latency_ms: 180,
      error_rate_pct: 0,
      last_error_code: null,
      last_success_at: null,
      last_health_check_at: null,
      last_health_check_ok: null,
    },
  };

  slots: KeySlotRecord[] = [
    {
      provider: "gemini",
      slot_id: "slot_1",
      secret_name: "GEMINI_API_KEY",
      status: "active",
      is_active: true,
      consecutive_failures: 0,
      quarantined_until: null,
      last_error_code: null,
      last_validated_at: null,
      last_used_at: null,
      last_rotated_at: null,
      total_requests: 0,
      total_failures: 0,
    },
    {
      provider: "gemini",
      slot_id: "slot_2",
      secret_name: "GEMINI_API_KEY_2",
      status: "standby",
      is_active: false,
      consecutive_failures: 0,
      quarantined_until: null,
      last_error_code: null,
      last_validated_at: null,
      last_used_at: null,
      last_rotated_at: null,
      total_requests: 0,
      total_failures: 0,
    },
    {
      provider: "openai",
      slot_id: "slot_1",
      secret_name: "OPENAI_API_KEY",
      status: "active",
      is_active: true,
      consecutive_failures: 0,
      quarantined_until: null,
      last_error_code: null,
      last_validated_at: null,
      last_used_at: null,
      last_rotated_at: null,
      total_requests: 0,
      total_failures: 0,
    },
    {
      provider: "openai",
      slot_id: "slot_2",
      secret_name: "OPENAI_API_KEY_2",
      status: "standby",
      is_active: false,
      consecutive_failures: 0,
      quarantined_until: null,
      last_error_code: null,
      last_validated_at: null,
      last_used_at: null,
      last_rotated_at: null,
      total_requests: 0,
      total_failures: 0,
    },
  ];

  rateAllowed = true;
  quota: QuotaAndBudgetResult = { allowed: true, plan: "free" };
  logs: AiRequestLogEntry[] = [];
  audits: RotationAuditEntry[] = [];
  locks = new Map<string, string>();

  async getConfig() {
    return this.config;
  }
  async getProviderHealth() {
    return this.health;
  }
  async updateProviderHealth(
    provider: ProviderId,
    patch: Partial<ProviderHealthRecord>,
  ) {
    this.health[provider] = { ...this.health[provider], ...patch };
  }
  async getKeySlots(provider?: ProviderId) {
    return provider
      ? this.slots.filter((s) => s.provider === provider)
      : this.slots;
  }
  async updateKeySlot(
    provider: ProviderId,
    slotId: KeySlotId,
    patch: Partial<KeySlotRecord>,
  ) {
    const idx = this.slots.findIndex(
      (s) => s.provider === provider && s.slot_id === slotId,
    );
    if (idx >= 0) this.slots[idx] = { ...this.slots[idx], ...patch };
  }
  async setActiveKeySlot(provider: ProviderId, slotId: KeySlotId) {
    for (const s of this.slots) {
      if (s.provider === provider) {
        s.is_active = s.slot_id === slotId;
        if (s.is_active) s.status = "active";
      }
    }
  }
  async checkRateLimit() {
    return this.rateAllowed;
  }
  async checkQuotaAndBudget() {
    return this.quota;
  }
  async findDuplicateRequest(userId: string, requestId: string) {
    const match = this.logs.find(
      (l) => l.user_id === userId && l.request_id === requestId,
    );
    return match ? { exists: true, status: match.status } : { exists: false };
  }
  async logRequest(entry: AiRequestLogEntry) {
    this.logs.push(entry);
  }
  async logRotationAudit(entry: RotationAuditEntry) {
    this.audits.push(entry);
  }
  async acquireRotationLock(lockName: string, holder: string) {
    if (this.locks.has(lockName)) return false;
    this.locks.set(lockName, holder);
    return true;
  }
  async releaseRotationLock(lockName: string, holder: string) {
    if (this.locks.get(lockName) === holder) {
      this.locks.delete(lockName);
    }
  }
}

const makeEnv = (vars: Record<string, string>): EnvReader => (name) => vars[name];
const noSleep = async () => {};

function geminiOkResponse(text: string) {
  return new Response(
    JSON.stringify({
      candidates: [{ content: { parts: [{ text }] } }],
      usageMetadata: { promptTokenCount: 40, candidatesTokenCount: 20 },
    }),
    { status: 200, headers: { "Content-Type": "application/json" } },
  );
}

function openaiOkResponse(text: string) {
  return new Response(
    JSON.stringify({
      choices: [{ message: { content: text } }],
      usage: { prompt_tokens: 45, completion_tokens: 25 },
    }),
    { status: 200, headers: { "Content-Type": "application/json" } },
  );
}

test("1. Gemini success & existing AI Wingman response compatibility", async () => {
  const store = new InMemoryAiEngineStore();
  store.config.routing_mode = "gemini_preferred";
  const res = await handleWingmanRequest(
    store,
    { userId: "u1", body: { prompt: "Give me a warm opener" } },
    {
      envReader: makeEnv({ GEMINI_API_KEY: "AIzaFakeGeminiKey1234567890123456" }),
      fetchFn: async () => geminiOkResponse("Try asking about their favorite Sunday ritual!"),
      sleepFn: noSleep,
    },
  );
  assert.equal(res.status, 200);
  assert.equal(res.body.provider, "gemini");
  assert.equal(typeof res.body.reply, "string");
  assert.ok((res.body.reply as string).includes("Sunday ritual"));
});

test("2. OpenAI success", async () => {
  const store = new InMemoryAiEngineStore();
  store.config.routing_mode = "openai_preferred";
  const res = await handleWingmanRequest(
    store,
    { userId: "u1", body: { prompt: "Polish my bio" } },
    {
      envReader: makeEnv({ OPENAI_API_KEY: "sk-proj-fakeopenai1234567890123456" }),
      fetchFn: async () => openaiOkResponse("Curated coffee lover & weekend explorer."),
      sleepFn: noSleep,
    },
  );
  assert.equal(res.status, 200);
  assert.equal(res.body.provider, "openai");
  assert.equal(res.body.reply, "Curated coffee lover & weekend explorer.");
});

test("3. Smart provider selection chooses best eligible provider by task & health", async () => {
  const store = new InMemoryAiEngineStore();
  store.config.routing_mode = "smart";
  // Degrade Gemini latency & error rate so OpenAI wins smart score
  store.health.gemini.avg_latency_ms = 3500;
  store.health.gemini.error_rate_pct = 40;
  const calledUrls: string[] = [];

  const res = await handleWingmanRequest(
    store,
    { userId: "u1", body: { prompt: "Rewrite bio", taskCategory: "bio_rewrite" } },
    {
      envReader: makeEnv({
        GEMINI_API_KEY: "AIzaFakeGeminiKey1234567890123456",
        OPENAI_API_KEY: "sk-proj-fakeopenai1234567890123456",
      }),
      fetchFn: async (url) => {
        calledUrls.push(String(url));
        return openaiOkResponse("Smart routed to OpenAI");
      },
      sleepFn: noSleep,
    },
  );
  assert.equal(res.status, 200);
  assert.equal(res.body.provider, "openai");
  assert.equal(calledUrls.length, 1); // Never sends to both simultaneously
});

test("4. Provider timeout triggers retry and fallback to secondary provider", async () => {
  const store = new InMemoryAiEngineStore();
  store.config.routing_mode = "gemini_preferred";

  const res = await handleWingmanRequest(
    store,
    { userId: "u1", body: { prompt: "Date idea" } },
    {
      envReader: makeEnv({
        GEMINI_API_KEY: "AIzaFakeGeminiKey1234567890123456",
        OPENAI_API_KEY: "sk-proj-fakeopenai1234567890123456",
      }),
      fetchFn: async (url) => {
        if (String(url).includes("generativelanguage")) {
          const err = new Error("The operation timed out");
          err.name = "TimeoutError";
          throw err;
        }
        return openaiOkResponse("Botanical garden walk");
      },
      sleepFn: noSleep,
    },
  );
  assert.equal(res.status, 200);
  assert.equal(res.body.provider, "openai");
  assert.equal(res.body.fallback_used, true);
});

test("5 & 8 & 9. Provider rate limit quarantines failed slot and rotates to slot_2", async () => {
  const store = new InMemoryAiEngineStore();
  store.config.routing_mode = "gemini_preferred";
  const usedKeys: string[] = [];

  const res = await handleWingmanRequest(
    store,
    { userId: "u1", body: { prompt: "Icebreaker" } },
    {
      envReader: makeEnv({
        GEMINI_API_KEY: "AIzaRateLimitedKey1111111111111111",
        GEMINI_API_KEY_2: "AIzaHealthyBackupKey22222222222222",
      }),
      fetchFn: async (_url, init) => {
        const key = (init?.headers as Record<string, string>)["x-goog-api-key"];
        usedKeys.push(key);
        if (key === "AIzaRateLimitedKey1111111111111111") {
          return new Response("Rate limit exceeded", { status: 429 });
        }
        return geminiOkResponse("Recovered via slot_2!");
      },
      sleepFn: noSleep,
    },
  );

  assert.equal(res.status, 200);
  assert.equal(res.body.reply, "Recovered via slot_2!");
  assert.equal(usedKeys.length, 2);
  const slot1 = store.slots.find((s) => s.provider === "gemini" && s.slot_id === "slot_1");
  const slot2 = store.slots.find((s) => s.provider === "gemini" && s.slot_id === "slot_2");
  assert.equal(slot1?.status, "quarantined");
  assert.equal(slot2?.is_active, true);
});

test("6. Provider 5xx triggers safe fallback to OpenAI", async () => {
  const store = new InMemoryAiEngineStore();
  store.config.routing_mode = "gemini_preferred";

  const res = await handleWingmanRequest(
    store,
    { userId: "u1", body: { prompt: "Help me reply" } },
    {
      envReader: makeEnv({
        GEMINI_API_KEY: "AIzaFakeGeminiKey1234567890123456",
        OPENAI_API_KEY: "sk-proj-fakeopenai1234567890123456",
      }),
      fetchFn: async (url) => {
        if (String(url).includes("generativelanguage")) {
          return new Response("Bad Gateway", { status: 502 });
        }
        return openaiOkResponse("OpenAI fallback reply");
      },
      sleepFn: noSleep,
    },
  );

  assert.equal(res.status, 200);
  assert.equal(res.body.provider, "openai");
  assert.equal(res.body.fallback_used, true);
});

test("7. Invalid API key marks slot invalid without retry loop and falls back", async () => {
  const store = new InMemoryAiEngineStore();
  store.config.routing_mode = "gemini_preferred";
  let geminiAttempts = 0;

  const res = await handleWingmanRequest(
    store,
    { userId: "u1", body: { prompt: "Hi" } },
    {
      envReader: makeEnv({
        GEMINI_API_KEY: "AIzaInvalidKey00000000000000000000",
        OPENAI_API_KEY: "sk-proj-fakeopenai1234567890123456",
      }),
      fetchFn: async (url) => {
        if (String(url).includes("generativelanguage")) {
          geminiAttempts++;
          return new Response("API key not valid", { status: 400 });
        }
        return openaiOkResponse("Fallback succeeded");
      },
      sleepFn: noSleep,
    },
  );

  assert.equal(res.status, 200);
  assert.equal(geminiAttempts, 1); // No same-key retry on permanent auth error
  const slot1 = store.slots.find((s) => s.provider === "gemini" && s.slot_id === "slot_1");
  assert.equal(slot1?.status, "invalid");
});

test("10. Rotation lock prevents concurrent rotation", async () => {
  const store = new InMemoryAiEngineStore();
  store.locks.set("ai_rotation_gemini", "other-worker");

  const result = await rotateProviderKeySlot(store, "gemini", {
    envReader: makeEnv({
      GEMINI_API_KEY: "AIzaKey111111111111111111111111111",
      GEMINI_API_KEY_2: "AIzaKey222222222222222222222222222",
    }),
    fetchFn: async () => new Response("{}", { status: 200 }),
  });

  assert.equal(result.rotated, false);
  assert.match(result.reason, /Concurrent rotation/i);
});

test("11. Rotation rollback when replacement key fails health validation", async () => {
  const store = new InMemoryAiEngineStore();
  const result = await rotateProviderKeySlot(store, "gemini", {
    targetSlotId: "slot_2",
    envReader: makeEnv({
      GEMINI_API_KEY: "AIzaKey111111111111111111111111111",
      GEMINI_API_KEY_2: "AIzaBadKey222222222222222222222222",
    }),
    fetchFn: async () => new Response("Unauthorized", { status: 401 }),
  });

  assert.equal(result.rotated, false);
  assert.equal(result.rolledBack, true);
  const slot1 = store.slots.find((s) => s.provider === "gemini" && s.slot_id === "slot_1");
  assert.equal(slot1?.is_active, true);
  assert.ok(store.audits.some((a) => a.action === "rollback" && a.status === "rolled_back"));
});

test("12. Both providers unavailable returns controlled 503 error", async () => {
  const store = new InMemoryAiEngineStore();
  const res = await handleWingmanRequest(
    store,
    { userId: "u1", body: { prompt: "Hello" } },
    {
      envReader: makeEnv({}),
      sleepFn: noSleep,
    },
  );
  assert.equal(res.status, 503);
  assert.equal(res.body.code, "ai_providers_unavailable");
});

test("13. Spending limit / quota reached returns controlled 429 error", async () => {
  const store = new InMemoryAiEngineStore();
  store.quota = {
    allowed: false,
    user_daily_count: 15,
    user_daily_limit: 15,
  };
  const res = await handleWingmanRequest(
    store,
    { userId: "u1", body: { prompt: "Hello" } },
    {
      envReader: makeEnv({ GEMINI_API_KEY: "AIzaFakeGeminiKey1234567890123456" }),
      sleepFn: noSleep,
    },
  );
  assert.equal(res.status, 429);
  assert.equal(res.body.code, "user_quota_exceeded");
});

test("15. Secret redaction strips Gemini and OpenAI keys", () => {
  const raw = "Failed with AIzaSyAbCdEfGhIjKlMnOpQrStUvWxYz123456 and sk-proj-abcdef1234567890123456";
  const safe = redactSecrets(raw);
  assert.ok(!safe.includes("AIzaSy"));
  assert.ok(!safe.includes("sk-proj-"));
  assert.ok(safe.includes("[REDACTED_GEMINI_KEY]"));
  assert.ok(safe.includes("[REDACTED_OPENAI_KEY]"));
});

test("16. Duplicate request protection rejects repeated requestId", async () => {
  const store = new InMemoryAiEngineStore();
  const env = makeEnv({ GEMINI_API_KEY: "AIzaFakeGeminiKey1234567890123456" });
  const first = await handleWingmanRequest(
    store,
    { userId: "u1", body: { prompt: "Opener", requestId: "req-123" } },
    { envReader: env, fetchFn: async () => geminiOkResponse("First reply"), sleepFn: noSleep },
  );
  assert.equal(first.status, 200);

  const dup = await handleWingmanRequest(
    store,
    { userId: "u1", body: { prompt: "Opener", requestId: "req-123" } },
    { envReader: env, fetchFn: async () => geminiOkResponse("Second reply"), sleepFn: noSleep },
  );
  assert.equal(dup.status, 409);
  assert.equal(dup.body.code, "duplicate_request");
});

test("17. SupabaseAiEngineStore falls back to env API keys when ai_key_slots/quota RPC are missing", async () => {
  const missingTable = { code: "PGRST205", message: "relation does not exist" };
  const chain: Record<string, unknown> = {
    select: () => chain,
    eq: () => chain,
    neq: () => chain,
    order: () => Promise.resolve({ data: null, error: missingTable }),
    maybeSingle: () => Promise.resolve({ data: null, error: missingTable }),
    insert: () => Promise.resolve({ data: null, error: missingTable }),
    upsert: () => Promise.resolve({ data: null, error: missingTable }),
    update: () => chain,
    then: (resolve: (v: unknown) => void) =>
      resolve({ data: null, error: missingTable }),
  };
  const fakeClient: SupabaseLikeClient = {
    from: () => chain,
    rpc: async (fn: string) => {
      if (fn === "vyom_check_edge_rate_limit_v1") {
        return { data: true, error: null };
      }
      return { data: null, error: { code: "PGRST202", message: "function not found" } };
    },
  };

  const store = new SupabaseAiEngineStore(fakeClient);
  const env = makeEnv({
    GEMINI_API_KEY: "AIzaFakeGeminiKey1234567890123456",
    OPENAI_API_KEY: "sk-proj-fakeopenai1234567890123456",
  });
  const res = await handleWingmanRequest(
    store,
    { userId: "u1", body: { prompt: "Suggest an icebreaker" } },
    { envReader: env, fetchFn: async () => geminiOkResponse("Ask about their favorite weekend spot!"), sleepFn: noSleep },
  );
  assert.equal(res.status, 200);
  assert.equal(res.body.reply, "Ask about their favorite weekend spot!");
  assert.equal(res.body.provider, "gemini");
});
