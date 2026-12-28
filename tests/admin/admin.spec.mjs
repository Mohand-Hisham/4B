// ADM-7: staff sign-in with MFA, through a real browser and the local stack.
import { randomUUID } from "node:crypto";

import { expect, test } from "@playwright/test";

import { addLocalStaff, runLocalSql } from "../../tool/local_staff.mjs";
import { localStack } from "../../tool/local_stack.mjs";
import { totp } from "../totp.mjs";

const { url, publishableKey, secretKey } = localStack();

async function newStaff(role = "support") {
  const account = {
    email: `${randomUUID()}@example.test`,
    password: `${randomUUID()}a1`,
  };
  const id = await addLocalStaff({ ...account, role });
  return { ...account, id };
}

async function submitSignIn(page, { email, password }) {
  await page.getByLabel("Work email").fill(email);
  await page.getByLabel("Password").fill(password);
  await page.getByRole("button", { name: "Sign in" }).click();
}

async function signIn(page, account) {
  await page.goto("/en/sign-in");
  await submitSignIn(page, account);
  await expect(page).toHaveURL("/en/mfa");
}

async function startEnrolment(page) {
  await page.getByRole("button", { name: "Set up the app" }).click();
  const image = page.getByRole("img", {
    name: "QR code for your authenticator app",
  });
  await expect(image).toBeVisible();
  // `next dev` crashes on an address that ends with a space or a line break. Only the
  // result is compared, so a failure doesn't print the secret inside the image.
  const source = await image.getAttribute("src");
  expect(source === source.trim()).toBe(true);
  const secret = await page.getByTestId("totp-secret").textContent();
  return secret.replaceAll(/\s/g, "");
}

async function submitCode(page, code) {
  await page.getByLabel("6-digit code").fill(code);
  await page.getByRole("button", { name: "Confirm" }).click();
}

async function enrol(page, account) {
  await signIn(page, account);
  const secret = await startEnrolment(page);
  await submitCode(page, totp(secret));
  await expect(page).toHaveURL("/en");
  return secret;
}

// Next.js adds an empty alert of its own outside the page content.
const alert = (page) => page.getByRole("main").getByRole("alert");

const sessionCookies = async (page) =>
  (await page.context().cookies()).filter((c) => c.name.startsWith("sb-"));

test("sends signed-out visitors to sign-in, in both languages", async ({
  page,
}) => {
  for (const [path, title, dir] of [
    ["/en", "Staff sign-in", "ltr"],
    ["/en/mfa", "Staff sign-in", "ltr"],
    ["/ar", "دخول الموظفين", "rtl"],
  ]) {
    await page.goto(path);
    await expect(page).toHaveURL(`/${path.slice(1, 3)}/sign-in`);
    await expect(page.getByRole("heading", { level: 1 })).toHaveText(title);
    await expect(page.locator("html")).toHaveAttribute("dir", dir);
  }
});

test("enrols, opens home, signs out, then asks for the same app again", async ({
  page,
}) => {
  const account = await newStaff("operations");
  const secret = await enrol(page, account);
  await expect(page.getByText(account.email)).toBeVisible();
  await expect(page.getByText("Operations", { exact: true })).toBeVisible();

  // The same page in Arabic, with the role translated.
  await page.getByRole("link", { name: "العربية" }).click();
  await expect(page).toHaveURL("/ar");
  await expect(page.locator("html")).toHaveAttribute("dir", "rtl");
  await expect(page.getByText("التشغيل", { exact: true })).toBeVisible();
  await page.goto("/en");

  await page.getByRole("button", { name: "Sign out" }).click();
  await expect(page).toHaveURL("/en/sign-in");
  expect(await sessionCookies(page)).toEqual([]);
  await page.goto("/en");
  await expect(page).toHaveURL("/en/sign-in");

  await submitSignIn(page, account);
  await expect(page).toHaveURL("/en/mfa");
  await expect(
    page.getByRole("button", { name: "Set up the app" }),
  ).toHaveCount(0);
  await submitCode(page, totp(secret));
  await expect(page).toHaveURL("/en");
  await expect(page.getByText(account.email)).toBeVisible();
});

test("gives one answer for a wrong password, an unknown email and a non-staff account", async ({
  page,
}) => {
  const staff = await newStaff();
  const outsider = {
    email: `${randomUUID()}@example.test`,
    password: `${randomUUID()}a1`,
  };
  const created = await fetch(`${url}/auth/v1/admin/users`, {
    method: "POST",
    headers: { apikey: secretKey, "Content-Type": "application/json" },
    body: JSON.stringify({ ...outsider, email_confirm: true }),
  });
  expect(created.status).toBe(200);

  for (const attempt of [
    { ...staff, password: "not the password 1" },
    { email: `${randomUUID()}@example.test`, password: "not the password 1" },
    outsider,
  ]) {
    await page.goto("/en/sign-in");
    await submitSignIn(page, attempt);
    await expect(alert(page)).toHaveText(
      "That email and password didn't work.",
    );
    await expect(page).toHaveURL("/en/sign-in");
    await expect(page.getByLabel("Password")).toHaveValue("");
    await expect(page.getByLabel("Password")).toHaveAccessibleDescription(
      "That email and password didn't work.",
    );
    expect(await sessionCookies(page)).toEqual([]);
  }
});

