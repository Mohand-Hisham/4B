// Runs against the built admin site and the local stack:
// `pnpm db:start`, `pnpm web:build`, then `pnpm admin:test`.
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";

import { defineConfig, devices } from "@playwright/test";

import { localStack } from "../../tool/local_stack.mjs";

const app = fileURLToPath(new URL("../../apps/admin/", import.meta.url));
const next = createRequire(`${app}package.json`).resolve("next/dist/bin/next");
const { url, publishableKey } = localStack();
const site = (port, supabaseUrl, testPhonePrefix = "") => ({
  command: `"${process.execPath}" "${next}" start --port ${port} --hostname 127.0.0.1`,
  cwd: app,
  url: `http://127.0.0.1:${port}/en/sign-in`,
  reuseExistingServer: false,
  env: {
    SUPABASE_URL: supabaseUrl,
    SUPABASE_PUBLISHABLE_KEY: publishableKey,
    // Empty, as in production, except on the main site.
    TEST_PHONE_PREFIX: testPhonePrefix,
    TEST_SIGN_IN_CODE: "123456",
  },
});

export default defineConfig({
  testDir: ".",
  outputDir: "../../build/admin-test",
  // Traces and screenshots would hold passwords and authenticator secrets.
  use: {
    baseURL: "http://127.0.0.1:4312",
    trace: "off",
    screenshot: "off",
    video: "off",
  },
  forbidOnly: true,
  retries: 0,
  workers: 1,
  reporter: "list",
  projects: [{ name: "chromium", use: devices["Desktop Chrome"] }],
  webServer: [
    site(4312, url, "2010000"),
    // Shows what staff see during an outage.
    site(4313, "http://127.0.0.1:1"),
    // drivers.spec.mjs answers here, as a server that misbehaves.
    site(4314, "http://127.0.0.1:4315"),
  ],
});
