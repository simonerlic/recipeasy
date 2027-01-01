import "reflect-metadata";
import { X509Certificate } from "@peculiar/x509";
import { APPLE_ROOT_CA_G3_PEM } from "./apple-root-ca-g3";

export const TRANSACTION_HEADER = "X-Recipeasy-Transaction";
export const EXPECTED_BUNDLE_ID = "dev.serlic.recipeasy";
export const EXPECTED_PRODUCT_ID = "dev.serlic.recipeasypro";

const ALLOWED_ENVIRONMENTS = new Set(["Production", "Sandbox", "Xcode"]);
const WWDR_OID = "1.2.840.113635.100.6.2.1";
const RECEIPT_SIGNING_OID = "1.2.840.113635.100.6.11.1";

export type VerifyFailure = "invalid_proof" | "not_subscribed";

export interface VerifiedTransaction {
  originalTransactionId: string;
  environment: string;
  bundleId: string;
  productId: string;
  expiresDate: number;
}

export type VerifyResult =
  | { ok: true; transaction: VerifiedTransaction }
  | { ok: false; reason: VerifyFailure };

export interface VerifyOptions {
  trustedRootPem?: string;
  nowMs?: number;
  requireAppleOids?: boolean;
}

interface JwsHeader {
  alg?: unknown;
  x5c?: unknown;
}

interface TransactionPayload {
  bundleId?: unknown;
  productId?: unknown;
  originalTransactionId?: unknown;
  expiresDate?: unknown;
  revocationDate?: unknown;
  environment?: unknown;
}