test("a password alone never opens home, and a wrong code changes nothing", async ({
  page,
}) => {
  const account = await newStaff();
  await signIn(page, account);
  await page.goto("/en");
  await expect(page).toHaveURL("/en/mfa");
  await page.goto("/en/sign-in");
  await expect(page).toHaveURL("/en/mfa");

  const secret = await startEnrolment(page);
  const wrong = totp(secret) === "000000" ? "111111" : "000000";
  await submitCode(page, wrong);
  await expect(alert(page)).toHaveText(
    "That code isn't right. Try the newest one in the app.",
  );
  await expect(page).toHaveURL("/en/mfa");
  // The same QR code still works after a mistake.
  await submitCode(page, totp(secret));
  await expect(page).toHaveURL("/en");
});

test("abandoned set-ups don't block a new one", async ({ page }) => {
  const account = await newStaff();
  await signIn(page, account);
  const first = await startEnrolment(page);
  await page.goto("/en/mfa");
  const second = await startEnrolment(page);
  expect(second).not.toBe(first);
  await submitCode(page, totp(second));
  await expect(page).toHaveURL("/en");
});

test("revoked staff are sent out on their next request", async ({ page }) => {
  const account = await newStaff();
  await enrol(page, account);
  runLocalSql(
    `update app.staff set active = false where user_id = '${account.id}'`,
  );
  await page.goto("/en");
  await expect(page).toHaveURL("/en/sign-in");
  await submitSignIn(page, account);
  await expect(alert(page)).toHaveText("That email and password didn't work.");
});

test("an ended session is sent out on its next request", async ({ page }) => {
  const account = await newStaff();
  await enrol(page, account);
  runLocalSql(`delete from auth.sessions where user_id = '${account.id}'`);
  await page.goto("/en");
  await expect(page).toHaveURL("/en/sign-in");
});

test("a forged session cookie opens nothing", async ({ page }) => {
  const account = await newStaff("super_admin");
  await enrol(page, account);
  const [cookie] = await sessionCookies(page);
  await page.context().clearCookies();
  const encode = (value) =>
    Buffer.from(JSON.stringify(value)).toString("base64url");
  const token = `${encode({ alg: "none", typ: "JWT" })}.${encode({
    sub: account.id,
    role: "authenticated",
    aal: "aal2",
    exp: Math.floor(Date.now() / 1000) + 3600,
  })}.x`;
  const session = {
    access_token: token,
    refresh_token: "x",
    token_type: "bearer",
    expires_in: 3600,
    expires_at: Math.floor(Date.now() / 1000) + 3600,
    user: { id: account.id, email: account.email },
  };
  await page.context().addCookies([
    {
      name: cookie.name.replace(/\.\d+$/, ""),
      value: `base64-${encode(session)}`,
      url: "http://127.0.0.1:4312",
    },
  ]);
  await page.goto("/en");
  await expect(page).toHaveURL("/en/sign-in");
  await expect(page.getByText(account.email)).toHaveCount(0);
});

test("keeps the session out of reach of the page", async ({ page }) => {
  const problems = [];
  page.on("console", (message) => {
    if (message.type() === "error") problems.push(message.text());
  });
  const scripts = [];
  const collect = (response) => {
    if (response.url().endsWith(".js")) scripts.push(response.text());
  };
  page.on("response", collect);
  await enrol(page, await newStaff());

  const cookies = await sessionCookies(page);
  expect(cookies.length).toBeGreaterThan(0);
  for (const cookie of cookies) {
    expect(cookie).toMatchObject({ httpOnly: true, sameSite: "Lax" });
    expect(cookie.expires).toBeLessThan(Date.now() / 1000 + 13 * 3600);
  }
  expect(await page.evaluate(() => document.cookie)).toBe("");

  const response = await page.reload();
  // Every script has to arrive before it can be checked.
  await page.waitForLoadState("networkidle");
  page.off("response", collect);
  const sources = [await response.text(), ...(await Promise.all(scripts))];
  const { access_token: accessToken, refresh_token: refreshToken } = JSON.parse(
    Buffer.from(
      cookies
        .sort((a, b) => a.name.localeCompare(b.name))
        .map((c) => c.value)
        .join("")
        .replace("base64-", ""),
      "base64url",
    ),
  );
  for (const source of sources) {
    for (const secret of [
      accessToken,
      refreshToken,
      publishableKey,
      secretKey,
    ]) {
      expect(source.includes(secret)).toBe(false);
    }
  }

  const headers = response.headers();
  expect(headers["cache-control"]).toContain("no-store");
  const policy = headers["content-security-policy"];
  const nonce = policy.match(/'nonce-([^']+)'/)[1];
  expect(policy).not.toMatch(/script-src[^;]*unsafe/);
  const nonces = await page
    .locator("script")
    .evaluateAll((all) => all.map((script) => script.nonce));
  expect(nonces.length).toBeGreaterThan(0);
  expect(new Set(nonces)).toEqual(new Set([nonce]));
  const again = (await page.reload()).headers()["content-security-policy"];
  expect(again).not.toBe(policy);
  expect(problems).toEqual([]);
});

test("controls are at least 48 pixels high", async ({ page }) => {
  await page.goto("/ar/sign-in");
  for (const control of await page.locator("input:visible, button, a").all()) {
    expect((await control.boundingBox()).height).toBeGreaterThanOrEqual(48);
  }
});

test("says so when the server can't be reached", async ({ page }) => {
  // This copy of the site points at an address where nothing listens.
  await page.goto("http://127.0.0.1:4313/en/sign-in");
  await submitSignIn(page, {
    email: "staff@example.test",
    password: "any password 1",
  });
  await expect(alert(page)).toHaveText(
    "We can't reach the server. Try again in a moment.",
  );
});
