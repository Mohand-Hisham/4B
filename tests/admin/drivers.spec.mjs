// ADM-1: staff review drivers, their vehicle and their documents, through a real browser
// and the local stack.
import { randomUUID } from "node:crypto";
import { once } from "node:events";
import { createServer } from "node:http";

import { expect, test } from "@playwright/test";

import { runLocalSql } from "../../tool/local_staff.mjs";
import {
  approveParts,
  reviewDriver,
  saveDocument,
  setupOf,
  submittedDriver,
} from "../driver_helpers.mjs";
import {
  newStaff as newApiStaff,
  publishableKey,
  secretKey,
  url,
} from "../local_api.mjs";
import {
  alert,
  enrol,
  newStaff,
  sessionCookies,
  sessionTokens,
} from "./staff_pages.mjs";

const documentNames = [
  "National ID",
  "Driving licence",
  "Vehicle licence",
  "Criminal record",
  "Photo",
];

let account;
let session;
let apiStaff;
test.beforeAll(async ({ browser }) => {
  const context = await browser.newContext({
    baseURL: "http://127.0.0.1:4312",
  });
  account = await newStaff("operations");
  await enrol(await context.newPage(), account);
  session = await context.cookies();
  await context.close();
  apiStaff = await newApiStaff("operations");
});

const asReviewer = (page) => page.context().addCookies(session);
const driverPage = (driver, locale = "en") => `/${locale}/drivers/${driver.id}`;
const button = (page, name) => page.getByRole("button", { name, exact: true });
const card = (page, name) => page.getByRole("article", { name, exact: true });
const saved = (page) =>
  expect(page.getByRole("status")).toHaveText("Your decision is saved.");

/** Opens the reason for this decision, writes it, and sends it. */
async function giveReason(page, name, reason) {
  const form = page.locator("details", {
    has: page.locator(`summary[aria-label="${name}"]`),
  });
  if ((await form.getAttribute("open")) === null) {
    await form.locator("summary").click();
  }
  await form.getByLabel("Reason").fill(reason);
  await button(page, name).click();
}

const audits = (action, target) =>
  Number(
    runLocalSql(
      `select count(*) from app.audit_log where action = '${action}' and target_id = '${target}'`,
    ),
  );
const documentId = (driver, kind) =>
  runLocalSql(
    `select id from app.driver_documents where driver_id = '${driver.id}' and kind = '${kind}' and status <> 'replaced' order by created_at desc limit 1`,
  );
const documentAudits = (driver) =>
  Number(
    runLocalSql(
      `select count(*) from app.audit_log where action = 'document.open' and target_id in (select id::text from app.driver_documents where driver_id = '${driver.id}')`,
    ),
  );

test("reviews every part of an application, then approves the driver", async ({
  page,
}) => {
  test.setTimeout(60_000);
  const driver = await submittedDriver({
    fullName: `Karim ${"Ali ".repeat(3)}`,
  });
  // First in the list, because the longest wait comes first.
  runLocalSql(
    `update app.driver_documents set created_at = '2020-01-01' where driver_id = '${driver.id}'`,
  );
  await asReviewer(page);
  await page.goto("/en");
  await page.getByRole("link", { name: "Drivers" }).click();
  await expect(page).toHaveURL("/en/drivers");
  await expect(
    page.getByRole("link", { name: "To review", exact: true }),
  ).toHaveAttribute("aria-current", "page");
  const row = page
    .getByRole("row")
    .filter({ has: page.locator(`a[href$="${driver.id}"]`) });
  await expect(row).toContainText("Maadi");
  await expect(row).toContainText("1 Jan 2020");
  await expect(row.getByRole("cell").nth(3)).toHaveText("6");
  await row.getByRole("link").click();

  await expect(page).toHaveURL(driverPage(driver));
  await expect(page.getByText("14 Mar 1994")).toBeVisible();
  await expect(page.getByText(driver.plate)).toBeVisible();
  await expect(button(page, "Approve: Driver application")).toHaveCount(0);
  await button(page, "Approve: Vehicle").click();
  await saved(page);
  for (const name of documentNames) {
    await button(page, `Approve: ${name}`).click();
    await expect(card(page, name).getByText("Approved")).toBeVisible();
  }
  await button(page, "Approve: Driver application").click();
  await expect(page.getByText("In review")).toHaveCount(0);
  await saved(page);
  await expect(page.getByRole("button")).toHaveCount(0);
  expect((await setupOf(driver)).status).toBe("approved");

  // A new photo from an approved driver comes back for review, beside the old one.
  await saveDocument(driver, "photo");
  await page.reload();
  await expect(card(page, "Photo")).toHaveCount(2);
  await expect(card(page, "Photo").first()).toContainText("Needs review");
  await expect(card(page, "Photo").last()).toContainText("Approved");
  await button(page, "Approve: Photo").click();
  await saved(page);
  await expect(card(page, "Photo")).toHaveCount(1);
});

