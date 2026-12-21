import type { KeySlotId, ProviderId } from "./types.ts";

export interface SecretSlotDefinition {
  provider: ProviderId;
  slotId: KeySlotId;
  secretName: string;
}

export const PROVIDER_SECRET_SLOTS: Record<ProviderId, SecretSlotDefinition[]> = {
  gemini: [
    { provider: "gemini", slotId: "slot_1", secretName: "GEMINI_API_KEY" },
    { provider: "gemini", slotId: "slot_2", secretName: "GEMINI_API_KEY_2" },
    { provider: "gemini", slotId: "slot_3", secretName: "GEMINI_API_KEY_3" },
  ],
  openai: [
    { provider: "openai", slotId: "slot_1", secretName: "OPENAI_API_KEY" },
    { provider: "openai", slotId: "slot_2", secretName: "OPENAI_API_KEY_2" },
    { provider: "openai", slotId: "slot_3", secretName: "OPENAI_API_KEY_3" },
  ],
};

export type EnvReader = (name: string) => string | undefined;

export const defaultEnvReader: EnvReader = (name: string) => {
  const denoGlobal = (globalThis as unknown as {
    Deno?: { env?: { get?: (key: string) => string | undefined } };
  }).Deno;
  if (denoGlobal?.env?.get) {
    return denoGlobal.env.get(name);
  }
  const nodeProcess = (globalThis as unknown as {
    process?: { env?: Record<string, string | undefined> };
  }).process;
  return nodeProcess?.env?.[name];
};

export function resolveSlotSecret(
  provider: ProviderId,
  slotId: KeySlotId,
  envReader: EnvReader = defaultEnvReader,
): { secretName: string; apiKey: string | null } {
  const def = PROVIDER_SECRET_SLOTS[provider].find((s) => s.slotId === slotId);
  if (!def) {
    return { secretName: "", apiKey: null };
  }
  const raw = envReader(def.secretName)?.trim() ?? "";
  return {
    secretName: def.secretName,
    apiKey: raw.length > 0 ? raw : null,
  };
}

/**
 * Redacts API key patterns and any known secret values from strings before logging.
 */
export function redactSecrets(
  input: string,
  extraSecrets: string[] = [],
): string {
  let out = input;
  for (const secret of extraSecrets) {
    const trimmed = secret.trim();
    if (trimmed.length >= 6) {
      out = out.split(trimmed).join("[REDACTED_SECRET]");
    }
  }
  // Redact common Google Gemini and OpenAI key formats
  out = out.replace(/AIza[0-9A-Za-z_-]{20,}/g, "[REDACTED_GEMINI_KEY]");
  out = out.replace(/sk-[A-Za-z0-9_-]{16,}/g, "[REDACTED_OPENAI_KEY]");
  out = out.replace(/Bearer\s+[A-Za-z0-9._-]{12,}/gi, "Bearer [REDACTED_TOKEN]");
  return out;
}

export function constantTimeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}
