// T-AUTH-1, T-AUTH-2 and T-AUTH-3 through the running local stack: Supabase Auth, its
// hooks, the send-otp function and the Data API together. Needs `pnpm db:start`.
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { randomInt, randomUUID } from "node:crypto";
import { readFileSync } from "node:fs";
import { before, describe, it } from "node:test";

import { addLocalStaff, runLocalSql } from "../tool/local_staff.mjs";
import { localStack } from "../tool/local_stack.mjs";
import { totp } from "./totp.mjs";

const { url, publishableKey, secretKey } = localStack();
const code = "123456";
// Random test numbers, so runs don't share the hourly limit.
const newPhone = (prefix = "2010000") => {
  const digits = 12 - prefix.length;
  const phone = `${prefix}${`${randomInt(10 ** digits)}`.padStart(digits, "0")}`;
  phones.add(phone);
  return phone;
};
// Codes, tokens and passwords must never reach any log.
const secrets = new Set();
const phones = new Set();
const newPassword = () => {
  const password = `${randomUUID()}a1`;
  secrets.add(password);
  return password;
};
const skipResendWait = (phone) =>
  runLocalSql(
    `update auth.users set confirmation_sent_at = now() - interval '2 minutes', recovery_sent_at = now() - interval '2 minutes' where phone = '${phone}'`,
  );

