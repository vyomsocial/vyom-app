// Shared Edge Function security utilities (EDGE-01, EDGE-02)

export function getAllowedOrigins(envOrigin?: string): string[] {
  const raw = envOrigin ?? "https://vyom.app";
  return raw
    .split(",")
    .map((o) => o.trim())
    .filter((o) => o.length > 0);
}

export function buildCorsHeaders(
  req: Request,
  envOrigin?: string,
): Record<string, string> {
  const allowed = getAllowedOrigins(envOrigin);
  const requestOrigin = req.headers.get("Origin")?.trim();
  const matchedOrigin = requestOrigin && allowed.includes(requestOrigin)
    ? requestOrigin
    : allowed[0] ?? "https://vyom.app";

  return {
    "Access-Control-Allow-Origin": matchedOrigin,
    "Access-Control-Allow-Headers":
      "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Vary": "Origin",
  };
}

export class BodyValidationError extends Error {
  status;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

export async function readJsonBodyWithLimit(
  req: Request,
  maxBytes: number,
): Promise<Record<string, unknown>> {
  const rawContentLength = req.headers.get("content-length");
  if (rawContentLength !== null) {
    const parsedLength = Number(rawContentLength);
    if (!Number.isFinite(parsedLength) || parsedLength < 0 || parsedLength > maxBytes) {
      throw new BodyValidationError(413, "Request payload is too large.");
    }
  }

  const rawText = await req.text();
  if (new TextEncoder().encode(rawText).length > maxBytes) {
    throw new BodyValidationError(413, "Request payload is too large.");
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(rawText);
  } catch {
    throw new BodyValidationError(400, "Invalid JSON payload.");
  }

  if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) {
    throw new BodyValidationError(400, "JSON body must be an object.");
  }
  return parsed as Record<string, unknown>;
}

export function escapeXmlDelimiters(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
}
