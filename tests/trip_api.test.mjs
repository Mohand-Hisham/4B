// The trip functions through the running Data API, as the apps will call them.
// Needs `pnpm db:start`. Races are in trip_races.test.mjs.
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { after, before, describe, it } from "node:test";

import { runLocalSql } from "../tool/local_staff.mjs";
import { call, newStaff, rpc, secretKey } from "./local_api.mjs";
import {
  pickup,
  simulateTrip,
  SimulatedDriver,
  SimulatedRider,
} from "./trip_helpers.mjs";

describe("trips", () => {
  const started = new Date().toISOString();
  let rider, driver, staff;
  before(async () => {
    [rider, driver] = await Promise.all([
      SimulatedRider.create(),
      SimulatedDriver.create(),
    ]);
    staff = await newStaff("operations");
  });
  after(() => driver.goOffline());

  it("goes from a request to the end", async () => {
    const { trip_id, offer, seen, end } = await simulateTrip({ rider, driver });
    assert.equal(offer.fare, "86.00");
    assert.equal(offer.driver_net, "77.40");
    assert.equal(offer.destination_area.en, "Downtown");
    assert.ok(!JSON.stringify(offer).includes("Road 9"));
    assert.equal(seen.pickup.address, "Road 9, Maadi");
    assert.equal(seen.driver.name, "Karim");
    assert.deepEqual(end, {
      trip_id,
      status: "completed",
      assignment_no: 1,
      gross: "86.00",
      total_due: "86.00",
      commission: "8.60",
      driver_net: "77.40",
    });
    // Neither side is told who the other one is.
    const told = JSON.stringify([offer, seen]);
    for (const secret of [rider.id, driver.id, driver.phone, "Mostafa"]) {
      assert.ok(!told.includes(secret));
    }
    assert.equal(await rider.trip(), null);
  });

  it("answers a repeated request with the same trip, and refuses a changed one", async () => {
    driver.goOffline();
    const quote = await rider.quote();
    const key = randomUUID();
    const first = await rider.request(quote, key);
    assert.deepEqual(await rider.request(quote, key), first);
    await assert.rejects(rider.request(await rider.quote(), key), {
      message: "idempotency_conflict",
    });
    // The driver comes online later, and the job finds them.
    driver.goTo(pickup);
    const offer = await driver.waitForOffer();
    await driver.act("accept_offer", { offer_id: offer.id });

    // Another person learns nothing, not even that the trip exists.
    const stranger = await SimulatedRider.create();
    for (const trip_id of [first.trip_id, randomUUID()]) {
      await assert.rejects(
        stranger.act("cancel_trip", { trip_id, reason: "plans_changed" }),
        { message: "trip_not_found" },
      );
    }
    assert.equal(await stranger.trip(), null);

    // A wrong step is refused, and written to the server's log.
    await assert.rejects(driver.act("start_trip", { trip_id: first.trip_id }), {
      message: "invalid_transition",
    });
    const { stdout, stderr } = spawnSync(
      "docker",
      ["logs", "--since", started, "supabase_db_fourb"],
      { encoding: "utf8", maxBuffer: 1 << 28 },
    );
    const log = stdout + stderr;
    assert.ok(
      log.includes(
        `invalid_transition trip=${first.trip_id} from=accepted to=in_progress role=driver`,
      ),
    );
    assert.doesNotMatch(
      log,
      /29\.960|31\.256|30\.044|Road 9|Tahrir/,
      "logged a place",
    );

    const staffCall = (name, token) =>
      rpc(
        name,
        {
          trip_id: first.trip_id,
          reason: "Test",
          idempotency_key: randomUUID(),
        },
        { token },
      );
    assert.equal(
      (await staffCall("admin_cancel_trip", staff.aal1)).body.message,
      "mfa_required",
    );
    assert.equal(
      (await staffCall("admin_cancel_trip", rider.token)).body.message,
      "not_allowed",
    );
    assert.equal(
      (await staffCall("admin_cancel_trip", staff.aal2)).body.status,
      "cancelled",
    );
    assert.equal(await rider.trip(), null);
    assert.deepEqual(await driver.now(), { trip: null, offer: null });
  });

  it("can't be reached without an account, by the server key, or as a table", async () => {
    const args = {
      quote_id: randomUUID(),
      pickup_address: null,
      destination_address: null,
      idempotency_key: randomUUID(),
    };
    assert.equal((await rpc("request_trip", args)).status, 401);
    assert.ok(
      [401, 403].includes(
        (await rpc("request_trip", args, { key: secretKey })).status,
      ),
    );
    assert.equal(
      (await rpc("match_trip", {}, { token: rider.token })).status,
      404,
    );
    for (const table of [
      "trips",
      "trip_offers",
      "trip_events",
      "driver_presence",
    ]) {
      const { status } = await call(`/rest/v1/${table}`, undefined, {
        token: rider.token,
        method: "GET",
      });
      assert.equal(status, 404, table);
    }
    for (const bad of [null, "x"]) {
      const { status } = await rpc(
        "request_trip",
        { ...args, idempotency_key: bad },
        { token: rider.token },
      );
      assert.equal(status, 400);
    }
  });

  it("keeps no place, name or phone number in a saved answer", () => {
    const saved = runLocalSql(
      `select string_agg(distinct k, ',' order by k) from app.idempotency_keys, jsonb_object_keys(response) k`,
    );
    assert.equal(
      saved
        .split(",")
        .filter(
          (key) =>
            ![
              "assignment_no",
              "blocked",
              "commission",
              "driver_net",
              "gross",
              "result",
              "status",
              "total_due",
              "trip_id",
            ].includes(key),
        )
        .join(),
      "",
    );
  });
});
