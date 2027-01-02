import "reflect-metadata";
import { jsonError } from "./errors";
import { applyGuardrails, MAX_BODY_BYTES } from "./guardrails";
import { TRANSACTION_HEADER, verifyTransactionJws, type VerifyOptions } from "./jws";
import { enforceRateLimits } from "./rate-limit";

const OPENAI_CHAT_COMPLETIONS_URL = "https://api.openai.com/v1/chat/completions";

export interface ProxyEnv extends Env {
  OPENAI_API_KEY: string;
}

export interface HandlerDeps {
  fetchImpl?: typeof fetch;
  verifyOptions?: VerifyOptions;
  now?: Date;
}

function clientIp(request: Request): string {
  return request.headers.get("CF-Connecting-IP") ?? request.headers.get("X-Forwarded-For") ?? "unknown";
}

async function readBodyWithLimit(request: Request): Promise<{ bytes: Uint8Array; text: string } | Response> {
  const contentLength = request.headers.get("Content-Length");
  if (contentLength) {
    const length = Number.parseInt(contentLength, 10);
    if (Number.isFinite(length) && length > MAX_BODY_BYTES) {
      return jsonError("payload_too_large");
    }
  }

  const buffer = await request.arrayBuffer();
  if (buffer.byteLength > MAX_BODY_BYTES) {
    return jsonError("payload_too_large");
  }

  return {
    bytes: new Uint8Array(buffer),
    text: new TextDecoder().decode(buffer),
  };
}

export async function handleRequest(
  request: Request,
  env: ProxyEnv,
  deps: HandlerDeps = {},
): Promise<Response> {
  const url = new URL(request.url);

  if (url.pathname !== "/v1/chat/completions") {
    return jsonError("not_found");
  }

  if (request.method !== "POST") {
    return jsonError("method_not_allowed");
  }

  const proof = request.headers.get(TRANSACTION_HEADER);
  if (!proof) {
    return jsonError("invalid_proof");
  }

  const verified = await verifyTransactionJws(proof, {
    ...deps.verifyOptions,
    nowMs: deps.now?.getTime() ?? deps.verifyOptions?.nowMs,
  });
  if (!verified.ok) {
    return jsonError(verified.reason);
  }

  console.log(
    JSON.stringify({
      message: "subscriber_proof_accepted",
      environment: verified.transaction.environment,
    }),
  );

  const allowed = await enforceRateLimits(
    env,
    verified.transaction.originalTransactionId,
    clientIp(request),
    deps.now ?? new Date(),
  );
  if (!allowed) {
    return jsonError("rate_limited");
  }

  const body = await readBodyWithLimit(request);
  if (body instanceof Response) {
    return body;
  }

  const guarded = applyGuardrails(body.text, body.bytes.byteLength);
  if (!guarded.ok) {
    return jsonError(guarded.code);
  }

  if (!env.OPENAI_API_KEY) {
    return jsonError("upstream_error");
  }

  const fetchImpl = deps.fetchImpl ?? fetch;
  let upstream: Response;
  try {
    upstream = await fetchImpl(OPENAI_CHAT_COMPLETIONS_URL, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${env.OPENAI_API_KEY}`,
      },
      body: JSON.stringify(guarded.body),
    });
  } catch {
    return jsonError("upstream_error");
  }

  const headers = new Headers();
  const contentType = upstream.headers.get("Content-Type");
  if (contentType) {
    headers.set("Content-Type", contentType);
  }
  headers.set("Cache-Control", "no-store");

  return new Response(upstream.body, {
    status: upstream.status,
    headers,
  });
}

export default {
  async fetch(request: Request, env: ProxyEnv): Promise<Response> {
    return handleRequest(request, env);
  },
} satisfies ExportedHandler<ProxyEnv>;
