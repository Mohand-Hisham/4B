// T-CONC-1, T-CONC-2, T-STATE-2, T-IDEM-1 and T-MATCH-4: many people acting at the same
// moment, each on a database connection of their own. The matching job keeps running
// meanwhile, as it would in production. Needs `pnpm db:start`.
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { after, before, describe, it } from "node:test";

import pg from "pg";

import { runLocalSql } from "../tool/local_staff.mjs";
import { approveSql, offlineSql, placeSql } from "./trip_helpers.mjs";

// More than 6 km from the place in the other trip tests, which may run at the same time.
const place = { lat: 30.0917, lon: 31.3254 };
const drivers = Array.from({ length: 50 }, () => randomUUID());
const riders = Array.from({ length: 20 }, () => randomUUID());
const people = [...drivers, ...riders];
const pool = new pg.Pool({
  host: "127.0.0.1",
  port: 54322,
  user: "postgres",
  password: "postgres",
  database: "postgres",
  max: 55,
});
const sql = async (text, values) => (await pool.query(text, values)).rows;

/**
 * Runs one API call for each entry of [person, function, ...arguments], all at once.
 * Every connection has begun its transaction before the first call is sent.
 */
async function atOnce(calls) {
  const clients = await Promise.all(calls.map(() => pool.connect()));
  try {
    await Promise.all(
      clients.map(async (client, i) => {
        await client.query("begin");
        await client.query(
          "select set_config('request.jwt.claims', $1, true), set_config('role', 'authenticated', true)",
          [
            JSON.stringify({
              sub: calls[i][0],
              session_id: calls[i][0],
              role: "authenticated",
              aal: "aal1",
            }),
          ],
        );
      }),
    );
    return await Promise.all(
      clients.map(async (client, i) => {
        const [, name, ...args] = calls[i];
        try {
          const { rows } = await client.query(
            `select api.${name}(${args.map((_, n) => `$${n + 1}`)}) as answer`,
            args,
          );
          await client.query("commit");
          return rows[0].answer;
        } catch (error) {
          await client.query("rollback");
          return { error: error.message, code: error.code };
        }
      }),
    );
  } finally {
    clients.forEach((client) => client.release());
  }
}
const one = async (...call) => (await atOnce([call]))[0];
const count = (answers, key, value) =>
  answers.filter((answer) => answer[key] === value).length;

async function newQuote(rider) {
  const [{ id }] = await sql(
    `insert into app.fare_quotes (rider_id, vehicle_type, pickup, destination, distance_m, duration_s,
       fare, pricing_rule_id, expires_at)
     select $1, 'economy', extensions.st_setsrid(extensions.st_makepoint($2, $3), 4326),
       extensions.st_setsrid(extensions.st_makepoint($2 + 0.05, $3), 4326), 6000, 900, 60, r.id, now() + interval '5 minutes'
     from app.pricing_rules r where r.vehicle_type = 'economy' and r.effective_from <= now()
       and (r.effective_to is null or r.effective_to > now()) limit 1
     returning id`,
    [rider, place.lon, place.lat],
  );
  return id;
}
async function newTrip(rider) {
  await sql("delete from app.rate_limits where subject = $1", [rider]);
  const answer = await one(
    rider,
    "request_trip",
    await newQuote(rider),
    null,
    null,
    randomUUID(),
  );
  assert.equal(answer.status, "searching", JSON.stringify(answer));
  return answer.trip_id;
}
const offersOf = (trip) =>
  sql(
    "select id, driver_id, status from app.trip_offers where trip_id = $1 order by driver_id",
    [trip],
  );
const tripOf = async (trip) =>
  (await sql("select * from app.trips where id = $1", [trip]))[0];
const pathOf = async (trip) =>
  (
    await sql(
      "select from_status, to_status from app.trip_events where trip_id = $1 order by id",
      [trip],
    )
  ).map((event) => [event.from_status, event.to_status]);
