// T-AUTH-1 (delivery and fallback) and T-AUTH-2 (nothing sensitive in the logs).
import { assertEquals, assertFalse } from "@std/assert";
import { Webhook } from "standardwebhooks";

import { createHandler, type Dependencies } from "./handler.ts";
import type { MessageProvider } from "./providers.ts";

const secret = `v1,whsec_${btoa("a test secret that is long enough")}`;
const phone = "201012345678";
const token = "9876543210";
const code = "482913";

function provider(
  channel: "whatsapp" | "sms",
  behaviour: "ok" | "fails" | "hangs",
) {
  const sent: string[] = [];
  const instance: MessageProvider = {
    channel,
    send: (to, message, signal) => {
      if (behaviour === "fails") throw new Error(`cannot reach ${to}: ${message}`);
      if (behaviour === "hangs") {
        return new Promise((_, reject) =>
          signal.addEventListener("abort", () => reject(signal.reason))
        );
      }
      sent.push(`${to}|${message}`);
      return Promise.resolve();
    },
  };
  return { instance, sent };
}

function setup(overrides: Partial<Dependencies> = {}) {
  const issued: unknown[][] = [];
  const discarded: string[][] = [];
  const logs: string[] = [];
  const handler = createHandler({
    secret,
    providers: [],
    timeoutMs: 20,
    issueCode: (...args) => {
      issued.push(args);
      return Promise.resolve({ code: args[2] ?? code });
    },
    discardCode: (...args) => {
      discarded.push(args);
      return Promise.resolve();
    },
    log: (line) => logs.push(line),
    ...overrides,
  });
  return { handler, issued, discarded, logs };
}

function request(body: unknown, sign = secret, at = new Date()) {
  const payload = JSON.stringify(body);
  const id = "msg_1";
  return new Request("http://localhost/send-otp", {
    method: "POST",
    body: payload,
    headers: {
      "webhook-id": id,
      "webhook-timestamp": `${Math.floor(at.getTime() / 1000)}`,
      "webhook-signature": new Webhook(sign.replace("v1,whsec_", "")).sign(id, at, payload),
    },
  });
}

const event = (extra = {}, user = {}) => ({
  user: { id: "u", phone, ...user },
  sms: { otp: token, phone, ...extra },
});

async function outcome(response: Response) {
  const body = await response.json();
  return [response.status, body.error?.http_code ?? null, body.error?.message ?? null];
}

Deno.test("sends the six-digit code by WhatsApp first, and never the token", async () => {
  const whatsapp = provider("whatsapp", "ok");
  const sms = provider("sms", "ok");
  const { handler, issued, discarded } = setup({
    providers: [whatsapp.instance, sms.instance],
  });
  assertEquals(await outcome(await handler(request(event()))), [200, null, null]);
  assertEquals(discarded, []);
  assertEquals(issued, [[phone, token, null]]);
  assertEquals(whatsapp.sent.length, 1);
  assertEquals(whatsapp.sent[0].includes(code), true);
  assertFalse(whatsapp.sent[0].includes(token));
  assertEquals(sms.sent, []);
});

for (const behaviour of ["fails", "hangs"] as const) {
  Deno.test(`falls back to SMS when WhatsApp ${behaviour}`, async () => {
    const sms = provider("sms", "ok");
    const { handler, logs } = setup({
      providers: [provider("whatsapp", behaviour).instance, sms.instance],
    });
    assertEquals(await outcome(await handler(request(event()))), [200, null, null]);
    assertEquals(sms.sent.length, 1);
    assertEquals(logs, ["send-otp: whatsapp failed"]);
  });
}

Deno.test("reports a failure when every channel fails, without leaking anything", async () => {
  const { handler, logs } = setup({
    providers: [provider("whatsapp", "fails").instance, provider("sms", "fails").instance],
  });
  assertEquals(await outcome(await handler(request(event()))), [200, 503, "delivery_failed"]);
  for (const secretText of [phone, token, code, secret]) {
    assertFalse(logs.join("\n").includes(secretText));
  }
});

Deno.test("fails when no provider is configured", async () => {
  const { handler, discarded } = setup();
  assertEquals(await outcome(await handler(request(event()))), [200, 503, "delivery_failed"]);
  assertEquals(discarded, [[phone, code]]);
});

Deno.test("still reports the failure when the code can't be discarded", async () => {
  const { handler, logs } = setup({
    discardCode: () => Promise.reject(new Error(`secret detail ${phone}`)),
  });
  assertEquals(await outcome(await handler(request(event()))), [200, 503, "delivery_failed"]);
  assertEquals(logs, ["send-otp: could not discard a code"]);
});

Deno.test("test numbers get the fixed code and no message", async () => {
  const sms = provider("sms", "ok");
  const { handler, issued } = setup({
    providers: [sms.instance],
    testNumbers: { prefix: "2010000", code: "123456" },
  });
  const user = { phone: "201000000001" };
  const response = await handler(request(event({ phone: user.phone }, user)));
  assertEquals(await outcome(response), [200, null, null]);
  assertEquals(issued, [["201000000001", token, "123456"]]);
  assertEquals(sms.sent, []);
  await handler(request(event()));
  assertEquals(issued[1], [phone, token, null]);
});

for (const [reason, status] of [["rate_limited", 429], ["phone_not_supported", 403]] as const) {
  Deno.test(`passes on ${reason}`, async () => {
    const sms = provider("sms", "ok");
    const { handler } = setup({
      providers: [sms.instance],
      issueCode: () => Promise.resolve({ error: reason }),
    });
    assertEquals(await outcome(await handler(request(event()))), [200, status, reason]);
    assertEquals(sms.sent, []);
  });
}

Deno.test("hides unexpected database errors", async () => {
  const { handler, logs } = setup({
    issueCode: () => Promise.reject(new Error(`secret detail ${phone}`)),
  });
  assertEquals(await outcome(await handler(request(event()))), [200, 503, "delivery_failed"]);
  assertEquals(logs, ["send-otp: could not issue a code"]);
});

Deno.test("refuses to send a code to a different number (phone change)", async () => {
  const { handler, issued } = setup();
  const response = await handler(request(event({ phone: "201099999999" })));
  assertEquals(await outcome(response), [200, 403, "phone_change_not_supported"]);
  assertEquals(issued, []);
});

Deno.test("rejects unsigned, wrongly signed, old and malformed requests", async () => {
  const { handler, issued } = setup();
  const other = `v1,whsec_${btoa("another secret, also long enough")}`;
  const old = new Date(Date.now() - 10 * 60 * 1000);
  const unsigned = new Request("http://localhost", { method: "POST", body: "{}" });
  assertEquals((await handler(unsigned)).status, 401);
  assertEquals((await handler(request(event(), other))).status, 401);
  assertEquals((await handler(request(event(), secret, old))).status, 401);
  assertEquals((await handler(new Request("http://localhost"))).status, 405);
  assertEquals((await handler(request({ user: {}, sms: {} }))).status, 400);
  assertEquals((await handler(request("text"))).status, 400);
  assertEquals(issued, []);
});