test("rejects a document with a reason, and refuses a blank one", async ({
  page,
}) => {
  const driver = await submittedDriver();
  await asReviewer(page);
  await page.goto(driverPage(driver));

  const reject = "Reject: National ID";
  await giveReason(page, reject, "   ");
  await expect(alert(page)).toHaveText(
    "Write a reason, in up to 500 characters.",
  );
  const field = card(page, "National ID").getByLabel("Reason");
  await expect(field).toHaveAccessibleDescription(
    /The driver reads this.*Write a reason/,
  );
  // The browser itself stops an empty one.
  await giveReason(page, reject, "");
  await expect(field).toHaveJSProperty("validity.valueMissing", true);
  await expect(card(page, "National ID")).toContainText("Needs review");

  await giveReason(page, reject, "The back is too dark.\nTry again.");
  await saved(page);
  await expect(card(page, "National ID")).toContainText("Rejected");
  await expect(card(page, "National ID")).toContainText(
    "The back is too dark.",
  );
  await expect(button(page, reject)).toHaveCount(0);
  const { documents } = await setupOf(driver);
  expect(documents.find(({ kind }) => kind === "national_id")).toMatchObject({
    state: "rejected",
    reject_reason: "The back is too dark.\nTry again.",
  });

  await giveReason(page, "Reject: Vehicle", "Wrong colour");
  await saved(page);
  await expect(page.getByText("Wrong colour")).toBeVisible();
  expect((await setupOf(driver)).vehicle.status).toBe("rejected");
});

test("sends an application back, rejects one, and changes a rejection", async ({
  page,
}) => {
  test.setTimeout(60_000);
  const driver = await submittedDriver();
  await asReviewer(page);
  await page.goto(driverPage(driver));
  await giveReason(
    page,
    "Send back for changes: Driver application",
    "Use your full name",
  );
  await saved(page);
  await expect(page.getByText("Not sent yet")).toBeVisible();
  await expect(page.getByText("Use your full name")).toBeVisible();
  await expect(page.getByRole("button")).toHaveCount(0);
  expect(await setupOf(driver)).toMatchObject({
    status: "draft",
    review_note: "Use your full name",
  });

  const other = await submittedDriver();
  await approveParts(other, apiStaff);
  await page.goto(driverPage(other));
  await giveReason(page, "Reject: Driver application", "Failed the check");
  await saved(page);
  await expect(
    page.getByRole("heading", { name: "Change the decision" }),
  ).toBeVisible();
  await expect(page.getByText("Failed the check")).toBeVisible();
  await expect(button(page, "Reject: Driver application")).toHaveCount(0);
  await giveReason(page, "Approve: Driver application", " ");
  await expect(alert(page)).toHaveText(
    "Write a reason, in up to 500 characters.",
  );
  await giveReason(page, "Approve: Driver application", "Wrong person");
  await expect(
    page.getByRole("heading", { name: "Change the decision" }),
  ).toHaveCount(0);
  await saved(page);
  expect(await setupOf(other)).toMatchObject({
    status: "approved",
    review_note: null,
  });

  const third = await submittedDriver();
  await reviewDriver(third, apiStaff, "rejected", "Failed the check");
  await page.goto(driverPage(third));
  await giveReason(
    page,
    "Send back for changes: Driver application",
    "Apply again",
  );
  await saved(page);
  expect((await setupOf(third)).status).toBe("draft");
});

