// Riders and drivers for the trip tests and the simulator. Local stack only.
//
// Going online arrives in Phase 5, so a driver's position is written with SQL here.
import { randomUUID } from "node:crypto";

import { runLocalSql } from "../tool/local_staff.mjs";
import { registerRider, rpc, secretKey, signIn } from "./local_api.mjs";

export const pickup = { lat: 29.9602, lon: 31.2569 };
export const destination = { lat: 30.0444, lon: 31.2357 };

const uuid = (value) => {
  if (!/^[0-9a-f-]{36}$/.test(value)) throw new Error("Not an id");
  return `'${value}'`;
};

/** SQL that makes `ids`, which already have profiles, approved drivers of an economy car. */
export const approveSql = (ids) => `
  insert into app.drivers (user_id, status, approved_at)
  select unnest(array[${ids.map(uuid)}]::uuid[]), 'approved', now()
  on conflict (user_id) do update set status = 'approved', approved_at = now();
  insert into app.vehicles (driver_id, type, make_model, year, colour, plate, status)
  select id, 'economy', 'Toyota Corolla', 2019, 'White', 'sim ' || left(md5(id::text), 8), 'approved'
  from unnest(array[${ids.map(uuid)}]::uuid[]) id;
  insert into app.driver_documents
    (driver_id, vehicle_id, kind, storage_path, back_storage_path, issued_on, expires_on, status)
  select v.driver_id, case when k = 'vehicle_licence' then v.id end, k, 'sim/' || v.driver_id || '/' || k,
    case when k in ('national_id', 'driving_licence', 'vehicle_licence') then 'sim/' || v.driver_id || '/back/' || k end,
    case when k = 'criminal_record' then private.today() end,
    case when k <> 'photo' then private.today() + 60 end, 'approved'
  from app.vehicles v,
    unnest(array['national_id', 'driving_licence', 'vehicle_licence', 'criminal_record', 'photo']) k
  where v.driver_id = any (array[${ids.map(uuid)}]::uuid[]);`;

/** SQL that puts drivers online, `metres` north of `place`. */
export const placeSql = (ids, place = pickup, metres = 50) => `
  insert into app.driver_presence (driver_id, is_online, location)
  select id, true, extensions.st_setsrid(extensions.st_makepoint(${Number(place.lon)},
    ${Number(place.lat) + metres / 110_900}), 4326)
  from unnest(array[${ids.map(uuid)}]::uuid[]) id
  on conflict (driver_id) do update set is_online = true, location = excluded.location, seen_at = now();`;

export const offlineSql = (ids) =>
  `update app.driver_presence set is_online = false, location = null where driver_id in (${ids.map(uuid)});`;

/** A person in one app, who talks to the real Data API. */
class Person {
  constructor(session) {
    this.id = session.id;
    this.phone = session.phone;
    this.token = session.access_token;
  }

  /** Returns the answer, or throws an error with the server's code. */
  async call(name, args) {
    const { status, body } = await rpc(name, args, { token: this.token });
    if (status >= 300) throw new Error(body?.message ?? `HTTP ${status}`);
    return body;
  }

  act(name, args) {
    return this.call(name, { ...args, idempotency_key: randomUUID() });
  }
}

export class SimulatedRider extends Person {
  static async create() {
    const session = await signIn();
    await registerRider(session);
    return new SimulatedRider(session);
  }

  /** Gets a price for the usual trip. The route is made up, so no map service is asked. */
  async quote() {
    const { status, body } = await rpc(
      "save_quotes",
      {
        rider_id: this.id,
        pickup_lat: pickup.lat,
        pickup_lon: pickup.lon,
        destination_lat: destination.lat,
        destination_lon: destination.lon,
        distance_m: 11405,
        duration_s: 1629,
      },
      { key: secretKey },
    );
    if (status !== 200) throw new Error(body.message);
    return body.options.find((option) => option.vehicle_type === "economy");
  }

  request(quote, key = randomUUID()) {
    return this.call("request_trip", {
      quote_id: quote.id,
      pickup_address: "Road 9, Maadi",
      destination_address: "Tahrir Square, Downtown",
      idempotency_key: key,
    });
  }

  async trip() {
    return (await this.call("get_active_trip", { app: "rider" })).trip;
  }
}

export class SimulatedDriver extends Person {
  static async create() {
    const session = await signIn();
    const driver = new SimulatedDriver(session);
    const account = await driver.call("get_account", {});
    await driver.call("save_account", {
      app: "driver",
      display_name: "Karim Mostafa",
      locale: "en",
      terms_version: account.terms_version,
      privacy_version: account.privacy_version,
    });
    runLocalSql(approveSql([driver.id]));
    return driver;
  }

  goTo(place, metres = 50) {
    runLocalSql(placeSql([this.id], place, metres));
  }

  goOffline() {
    runLocalSql(offlineSql([this.id]));
  }

  now() {
    return this.call("get_active_trip", { app: "driver" });
  }

  /** Waits for an offer, for as long as the matching job may need. */
  async waitForOffer(milliseconds = 12_000) {
    for (const end = Date.now() + milliseconds; Date.now() < end;) {
      const { offer } = await this.now();
      if (offer) return offer;
      await new Promise((done) => setTimeout(done, 300));
    }
    throw new Error("No offer arrived");
  }
}

/** One whole trip through the real API. Calls `say` after each step. */
export async function simulateTrip({ rider, driver, say = () => {} }) {
  driver.goTo(pickup, 400);
  say("driver", "is online, 400 m from the pickup");
  const quote = await rider.quote();
  say("rider", `sees the price: EGP ${quote.fare}`);
  const { trip_id } = await rider.request(quote);
  say("rider", "requests the trip");
  const offer = await driver.waitForOffer();
  say(
    "driver",
    `gets an offer: ${offer.pickup_distance_m} m away, to ${offer.destination_area.en}, keeps EGP ${offer.driver_net}, ${offer.seconds_left} s to answer`,
  );
  await driver.act("accept_offer", { offer_id: offer.id });
  const seen = await rider.trip();
  say(
    "rider",
    `sees ${seen.driver.name}, ${seen.driver.vehicle.colour} ${seen.driver.vehicle.make_model}`,
  );
  driver.goTo(pickup);
  await driver.act("mark_arrived", { trip_id, far_reason: null });
  say("driver", "arrived");
  await driver.act("start_trip", { trip_id });
  say("driver", "started the trip");
  driver.goTo(destination);
  const end = await driver.act("complete_trip", { trip_id, far_reason: null });
  say(
    "driver",
    `completed it: rider pays EGP ${end.total_due}, commission ${end.commission}, driver keeps ${end.driver_net}`,
  );
  return { trip_id, offer, seen, end };
}
