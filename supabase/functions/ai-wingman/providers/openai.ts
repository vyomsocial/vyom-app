import type {
  NormalizedAiRequest,
  NormalizedAiResponse,
  ProviderAdapter,
  TaskCategory,
} from "../types.ts";
import {
  classifyHttpStatus,
  classifyThrownError,
  ProviderAdapterError,
} from "./base.ts";

// USD per 1M tokens (approximate standard API pricing for cost tracking)
const OPENAI_PRICING_PER_1M: Record<string, { input: number; output: number }> = {
  "gpt-4o-mini": { input: 0.15, output: 0.6 },
  "gpt-4.1-mini": { input: 0.4, output: 1.6 },
  "gpt-4.1-nano": { input: 0.1, output: 0.4 },
  "gpt-4o": { input: 2.5, output: 10.0 },
};

const OPENAI_ALLOWED_MODELS = new Set(Object.keys(OPENAI_PRICING_PER_1M));

export const openaiAdapter: ProviderAdapter = {
  providerId: "openai",

  getDefaultModel(taskCategory: TaskCategory, configuredModel?: string): string {
    const trimmed = configuredModel?.trim() ?? "";
    if (trimmed && OPENAI_ALLOWED_MODELS.has(trimmed)) {
      // Cost safeguard: avoid routing routine chat/icebreakers to expensive flagship model
      if (
        trimmed === "gpt-4o" &&
        (taskCategory === "wingman_chat" ||
          taskCategory === "icebreaker" ||
          taskCategory === "general")
      ) {
        return "gpt-4o-mini";
      }
      return trimmed;
    }
    if (taskCategory === "icebreaker") {
      return "gpt-4.1-nano";
    }
    return "gpt-4o-mini";
  },

  estimateCostUsd(
    model: string,
    inputTokens: number,
    outputTokens: number,
  ): number {
    const pricing = OPENAI_PRICING_PER_1M[model] ??
      OPENAI_PRICING_PER_1M["gpt-4o-mini"];
    const cost =
      (inputTokens * pricing.input + outputTokens * pricing.output) / 1_000_000;
    return Number(cost.toFixed(6));
  },

  async generate(
    req: NormalizedAiRequest,
    apiKey: string,
    fetchFn: typeof fetch = fetch,
  ): Promise<NormalizedAiResponse> {
    const startedAt = Date.now();
    const model = req.model || this.getDefaultModel(req.taskCategory);
    const url = "https://api.openai.com/v1/chat/completions";

    try {
      const response = await fetchFn(url, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Authorization": `Bearer ${apiKey}`,
        },
        signal: AbortSignal.timeout(req.timeoutMs),
        body: JSON.stringify({
          model,
          temperature: req.temperature,
          max_tokens: req.maxOutputTokens,
          messages: [
            { role: "system", content: req.systemContext },
            { role: "user", content: req.prompt },
          ],
        }),
      });

      if (!response.ok) {
        const errBody = await response.text().catch(() => "");
        await response.body?.cancel?.().catch(() => undefined);
        throw new ProviderAdapterError(
          classifyHttpStatus(response.status, errBody),
        );
      }

      const data = await response.json();
      const text = data?.choices?.[0]?.message?.content;
      const trimmed = typeof text === "string" ? text.trim() : "";

      if (!trimmed) {
        throw new ProviderAdapterError({
          kind: "empty_response",
          code: "openai_empty_response",
          message: "OpenAI returned no usable text",
          retryableSameKey: true,
          quarantineKey: false,
          permanentInvalidKey: false,
        });
      }

      const usage = data?.usage ?? {};
      const inputTokens = Number(usage.prompt_tokens ?? 0) || 0;
      const outputTokens = Number(usage.completion_tokens ?? 0) || 0;
      const latencyMs = Math.max(1, Date.now() - startedAt);

      return {
        provider: "openai",
        model,
        reply: trimmed,
        inputTokens,
        outputTokens,
        estimatedCostUsd: this.estimateCostUsd(
          model,
          inputTokens,
          outputTokens,
        ),
        latencyMs,
      };
    } catch (err) {
      throw new ProviderAdapterError(classifyThrownError(err));
    }
  },

  async healthCheck(
    model: string,
    apiKey: string,
    timeoutMs: number,
    fetchFn: typeof fetch = fetch,
  ): Promise<{ ok: boolean; latencyMs: number; errorCode?: string }> {
    const startedAt = Date.now();
    const targetModel = model || "gpt-4o-mini";
    const url = `https://api.openai.com/v1/models/${encodeURIComponent(targetModel)}`;
    try {
      const response = await fetchFn(url, {
        method: "GET",
        headers: {
          "Authorization": `Bearer ${apiKey}`,
        },
        signal: AbortSignal.timeout(timeoutMs),
      });
      const latencyMs = Math.max(1, Date.now() - startedAt);
      if (!response.ok) {
        const errBody = await response.text().catch(() => "");
        await response.body?.cancel?.().catch(() => undefined);
        const detail = classifyHttpStatus(response.status, errBody);
        return { ok: false, latencyMs, errorCode: detail.code };
      }
      await response.body?.cancel?.().catch(() => undefined);
      return { ok: true, latencyMs };
    } catch (err) {
      const detail = classifyThrownError(err);
      return {
        ok: false,
        latencyMs: Math.max(1, Date.now() - startedAt),
        errorCode: detail.code,
      };
    }
  },
};
