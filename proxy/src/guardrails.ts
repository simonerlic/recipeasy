export const ALLOWED_MODEL = "gpt-6-luna";
export const MAX_COMPLETION_TOKENS = 4000;
export const MAX_BODY_BYTES = 64 * 1024;

export type GuardrailResult =
  | { ok: true; body: Record<string, unknown> }
  | { ok: false; code: "invalid_request" | "payload_too_large" };

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null && !Array.isArray(value);
}

export function applyGuardrails(rawBody: string, byteLength: number): GuardrailResult {
  if (byteLength > MAX_BODY_BYTES) {
    return { ok: false, code: "payload_too_large" };
  }

  let parsed: unknown;
  try {
    parsed = JSON.parse(rawBody);
  } catch {
    return { ok: false, code: "invalid_request" };
  }

  if (!isRecord(parsed)) {
    return { ok: false, code: "invalid_request" };
  }

  if (parsed.model !== ALLOWED_MODEL) {
    return { ok: false, code: "invalid_request" };
  }

  if (parsed.stream === true) {
    return { ok: false, code: "invalid_request" };
  }

  const responseFormat = parsed.response_format;
  if (!isRecord(responseFormat) || responseFormat.type !== "json_schema") {
    return { ok: false, code: "invalid_request" };
  }

  if (!isRecord(responseFormat.json_schema)) {
    return { ok: false, code: "invalid_request" };
  }

  const sanitized: Record<string, unknown> = { ...parsed };
  sanitized.model = ALLOWED_MODEL;
  sanitized.reasoning_effort = "none";
  sanitized.stream = false;

  const requestedMax = sanitized.max_completion_tokens;
  if (typeof requestedMax === "number" && Number.isFinite(requestedMax)) {
    sanitized.max_completion_tokens = Math.min(
      Math.max(1, Math.floor(requestedMax)),
      MAX_COMPLETION_TOKENS,
    );
  } else {
    sanitized.max_completion_tokens = MAX_COMPLETION_TOKENS;
  }

  delete sanitized.max_tokens;

  return { ok: true, body: sanitized };
}
