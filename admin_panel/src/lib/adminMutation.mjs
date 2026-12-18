export function validateAdminMutationResponse(status, json, fallbackMessage) {
  if (status >= 200 && status < 300 && json?.ok === true) {
    return null;
  }
  if (json?.error && typeof json.error === "string") {
    return json.error;
  }
  return `${fallbackMessage} (${status})`;
}
