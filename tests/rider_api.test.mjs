// RID-1, RID-2, RID-13 and T-FARE-2 through the running local stack: the Data API and the
// two functions that use the map service. The functions run here from their source, with the
// made-up map service, so a run costs nothing and gives the same answer everywhere.
// Needs `pnpm db:start`.
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { randomInt } from "node:crypto";
import { after, before, describe, it } from "node:test";
import { fileURLToPath } from "node:url";

import { runLocalSql } from "../tool/local_staff.mjs";
import {
  call,
  newStaff,
  publishableKey,
  registerRider,
  rpc,
  secretKey,
  signIn,
  url,
} from "./local_api.mjs";

const maadi = { lat: 29.9602, lon: 31.2569 };
const tahrir = { lat: 30.0444, lon: 31.2357 };
const sokhna = { lat: 29.6396, lon: 32.3057 };
const alexandria = { lat: 31.2001, lon: 29.9187 };

const servers = [];
let log = "";

/** Runs one Edge Function and returns its address. */
async function serve(name) {
  const port = randomInt(20000, 40000);
  const windows = process.platform === "win32";
  const deno = fileURLToPath(
    new URL(
      `../node_modules/deno/deno${windows ? ".exe" : ""}`,
      import.meta.url,
    ),
  );
  const folder = fileURLToPath(
    new URL(`../supabase/functions/${name}/`, import.meta.url),
  );
  const server = spawn(
    deno,
    ["run", "--frozen", "--allow-net", "--allow-env", "index.ts"],
    {
      cwd: folder,
      env: {
        ...process.env,
        DENO_SERVE_ADDRESS: `tcp:127.0.0.1:${port}`,
        SUPABASE_URL: url,
        SUPABASE_SERVICE_ROLE_KEY: secretKey,
        MAPS_PROVIDER: "fake",
      },
      stdio: ["ignore", "pipe", "pipe"],
    },
  );
  servers.push(server);
  server.stdout.on("data", (data) => (log += data));
  server.stderr.on("data", (data) => (log += data));
  const address = `http://127.0.0.1:${port}`;
  for (let i = 0; i < 100; i++) {
    try {
      await (await fetch(address)).body?.cancel();
      return address;
    } catch {
      await new Promise((done) => setTimeout(done, 100));
    }
  }
  throw new Error(`${name} did not start: ${log}`);
}