/** Ends every open trip of these people, and keeps the drivers fresh. */
async function clear(online = drivers) {
  await sql(
    `update app.trips set status = 'cancelled', cancelled_by = 'admin', cancelled_at = now()
     where rider_id = any ($1) and status in ('searching', 'accepted', 'arrived', 'in_progress')`,
    [riders],
  );
  // On its own, so that it sees an offer the job sent while the statement above waited.
  await sql(
    `update app.trip_offers o set status = 'superseded' from app.trips t
     where t.id = o.trip_id and t.rider_id = any ($1) and o.status = 'pending'`,
    [riders],
  );
  await sql(offlineSql(drivers));
  await sql(
    "update app.riders set blocked_until = null where user_id = any ($1)",
    [riders],
  );
  if (online.length) await sql(placeSql(online, place));
}
const setBatch = (size) =>
  sql(
    "update app.app_settings set value = to_jsonb($1::int) where key = 'offer_batch_size'",
    [size],
  );
const pendingIndex =
  "create unique index if not exists offers_one_pending_per_driver on app.trip_offers (driver_id) where status = 'pending'";
// What pg_cron runs, commits included.
const runJob = async () => {
  const [{ command }] = await sql(
    "select command from cron.job where jobname = 'match-trips'",
  );
  await sql(command);
};
const matching = (active) =>
  runLocalSql(
    `select cron.alter_job((select jobid from cron.job where jobname = 'match-trips'), active := ${active})`,
  );

