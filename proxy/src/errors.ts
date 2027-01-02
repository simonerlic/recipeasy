export type ErrorCode =
  | "invalid_proof"
  | "not_subscribed"
  | "rate_limited"
  | "invalid_request"
  | "payload_too_large"
  | "method_not_allowed"
  | "not_found"
  | "upstream_error";

const STATUS_BY_CODE: Record<ErrorCode, number> = {
  invalid_proof: 401,
  not_subscribed: 402,
  rate_limited: 429,
  invalid_request: 400,
  payload_too_large: 413,
  method_not_allowed: 405,
  not_found: 404,
  upstream_error: 502,
};

const MESSAGE_BY_CODE: Record<ErrorCode, string> = {
  invalid_proof: "Invalid subscription proof",
  not_subscribed: "Subscription required",
  rate_limited: "Too many requests",
  invalid_request: "Invalid request",
  payload_too_large: "Request too large",
  method_not_allowed: "Method not allowed",
  not_found: "Not found",
  upstream_error: "Upstream request failed",
};

export function jsonError(code: ErrorCode, status = STATUS_BY_CODE[code]): Response {
  return Response.json(
    {
      error: {
        code,
        message: MESSAGE_BY_CODE[code],
      },
    },
    {
      status,
      headers: {
        "Cache-Control": "no-store",
      },
    },
  );
}
