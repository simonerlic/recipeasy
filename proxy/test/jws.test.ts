import { describe, expect, it } from "vitest";
import { verifyTransactionJws } from "../src/jws";
import { appleSandboxTransactionJws as appleSandboxJws } from "./fixtures/apple-sandbox-transaction";
import { createTestChain, signJws, validPayload } from "./helpers";

describe("verifyTransactionJws", () => {
  it("accepts a valid sandbox transaction", async () => {
    const chain = await createTestChain();
    const jws = await signJws(chain, validPayload({ environment: "Sandbox" }));
    const result = await verifyTransactionJws(jws, {
      trustedRootPem: chain.rootPem,
      requireAppleOids: true,
    });
    expect(result.ok).toBe(true);
    if (result.ok) {
      expect(result.transaction.environment).toBe("Sandbox");
      expect(result.transaction.originalTransactionId).toBe("1000000123456789");
    }
  });

  it("accepts Xcode and Production environments", async () => {
    const chain = await createTestChain();
    for (const environment of ["Xcode", "Production"]) {
      const jws = await signJws(chain, validPayload({ environment }));
      const result = await verifyTransactionJws(jws, {
        trustedRootPem: chain.rootPem,
        requireAppleOids: true,
      });
      expect(result.ok).toBe(true);
    }
  });

  it("rejects a malformed token", async () => {
    const result = await verifyTransactionJws("not-a-jws");
    expect(result).toEqual({ ok: false, reason: "invalid_proof" });
  });

  it("rejects a token with the wrong algorithm", async () => {
    const chain = await createTestChain();
    const jws = await signJws(chain, validPayload(), { alg: "none" });
    const result = await verifyTransactionJws(jws, { trustedRootPem: chain.rootPem });
    expect(result).toEqual({ ok: false, reason: "invalid_proof" });
  });

  it("rejects a token whose chain does not reach the trusted root", async () => {
    const chain = await createTestChain();
    const other = await createTestChain();
    const jws = await signJws(chain, validPayload());
    const result = await verifyTransactionJws(jws, { trustedRootPem: other.rootPem });
    expect(result).toEqual({ ok: false, reason: "invalid_proof" });
  });

  it("rejects a tampered payload", async () => {
    const chain = await createTestChain();
    const jws = await signJws(chain, validPayload());
    const [header, , signature] = jws.split(".");
    const tamperedPayload = btoa(JSON.stringify(validPayload({ productId: "other" })))
      .replace(/\+/g, "-")
      .replace(/\//g, "_")
      .replace(/=+$/g, "");
    const result = await verifyTransactionJws(`${header}.${tamperedPayload}.${signature}`, {
      trustedRootPem: chain.rootPem,
    });
    expect(result).toEqual({ ok: false, reason: "invalid_proof" });
  });

  it("rejects the wrong bundle or product as not subscribed", async () => {
    const chain = await createTestChain();
    const wrongBundle = await signJws(chain, validPayload({ bundleId: "com.example.app" }));
    const wrongProduct = await signJws(chain, validPayload({ productId: "other.product" }));
    expect(
      await verifyTransactionJws(wrongBundle, { trustedRootPem: chain.rootPem }),
    ).toEqual({ ok: false, reason: "not_subscribed" });
    expect(
      await verifyTransactionJws(wrongProduct, { trustedRootPem: chain.rootPem }),
    ).toEqual({ ok: false, reason: "not_subscribed" });
  });

  it("rejects revoked or expired subscriptions", async () => {
    const chain = await createTestChain();
    const revoked = await signJws(chain, validPayload({ revocationDate: Date.now() - 1000 }));
    const expired = await signJws(chain, validPayload({ expiresDate: Date.now() - 1000 }));
    expect(await verifyTransactionJws(revoked, { trustedRootPem: chain.rootPem })).toEqual({
      ok: false,
      reason: "not_subscribed",
    });
    expect(await verifyTransactionJws(expired, { trustedRootPem: chain.rootPem })).toEqual({
      ok: false,
      reason: "not_subscribed",
    });
  });

  it("verifies a real Apple sandbox JWS chain and rejects the foreign app ids", async () => {
    const result = await verifyTransactionJws(appleSandboxJws, {
      nowMs: 1_714_144_500_000,
    });
    expect(result).toEqual({ ok: false, reason: "not_subscribed" });
  });

  it("rejects a locally signed Xcode-style proof against Apple Root CA G3", async () => {
    const chain = await createTestChain();
    const jws = await signJws(chain, validPayload({ environment: "Xcode" }));
    const result = await verifyTransactionJws(jws);
    expect(result).toEqual({ ok: false, reason: "invalid_proof" });
  });
});