test("withdraws an approval, and finds who has a plate", async ({ page }) => {
  test.setTimeout(60_000);
  const first = await submittedDriver();
  await approveParts(first, apiStaff);
  await reviewDriver(first, apiStaff, "approved", null);
  const second = await submittedDriver({ plate: first.plate });
  await asReviewer(page);

  await page.goto(driverPage(second));
  await page.getByRole("link", { name: "See who has this plate" }).click();
  await expect(page).toHaveURL(driverPage(first));
  await expect(
    page.getByRole("link", { name: "See who has this plate" }),
  ).toHaveCount(0);
  runLocalSql(
    `update app.drivers set status = 'suspended', suspended_from = 'approved' where user_id = '${first.id}'`,
  );
  await page.reload();
  await giveReason(page, "Withdraw approval: Vehicle", "The car was sold");
  await saved(page);
  await expect(page.getByText("The car was sold")).toBeVisible();
  await giveReason(page, "Withdraw approval: National ID", "Not genuine");
  await saved(page);
  await expect(card(page, "National ID")).toContainText("Rejected");

  await page.goto(driverPage(second));
  await button(page, "Approve: Vehicle").click();
  await saved(page);
  expect((await setupOf(second)).vehicle.status).toBe("approved");
});

test("approves a document and a vehicle after rejecting them", async ({
  page,
}) => {
  test.setTimeout(60_000);
  const driver = await submittedDriver();
  await approveParts(driver, apiStaff);
  await reviewDriver(driver, apiStaff, "approved", null);
  await asReviewer(page);
  await page.goto(driverPage(driver));
  await giveReason(page, "Withdraw approval: Photo", "Not the same person");
  await saved(page);
  await expect(card(page, "Photo")).toContainText(
    "The driver can send a new one from the app.",
  );
  await giveReason(page, "Approve after all: Photo", " ");
  await expect(alert(page)).toHaveText(
    "Write a reason, in up to 500 characters.",
  );
  await giveReason(page, "Approve after all: Photo", "Checked again");
  await saved(page);
  await expect(card(page, "Photo")).toContainText("Approved");
  await expect(card(page, "Photo")).not.toContainText("Not the same person");

  await giveReason(page, "Withdraw approval: Vehicle", "Wrong plate");
  await giveReason(page, "Approve after all: Vehicle", "The plate is right");
  await expect(button(page, "Approve after all: Vehicle")).toHaveCount(0);
  await saved(page);
  expect((await setupOf(driver)).online_blockers).toEqual([]);

  // A rejected applicant can't send anything until staff send the application back.
  const other = await submittedDriver();
  await reviewDriver(other, apiStaff, "rejected", "Failed the check");
  await page.goto(driverPage(other));
  await giveReason(page, "Reject: Photo", "Too dark");
  await saved(page);
  await expect(card(page, "Photo")).toContainText(
    "Send the application back so the driver can change this.",
  );
});

test("doesn't show an application that was never sent", async ({ page }) => {
  const driver = await submittedDriver();
  runLocalSql(
    `update app.drivers set status = 'draft', submitted_at = null where user_id = '${driver.id}'`,
  );
  await asReviewer(page);
  expect((await page.goto(driverPage(driver))).status()).toBe(404);
  const photo = `/en/drivers/documents/${documentId(driver, "photo")}/front`;
  expect((await page.request.get(photo)).status()).toBe(404);
});

test("explains why a decision can't be saved, and keeps the reason", async ({
  page,
}) => {
  test.setTimeout(60_000);
  const first = await submittedDriver();
  await approveParts(first, apiStaff);
  const driver = await submittedDriver({ plate: first.plate });
  await asReviewer(page);
  await page.goto(driverPage(driver));

  await button(page, "Approve: Vehicle").click();
  await expect(alert(page)).toHaveText(
    "Another approved vehicle has this plate.",
  );

  // The driver replaces the photo while staff look at the old one.
  await saveDocument(driver, "photo");
  await giveReason(page, "Reject: Photo", "Take off the sunglasses");
  await expect(card(page, "Photo").getByRole("alert")).toHaveText(
    /already reviewed or replaced/,
  );
  await expect(card(page, "Photo").getByLabel("Reason")).toHaveValue(
    "Take off the sunglasses",
  );

  // Another document expires while the page is open.
  const record = documentId(driver, "criminal_record");
  runLocalSql(
    `update app.driver_documents set expires_on = current_date - 5 where id = '${record}'`,
  );
  await button(page, "Approve: Criminal record").click();
  await expect(card(page, "Criminal record").getByRole("alert")).toHaveText(
    /has expired/,
  );
  await page.reload();
  await expect(card(page, "Criminal record")).toContainText("Expired");
  await expect(button(page, "Approve: Criminal record")).toHaveCount(0);

  // Another person suspends the driver.
  runLocalSql(
    `update app.drivers set status = 'suspended', suspended_from = 'submitted' where user_id = '${driver.id}'`,
  );
  await button(page, "Approve: National ID").click();
  await expect(card(page, "National ID").getByRole("alert")).toHaveText(
    /status has changed/,
  );
  await page.reload();
  await expect(page.getByText(/This driver is suspended/)).toBeVisible();
  await expect(page.getByRole("button")).toHaveCount(0);
});