async function ask(address, body, token) {
  const response = await fetch(address, {
    method: "POST",
    headers: {
      apikey: publishableKey,
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
    body: JSON.stringify(body),
  });
  return { status: response.status, body: await response.json() };
}

async function newRider() {
  const session = await signIn();
  await registerRider(session);
  return { id: session.id, token: session.access_token };
}

describe("places and prices", () => {
  let search, quote, rider;
  before(async () => {
    [search, quote] = await Promise.all([
      serve("places-search"),
      serve("quote-fare"),
    ]);
    rider = await newRider();
  });
  after(() => servers.forEach((server) => server.kill()));

  it("finds places in both languages, and marks the ones outside the area", async () => {
    const find = async (text, language) => {
      const { status, body } = await ask(
        search,
        { action: "search", text, language, near: maadi },
        rider.token,
      );
      assert.equal(status, 200, JSON.stringify(body));
      return body.places.map((place) => [place.name, place.in_area]);
    };
    assert.deepEqual(await find("tahrir", "en"), [
      ["Tahrir Square", true],
      ["Tahrir Street", true],
    ]);
    assert.deepEqual(await find("السخنة", "ar"), [["العين السخنة", false]]);
    const pin = await ask(
      search,
      { action: "reverse", ...maadi, language: "en" },
      rider.token,
    );
    assert.equal(pin.body.places[0].name, "Road 9");
  });

  it("prices every vehicle type from the saved prices", async () => {
    const { status, body } = await ask(
      quote,
      { pickup: maadi, destination: tahrir, fare: "1.00", distance_m: 1 },
      rider.token,
    );
    assert.equal(status, 200, JSON.stringify(body));
    assert.equal(body.valid_seconds, 300);
    assert.deepEqual(body.route.at(-1), [tahrir.lat, tahrir.lon]);
    assert.ok(body.distance_m > 9000);
    // Worked out by hand: the sample prices in supabase/seed, and the fake route.
    assert.deepEqual([body.distance_m, body.duration_s], [11405, 1629]);
    assert.deepEqual(
      body.options.map((option) => [option.vehicle_type, option.fare]),
      [
        ["economy", "86.00"],
        ["comfort", "122.00"],
        ["motorbike", "49.00"],
      ],
    );
    const saved = runLocalSql(
      `select count(*) from app.fare_quotes where rider_id = '${rider.id}'
       and distance_m = ${body.distance_m} and used_at is null`,
    );
    assert.equal(saved, "3");
  });

  it("refuses trips that 4B can't make", async () => {
    for (const [pickup, destination, error] of [
      [alexandria, tahrir, "pickup_outside_area"],
      [maadi, sokhna, "destination_outside_area"],
      [maadi, maadi, "places_too_close"],
    ]) {
      const { status, body } = await ask(
        quote,
        { pickup, destination },
        rider.token,
      );
      assert.deepEqual([status, body], [422, { error }]);
    }
  });

  it("answers nobody but active riders", async () => {
    const trip = { pickup: maadi, destination: tahrir };
    const text = { action: "search", text: "tahrir", language: "en" };
    const { access_token: visitor } = await signIn();
    const staff = await newStaff("operations");
    for (const [address, body] of [
      [quote, trip],
      [search, text],
    ]) {
      assert.equal((await ask(address, body)).status, 401);
      assert.equal((await ask(address, body, "wrong")).status, 401);
      assert.equal((await ask(address, body, publishableKey)).status, 401);
      for (const token of [visitor, staff.aal2]) {
        assert.deepEqual(await ask(address, body, token), {
          status: 403,
          body: { error: "not_a_rider" },
        });
      }
    }
    const suspended = await newRider();
    const change = await rpc(
      "admin_set_rider_status",
      { user_id: suspended.id, status: "suspended", reason: "Test" },
      { token: staff.aal2 },
    );
    assert.equal(change.status, 204);
    assert.equal((await ask(quote, trip, suspended.token)).status, 401);
  });

  it("lets nobody save a quote or use one directly", async () => {
    const quotes = {
      rider_id: rider.id,
      pickup_lat: maadi.lat,
      pickup_lon: maadi.lon,
      destination_lat: tahrir.lat,
      destination_lon: tahrir.lon,
      distance_m: 1,
      duration_s: 1,
    };
    for (const token of [rider.token, undefined]) {
      const { status } = await rpc("save_quotes", quotes, { token });
      assert.ok([401, 403].includes(status), `${status}`);
    }
    const use = await rpc("use_quote", { id: rider.id }, rider);
    assert.equal(use.status, 404);
  });

  it("holds the limit when many quotes are asked for at once", async () => {
    const busy = await newRider();
    const answers = await Promise.all(
      Array.from({ length: 30 }, () =>
        ask(quote, { pickup: maadi, destination: tahrir }, busy.token),
      ),
    );
    const count = (status) => answers.filter((a) => a.status === status).length;
    assert.deepEqual([count(200), count(429)], [20, 10]);
  });

  it("keeps saved places private to their rider", async () => {
    const other = await newRider();
    const saved = await rpc(
      "save_place",
      {
        id: null,
        kind: "other",
        name: "Gym",
        address: "Road 233, Maadi",
        place_id: null,
        ...maadi,
      },
      rider,
    );
    assert.equal(saved.status, 200, JSON.stringify(saved.body));
    const [{ id }] = saved.body;
    assert.deepEqual((await rpc("get_saved_places", {}, other)).body, []);
    await rpc("delete_place", { id }, other);
    assert.equal((await rpc("get_saved_places", {}, rider)).body.length, 1);
    // One home, however many requests arrive together.
    const home = {
      id: null,
      kind: "home",
      name: null,
      address: "Home",
      place_id: null,
      ...maadi,
    };
    const answers = await Promise.all(
      Array.from({ length: 10 }, () => rpc("save_place", home, other)),
    );
    assert.ok(answers.every((answer) => answer.status === 200));
    assert.equal((await rpc("get_saved_places", {}, other)).body.length, 1);
    assert.equal((await rpc("get_saved_places", {})).status, 401);
  });

  it("is deployed behind the gateway, which refuses strangers", async () => {
    for (const name of ["places-search", "quote-fare"]) {
      const { status } = await call(`/functions/v1/${name}`, {});
      assert.equal(status, 401, name);
      const answer = await call(`/functions/v1/${name}`, {}, rider);
      assert.deepEqual(answer, {
        status: 400,
        body: { error: "invalid_input" },
      });
    }
  });

  it("wrote no place, token or person to its log", () => {
    assert.doesNotMatch(log, /29\.9|30\.0|tahrir|السخنة|eyJ/i);
    assert.ok(!log.includes(rider.id));
  });
});