function decodeBase64Url(input: string): Uint8Array {
  const padded = input.replace(/-/g, "+").replace(/_/g, "/");
  const padLength = (4 - (padded.length % 4)) % 4;
  const binary = atob(padded + "=".repeat(padLength));
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

function decodeBase64(input: string): Uint8Array {
  const binary = atob(input);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i += 1) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

function pemToDer(pem: string): Uint8Array {
  const body = pem
    .replace(/-----BEGIN CERTIFICATE-----/g, "")
    .replace(/-----END CERTIFICATE-----/g, "")
    .replace(/\s+/g, "");
  return decodeBase64(body);
}

function bytesEqual(a: Uint8Array, b: Uint8Array): boolean {
  if (a.byteLength !== b.byteLength) {
    return false;
  }
  let diff = 0;
  for (let i = 0; i < a.byteLength; i += 1) {
    diff |= a[i]! ^ b[i]!;
  }
  return diff === 0;
}

function derEcdsaToP1363(der: Uint8Array, size: number): Uint8Array {
  if (der.length < 8 || der[0] !== 0x30) {
    throw new Error("invalid ecdsa der");
  }
  let offset = 2;
  if (der[1]! & 0x80) {
    offset += der[1]! & 0x7f;
  }
  if (der[offset] !== 0x02) {
    throw new Error("invalid ecdsa der");
  }
  const rLen = der[offset + 1]!;
  const r = der.subarray(offset + 2, offset + 2 + rLen);
  offset = offset + 2 + rLen;
  if (der[offset] !== 0x02) {
    throw new Error("invalid ecdsa der");
  }
  const sLen = der[offset + 1]!;
  const s = der.subarray(offset + 2, offset + 2 + sLen);

  const out = new Uint8Array(size * 2);
  out.set(r.subarray(Math.max(0, r.length - size)), size - Math.min(size, r.length));
  out.set(s.subarray(Math.max(0, s.length - size)), size * 2 - Math.min(size, s.length));
  return out;
}

function hasOid(cert: X509Certificate, oid: string): boolean {
  return cert.extensions.some((extension) => extension.type === oid);
}

function parseJson<T>(bytes: Uint8Array): T {
  return JSON.parse(new TextDecoder().decode(bytes)) as T;
}

async function verifyCertificateChain(
  x5c: string[],
  trustedRootPem: string,
  now: Date,
  requireAppleOids: boolean,
): Promise<X509Certificate | null> {
  if (x5c.length < 2 || x5c.length > 3) {
    return null;
  }

  const certs = x5c.map((entry) => new X509Certificate(decodeBase64(entry)));
  const trustedRoot = new X509Certificate(trustedRootPem);
  const leaf = certs[0]!;
  const presentedRoot = certs[certs.length - 1]!;

  if (!bytesEqual(new Uint8Array(presentedRoot.rawData), pemToDer(trustedRootPem))) {
    // Allow a chain that omits the root, as long as the last cert is issued by the trusted root.
    if (certs.length === 3) {
      return null;
    }
    const issuedByRoot = await presentedRoot.verify({ publicKey: trustedRoot, date: now });
    if (!issuedByRoot) {
      return null;
    }
  }

  for (const cert of certs) {
    if (now < cert.notBefore || now > cert.notAfter) {
      return null;
    }
  }

  for (let i = 0; i < certs.length - 1; i += 1) {
    const child = certs[i]!;
    const issuer = certs[i + 1]!;
    const valid = await child.verify({ publicKey: issuer, date: now });
    if (!valid) {
      return null;
    }
  }

  if (certs.length === 2) {
    const valid = await presentedRoot.verify({ publicKey: trustedRoot, date: now });
    if (!valid) {
      return null;
    }
  }

  if (requireAppleOids) {
    const intermediate = certs.length === 3 ? certs[1]! : certs[1]!;
    if (!hasOid(intermediate, WWDR_OID) || !hasOid(leaf, RECEIPT_SIGNING_OID)) {
      return null;
    }
  }

  return leaf;
}

async function verifyEs256(
  leaf: X509Certificate,
  signingInput: string,
  signature: Uint8Array,
): Promise<boolean> {
  const key = await crypto.subtle.importKey(
    "spki",
    leaf.publicKey.rawData,
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["verify"],
  );

  let rawSignature = signature;
  if (signature.length !== 64) {
    try {
      rawSignature = derEcdsaToP1363(signature, 32);
    } catch {
      return false;
    }
  }

  return crypto.subtle.verify(
    { name: "ECDSA", hash: "SHA-256" },
    key,
    rawSignature,
    new TextEncoder().encode(signingInput),
  );
}

export async function verifyTransactionJws(
  jws: string,
  options: VerifyOptions = {},
): Promise<VerifyResult> {
  const trustedRootPem = options.trustedRootPem ?? APPLE_ROOT_CA_G3_PEM;
  const nowMs = options.nowMs ?? Date.now();
  const requireAppleOids = options.requireAppleOids ?? trustedRootPem === APPLE_ROOT_CA_G3_PEM;
  const now = new Date(nowMs);

  const parts = jws.split(".");
  if (parts.length !== 3 || parts.some((part) => part.length === 0)) {
    return { ok: false, reason: "invalid_proof" };
  }

  let header: JwsHeader;
  let payload: TransactionPayload;
  try {
    header = parseJson<JwsHeader>(decodeBase64Url(parts[0]!));
    payload = parseJson<TransactionPayload>(decodeBase64Url(parts[1]!));
  } catch {
    return { ok: false, reason: "invalid_proof" };
  }

  if (header.alg !== "ES256" || !Array.isArray(header.x5c) || header.x5c.length === 0) {
    return { ok: false, reason: "invalid_proof" };
  }

  if (!header.x5c.every((entry) => typeof entry === "string")) {
    return { ok: false, reason: "invalid_proof" };
  }

  let leaf: X509Certificate | null;
  try {
    leaf = await verifyCertificateChain(
      header.x5c as string[],
      trustedRootPem,
      now,
      requireAppleOids,
    );
  } catch {
    return { ok: false, reason: "invalid_proof" };
  }

  if (!leaf) {
    return { ok: false, reason: "invalid_proof" };
  }

  let signatureOk = false;
  try {
    signatureOk = await verifyEs256(leaf, `${parts[0]}.${parts[1]}`, decodeBase64Url(parts[2]!));
  } catch {
    signatureOk = false;
  }
  if (!signatureOk) {
    return { ok: false, reason: "invalid_proof" };
  }

  if (payload.bundleId !== EXPECTED_BUNDLE_ID || payload.productId !== EXPECTED_PRODUCT_ID) {
    return { ok: false, reason: "not_subscribed" };
  }

  if (typeof payload.environment !== "string" || !ALLOWED_ENVIRONMENTS.has(payload.environment)) {
    return { ok: false, reason: "invalid_proof" };
  }

  if (payload.revocationDate !== undefined && payload.revocationDate !== null) {
    return { ok: false, reason: "not_subscribed" };
  }

  if (typeof payload.expiresDate !== "number" || payload.expiresDate <= nowMs) {
    return { ok: false, reason: "not_subscribed" };
  }

  if (
    (typeof payload.originalTransactionId !== "string" &&
      typeof payload.originalTransactionId !== "number") ||
    String(payload.originalTransactionId).length === 0
  ) {
    return { ok: false, reason: "invalid_proof" };
  }

  return {
    ok: true,
    transaction: {
      originalTransactionId: String(payload.originalTransactionId),
      environment: payload.environment,
      bundleId: EXPECTED_BUNDLE_ID,
      productId: EXPECTED_PRODUCT_ID,
      expiresDate: payload.expiresDate,
    },
  };
}
