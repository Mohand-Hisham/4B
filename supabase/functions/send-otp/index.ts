// Send SMS hook for Supabase Auth: issues a six-digit code and delivers it by
// WhatsApp, then SMS. Neither provider exists yet, so only test numbers can sign in.
import { createHandler, type IssueResult } from "./handler.ts";

function required(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`${name} is not set`);
  return value;
}

const url = `${required("SUPABASE_URL")}/rest/v1/rpc`;
const key = required("SUPABASE_SERVICE_ROLE_KEY");

function call(name: string, parameters: unknown, timeoutMs: number): Promise<Response> {
  return fetch(`${url}/${name}`, {
    method: "POST",
    headers: {
      apikey: key,
      Authorization: `Bearer ${key}`,
      "Content-Type": "application/json",
      "Content-Profile": "api",
    },
    body: JSON.stringify(parameters),
    signal: AbortSignal.timeout(timeoutMs),
  });
}

async function issueCode(
  phone: string,
  token: string,
  testCode: string | null,
): Promise<IssueResult> {
  const response = await call("issue_login_code", { phone, token, test_code: testCode }, 1500);
  const body = await response.json();
  if (response.ok && typeof body === "string") return { code: body };
  if (body?.message === "rate_limited" || body?.message === "phone_not_supported") {
    return { error: body.message };
  }
  throw new Error("unexpected answer");
}

async function discardCode(phone: string, code: string): Promise<void> {
  const response = await call("discard_login_code", { phone, code }, 1000);
  await response.body?.cancel();
  if (!response.ok) throw new Error("unexpected answer");
}

// Both must be set, so a missing setting turns test numbers off instead of on.
const prefix = Deno.env.get("OTP_TEST_PREFIX");
const code = Deno.env.get("OTP_TEST_CODE");

Deno.serve(createHandler({
  secret: required("SEND_SMS_HOOK_SECRET"),
  providers: [],
  timeoutMs: 1000,
  issueCode,
  discardCode,
  testNumbers: prefix && code ? { prefix, code } : undefined,
  log: (line) => console.error(line),
}));