describe("races", { timeout: 300_000 }, () => {
  before(async () => {
    await sql(`
      insert into auth.users (id, email)
        select id, id || '@example.test' from unnest(array['${people.join("','")}']::uuid[]) id;
      insert into auth.sessions (id, user_id)
        select id, id from unnest(array['${people.join("','")}']::uuid[]) id;
      insert into app.profiles (id, display_name, locale)
        select id, 'Race Person', 'en' from unnest(array['${people.join("','")}']::uuid[]) id;
      insert into app.riders (user_id)
        select unnest(array['${riders.join("','")}']::uuid[]);
      ${approveSql(drivers)}`);
  });
  after(async () => {
    matching(true);
    await setBatch(4);
    await clear([]);
    await sql(pendingIndex);
    await pool.end();
  });

  it("T-CONC-1: 50 drivers accept one trip at once, 100 times: one wins each time", async () => {
    await setBatch(50);
    const winners = new Set();
    for (let round = 0; round < 100; round++) {
      await clear();
      const trip = await newTrip(riders[round % riders.length]);
      const offers = await offersOf(trip);
      assert.equal(offers.length, 50);
      const answers = await atOnce(
        offers.map((offer) => [
          offer.driver_id,
          "accept_offer",
          offer.id,
          randomUUID(),
        ]),
      );
      assert.deepEqual(
        [
          count(answers, "result", "accepted"),
          count(answers, "result", "trip_taken"),
        ],
        [1, 49],
        JSON.stringify(answers.filter((a) => a.result !== "trip_taken")),
      );
      const winner =
        offers[answers.findIndex((a) => a.result === "accepted")].driver_id;
      winners.add(winner);
      const { status, driver_id, assignment_no } = await tripOf(trip);
      assert.deepEqual(
        [status, driver_id, assignment_no],
        ["accepted", winner, 1],
      );
      const after = await offersOf(trip);
      assert.deepEqual(
        [
          count(after, "status", "accepted"),
          count(after, "status", "superseded"),
        ],
        [1, 49],
      );
      assert.deepEqual(await pathOf(trip), [
        [null, "searching"],
        ["searching", "accepted"],
      ]);
    }
    assert.ok(winners.size > 1, "the race was never close");
    await setBatch(4);
  });

  it("T-CONC-2: one driver accepts two trips at once: one succeeds", async () => {
    // The index normally makes two live offers impossible. Without it, the row lock decides.
    await sql("drop index app.offers_one_pending_per_driver");
    try {
      for (let round = 0; round < 50; round++) {
        await clear([]);
        const trips = [await newTrip(riders[0]), await newTrip(riders[1])];
        await sql(placeSql([drivers[0]], place));
        await sql(
          `with locked as (select id from app.trips where id = any ($1) order by id for update)
           insert into app.trip_offers (trip_id, driver_id, round, pickup_distance_m, expires_at)
           select id, $2, 1, 50, now() + interval '15 seconds' from locked
           on conflict do nothing`,
          [trips, drivers[0]],
        );
        const offers = (
          await Promise.all(trips.map((trip) => offersOf(trip)))
        ).flat();
        assert.equal(offers.length, 2);
        const answers = await atOnce(
          offers.map((offer) => [
            drivers[0],
            "accept_offer",
            offer.id,
            randomUUID(),
          ]),
        );
        assert.deepEqual(
          [
            count(answers, "result", "accepted"),
            count(answers, "error", "driver_busy"),
          ],
          [1, 1],
          JSON.stringify(answers),
        );
        const [{ active }] = await sql(
          "select count(*)::int as active from app.trips where driver_id = $1 and status = 'accepted'",
          [drivers[0]],
        );
        assert.equal(active, 1);
      }
    } finally {
      await clear([]);
      await sql(pendingIndex);
    }
  });

  it("offers one driver to one trip when 20 trips search at once", async () => {
    for (let round = 0; round < 10; round++) {
      await clear([drivers[0]]);
      await sql("delete from app.rate_limits where subject = any ($1)", [
        riders,
      ]);
      const quotes = await Promise.all(riders.map(newQuote));
      const answers = await atOnce(
        riders.map((rider, i) => [
          rider,
          "request_trip",
          quotes[i],
          null,
          null,
          randomUUID(),
        ]),
      );
      assert.equal(
        count(answers, "status", "searching"),
        20,
        JSON.stringify(answers),
      );
      const [{ offers }] = await sql(
        "select count(*)::int as offers from app.trip_offers where driver_id = $1 and status = 'pending'",
        [drivers[0]],
      );
      assert.equal(offers, 1);
    }
  });

  it("T-STATE-2: a rider cancels as a driver accepts: one consistent result", async () => {
    const seen = { accepted: 0, trip_ended: 0 };
    for (let round = 0; round < 100; round++) {
      await clear([drivers[0]]);
      const rider = riders[round % riders.length];
      const trip = await newTrip(rider);
      const [offer] = await offersOf(trip);
      const calls = [
        [rider, "cancel_trip", trip, "plans_changed", randomUUID()],
        [drivers[0], "accept_offer", offer.id, randomUUID()],
      ];
      const reversed = round % 2 === 1;
      const answers = await atOnce(reversed ? calls.toReversed() : calls);
      const [cancelled, accepted] = reversed ? answers.toReversed() : answers;
      assert.equal(cancelled.status, "cancelled", JSON.stringify(answers));
      assert.ok(accepted.result in seen, JSON.stringify(accepted));
      seen[accepted.result]++;
      const { status, driver_id } = await tripOf(trip);
      assert.equal(status, "cancelled");
      if (accepted.result === "accepted") {
        assert.equal(driver_id, drivers[0]);
        assert.deepEqual(await pathOf(trip), [
          [null, "searching"],
          ["searching", "accepted"],
          ["accepted", "cancelled"],
        ]);
      } else {
        assert.equal(driver_id, null);
        assert.deepEqual(await pathOf(trip), [
          [null, "searching"],
          ["searching", "cancelled"],
        ]);
      }
      const free = await one(drivers[0], "get_active_trip", "driver");
      assert.deepEqual(free, { trip: null, offer: null });
    }
    assert.ok(seen.accepted > 0 && seen.trip_ended > 0, JSON.stringify(seen));
  });

  it("T-IDEM-1: the same request sent 20 times at once creates one trip", async () => {
    for (let round = 0; round < 20; round++) {
      await clear([]);
      const rider = riders[round];
      await sql("delete from app.rate_limits where subject = $1", [rider]);
      const quote = await newQuote(rider);
      const key = randomUUID();
      const answers = await atOnce(
        Array.from({ length: 20 }, () => [
          rider,
          "request_trip",
          quote,
          null,
          null,
          key,
        ]),
      );
      assert.equal(new Set(answers.map((a) => a.trip_id)).size, 1);
      assert.equal(count(answers, "status", "searching"), 20);
      const trips = await sql("select id from app.trips where quote_id = $1", [
        quote,
      ]);
      assert.equal(trips.length, 1);
    }
  });

  it("creates one trip when a rider sends 20 different requests at once", async () => {
    for (let round = 0; round < 10; round++) {
      await clear([]);
      const rider = riders[round];
      await sql("delete from app.rate_limits where subject = $1", [rider]);
      const quotes = await Promise.all(
        Array.from({ length: 20 }, () => newQuote(rider)),
      );
      const answers = await atOnce(
        quotes.map((quote) => [
          rider,
          "request_trip",
          quote,
          null,
          null,
          randomUUID(),
        ]),
      );
      assert.deepEqual(
        [
          count(answers, "status", "searching"),
          count(answers, "error", "trip_active"),
        ],
        [1, 19],
        JSON.stringify(answers),
      );
    }
  });

  it("completes a trip once when the request is repeated 20 times at once", async () => {
    await clear([drivers[0]]);
    const trip = await newTrip(riders[0]);
    const [offer] = await offersOf(trip);
    await one(drivers[0], "accept_offer", offer.id, randomUUID());
    await one(drivers[0], "mark_arrived", trip, null, randomUUID());
    await one(drivers[0], "start_trip", trip, randomUUID());
    const key = randomUUID();
    const answers = await atOnce(
      Array.from({ length: 20 }, () => [
        drivers[0],
        "complete_trip",
        trip,
        "rider_request",
        key,
      ]),
    );
    assert.equal(count(answers, "status", "completed"), 20);
    assert.equal((await pathOf(trip)).length, 5);
  });

  it("T-MATCH-4: an expired offer can't be accepted while the job is stopped", async () => {
    await clear([drivers[0]]);
    matching(false);
    try {
      const trip = await newTrip(riders[0]);
      const [offer] = await offersOf(trip);
      await sql(
        "update app.trip_offers set expires_at = now() + interval '300 milliseconds' where id = $1",
        [offer.id],
      );
      await new Promise((done) => setTimeout(done, 600));
      const answer = await one(
        drivers[0],
        "accept_offer",
        offer.id,
        randomUUID(),
      );
      assert.equal(answer.result, "offer_expired");
      assert.equal((await offersOf(trip))[0].status, "pending", "no job ran");
      matching(true);
      for (let i = 0; i < 80; i++) {
        if ((await offersOf(trip))[0].status === "expired") return;
        await new Promise((done) => setTimeout(done, 250));
      }
      assert.fail("the job didn't expire the offer once it was back");
    } finally {
      matching(true);
    }
  });

  it("an offer that ends while its driver waits for the lock is refused", async () => {
    await clear([drivers[0]]);
    const trip = await newTrip(riders[0]);
    const [offer] = await offersOf(trip);
    await sql(
      "update app.trip_offers set expires_at = now() + interval '500 milliseconds' where id = $1",
      [offer.id],
    );
    const blocker = await pool.connect();
    await blocker.query("begin");
    await blocker.query("select from app.trips where id = $1 for update", [
      trip,
    ]);
    const answer = one(drivers[0], "accept_offer", offer.id, randomUUID());
    await new Promise((done) => setTimeout(done, 1000));
    await blocker.query("commit");
    blocker.release();
    assert.equal((await answer).result, "offer_expired");
  });

  it("holds one trip at a time while the matching job runs", async () => {
    await clear([]);
    for (const rider of riders) await newTrip(rider);
    // Slows every trip down, so that the job takes about 2 seconds.
    await sql(`create function private.test_slow() returns trigger language plpgsql set search_path = '' as
      $$ begin perform pg_sleep(0.1); return new; end $$`);
    await sql(`create trigger a_slow before update of search_round on app.trips
      for each row execute function private.test_slow()`);
    try {
      const job = runJob();
      const waits = [];
      for (let i = 0; i < 5; i++) {
        const started = Date.now();
        await sql(
          "select from app.trips where rider_id = $1 and status = 'searching' for update",
          [riders[0]],
        );
        waits.push(Date.now() - started);
        await new Promise((done) => setTimeout(done, 200));
      }
      await job;
      assert.ok(Math.max(...waits) < 700, `waited ${waits} ms`);
    } finally {
      await sql("drop trigger a_slow on app.trips");
      await sql("drop function private.test_slow()");
    }
  });

  it("survives everybody doing everything at once, without a deadlock", async () => {
    await clear();
    await sql("delete from app.rate_limits where subject = any ($1)", [riders]);
    const unexpected = [];
    const expected = new Set([
      "trip_active",
      "rate_limited",
      "rider_blocked",
      "invalid_transition",
      "trip_not_found",
      "driver_busy",
      "too_early",
      "offer_not_found",
    ]);
    const attempt = async (...call) => {
      const answer = await one(...call);
      if (answer.error && !expected.has(answer.error)) unexpected.push(answer);
      return answer;
    };
    const until = Date.now() + 12_000;
    let done = 0;
    const pick = (list) => list[Math.floor(Math.random() * list.length)];
    const rider = async (id) => {
      while (Date.now() < until) {
        await sql("delete from app.rate_limits where subject = $1", [id]);
        await sql(
          "update app.riders set blocked_until = null where user_id = $1",
          [id],
        );
        const { trip_id } = await attempt(
          id,
          "request_trip",
          await newQuote(id),
          null,
          null,
          randomUUID(),
        );
        await new Promise((next) => setTimeout(next, Math.random() * 300));
        if (trip_id && Math.random() < 0.6) {
          await attempt(
            id,
            "cancel_trip",
            trip_id,
            "plans_changed",
            randomUUID(),
          );
        }
      }
    };
    const driver = async (id) => {
      while (Date.now() < until) {
        await sql(
          "update app.driver_presence set seen_at = now() where driver_id = $1",
          [id],
        );
        const { trip, offer } = await attempt(id, "get_active_trip", "driver");
        if (offer) {
          await (Math.random() < 0.7
            ? attempt(id, "accept_offer", offer.id, randomUUID())
            : attempt(id, "reject_offer", offer.id));
        } else if (trip) {
          await attempt(
            id,
            ...pick([
              ["mark_arrived", trip.id, "gps_wrong", randomUUID()],
              ["start_trip", trip.id, randomUUID()],
              ["complete_trip", trip.id, "gps_wrong", randomUUID()],
              ["driver_cancel_trip", trip.id, "pickup_too_far", randomUUID()],
            ]),
          );
          done++;
        } else {
          await new Promise((next) => setTimeout(next, 50));
        }
      }
    };
    const job = async () => {
      while (Date.now() < until) {
        await runJob();
      }
    };
    await Promise.all([
      ...riders.map(rider),
      ...drivers.slice(0, 25).map(driver),
      job(),
      job(),
    ]);
    assert.deepEqual(unexpected, []);
    assert.ok(done > 100, `only ${done} actions`);
    // Every trip followed the listed moves, and its last event is its status.
    const [{ broken }] = await sql(
      `select count(*)::int as broken from (
         select t.status, e.to_status, e.from_status, e.id,
           lag(e.to_status) over w as before, lead(e.id) over w as next_id
         from app.trips t join app.trip_events e on e.trip_id = t.id
         where t.rider_id = any ($1) and t.cancelled_by is distinct from 'admin'
         window w as (partition by t.id order by e.id)) x
       where x.from_status is distinct from x.before
         or (x.before is not null and not private.may_move(x.before, x.to_status))
         or (x.next_id is null and x.to_status <> x.status)`,
      [riders],
    );
    assert.equal(broken, 0);
  });
});
