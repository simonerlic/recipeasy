import { cloudflareTest } from "@cloudflare/vitest-plugin";
import { defineConfig } from "vitest/config";

export default defineConfig({
  plugins: [
    cloudflareTest({
      wrangler: { configPath: "./wrangler.jsonc" },
      miniflare: {
        kvNamespaces: ["RATE_LIMITS"],
        bindings: {
          OPENAI_API_KEY: "test-openai-key",
        },
      },
    }),
  ],
});