test("a form that was tampered with changes nothing", async ({ page }) => {
  const driver = await submittedDriver();
  await asReviewer(page);
  for (const [name, value] of [
    ["decision", "replaced"],
    ["target", "staff"],
    ["id", "1"],
    ["driverId", "../../sign-in"],
  ]) {
    await page.goto(driverPage(driver));
    await card(page, "Photo")
      .locator(`form:not(details form) input[name=${name}]`)
      .evaluate((input, changed) => (input.value = changed), value);
    await button(page, "Approve: Photo").click();
    await expect(alert(page)).toHaveText(/can't reach the server/);
    await expect(page).toHaveURL(driverPage(driver));
  }
  await page.reload();
  await expect(card(page, "Photo")).toContainText("Needs review");
});

test("a reviewer who lost access or signed out can't save a decision", async ({
  page,
}) => {
  const driver = await submittedDriver();
  const reviewer = await newStaff("operations");
  await enrol(page, reviewer);
  await page.goto(driverPage(driver));
  runLocalSql(
    `update app.staff set role = 'support' where user_id = '${reviewer.id}'`,
  );
  await button(page, "Approve: Photo").click();
  await expect(page).toHaveURL("/en");

  runLocalSql(
    `update app.staff set role = 'operations' where user_id = '${reviewer.id}'`,
  );
  await page.goto(driverPage(driver));
  await page.context().clearCookies();
  await button(page, "Approve: Photo").click();
  await expect(page).toHaveURL("/en/sign-in");
  expect(audits("document.review", documentId(driver, "photo"))).toBe(0);
});

test("opens a photo with safe headers, and records it once", async ({
  page,
}) => {
  const driver = await submittedDriver();
  const id = documentId(driver, "national_id");
  await asReviewer(page);
  await page.goto(driverPage(driver));
  await page.goto("/en/drivers");
  await page.goto(driverPage(driver));
  await page.waitForLoadState("networkidle");
  expect(audits("driver.view", driver.id)).toBe(2);
  expect(documentAudits(driver)).toBe(0);

  const link = card(page, "National ID").getByRole("link", {
    name: "Open back: National ID",
  });
  await expect(link).toHaveAttribute("target", "_blank");
  await expect(link).toHaveAttribute("rel", "noreferrer");
  const [tab] = await Promise.all([page.waitForEvent("popup"), link.click()]);
  await tab.waitForLoadState();
  await expect(tab).toHaveURL(`/en/drivers/documents/${id}/back`);
  expect(audits("document.open", id)).toBe(1);
  expect(
    runLocalSql(
      `select staff_id || ' ' || (after ->> 'side') from app.audit_log where action = 'document.open' and target_id = '${id}'`,
    ),
  ).toBe(`${account.id} back`);

  for (const side of ["front", "back"]) {
    const response = await page.request.get(
      `/en/drivers/documents/${id}/${side}`,
    );
    expect(response.status()).toBe(200);
    const body = await response.body();
    expect(body.equals(driver.files.national_id[side])).toBe(true);
    // Each header once: two policies or types would leave it to the browser to choose.
    const sent = (name) =>
      response
        .headersArray()
        .filter((header) => header.name.toLowerCase() === name)
        .map((header) => header.value);
    expect(sent("content-type")).toEqual(["image/jpeg"]);
    expect(sent("x-content-type-options")).toEqual(["nosniff"]);
    expect(sent("cache-control")).toEqual(["private, no-store"]);
    expect(sent("content-disposition")).toEqual(["inline"]);
    expect(sent("content-security-policy")).toEqual([
      "default-src 'none'; sandbox",
    ]);
    const headers = JSON.stringify(response.headersArray());
    for (const secret of [url, publishableKey, driver.id, "token="]) {
      expect(headers.includes(secret)).toBe(false);
    }
  }
  expect(audits("document.open", id)).toBe(3);
});

test("refuses a photo that isn't there", async ({ page }) => {
  const driver = await submittedDriver();
  const id = documentId(driver, "photo");
  await asReviewer(page);
  for (const path of [
    `/en/drivers/documents/${id}/back`,
    `/en/drivers/documents/${id}/side`,
    `/en/drivers/documents/${randomUUID()}/front`,
    `/en/drivers/documents/1/front`,
    `/fr/drivers/documents/${id}/front`,
  ]) {
    const response = await page.request.get(path);
    expect([path, response.status()]).toEqual([path, 404]);
  }
});

test("passes on nothing but a photo from Storage", async ({ page }) => {
  // This copy of the site talks to a stand-in, because the real Storage takes only JPEGs.
  let reply;
  const seen = [];
  const server = createServer((request, response) => {
    seen.push(request);
    if (request.url === "/functions/v1/document-url") {
      response.setHeader("Content-Type", "application/json");
      response.writeHead(reply.function ?? 200);
      response.end(JSON.stringify({ url: reply.url ?? "/object/sign/x" }));
    } else {
      response.writeHead(reply.status ?? 200, reply.headers);
      response.end("<script>alert(1)</script>");
    }
  }).listen(4315, "127.0.0.1");
  await once(server, "listening");
  const get = async (next) => {
    reply = next;
    seen.length = 0;
    const response = await page.request.get(
      `http://127.0.0.1:4314/en/drivers/documents/${randomUUID()}/front`,
    );
    return [response.status(), (await response.body()).length];
  };
  const jpeg = { "Content-Type": "image/jpeg" };
  try {
    expect((await get({ headers: jpeg }))[0]).toBe(200);
    // The signed address is enough. No key goes with it.
    expect(seen.map((request) => request.url)).toEqual([
      "/functions/v1/document-url",
      "/storage/v1/object/sign/x",
    ]);
    expect(seen[1].headers.apikey).toBeUndefined();
    expect(seen[1].headers.authorization).toBeUndefined();

    for (const next of [
      { headers: { "Content-Type": "text/html" } },
      { headers: { "Content-Type": "image/svg+xml" } },
      { headers: {} },
      { headers: jpeg, status: 400 },
      { headers: { ...jpeg, Location: "/elsewhere" }, status: 302 },
      { headers: jpeg, function: 429 },
      { headers: jpeg, function: 500 },
      { headers: jpeg, url: "@elsewhere.test/x" },
      { headers: jpeg, url: 5 },
    ]) {
      expect([next, await get(next)]).toEqual([next, [503, 0]]);
    }
    for (const status of [401, 403, 404]) {
      expect(await get({ function: status })).toEqual([status, 0]);
    }
  } finally {
    server.closeAllConnections();
    server.close();
  }
  expect(await get({})).toEqual([503, 0]);
});

test("only operations and super admins get in", async ({ page, browser }) => {
  test.setTimeout(90_000);
  const driver = await submittedDriver();
  const photo = `/en/drivers/documents/${documentId(driver, "photo")}/front`;

  const refused = async (visitor, target, status) => {
    for (const path of ["/en/drivers", driverPage(driver)]) {
      await visitor.goto(path);
      await expect(visitor).toHaveURL(target);
      await expect(visitor.getByText(driver.fullName)).toHaveCount(0);
    }
    const response = await visitor.request.get(photo);
    expect(response.status()).toBe(status);
    expect((await response.body()).length).toBe(0);
  };

  await refused(page, "/en/sign-in", 401);
  for (const role of ["support", "finance"]) {
    const context = await browser.newContext({
      baseURL: "http://127.0.0.1:4312",
    });
    const visitor = await context.newPage();
    await enrol(visitor, await newStaff(role));
    await expect(visitor.getByRole("link", { name: "Drivers" })).toHaveCount(0);
    await expect(visitor.getByText(/tools for your role/)).toBeVisible();
    await refused(visitor, "/en", 403);
    await context.close();
  }
  expect(audits("driver.view", driver.id)).toBe(0);
  expect(documentAudits(driver)).toBe(0);

  await enrol(page, await newStaff("super_admin"));
  await page.getByRole("link", { name: "Drivers" }).click();
  await page.goto(driverPage(driver));
  await expect(page.getByText(driver.fullName)).toBeVisible();
  expect((await page.request.get(photo)).status()).toBe(200);
});

test("staff who haven't passed MFA are sent there", async ({ page }) => {
  const driver = await submittedDriver();
  const reviewer = await newStaff("operations");
  await page.goto("/en/sign-in");
  await page.getByLabel("Work email").fill(reviewer.email);
  await page.getByLabel("Password").fill(reviewer.password);
  await page.getByRole("button", { name: "Sign in" }).click();
  await expect(page).toHaveURL("/en/mfa");
  for (const path of ["/en/drivers", driverPage(driver)]) {
    await page.goto(path);
    await expect(page).toHaveURL("/en/mfa");
  }
  const response = await page.request.get(
    `/en/drivers/documents/${documentId(driver, "photo")}/front`,
  );
  expect(response.status()).toBe(403);
});

test("shows a driver's text as text, and leaks nothing about the server", async ({
  page,
}) => {
  const colour = "<img src=x onerror=alert(1)>";
  const driver = await submittedDriver({ colour });
  let ran = false;
  page.on("dialog", (dialog) => {
    ran = true;
    return dialog.dismiss();
  });
  await asReviewer(page);
  const response = await page.goto(driverPage(driver));
  await expect(page.getByText(colour)).toBeVisible();
  await expect(page.locator("main img")).toHaveCount(0);
  expect(ran).toBe(false);

  const html = await response.text();
  const paths = runLocalSql(
    `select string_agg(storage_path, ',') from app.driver_documents where driver_id = '${driver.id}'`,
  ).split(",");
  for (const secret of [
    url,
    publishableKey,
    secretKey,
    ...sessionTokens(await sessionCookies(page)),
    ...paths,
    "storage/v1",
  ]) {
    expect(html.includes(secret)).toBe(false);
  }
});

test("reads right to left in Arabic, and keeps the page on a switch", async ({
  page,
}) => {
  const driver = await submittedDriver();
  await asReviewer(page);
  await page.goto("/ar/drivers?list=waiting");
  await expect(page.locator("html")).toHaveAttribute("dir", "rtl");
  await expect(page.getByRole("heading", { level: 1 })).toHaveText("السواقين");
  await page.getByRole("link", { name: "English" }).click();
  await expect(page).toHaveURL("/en/drivers?list=waiting");

  await page.goto(driverPage(driver, "ar"));
  await expect(page.locator("html")).toHaveAttribute("dir", "rtl");
  await expect(page.getByText("المعادي")).toBeVisible();
  await button(page, "قبول: الصورة الشخصية").click();
  await expect(page.getByRole("status")).toHaveText("القرار اتحفظ.");
  await expect(page).toHaveURL(/^[^?]*\/ar\/drivers\//);
});

test("puts drivers in the right list, and survives odd addresses", async ({
  page,
}) => {
  const driver = await submittedDriver();
  await approveParts(driver, apiStaff);
  await reviewDriver(driver, apiStaff, "rejected", "Failed the check");
  // The newest are last, so an old date brings this one to the first page.
  runLocalSql(
    `update app.drivers set submitted_at = '2020-01-01' where user_id = '${driver.id}'`,
  );
  await asReviewer(page);
  const link = page.locator(`a[href$="/drivers/${driver.id}"]`);
  await page.goto("/en/drivers");
  await expect(link).toHaveCount(0);
  await page.getByRole("link", { name: "Rejected", exact: true }).click();
  await expect(page).toHaveURL("/en/drivers?list=rejected");
  await expect(link).toHaveCount(1);

  await page.goto("/en/drivers?list=nonsense&page=-3&page=2");
  await expect(
    page.getByRole("link", { name: "To review", exact: true }),
  ).toHaveAttribute("aria-current", "page");
  await page.goto("/en/drivers?list=rejected&page=9999");
  await expect(page.getByText("No drivers in this list.")).toBeVisible();
  await page.getByRole("link", { name: "Previous page" }).click();
  await expect(page.locator("tbody tr").first()).toBeVisible();

  for (const path of ["1", randomUUID(), "documents"]) {
    expect((await page.goto(`/en/drivers/${path}`)).status()).toBe(404);
  }
});

test("moves between pages of a long list", async ({ page }) => {
  // Accounts without a session are enough for a list.
  const marker = randomUUID().slice(0, 8);
  runLocalSql(`
    with people as (
      insert into auth.users (id, instance_id, aud, role)
      select gen_random_uuid(), '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated'
      from generate_series(1, 51) returning id
    ), profiles as (
      insert into app.profiles (id, display_name, locale) select id, 'Test', 'en' from people returning id
    )
    insert into app.drivers (user_id, status, full_name, date_of_birth, area, submitted_at)
    select id, 'rejected', 'Paged ${marker}', '1990-01-01', 'giza', '2019-01-01' from profiles`);
  await asReviewer(page);
  try {
    await page.goto("/en/drivers?list=rejected");
    await expect(page.locator("tbody tr")).toHaveCount(50);
    await expect(page.getByRole("link", { name: "Previous page" })).toHaveCount(
      0,
    );
    await page.getByRole("link", { name: "Next page" }).click();
    await expect(page).toHaveURL("/en/drivers?list=rejected&page=2");
    await expect(page.getByText(`Paged ${marker}`)).toHaveCount(1);
    await page.getByRole("link", { name: "Previous page" }).click();
    await expect(page).toHaveURL("/en/drivers?list=rejected");
  } finally {
    runLocalSql(
      `delete from auth.users where id in (select user_id from app.drivers where full_name = 'Paged ${marker}')`,
    );
  }
});

test("finds a driver by either name, whichever list they are in", async ({
  page,
}) => {
  const name = `Salma ${randomUUID().slice(0, 8)}`;
  const inApp = `Soso ${randomUUID().slice(0, 8)}`;
  const driver = await submittedDriver({ fullName: name });
  runLocalSql(
    `update app.profiles set display_name = '${inApp}' where id = '${driver.id}'`,
  );
  runLocalSql(
    `update app.drivers set status = 'suspended', suspended_from = 'submitted' where user_id = '${driver.id}'`,
  );
  await asReviewer(page);
  await page.goto("/en/drivers");
  for (const words of [name.toUpperCase(), inApp]) {
    await page.getByLabel("Search for a driver").fill(words);
    await button(page, "Search").click();
    await expect(page.getByLabel("Search for a driver")).toHaveValue(words);
    await expect(page.locator("tbody tr")).toHaveCount(1);
    await expect(page.locator("tbody tr")).toContainText(name);
    await expect(page.locator("tbody tr")).toContainText(inApp);
    await expect(page.locator(".tabs [aria-current]")).toHaveCount(0);
  }
  // Switching language keeps the search.
  await page.locator("header a").click();
  await expect(page.locator("html")).toHaveAttribute("dir", "rtl");
  await expect(page.locator("tbody tr")).toHaveCount(1);

  await page.goto("/en/drivers?search=%25");
  await expect(page.getByText("No driver has this name.")).toBeVisible();
  await page.getByRole("link", { name: "To review", exact: true }).click();
  await expect(page).toHaveURL("/en/drivers?list=review");
  await expect(page.getByLabel("Search for a driver")).toHaveValue("");
});

test("controls are at least 48 pixels high", async ({ page }) => {
  const driver = await submittedDriver();
  await asReviewer(page);
  for (const path of ["/ar", "/ar/drivers", driverPage(driver, "ar")]) {
    await page.goto(path);
    for (const details of await page.locator("details").all()) {
      await details.locator("summary").click();
    }
    const controls = await page
      .locator("textarea, input[type=search], button, a, summary")
      .filter({ visible: true })
      .all();
    expect(controls.length).toBeGreaterThan(2);
    for (const control of controls) {
      expect((await control.boundingBox()).height).toBeGreaterThanOrEqual(48);
    }
  }
});
