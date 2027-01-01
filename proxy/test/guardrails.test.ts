import { describe, expect, it } from "vitest";
import { applyGuardrails, MAX_BODY_BYTES, MAX_COMPLETION_TOKENS } from "../src/guardrails";

function validChatBody(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    model: "gpt-6-luna",
    reasoning_effort: "none",
    temperature: 0.7,
    messages: [{ role: "user", content: "pasta" }],
    response_format: {
      type: "json_schema",
      json_schema: {
        name: "recipe_response",
        strict: true,
        schema: { type: "object" },
      },
    },
    ...overrides,
  };
}

describe("applyGuardrails", () => {
  it("accepts a valid recipe request and forces server-side settings", () => {
    const raw = JSON.stringify(
      validChatBody({
        reasoning_effort: "high",
        max_completion_tokens: 9000,
        stream: false,
      }),
    );
    const result = applyGuardrails(raw, raw.length);
    expect(result.ok).toBe(true);
    if (result.ok) {
      expect(result.body.model).toBe("gpt-6-luna");
      expect(result.body.reasoning_effort).toBe("none");
      expect(result.body.max_completion_tokens).toBe(MAX_COMPLETION_TOKENS);
      expect(result.body.stream).toBe(false);
    }
  });

  it("rejects a disallowed model", () => {
    const raw = JSON.stringify(validChatBody({ model: "gpt-4o" }));
    expect(applyGuardrails(raw, raw.length)).toEqual({ ok: false, code: "invalid_request" });
  });

  it("rejects streaming", () => {
    const raw = JSON.stringify(validChatBody({ stream: true }));
    expect(applyGuardrails(raw, raw.length)).toEqual({ ok: false, code: "invalid_request" });
  });

  it("requires json_schema response_format", () => {
    const raw = JSON.stringify(validChatBody({ response_format: { type: "json_object" } }));
    expect(applyGuardrails(raw, raw.length)).toEqual({ ok: false, code: "invalid_request" });
  });

  it("rejects oversized bodies", () => {
    const raw = JSON.stringify(validChatBody());
    expect(applyGuardrails(raw, MAX_BODY_BYTES + 1)).toEqual({
      ok: false,
      code: "payload_too_large",
    });
  });
});
