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
const GEMINI_PRICING_PER_1M: Record<string, { input: number; output: number }> = {
  "gemini-2.5-flash-lite": { input: 0.1, output: 0.4 },
  "gemini-2.5-flash": { input: 0.15, output: 0.6 },
  "gemini-2.0-flash": { input: 0.1, output: 0.4 },
  "gemini-2.5-pro": { input: 1.25, output: 5.0 },
};

const GEMINI_ALLOWED_MODELS = new Set(Object.keys(GEMINI_PRICING_PER_1M));

export const geminiAdapter: ProviderAdapter = {
  providerId: "gemini",

  getDefaultModel(taskCategory: TaskCategory, configuredModel?: string): string {
    const trimmed = configuredModel?.trim() ?? "";
    if (trimmed && GEMINI_ALLOWED_MODELS.has(trimmed)) {
      // Cost safeguard: do not send simple chat/icebreakers to Pro unless explicitly needed
      if (
        trimmed === "gemini-2.5-pro" &&
        (taskCategory === "wingman_chat" ||
          taskCategory === "icebreaker" ||
          taskCategory === "general")
      ) {
        return "gemini-2.5-flash";
      }
      return trimmed;
    }
    if (taskCategory === "icebreaker") {
      return "gemini-2.5-flash-lite";
    }
    return "gemini-2.5-flash";
  },

  estimateCostUsd(
    model: string,
    inputTokens: number,
    outputTokens: number,
  ): number {
    const pricing = GEMINI_PRICING_PER_1M[model] ??
      GEMINI_PRICING_PER_1M["gemini-2.5-flash"];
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
    const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(model)}:generateContent`;

    try {
      const response = await fetchFn(url, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-goog-api-key": apiKey,
        },
        signal: AbortSignal.timeout(req.timeoutMs),
        body: JSON.stringify({
          systemInstruction: {
            parts: [{ text: req.systemContext }],
          },
          contents: [
            {
              role: "user",
              parts: [{ text: req.prompt }],
            },
          ],
          generationConfig: {
            temperature: req.temperature,
            maxOutputTokens: req.maxOutputTokens,
          },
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
      const parts = data?.candidates?.[0]?.content?.parts;
      const text = Array.isArray(parts)
        ? parts
            .map((p: Record<string, unknown>) =>
              typeof p?.text === "string" ? p.text : "",
            )
            .join("")
            .trim()
        : "";

      if (!text) {
        throw new ProviderAdapterError({
          kind: "empty_response",
          code: "gemini_empty_response",
          message: "Gemini returned no usable text",
          retryableSameKey: true,
          quarantineKey: false,
          permanentInvalidKey: false,
        });
      }

      const usage = data?.usageMetadata ?? {};
      const inputTokens = Number(usage.promptTokenCount ?? 0) || 0;
      const outputTokens = Number(usage.candidatesTokenCount ?? 0) || 0;
      const latencyMs = Math.max(1, Date.now() - startedAt);

      return {
        provider: "gemini",
        model,
        reply: text,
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
    const targetModel = model || "gemini-2.5-flash";
    const url = `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(targetModel)}`;
    try {
      const response = await fetchFn(url, {
        method: "GET",
        headers: {
          "x-goog-api-key": apiKey,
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
