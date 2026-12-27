// T-DOC-1 and driver onboarding through the running local stack: the Data API, the
// document-url function and Storage together. Needs `pnpm db:start`.
import assert from "node:assert/strict";
import { randomBytes, randomUUID } from "node:crypto";
import { before, describe, it } from "node:test";

import { runLocalSql } from "../tool/local_staff.mjs";
import {
  call,
  newStaff,
  publishableKey,
  rpc,
  secretKey,
  signIn,
  url,
} from "./local_api.mjs";

const day = (offset) =>
  new Date(Date.now() + offset * 86_400_000).toISOString().slice(0, 10);
const jpeg = () =>
  Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xe0]), randomBytes(500)]);

const documentUrl = (body, token) =>
  call("/functions/v1/document-url", body, { token });

async function newDriver() {
  const { access_token: token, id } = await signIn();
  const { body: account } = await rpc("get_account", {}, { token });
  const saved = await rpc(
    "save_account",
    {
      app: "driver",
      display_name: "Test Driver",
      locale: "en",
      terms_version: account.terms_version,
      privacy_version: account.privacy_version,
    },
    { token },
  );
  assert.equal(saved.status, 200, JSON.stringify(saved.body));
  return { id, token };
}

const put = ({ bucket, path, token }, body, type = "image/jpeg") =>
  fetch(
    `${url}/storage/v1/object/upload/sign/${bucket}/${path}?token=${token}`,
    { method: "PUT", headers: { "Content-Type": type }, body },
  );

async function upload(driver, kind, file = jpeg()) {
  const link = await documentUrl({ action: "upload", kind }, driver.token);
  assert.equal(link.status, 200, JSON.stringify(link.body));
  assert.equal((await put(link.body, file)).status, 200);
  return link.body.path;
}

async function saveDocument(driver, kind, date) {
  const twoSides = kind.endsWith("licence") || kind === "national_id";
  const { status, body } = await rpc(
    "save_document",
    {
      kind,
      front_path: await upload(driver, kind),
      back_path: twoSides ? await upload(driver, kind) : null,
      document_date: date,
    },
    { token: driver.token },
  );
  assert.equal(status, 200, JSON.stringify(body));
  return body;
}

const plate = () => `س ن ${1000 + (randomBytes(2).readUInt16BE() % 9000)}`;

