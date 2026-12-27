// Writes the local stack's address and publishable key where the apps read them.
// Both files are ignored by git. Run while the local stack is up.
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

import { localStack } from "./local_stack.mjs";

const { url, publishableKey } = localStack();
const at = (path) => fileURLToPath(new URL(`../${path}`, import.meta.url));

// A phone or emulator reaches this computer through `adb reverse tcp:54321 tcp:54321`.
writeFileSync(
  at(".env.dev.json"),
  `${JSON.stringify(
    {
      SUPABASE_URL: url,
      SUPABASE_PUBLISHABLE_KEY: publishableKey,
    },
    null,
    2,
  )}\n`,
);
// The admin site creates test drivers only where test numbers are on.
const functions = readFileSync(at("supabase/functions/.env"), "utf8");
const setting = (name) =>
  functions.match(new RegExp(`^${name}=(.*)$`, "m"))?.[1].trim() ?? "";
writeFileSync(
  at("apps/admin/.env.local"),
  `SUPABASE_URL=${url}
SUPABASE_PUBLISHABLE_KEY=${publishableKey}
TEST_PHONE_PREFIX=${setting("OTP_TEST_PREFIX")}
TEST_SIGN_IN_CODE=${setting("OTP_TEST_CODE")}
`,
);
console.log("Wrote .env.dev.json and apps/admin/.env.local");