async function call(path, body, { token, key = publishableKey, method } = {}) {
  const response = await fetch(`${url}${path}`, {
    method: method ?? "POST",
    headers: {
      apikey: key,
      "Content-Type": "application/json",
      "Content-Profile": "api",
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  const text = await response.text();
  return { status: response.status, body: text ? JSON.parse(text) : null };
}
const rpc = (name, args, options) =>
  call(`/rest/v1/rpc/${name}`, args, options);
const requestCode = (phone) => call("/auth/v1/otp", { phone });
const verify = (phone, token) =>
  call("/auth/v1/verify", { type: "sms", phone, token });

async function signIn(phone = newPhone(), { request = true } = {}) {
  if (request) assert.equal((await requestCode(phone)).status, 200);
  const redeemed = await rpc("redeem_login_code", { phone, code });
  assert.match(redeemed.body.token, /^\d{6,10}$/);
  secrets.add(redeemed.body.token);
  const { status, body } = await verify(phone, redeemed.body.token);
  assert.equal(status, 200, JSON.stringify(body));
  secrets.add(body.access_token).add(body.refresh_token);
  return { phone, id: body.user.id, ...body };
}

const refresh = (token) =>
  call("/auth/v1/token?grant_type=refresh_token", { refresh_token: token });

async function registerRider(session) {
  const account = await rpc("get_account", {}, { token: session.access_token });
  const { status, body } = await rpc(
    "save_account",
    {
      app: "rider",
      display_name: "Test Rider",
      locale: "en",
      terms_version: account.body.terms_version,
      privacy_version: account.body.privacy_version,
    },
    { token: session.access_token },
  );
  assert.equal(status, 200, JSON.stringify(body));
  return body;
}

async function newStaff(role) {
  const email = `${randomUUID()}@example.test`;
  const password = newPassword();
  const id = await addLocalStaff({ email, password, role });
  const signInStaff = () =>
    call("/auth/v1/token?grant_type=password", { email, password });
  const first = await signInStaff();
  assert.equal(first.status, 200, JSON.stringify(first.body));
  const enrolled = await call(
    "/auth/v1/factors",
    { factor_type: "totp", friendly_name: "test" },
    { token: first.body.access_token },
  );
  assert.equal(enrolled.status, 200, JSON.stringify(enrolled.body));
  secrets.add(enrolled.body.totp.secret);
  const factor = `/auth/v1/factors/${enrolled.body.id}`;
  const challenge = await call(
    `${factor}/challenge`,
    {},
    { token: first.body.access_token },
  );
  const verified = await call(
    `${factor}/verify`,
    { challenge_id: challenge.body.id, code: totp(enrolled.body.totp.secret) },
    { token: first.body.access_token },
  );
  assert.equal(verified.status, 200, JSON.stringify(verified.body));
  return {
    id,
    email,
    signInStaff,
    aal1: first.body.access_token,
    aal2: verified.body.access_token,
    refreshToken: verified.body.refresh_token,
  };
}

describe("phone sign-in", () => {
  it("signs in, registers, refreshes and signs out", async () => {
    const session = await signIn();
    assert.ok(session.expires_in <= 3600);
    const account = await registerRider(session);
    assert.equal(account.rider_status, "active");
    const renewed = await refresh(session.refresh_token);
    assert.equal(renewed.status, 200);
    secrets.add(renewed.body.access_token).add(renewed.body.refresh_token);
    const token = renewed.body.access_token;
    assert.equal((await rpc("get_account", {}, { token })).status, 200);
    const out = await call("/auth/v1/logout", undefined, { token });
    assert.equal(out.status, 204);
    // Signing out works at once, not when the token expires.
    const after = await rpc("get_account", {}, { token });
    assert.equal(after.body.message, "not_authenticated");
  });

  it("never accepts the six-digit code directly at Supabase Auth", async () => {
    const phone = newPhone();
    assert.equal((await requestCode(phone)).status, 200);
    assert.equal((await verify(phone, code)).status, 403);
  });

  it("refuses Auth's own token until the code is redeemed", async () => {
    // The strongest attacker: they already guessed the token inside Supabase Auth.
    const phone = newPhone();
    await requestCode(phone);
    const planted = "424242";
    runLocalSql(
      `update auth.users set confirmation_token = encode(sha224(convert_to('${phone}${planted}', 'UTF8')), 'hex') where phone = '${phone}'`,
    );
    const early = await verify(phone, planted);
    assert.equal(early.status, 403);
    assert.equal(early.body.msg ?? early.body.message, "sign_in_not_allowed");
    assert.equal(early.body.access_token, undefined);
  });

  it("stops after five wrong attempts, even when they race", async () => {
    const phone = newPhone();
    await requestCode(phone);
    const guesses = await Promise.all(
      Array.from({ length: 20 }, () =>
        rpc("redeem_login_code", { phone, code: "000000" }),
      ),
    );
    const errors = guesses.map((guess) => guess.body.error).sort();
    assert.deepEqual(errors, [
      ...Array(15).fill("code_expired"),
      ...Array(5).fill("code_invalid"),
    ]);
    const right = await rpc("redeem_login_code", { phone, code });
    assert.equal(right.body.error, "code_expired");
  });

  it("allows one request a minute for each phone", async () => {
    const phone = newPhone();
    assert.equal((await requestCode(phone)).status, 200);
    const again = await requestCode(phone);
    assert.equal(again.status, 429);
    assert.equal(again.body.error_code, "over_sms_send_rate_limit");
  });

  it("allows five requests an hour for each phone", async () => {
    const phone = newPhone();
    for (let i = 0; i < 6; i++) {
      const { status, body } = await requestCode(phone);
      assert.equal(status, i < 5 ? 200 : 429, JSON.stringify(body));
      if (i === 5) assert.equal(body.msg ?? body.message, "rate_limited");
      // Skips the one-minute wait, which has its own test.
      skipResendWait(phone);
    }
  });

  it("does not claim to have sent a code when no provider exists", async () => {
    // Nothing is sent. A failure must not use up the five requests an hour either.
    const phone = newPhone("2012");
    for (let i = 0; i < 6; i++) {
      const { status, body } = await requestCode(phone);
      assert.equal(status, 503, JSON.stringify(body));
      assert.equal(body.msg ?? body.message, "delivery_failed");
    }
  });

  for (const phone of ["+16505550100", "+20223456789"]) {
    it(`refuses ${phone}`, async () => {
      const { status, body } = await requestCode(phone);
      assert.equal(status, 403);
      assert.equal(body.msg ?? body.message, "phone_not_supported");
    });
  }
});

describe("ways around the code", () => {
  it("refuses email sign-up, email codes and anonymous users", async () => {
    const email = `${randomUUID()}@example.test`;
    const password = newPassword();
    const signUp = await call("/auth/v1/signup", { email, password });
    assert.equal(signUp.status, 403);
    assert.ok((await call("/auth/v1/otp", { email })).status >= 400);
    assert.ok((await call("/auth/v1/signup", {})).status >= 400);
    const count = runLocalSql(
      `select count(*) from auth.users where email = '${email}'`,
    );
    assert.equal(count, "0");
  });

  it("gives no session for a phone sign-up with a password", async () => {
    const phone = newPhone();
    const password = newPassword();
    const signUp = await call("/auth/v1/signup", { phone, password });
    assert.equal(signUp.body.access_token, undefined);
    // The real owner signs in with a code. The planted password must stay useless.
    await signIn(phone, { request: false });
    const planted = await call("/auth/v1/token?grant_type=password", {
      phone,
      password,
    });
    assert.ok(planted.status >= 400);
    assert.equal(planted.body.access_token, undefined);
  });

  it("refuses a password that a phone user added later", async () => {
    const session = await signIn();
    const password = newPassword();
    await call(
      "/auth/v1/user",
      { password },
      { token: session.access_token, method: "PUT" },
    );
    const result = await call("/auth/v1/token?grant_type=password", {
      phone: session.phone,
      password,
    });
    assert.equal(result.status, 403);
    assert.equal(result.body.access_token, undefined);
  });

  it("never links an email to a phone account", async () => {
    // Otherwise a borrowed phone gives a sign-in link that outlives every session.
    const session = await signIn();
    const email = `${randomUUID()}@example.test`;
    const added = await call(
      "/auth/v1/user",
      { email },
      { token: session.access_token, method: "PUT" },
    );
    assert.ok(added.status >= 400);
    const stored = runLocalSql(
      `select count(*) from auth.users where email = '${email}' or email_change = '${email}'`,
    );
    assert.equal(stored, "0");
    // The account itself still works.
    const token = session.access_token;
    assert.equal((await rpc("get_account", {}, { token })).status, 200);
  });

  it("refuses to move an account to another number", async () => {
    const session = await signIn();
    const { status } = await call(
      "/auth/v1/user",
      { phone: newPhone() },
      { token: session.access_token, method: "PUT" },
    );
    assert.equal(status, 403);
  });

  it("does not let clients issue codes or call staff functions", async () => {
    const args = { phone: newPhone(), token: "1234567890", test_code: null };
    assert.equal((await rpc("issue_login_code", args)).status, 401);
    const session = await signIn();
    const token = session.access_token;
    assert.equal((await rpc("issue_login_code", args, { token })).status, 403);
    const me = await rpc("admin_get_me", {}, { token });
    assert.equal(me.body.message, "not_allowed");
  });

  it("rejects an unsigned call to send-otp", async () => {
    const { status } = await fetch(`${url}/functions/v1/send-otp`, {
      method: "POST",
      body: "{}",
    });
    assert.equal(status, 401);
  });
});

describe("staff sign-in and lost access", () => {
  let admin;
  before(async () => {
    admin = await newStaff("super_admin");
  });

  it("needs MFA", async () => {
    const before = await rpc("admin_get_me", {}, { token: admin.aal1 });
    assert.equal(before.body.message, "mfa_required");
    const after = await rpc("admin_get_me", {}, { token: admin.aal2 });
    assert.deepEqual(after.body, { role: "super_admin", email: admin.email });
  });

  it("refuses an email account without a staff role", async () => {
    const credentials = {
      email: `${randomUUID()}@example.test`,
      password: newPassword(),
    };
    const created = await call(
      "/auth/v1/admin/users",
      { ...credentials, email_confirm: true },
      { key: secretKey },
    );
    assert.equal(created.status, 200);
    const result = await call(
      "/auth/v1/token?grant_type=password",
      credentials,
    );
    assert.equal(result.status, 403);
    assert.equal(result.body.access_token, undefined);
  });

  it("cuts off revoked staff at once", async () => {
    const support = await newStaff("support");
    const revoked = await rpc(
      "admin_save_staff",
      { user_id: support.id, role: "support", active: false, reason: "Left" },
      { token: admin.aal2 },
    );
    assert.equal(revoked.status, 204, JSON.stringify(revoked.body));
    const me = await rpc("admin_get_me", {}, { token: support.aal2 });
    assert.equal(me.body.message, "not_authenticated");
    assert.ok((await refresh(support.refreshToken)).status >= 400);
    assert.equal((await support.signInStaff()).status, 403);
  });

  it("cuts off a suspended rider at once, and explains it next time", async () => {
    const session = await signIn();
    await registerRider(session);
    const suspended = await rpc(
      "admin_set_rider_status",
      { user_id: session.id, status: "suspended", reason: "Test" },
      { token: admin.aal2 },
    );
    assert.equal(suspended.status, 204, JSON.stringify(suspended.body));
    const old = await rpc("get_account", {}, { token: session.access_token });
    assert.equal(old.body.message, "not_authenticated");
    assert.ok((await refresh(session.refresh_token)).status >= 400);

    skipResendWait(session.phone);
    const again = await signIn(session.phone);
    const account = await rpc("get_account", {}, { token: again.access_token });
    assert.equal(account.body.rider_status, "suspended");
  });
});

describe("logs", () => {
  it("contain no code, token or password, and no phone number of ours", () => {
    assert.ok(secrets.size > 10 && phones.size > 3);
    for (const container of ["auth", "rest", "kong", "edge_runtime", "db"]) {
      // Containers log to both streams.
      const { stdout, stderr, status } = spawnSync(
        "docker",
        ["logs", "--since", "10m", `supabase_${container}_fourb`],
        { encoding: "utf8", maxBuffer: 1 << 28 },
      );
      assert.equal(status, 0);
      const logs = stdout + stderr;
      // The typed code. A dot before it means the fraction of a second in a time.
      assert.ok(
        !/(?<![\d.])123456(?!\d)/.test(logs),
        `${container} logged a sign-in code`,
      );
      for (const value of secrets) {
        assert.ok(!logs.includes(value), `${container} logged a secret value`);
      }
      // Supabase Auth records the phone number as the username in its own log, and
      // has no setting to stop it. See docs/SECURITY.md section 3.
      if (container === "auth") continue;
      for (const phone of phones) {
        assert.ok(!logs.includes(phone), `${container} logged a phone number`);
      }
    }
  });
});

describe("settings that reach hosted projects", () => {
  it("do not include test numbers or local secrets", () => {
    // `supabase secrets set` uploads everything in edge_runtime.secrets as well.
    const config = readFileSync(
      new URL("../supabase/config.jsonc", import.meta.url),
      "utf8",
    ).replace(/^\s*\/\/.*$/gm, "");
    assert.match(config, /"edge_runtime": \{/);
    assert.doesNotMatch(config, /OTP_TEST|"edge_runtime": \{[^}]*"secrets"/);
  });
});
