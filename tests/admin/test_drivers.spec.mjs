// Creating drivers for testing from the admin site, against the local stack.
import { expect, test } from "@playwright/test";

import { runLocalSql } from "../../tool/local_staff.mjs";
import { rpc, signIn } from "../local_api.mjs";
import { alert, enrol, newStaff } from "./staff_pages.mjs";

let account;
let session;
test.beforeAll(async ({ browser }) => {
  const context = await browser.newContext({
    baseURL: "http://127.0.0.1:4312",
  });
  account = await newStaff("operations");
  await enrol(await context.newPage(), account);
  session = await context.cookies();
  await context.close();
});

const create = async (page) => {
  await page.getByRole("button", { name: "Create driver" }).click();
  const result = page.getByRole("status");
  await expect(result).toBeVisible({ timeout: 30_000 });
  const phone = (await result.textContent()).match(/010\d{8}/)[0];
  const href = await result.getByRole("link").getAttribute("href");
  return { result, phone, id: href.split("/").at(-1) };
};
/** Signs in with the shown number, as the driver app does. */
const setupOf = async (phone) => {
  // Making the driver used the first code, a moment ago.
  runLocalSql(
    `update auth.users set confirmation_sent_at = now() - interval '2 minutes', recovery_sent_at = now() - interval '2 minutes' where phone = '2${phone}'`,
  );
  runLocalSql(
    "update app.login_codes set created_at = created_at - interval '2 minutes'",
  );
  const { access_token: token } = await signIn(`2${phone}`);
  const account = await rpc("get_account", {}, { token });
  expect(account.body.consent_required).toBe(false);
  return (await rpc("get_driver_setup", {}, { token })).body;
};

test("creates approved drivers without any documents", async ({ page }) => {
  test.setTimeout(90_000);
  await page.context().addCookies(session);
  await page.goto("/en/drivers");
  await page.getByRole("link", { name: "New test driver" }).click();
  await expect(page).toHaveURL("/en/drivers/new");
  const first = await create(page);
  await expect(first.result).toContainText("Approved and ready to sign in");
  await expect(first.result).toContainText("123456");
  await expect(first.result).toContainText("Wait one minute");
  expect(await setupOf(first.phone)).toMatchObject({
    status: "approved",
    online_blockers: [],
    details: { full_name: `Test Driver ${first.phone.slice(-5)}` },
  });
  // Seven approvals, all by the person who asked.
  expect(
    runLocalSql(
      `select count(*) from app.audit_log where staff_id = '${account.id}' and action like '%.review' and after ->> 'status' = 'approved'`,
    ),
  ).toBe("7");
  // Staff are still signed in as themselves, and see a real picture.
  const photo = runLocalSql(
    `select id from app.driver_documents where driver_id = '${first.id}' and kind = 'photo'`,
  );
  const shown = await page.request.get(`/en/drivers/documents/${photo}/front`);
  expect(shown.headers()["content-type"]).toBe("image/jpeg");

  // The page stays open for the next one.
  await page.goto("/ar/drivers/new");
  await expect(page.locator("html")).toHaveAttribute("dir", "rtl");
  await page.goto("/en/drivers/new");
  await page.getByLabel("Full name").fill("منى علي");
  await page.getByLabel("Vehicle", { exact: true }).selectOption("motorbike");
  const second = await create(page);
  expect(second.phone).not.toBe(first.phone);
  expect(await setupOf(second.phone)).toMatchObject({
    status: "approved",
    details: { full_name: "منى علي" },
    vehicle: { type: "motorbike" },
  });
});

test("uses chosen photos, and can leave the review to staff", async ({
  page,
}) => {
  test.setTimeout(60_000);
  await page.context().addCookies(session);
  await page.goto("/en/drivers/new");
  await page.getByText("Use my own photos").click();
  await page.getByLabel("Photo", { exact: true }).setInputFiles({
    name: "a.png",
    mimeType: "image/png",
    buffer: Buffer.from("not a picture"),
  });
  await page.getByRole("button", { name: "Create driver" }).click();
  await expect(alert(page)).toHaveText(/isn't a photo we can read/);

  // A PNG of the page itself, as a photo that is larger than the limit.
  const png = await page.screenshot({ fullPage: true });
  await page.getByLabel("National ID: back").setInputFiles({
    name: "id.png",
    mimeType: "image/png",
    buffer: png,
  });
  await page.getByLabel("Approve everything now").uncheck();
  const { result, id } = await create(page);
  await expect(result).toContainText("waiting for your review");
  await result.getByRole("link").click();
  await expect(
    page.getByRole("button", { name: "Approve: Vehicle", exact: true }),
  ).toBeVisible();
  const back = await page.request.get(
    await page
      .getByRole("link", { name: "Open back: National ID" })
      .getAttribute("href"),
  );
  const front = await page.request.get(
    await page
      .getByRole("link", { name: "Open front: National ID" })
      .getAttribute("href"),
  );
  const [chosen, placeholder] = [await back.body(), await front.body()];
  expect([...chosen.subarray(0, 3)]).toEqual([0xff, 0xd8, 0xff]);
  expect(chosen.equals(placeholder)).toBe(false);
  expect(
    runLocalSql(`select status from app.drivers where user_id = '${id}'`),
  ).toBe("submitted");
});

test("explains a name that the database refuses", async ({ page }) => {
  await page.context().addCookies(session);
  await page.goto("/en/drivers/new");
  await page.getByLabel("Full name").fill("Mona");
  await page.getByRole("button", { name: "Create driver" }).click();
  await expect(alert(page)).toHaveText(/Check the name/, { timeout: 15_000 });
});

test("is for reviewers only, and only where test numbers are on", async ({
  page,
}) => {
  await page.goto("/en/drivers/new");
  await expect(page).toHaveURL("/en/sign-in");
  await enrol(page, await newStaff("support"));
  await page.goto("/en/drivers/new");
  await expect(page).toHaveURL("/en");
  // This copy of the site has no test numbers, like production.
  const off = await page.request.get("http://127.0.0.1:4314/en/drivers/new");
  expect(off.status()).toBe(404);
});
