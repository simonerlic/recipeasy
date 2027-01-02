import "reflect-metadata";
import {
  BasicConstraintsExtension,
  Extension,
  X509Certificate,
  X509CertificateGenerator,
} from "@peculiar/x509";

export interface TestChain {
  rootPem: string;
  x5c: string[];
  leafPrivateKey: CryptoKey;
}

function bytesToBase64(bytes: ArrayBuffer | Uint8Array): string {
  const view = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  let binary = "";
  for (const byte of view) {
    binary += String.fromCharCode(byte);
  }
  return btoa(binary);
}

function bytesToBase64Url(bytes: ArrayBuffer | Uint8Array): string {
  return bytesToBase64(bytes).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
}

async function generateP256(): Promise<CryptoKeyPair> {
  const keys = await crypto.subtle.generateKey({ name: "ECDSA", namedCurve: "P-256" }, true, [
    "sign",
    "verify",
  ]);
  if (!("privateKey" in keys) || !("publicKey" in keys)) {
    throw new Error("expected ECDSA key pair");
  }
  return keys;
}

export async function createTestChain(): Promise<TestChain> {
  const rootKeys = await generateP256();
  const intermediateKeys = await generateP256();
  const leafKeys = await generateP256();

  const root = await X509CertificateGenerator.createSelfSigned({
    name: "CN=Test Root",
    keys: rootKeys,
    extensions: [new BasicConstraintsExtension(true, 2, true)],
  });

  const intermediate = await X509CertificateGenerator.create({
    subject: "CN=Test Intermediate",
    issuer: root.subject,
    publicKey: intermediateKeys.publicKey,
    signingKey: rootKeys.privateKey,
    extensions: [
      new BasicConstraintsExtension(true, 1, true),
      new Extension("1.2.840.113635.100.6.2.1", false, new Uint8Array([0x05, 0x00])),
    ],
  });

  const leaf = await X509CertificateGenerator.create({
    subject: "CN=Test Leaf",
    issuer: intermediate.subject,
    publicKey: leafKeys.publicKey,
    signingKey: intermediateKeys.privateKey,
    extensions: [
      new BasicConstraintsExtension(false, undefined, true),
      new Extension("1.2.840.113635.100.6.11.1", false, new Uint8Array([0x05, 0x00])),
    ],
  });

  return {
    rootPem: root.toString("pem"),
    x5c: [leaf.toString("base64"), intermediate.toString("base64"), root.toString("base64")],
    leafPrivateKey: leafKeys.privateKey,
  };
}

export async function signJws(
  chain: TestChain,
  payload: Record<string, unknown>,
  headerOverrides: Record<string, unknown> = {},
): Promise<string> {
  const header = {
    alg: "ES256",
    x5c: chain.x5c,
    ...headerOverrides,
  };
  const encodedHeader = bytesToBase64Url(new TextEncoder().encode(JSON.stringify(header)));
  const encodedPayload = bytesToBase64Url(new TextEncoder().encode(JSON.stringify(payload)));
  const signingInput = `${encodedHeader}.${encodedPayload}`;
  const signature = await crypto.subtle.sign(
    { name: "ECDSA", hash: "SHA-256" },
    chain.leafPrivateKey,
    new TextEncoder().encode(signingInput),
  );
  return `${signingInput}.${bytesToBase64Url(signature)}`;
}

export function validPayload(overrides: Record<string, unknown> = {}): Record<string, unknown> {
  return {
    bundleId: "dev.serlic.recipeasy",
    productId: "dev.serlic.recipeasypro",
    originalTransactionId: "1000000123456789",
    expiresDate: Date.now() + 60 * 60 * 1000,
    environment: "Sandbox",
    ...overrides,
  };
}

export function validChatBody(overrides: Record<string, unknown> = {}): Record<string, unknown> {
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

export { X509Certificate };
