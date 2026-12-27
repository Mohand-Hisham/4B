// Makes drivers on the local stack through the same calls as the driver app.
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";

import { call, rpc, signIn, url } from "./local_api.mjs";

const day = (offset) =>
  new Date(Date.now() + offset * 86_400_000).toISOString().slice(0, 10);
export const jpeg = () =>
  Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), randomBytes(500)]);
export const newPlate = () =>
  `س ن ${1000 + (randomBytes(2).readUInt16BE() % 9000)}`;

const documentDates = {
  national_id: day(900),
  driving_licence: day(800),
  vehicle_licence: day(700),
  criminal_record: day(-3),
  photo: null,
};
export const documentKinds = Object.keys(documentDates);

async function succeed(name, args, token) {
  const { status, body } = await rpc(name, args, { token });
  assert.ok(status < 300, `${name}: ${JSON.stringify(body)}`);
  return body;
}

export async function upload(driver, kind, file = jpeg()) {
  const { status, body: link } = await call(
    "/functions/v1/document-url",
    { action: "upload", kind },
    { token: driver.token },
  );
  assert.equal(status, 200);
  const sent = await fetch(
    `${url}/storage/v1/object/upload/sign/${link.bucket}/${link.path}?token=${link.token}`,
    { method: "PUT", headers: { "Content-Type": "image/jpeg" }, body: file },
  );
  assert.equal(sent.status, 200);
  return link.path;
}

/** Saves a document, and returns the files that were uploaded. */
export async function saveDocument(driver, kind) {
  const twoSides = kind.endsWith("licence") || kind === "national_id";
  const front = jpeg();
  const back = twoSides ? jpeg() : null;
  await succeed(
    "save_document",
    {
      kind,
      front_path: await upload(driver, kind, front),
      back_path: back && (await upload(driver, kind, back)),
      document_date: documentDates[kind],
    },
    driver.token,
  );
  return { front, back };
}

/** A driver who has sent a complete application. */
export async function submittedDriver({
  fullName = "Karim Mostafa Ali",
  colour = "White",
  plate = newPlate(),
} = {}) {
  const { access_token: token, id } = await signIn();
  const account = await succeed("get_account", {}, token);
  await succeed(
    "save_account",
    {
      app: "driver",
      display_name: "Test Driver",
      locale: "en",
      terms_version: account.terms_version,
      privacy_version: account.privacy_version,
    },
    token,
  );
  await succeed(
    "save_driver_details",
    { full_name: fullName, date_of_birth: "1994-03-14", area: "maadi" },
    token,
  );
  await succeed(
    "save_vehicle",
    {
      type: "economy",
      make_model: "Toyota Corolla",
      year: 2019,
      colour,
      plate,
    },
    token,
  );
  const driver = { id, token, fullName, plate, files: {} };
  for (const kind of documentKinds) {
    driver.files[kind] = await saveDocument(driver, kind);
  }
  await succeed("submit_onboarding", {}, token);
  return driver;
}

/** Approves the vehicle and every document as `staff`, but not the driver. */
export async function approveParts(driver, staff) {
  const { vehicle, documents } = await succeed(
    "admin_get_driver",
    { user_id: driver.id },
    staff.aal2,
  );
  const decision = { decision: "approved", reason: null };
  await succeed(
    "admin_review_vehicle",
    { vehicle_id: vehicle.id, ...decision },
    staff.aal2,
  );
  for (const { id } of documents) {
    await succeed(
      "admin_review_document",
      { document_id: id, ...decision },
      staff.aal2,
    );
  }
}

export const reviewDriver = (driver, staff, decision, reason) =>
  succeed(
    "admin_review_driver",
    { user_id: driver.id, decision, reason },
    staff.aal2,
  );

export const setupOf = (driver) =>
  succeed("get_driver_setup", {}, driver.token);
