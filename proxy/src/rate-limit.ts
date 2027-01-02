export const SUBSCRIBER_HOURLY_LIMIT = 30;
export const SUBSCRIBER_DAILY_LIMIT = 200;

export interface RateLimitBindings {
  RATE_LIMITS: KVNamespace;
  IP_RATE_LIMITER: RateLimit;
}

function hourStamp(now: Date): string {
  return now.toISOString().slice(0, 13);
}

function dayStamp(now: Date): string {
  return now.toISOString().slice(0, 10);
}

async function readCount(kv: KVNamespace, key: string): Promise<number> {
  const raw = await kv.get(key);
  if (!raw) {
    return 0;
  }
  const parsed = Number.parseInt(raw, 10);
  return Number.isFinite(parsed) ? parsed : 0;
}

async function increment(kv: KVNamespace, key: string, ttlSeconds: number): Promise<number> {
  const next = (await readCount(kv, key)) + 1;
  await kv.put(key, String(next), { expirationTtl: ttlSeconds });
  return next;
}

export async function enforceRateLimits(
  env: RateLimitBindings,
  originalTransactionId: string,
  ip: string,
  now = new Date(),
): Promise<boolean> {
  const ipKey = ip || "unknown";
  const ipResult = await env.IP_RATE_LIMITER.limit({ key: ipKey });
  if (!ipResult.success) {
    return false;
  }

  const hourKey = `sub:h:${originalTransactionId}:${hourStamp(now)}`;
  const dayKey = `sub:d:${originalTransactionId}:${dayStamp(now)}`;

  const hourCount = await readCount(env.RATE_LIMITS, hourKey);
  const dayCount = await readCount(env.RATE_LIMITS, dayKey);
  if (hourCount >= SUBSCRIBER_HOURLY_LIMIT || dayCount >= SUBSCRIBER_DAILY_LIMIT) {
    return false;
  }

  await increment(env.RATE_LIMITS, hourKey, 2 * 60 * 60);
  await increment(env.RATE_LIMITS, dayKey, 2 * 24 * 60 * 60);
  return true;
}
