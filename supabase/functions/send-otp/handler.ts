import { Webhook } from "standardwebhooks";

import { deliver, type MessageProvider } from "./providers.ts";

export type IssueResult = { code: string } | { error: "rate_limited" | "phone_not_supported" };

export interface Dependencies {
  /** The hook secret, as `v1,whsec_<base64>`. */
  secret: string;
  /** In the order to try them: WhatsApp, then SMS. */
  providers: readonly MessageProvider[];
  /** For each channel. Everything must fit in the five seconds that Supabase Auth waits. */
  timeoutMs: number;
  issueCode(phone: string, token: string, testCode: string | null): Promise<IssueResult>;
  /** Withdraws a code that nobody received. */
  discardCode(phone: string, code: string): Promise<void>;
  /** Numbers with this prefix get a fixed code and no message. Never set in production. */
  testNumbers?: { prefix: string; code: string };
  log(line: string): void;
}

const statuses = {
  rate_limited: 429,
  phone_not_supported: 403,
  phone_change_not_supported: 403,
  delivery_failed: 503,
} as const;

/** Supabase Auth reads errors from the body of a 200 response. */
function answer(error?: keyof typeof statuses): Response {
  return Response.json(
    error ? { error: { http_code: statuses[error], message: error } } : {},
  );
}

function read(value: unknown, ...path: string[]): string | null {
  for (const key of path) {
    if (typeof value !== "object" || value === null) return null;
    value = (value as Record<string, unknown>)[key];
  }
  return typeof value === "string" && value !== "" ? value : null;
}

export function createHandler(deps: Dependencies): (request: Request) => Promise<Response> {
  const webhook = new Webhook(deps.secret.replace("v1,whsec_", ""));

  return async (request) => {
    if (request.method !== "POST") return new Response(null, { status: 405 });
    let event: unknown;
    try {
      event = webhook.verify(await request.text(), Object.fromEntries(request.headers));
    } catch {
      return new Response(null, { status: 401 });
    }

    const phone = read(event, "user", "phone");
    const token = read(event, "sms", "otp");
    if (!phone || !token) return new Response(null, { status: 400 });
    // A changed number arrives as sms.phone. Moving an account to another number isn't
    // supported, and must not become a way around the checks for new numbers.
    if ((read(event, "sms", "phone") ?? phone) !== phone) {
      return answer("phone_change_not_supported");
    }

    const isTest = deps.testNumbers !== undefined && phone.startsWith(deps.testNumbers.prefix);
    let issued: IssueResult;
    try {
      issued = await deps.issueCode(phone, token, isTest ? deps.testNumbers!.code : null);
    } catch {
      deps.log("send-otp: could not issue a code");
      return answer("delivery_failed");
    }
    if ("error" in issued) return answer(issued.error);
    if (isTest) return answer();

    // Both languages, because the user's language isn't known before they sign in.
    const message = `${issued.code} هو كود الدخول لـ 4B. ماتشاركوش مع حد.\n` +
      `${issued.code} is your 4B sign-in code. Don't share it.`;
    const { delivered, failed } = await deliver(deps.providers, phone, message, deps.timeoutMs);
    for (const channel of failed) deps.log(`send-otp: ${channel} failed`);
    if (delivered) return answer();
    try {
      await deps.discardCode(phone, issued.code);
    } catch {
      deps.log("send-otp: could not discard a code");
    }
    return answer("delivery_failed");
  };
}
