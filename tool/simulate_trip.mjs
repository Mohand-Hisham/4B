// Plays trips on the local stack and prints each step: pnpm trip:simulate
import {
  pickup,
  simulateTrip,
  SimulatedDriver,
  SimulatedRider,
} from "../tests/trip_helpers.mjs";
import { runLocalSql } from "./local_staff.mjs";

const started = Date.now();
const say = (who, what) =>
  console.log(
    `${((Date.now() - started) / 1000).toFixed(1).padStart(5)} s  ${who.padEnd(8)} ${what}`,
  );
const events = (trip) =>
  console.log(
    `\nWritten down in trip_events:\n  ${runLocalSql(
      `select '  ' || coalesce(from_status, 'new') || ' -> ' || to_status || ', by the ' || actor_role
         || coalesce(' (' || reason || ')', '')
       from app.trip_events where trip_id = '${trip}' order by id`,
    )}\n`,
  );

const [rider, first, second] = await Promise.all([
  SimulatedRider.create(),
  SimulatedDriver.create(),
  SimulatedDriver.create(),
]);
try {
  console.log("1. A whole trip\n");
  events((await simulateTrip({ rider, driver: first, say })).trip_id);

  console.log("2. The driver cancels, and another one takes over\n");
  first.goTo(pickup, 100);
  second.goOffline();
  const { trip_id } = await rider.request(await rider.quote());
  say("rider", "requests another trip");
  await first.act("accept_offer", {
    offer_id: (await first.waitForOffer()).id,
  });
  say("driver 1", "accepts");
  second.goTo(pickup, 900);
  await first.act("driver_cancel_trip", { trip_id, reason: "vehicle_problem" });
  say("driver 1", "cancels: the vehicle has a problem");
  await second.act("accept_offer", {
    offer_id: (await second.waitForOffer()).id,
  });
  say("driver 2", "was asked at once, and accepts");
  await rider.act("cancel_trip", { trip_id, reason: "plans_changed" });
  say("rider", "cancels before the trip starts, for free");
  events(trip_id);
} finally {
  first.goOffline();
  second.goOffline();
}
