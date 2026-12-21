import type { ProviderErrorDetail } from "../types.ts";

export class ProviderAdapterError extends Error {
  readonly detail: ProviderErrorDetail;

  constructor(detail: ProviderErrorDetail) {
    super(detail.message);
    this.name = "ProviderAdapterError";
    this.detail = detail;
  }
}

export function classifyHttpStatus(
  httpStatus: number,
  bodyText: string,
): ProviderErrorDetail {
  const lower = bodyText.toLowerCase();

  if (httpStatus === 401 || httpStatus === 403) {
    return {
      kind: "auth_error",
      httpStatus,
      code: `http_${httpStatus}_auth`,
      message: "Provider authentication or permission failed",
      retryableSameKey: false,
      quarantineKey: true,
      permanentInvalidKey: true,
    };
  }

  if (
    httpStatus === 400 &&
    (lower.includes("api key not valid") ||
      lower.includes("api_key_invalid") ||
      lower.includes("invalid api key") ||
      lower.includes("incorrect api key"))
  ) {
    return {
      kind: "auth_error",
      httpStatus,
      code: "http_400_invalid_key",
      message: "Provider rejected API key",
      retryableSameKey: false,
      quarantineKey: true,
      permanentInvalidKey: true,
    };
  }

  if (httpStatus === 429) {
    return {
      kind: "rate_limit",
      httpStatus,
      code: "http_429_rate_limit",
      message: "Provider rate limit or quota exceeded",
      retryableSameKey: true,
      quarantineKey: true,
      permanentInvalidKey: false,
    };
  }

  if (httpStatus === 400 || httpStatus === 404 || httpStatus === 422) {
    return {
      kind: "invalid_request",
      httpStatus,
      code: `http_${httpStatus}_invalid_request`,
      message: "Provider rejected request parameters or model",
      retryableSameKey: false,
      quarantineKey: false,
      permanentInvalidKey: false,
    };
  }

  if (httpStatus >= 500) {
    return {
      kind: "server_error",
      httpStatus,
      code: `http_${httpStatus}_server`,
      message: "Provider upstream server error",
      retryableSameKey: true,
      quarantineKey: false,
      permanentInvalidKey: false,
    };
  }

  return {
    kind: "server_error",
    httpStatus,
    code: `http_${httpStatus}_unexpected`,
    message: "Unexpected provider response",
    retryableSameKey: false,
    quarantineKey: false,
    permanentInvalidKey: false,
  };
}

export function classifyThrownError(err: unknown): ProviderErrorDetail {
  if (err instanceof ProviderAdapterError) {
    return err.detail;
  }
  const name = err instanceof Error ? err.name : "";
  const msg = err instanceof Error ? err.message : String(err);
  if (
    name === "TimeoutError" ||
    name === "AbortError" ||
    msg.toLowerCase().includes("timed out") ||
    msg.toLowerCase().includes("aborted")
  ) {
    return {
      kind: "timeout",
      code: "provider_timeout",
      message: "Provider request timed out",
      retryableSameKey: true,
      quarantineKey: false,
      permanentInvalidKey: false,
    };
  }
  return {
    kind: "network_error",
    code: "provider_network_error",
    message: "Provider network request failed",
    retryableSameKey: true,
    quarantineKey: false,
    permanentInvalidKey: false,
  };
}
