// What a staff member does in the browser to get in. Shared by the admin tests.
import { randomUUID } from "node:crypto";

import { expect } from "@playwright/test";

import { addLocalStaff } from "../../tool/local_staff.mjs";
import { totp } from "../totp.mjs";

export async function newStaff(role = "support") {
  const account = {
    email: `${randomUUID()}@example.test`,
    password: `${randomUUID()}a1`,
  };
  const id = await addLocalStaff({ ...account, role });
  return { ...account, id };
}

export async function submitSignIn(page, { email, password }) {
  await page.getByLabel("Work email").fill(email);
  await page.getByLabel("Password").fill(password);
  await page.getByRole("button", { name: "Sign in" }).click();
}

export async function signIn(page, account) {
  await page.goto("/en/sign-in");
  await submitSignIn(page, account);
  await expect(page).toHaveURL("/en/mfa");
}

export async function startEnrolment(page) {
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

export async function submitCode(page, code) {
  await page.getByLabel("6-digit code").fill(code);
  await page.getByRole("button", { name: "Confirm" }).click();
}

export async function enrol(page, account) {
  await signIn(page, account);
  const secret = await startEnrolment(page);
  await submitCode(page, totp(secret));
  await expect(page).toHaveURL("/en");
  return secret;
}

// Next.js adds an empty alert of its own outside the page content.
export const alert = (page) => page.getByRole("main").getByRole("alert");

export const sessionCookies = async (page) =>
  (await page.context().cookies()).filter((c) => c.name.startsWith("sb-"));

/** The two tokens inside the session cookies. Never print them. */
export function sessionTokens(cookies) {
  const { access_token, refresh_token } = JSON.parse(
    Buffer.from(
      [...cookies]
        .sort((a, b) => a.name.localeCompare(b.name))
        .map((c) => c.value)
        .join("")
        .replace("base64-", ""),
      "base64url",
    ),
  );
  return [access_token, refresh_token];
}
