// Calls the local stack the way the apps and the admin site do. Shared by the API tests.
import assert from "node:assert/strict";
import { randomInt, randomUUID } from "node:crypto";

import { addLocalStaff, runLocalSql } from "../tool/local_staff.mjs";
import { localStack } from "../tool/local_stack.mjs";
import { totp } from "./totp.mjs";

export const { url, publishableKey, secretKey } = localStack();
export const code = "123456";
// Random test numbers, so runs don't share the hourly limit.
export const newPhone = (prefix = "2010000") => {
  const digits = 12 - prefix.length;
  const phone = `${prefix}${`${randomInt(10 ** digits)}`.padStart(digits, "0")}`;
  phones.add(phone);
  return phone;
};
// Codes, tokens and passwords must never reach any log.
export const secrets = new Set();
export const phones = new Set();
export const newPassword = () => {
  const password = `${randomUUID()}a1`;
  secrets.add(password);
  return password;
};
export const skipResendWait = (phone) =>
  runLocalSql(
    `update auth.users set confirmation_sent_at = now() - interval '2 minutes', recovery_sent_at = now() - interval '2 minutes' where phone = '${phone}'`,
  );

export async function call(
  path,
  body,
  { token, key = publishableKey, method } = {},
) {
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
export const rpc = (name, args, options) =>
  call(`/rest/v1/rpc/${name}`, args, options);
export const requestCode = (phone) => call("/auth/v1/otp", { phone });
export const verify = (phone, token) =>
  call("/auth/v1/verify", { type: "sms", phone, token });

export async function signIn(phone = newPhone(), { request = true } = {}) {
  if (request) assert.equal((await requestCode(phone)).status, 200);
  const redeemed = await rpc("redeem_login_code", { phone, code });
  assert.match(redeemed.body.token, /^\d{6,10}$/);
  secrets.add(redeemed.body.token);
  const { status, body } = await verify(phone, redeemed.body.token);
  assert.equal(status, 200, JSON.stringify(body));
  secrets.add(body.access_token).add(body.refresh_token);
  return { phone, id: body.user.id, ...body };
}

export const refresh = (token) =>
  call("/auth/v1/token?grant_type=refresh_token", { refresh_token: token });

export async function registerRider(session) {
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

export async function newStaff(role) {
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
