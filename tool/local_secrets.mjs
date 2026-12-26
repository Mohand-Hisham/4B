// Creates the secrets of the local stack, once: supabase/.env for Supabase Auth and
// supabase/functions/.env for Edge Functions. Git ignores both files, and hosted
// projects have their own secrets.
import { randomBytes } from "node:crypto";
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const at = (path) =>
  fileURLToPath(new URL(`../supabase/${path}`, import.meta.url));

function create(path, text) {
  if (existsSync(at(path))) return;
  writeFileSync(at(path), text, { mode: 0o600 });
  console.log(`Created supabase/${path}`);
}

const secret = `v1,whsec_${randomBytes(32).toString("base64")}`;
create(".env", `SEND_SMS_HOOK_SECRET="${secret}"\n`);
create(
  "functions/.env",
  `${readFileSync(at(".env"), "utf8").trim()}
# Every number that starts with this signs in with this code, and gets no message.
# Never in production: anyone could sign in with these numbers.
OTP_TEST_PREFIX=2010000
OTP_TEST_CODE=123456
`,
);
