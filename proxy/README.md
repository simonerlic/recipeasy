# Recipeasy subscriber proxy

Cloudflare Worker that keeps the subscriber OpenAI API key off the iOS app. The app sends a StoreKit 2 transaction JWS. This Worker verifies that proof, applies request guardrails, rate limits the subscriber, and forwards the call to OpenAI.

Deployed URL:

`https://recipeasy-proxy.simonerlic.workers.dev/v1/chat/completions`

## Request contract

- Method and path: `POST /v1/chat/completions`
- Header: `X-Recipeasy-Transaction: <Transaction.jwsRepresentation>`
- Body: OpenAI Chat Completions JSON

The Worker checks:

- JWS `alg` is `ES256`
- `x5c` chain verifies up to the embedded Apple Root CA G3
- `bundleId` is `dev.serlic.recipeasy`
- `productId` is `dev.serlic.recipeasypro`
- transaction is not revoked
- `expiresDate` is in the future
- `environment` is `Production`, `Sandbox`, or `Xcode`

Guardrails:

- model must be `gpt-6-luna`
- `reasoning_effort` is forced to `none`
- `max_completion_tokens` is capped at 4000
- request body is capped at 64 KiB
- `response_format.type` must be `json_schema`
- streaming is rejected

## Error contract

Errors are JSON and do not include verification details:

| Status | Code | Meaning |
| --- | --- | --- |
| 401 | `invalid_proof` | Missing or invalid StoreKit proof |
| 402 | `not_subscribed` | Wrong product, revoked, or expired |
| 429 | `rate_limited` | Subscriber or IP limit exceeded |
| 400 | `invalid_request` | Guardrail rejection |
| 413 | `payload_too_large` | Body over 64 KiB |

```json
{ "error": { "code": "invalid_proof", "message": "Invalid subscription proof" } }
```

## Rate limits

- Per subscriber (`originalTransactionId`): 30 requests per hour and 200 per day, stored in KV
- Per IP: 120 requests per 60 seconds via the Workers Rate Limiting binding

## Deploy

You need a Cloudflare account that can create Workers, KV namespaces, and secrets. This repo does not include credentials.

1. Install dependencies:

```sh
cd proxy
npm install
```

2. The KV namespace is already created. `wrangler.jsonc` binds `RATE_LIMITS` to `a46ea292282f43f591d01983121a05aa`. Preview URLs are disabled.

3. Set the OpenAI secret:

```sh
npx wrangler secret put OPENAI_API_KEY
```

4. Deploy:

```sh
npx wrangler deploy
```

Bindings and secrets that must exist:

- Secret: `OPENAI_API_KEY`
- KV namespace binding: `RATE_LIMITS`
- Rate limiting binding: `IP_RATE_LIMITER` (`namespace_id` `6514`, 120 requests / 60 seconds)

The rate limiting namespace ID is an account-local integer. Change `6514` if that ID is already used by another limiter in the same Cloudflare account.

`compatibility_date` is `2026-12-31`, the newest date supported by the current Wrangler/workerd toolchain used to build this Worker.

## Tests

```sh
cd proxy
npm test
```

Tests mock OpenAI and use a generated certificate chain. They do not need Cloudflare credentials.

## Sandbox device check

Xcode StoreKit Testing signs transactions with a local certificate, not Apple Root CA G3. The deployed Worker rejects those proofs. Do not add a production bypass for Xcode-signed tokens.

To verify the success path:

1. Install a development or TestFlight build on a device.
2. Sign in with a Sandbox Apple ID.
3. Subscribe to Recipeasy Pro.
4. Generate a recipe. The app sends `Transaction.jwsRepresentation` in `X-Recipeasy-Transaction`.
5. Confirm the Worker accepts the Sandbox proof and returns a recipe.

`proxy/test/fixtures/apple-sandbox-transaction.jws` is a real Apple-signed Sandbox transaction from another app. The unit test checks that the Worker verifies that Apple chain, then rejects it because the bundle and product IDs are not Recipeasy.