describe("driver onboarding", () => {
  let staff;
  let support;
  let driver;
  let stranger;
  before(async () => {
    staff = await newStaff("operations");
    support = await newStaff("support");
    driver = await newDriver();
    stranger = await newDriver();
  });

  const reviewed = async (name, args) => {
    const result = await rpc(name, args, { token: staff.aal2 });
    assert.equal(result.status, 204, JSON.stringify(result.body));
  };

  it("goes from sign-up to approval", async () => {
    const options = { token: driver.token };
    const details = await rpc(
      "save_driver_details",
      {
        full_name: "Karim Mostafa Ali",
        date_of_birth: "1994-03-14",
        area: "maadi",
      },
      options,
    );
    assert.equal(details.status, 200, JSON.stringify(details.body));
    const vehicle = await rpc(
      "save_vehicle",
      {
        type: "economy",
        make_model: "Toyota Corolla",
        year: 2019,
        colour: "White",
        plate: plate(),
      },
      options,
    );
    assert.equal(vehicle.status, 200, JSON.stringify(vehicle.body));
    for (const [kind, date] of [
      ["national_id", day(900)],
      ["driving_licence", day(800)],
      ["vehicle_licence", day(700)],
      ["criminal_record", day(-3)],
      ["photo", null],
    ]) {
      await saveDocument(driver, kind, date);
    }
    const sent = await rpc("submit_onboarding", {}, options);
    assert.equal(sent.body.status, "submitted", JSON.stringify(sent.body));

    const { body: application } = await rpc(
      "admin_get_driver",
      { user_id: driver.id },
      { token: staff.aal2 },
    );
    assert.equal(application.documents.length, 5);
    await reviewed("admin_review_vehicle", {
      vehicle_id: application.vehicle.id,
      decision: "approved",
      reason: null,
    });
    for (const { id } of application.documents) {
      await reviewed("admin_review_document", {
        document_id: id,
        decision: "approved",
        reason: null,
      });
    }
    await reviewed("admin_review_driver", {
      user_id: driver.id,
      decision: "approved",
      reason: null,
    });
    const after = await rpc("get_driver_setup", {}, options);
    assert.equal(after.body.status, "approved");
    assert.deepEqual(after.body.online_blockers, []);
  });

  it("lets a reviewer open a document, and nobody else", async () => {
    const photo = jpeg();
    const path = await upload(driver, "photo", photo);
    const saved = await rpc(
      "save_document",
      { kind: "photo", front_path: path, back_path: null, document_date: null },
      { token: driver.token },
    );
    assert.equal(saved.status, 200);
    const documentId = runLocalSql(
      `select id from app.driver_documents where storage_path = '${path}'`,
    );
    const view = { action: "view", document_id: documentId, side: "front" };
    for (const [token, error] of [
      [driver.token, "not_allowed"],
      [stranger.token, "not_allowed"],
      [support.aal2, "not_allowed"],
      [staff.aal1, "mfa_required"],
    ]) {
      const refused = await documentUrl(view, token);
      assert.deepEqual([refused.status, refused.body], [403, { error }]);
    }
    for (const token of [undefined, publishableKey, "x.y.z"]) {
      const refused = await documentUrl(view, token);
      assert.equal(refused.status, 401);
      assert.equal(refused.body?.url, undefined);
    }

    const opened = await documentUrl(view, staff.aal2);
    assert.equal(opened.status, 200, JSON.stringify(opened.body));
    const link = `${url}/storage/v1${opened.body.url}`;
    const file = await fetch(link);
    assert.equal(file.headers.get("content-type"), "image/jpeg");
    assert.deepEqual(Buffer.from(await file.arrayBuffer()), photo);

    // The link ends after a minute. Its own token says so.
    const [, payload] = new URL(link).searchParams.get("token").split(".");
    const { iat, exp } = JSON.parse(Buffer.from(payload, "base64url"));
    assert.equal(exp - iat, 60);
    // A link for one file doesn't open another.
    const other = link.replace(path, `${stranger.id}/${randomUUID()}`);
    assert.ok((await fetch(other)).status >= 400);

    const log = runLocalSql(
      `select staff_id || ' ' || role from app.audit_log where action = 'document.open' and target_id = '${documentId}'`,
    );
    assert.equal(log, `${staff.id} operations`, "one entry, for the reviewer");
  });

  it("refuses a view link after it expires", async () => {
    const path = await upload(driver, "photo");
    const link = await expiredLink(path);
    assert.ok((await fetch(link)).status >= 400);
  });

  it("never lets an uploaded file be replaced", async () => {
    const link = await documentUrl(
      { action: "upload", kind: "photo" },
      driver.token,
    );
    assert.equal((await put(link.body, jpeg())).status, 200);
    // Staff may already have approved the first file.
    const again = await put(link.body, jpeg());
    assert.ok(again.status >= 400);
    const forced = await fetch(
      `${url}/storage/v1/object/upload/sign/${link.body.bucket}/${link.body.path}?token=${link.body.token}`,
      {
        method: "PUT",
        headers: { "Content-Type": "image/jpeg", "x-upsert": "true" },
        body: jpeg(),
      },
    );
    assert.ok(forced.status >= 400);
  });

  it("limits what and where a link can upload", async () => {
    const { body: link } = await documentUrl(
      { action: "upload", kind: "national_id" },
      driver.token,
    );
    for (const type of ["text/html", "image/svg+xml", "application/pdf"]) {
      assert.ok((await put(link, "<script>", type)).status >= 400, type);
    }
    const tooBig = await put(link, Buffer.alloc(10 * 1024 * 1024 + 1));
    assert.ok(tooBig.status >= 400);
    const elsewhere = { ...link, path: `${stranger.id}/${randomUUID()}` };
    assert.ok((await put(elsewhere, jpeg())).status >= 400);
  });

  it("gives no other way into Storage", async () => {
    const path = await upload(driver, "national_id");
    const object = `driver-documents/${path}`;
    for (const token of [driver.token, stranger.token, staff.aal2]) {
      const options = { token };
      const attempts = {
        download: call(
          `/storage/v1/object/authenticated/${object}`,
          undefined,
          {
            ...options,
            method: "GET",
          },
        ),
        publicly: call(`/storage/v1/object/public/${object}`, undefined, {
          ...options,
          method: "GET",
        }),
        sign: call(
          `/storage/v1/object/sign/${object}`,
          { expiresIn: 60 },
          options,
        ),
        signUpload: call(
          `/storage/v1/object/upload/sign/driver-documents/${driver.id}/mine`,
          {},
          options,
        ),
        move: call(
          "/storage/v1/object/move",
          {
            bucketId: "driver-documents",
            sourceKey: path,
            destinationKey: `${stranger.id}/x`,
          },
          options,
        ),
      };
      for (const [name, attempt] of Object.entries(attempts)) {
        assert.ok((await attempt).status >= 400, `${name} was refused`);
      }
      const listed = await call(
        "/storage/v1/object/list/driver-documents",
        { prefix: driver.id },
        options,
      );
      assert.deepEqual(listed.body, []);
      // Storage answers a delete with the list of what it removed.
      await call(
        "/storage/v1/object/driver-documents",
        { prefixes: [path] },
        {
          ...options,
          method: "DELETE",
        },
      );
    }
    assert.equal(
      runLocalSql(
        `select count(*) from storage.objects where name = '${path}'`,
      ),
      "1",
      "the file is still there",
    );
  });

  it("does not accept another driver's file", async () => {
    const theirs = await upload(stranger, "photo");
    const { body } = await rpc(
      "save_document",
      {
        kind: "photo",
        front_path: theirs,
        back_path: null,
        document_date: null,
      },
      { token: driver.token },
    );
    assert.equal(body.message, "file_missing");
  });

  it("gives one result when a driver and a reviewer act at once", async () => {
    for (let round = 0; round < 10; round++) {
      await saveDocument(driver, "photo", null);
      const pending = runLocalSql(
        `select id from app.driver_documents where driver_id = '${driver.id}' and kind = 'photo' and status = 'pending'`,
      );
      const path = await upload(driver, "photo");
      const review = () =>
        rpc(
          "admin_review_document",
          { document_id: pending, decision: "approved", reason: null },
          { token: staff.aal2 },
        );
      const [replaced, ...reviews] = await Promise.all([
        rpc(
          "save_document",
          {
            kind: "photo",
            front_path: path,
            back_path: null,
            document_date: null,
          },
          { token: driver.token },
        ),
        review(),
        review(),
      ]);
      assert.equal(replaced.status, 200, JSON.stringify(replaced.body));
      const won = reviews.filter(({ status }) => status === 204).length;
      assert.ok(won <= 1, "one decision at most");
      for (const { status, body } of reviews) {
        if (status !== 204) assert.equal(body.message, "already_reviewed");
      }
      const counts = runLocalSql(
        `select count(*) filter (where status = 'approved'), count(*) filter (where status = 'pending') from app.driver_documents where driver_id = '${driver.id}' and kind = 'photo'`,
      );
      assert.equal(counts, "1|1");
      runLocalSql(`delete from app.rate_limits`);
    }
  });
});

/** A link that Storage signed for one second, once that second has passed. */
async function expiredLink(path) {
  const { status, body } = await call(
    `/storage/v1/object/sign/profile-photos/${path}`,
    { expiresIn: 1 },
    { key: secretKey },
  );
  assert.equal(status, 200, JSON.stringify(body));
  const link = `${url}/storage/v1${body.signedURL}`;
  assert.equal((await fetch(link)).status, 200);
  await new Promise((resolve) => setTimeout(resolve, 2100));
  return link;
}
