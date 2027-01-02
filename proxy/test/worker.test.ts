import { env } from "cloudflare:workers";
import { describe, expect, it } from "vitest";
import { handleRequest, type ProxyEnv } from "../src/index";
import { TRANSACTION_HEADER } from "../src/jws";
import { SUBSCRIBER_HOURLY_LIMIT } from "../src/rate-limit";
import { createTestChain, signJws, validChatBody, validPayload } from "./helpers";

const proxyEnv = env as unknown as ProxyEnv;

async function authorizedRequest(
  chain: Awaited<ReturnType<typeof createTestChain>>,
  body: Record<string, unknown> = validChatBody(),
  payloadOverrides: Record<string, unknown> = {},
  ip = "203.0.113.10",
): Promise<Request> {
  const jws = await signJws(chain, validPayload(payloadOverrides));
  return new Request("https://recipeasy-proxy.example/v1/chat/completions", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      [TRANSACTION_HEADER]: jws,
      "CF-Connecting-IP": ip,
    },
    body: JSON.stringify(body),
  });
}

describe("recipeasy-proxy worker", () => {
  it("returns 401 when the transaction header is missing", async () => {
    const response = await handleRequest(
      new Request("https://recipeasy-proxy.example/v1/chat/completions", {
        method: "POST",
        body: JSON.stringify(validChatBody()),
      }),
      proxyEnv,
    );
    expect(response.status).toBe(401);
    expect(await response.json()).toEqual({
      error: { code: "invalid_proof", message: "Invalid subscription proof" },
    });
  });

  it("returns 401 for an invalid proof", async () => {
    const response = await handleRequest(
      new Request("https://recipeasy-proxy.example/v1/chat/completions", {
        method: "POST",
        headers: { [TRANSACTION_HEADER]: "bad.token.value" },
        body: JSON.stringify(validChatBody()),
      }),
      proxyEnv,
    );
    expect(response.status).toBe(401);
  });

  it("returns 402 for an expired subscription", async () => {
    const chain = await createTestChain();
    const request = await authorizedRequest(chain, validChatBody(), {
      expiresDate: Date.now() - 5_000,
    });
    const response = await handleRequest(request, proxyEnv, {
      verifyOptions: { trustedRootPem: chain.rootPem, requireAppleOids: true },
    });
    expect(response.status).toBe(402);
    expect(await response.json()).toEqual({
      error: { code: "not_subscribed", message: "Subscription required" },
    });
  });

  it("forwards a valid request to OpenAI with guardrails applied", async () => {
    const chain = await createTestChain();
    const request = await authorizedRequest(
      chain,
      validChatBody({ reasoning_effort: "high", max_completion_tokens: 8000 }),
      { originalTransactionId: "forward-1" },
      "203.0.113.20",
    );

    let captured: { url: string; init?: RequestInit } | undefined;
    const response = await handleRequest(request, proxyEnv, {
      verifyOptions: { trustedRootPem: chain.rootPem, requireAppleOids: true },
      fetchImpl: async (input, init) => {
        captured = { url: String(input), init };
        return Response.json({ id: "cmpl_test", choices: [] });
      },
    });

    expect(response.status).toBe(200);
    expect(captured?.url).toBe("https://api.openai.com/v1/chat/completions");
    const forwarded = JSON.parse(String(captured?.init?.body));
    expect(forwarded.model).toBe("gpt-6-luna");
    expect(forwarded.reasoning_effort).toBe("none");
    expect(forwarded.max_completion_tokens).toBe(4000);
    const headers = new Headers(captured?.init?.headers);
    expect(headers.get("Authorization")).toBe("Bearer test-openai-key");
  });

  it("rejects a disallowed model before calling OpenAI", async () => {
    const chain = await createTestChain();
    const request = await authorizedRequest(
      chain,
      validChatBody({ model: "gpt-4o" }),
      { originalTransactionId: "guard-1" },
      "203.0.113.21",
    );
    let called = false;
    const response = await handleRequest(request, proxyEnv, {
      verifyOptions: { trustedRootPem: chain.rootPem, requireAppleOids: true },
      fetchImpl: async () => {
        called = true;
        return new Response("nope");
      },
    });
    expect(response.status).toBe(400);
    expect(called).toBe(false);
  });

  it("rate limits a subscriber after the hourly allowance", async () => {
    const chain = await createTestChain();
    const originalTransactionId = `hourly-${crypto.randomUUID()}`;
    const deps = {
      verifyOptions: { trustedRootPem: chain.rootPem, requireAppleOids: true },
      fetchImpl: async () => Response.json({ ok: true }),
    };

    for (let i = 0; i < SUBSCRIBER_HOURLY_LIMIT; i += 1) {
      const request = await authorizedRequest(
        chain,
        validChatBody(),
        { originalTransactionId },
        "203.0.113.30",
      );
      const response = await handleRequest(request, proxyEnv, deps);
      expect(response.status).toBe(200);
    }

    const limited = await handleRequest(
      await authorizedRequest(chain, validChatBody(), { originalTransactionId }, "203.0.113.30"),
      proxyEnv,
      deps,
    );
    expect(limited.status).toBe(429);
    expect(await limited.json()).toEqual({
      error: { code: "rate_limited", message: "Too many requests" },
    });
  });
});
