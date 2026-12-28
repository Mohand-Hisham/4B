// PAY-1 and T-FARE-2: the rider sends two points, and nothing they send can change the price.
import { assertEquals, assertFalse } from "@std/assert";

import type { Result } from "../_shared/database.ts";
import { fakeMaps } from "../_shared/fake_maps.ts";
import type { MapsProvider } from "../_shared/maps.ts";
import { createHandler } from "./handler.ts";

const rider = "00000000-0000-4000-8000-000000000001";
const pickup = { lat: 29.96, lon: 31.25 };
const destination = { lat: 30.04, lon: 31.23 };
const saved = {
  options: [{ id: "q1", vehicle_type: "economy", fare: "85.00" }],
  valid_seconds: 300,
};
const route = { distanceM: 11309, durationS: 2689, line: [pickup, destination] };

function setup(
  answers: Record<string, Result> = {},
  maps: Partial<MapsProvider> = {},
) {
  const calls: unknown[][] = [];
  const logs: string[] = [];
  const handler = createHandler({
    callAsUser: (...args) => {
      calls.push(args);
      return Promise.resolve(
        answers[args[0]] ?? { data: args[0] === "start_quote" ? rider : saved },
      );
    },
    server: { authorization: "Bearer server", apikey: "server" },
    maps: { ...fakeMaps, route: () => Promise.resolve(route), ...maps },
    log: (line) => logs.push(line),
  });
  return { handler, calls, logs };
}
const request = (body: unknown) =>
  new Request("http://localhost/quote-fare", {
    method: "POST",
    headers: { Authorization: "Bearer user", apikey: "key" },
    body: typeof body === "string" ? body : JSON.stringify(body),
  });

Deno.test("checks the rider, asks for the route, then saves with the server's key", async () => {
  const { handler, calls } = setup();
  const response = await handler(
    request({ pickup, destination, rider_id: "x", distance_m: 1, fare: "1.00" }),
  );
  assertEquals(response.headers.get("cache-control"), "no-store");
  assertEquals(await response.json(), {
    ...saved,
    distance_m: 11309,
    duration_s: 2689,
    route: [[29.96, 31.25], [30.04, 31.23]],
  });
  const trip = {
    pickup_lat: 29.96,
    pickup_lon: 31.25,
    destination_lat: 30.04,
    destination_lon: 31.23,
  };
  assertEquals(calls, [
    ["start_quote", trip, { authorization: "Bearer user", apikey: "key" }],
    ["save_quotes", { rider_id: rider, ...trip, distance_m: 11309, duration_s: 2689 }, {
      authorization: "Bearer server",
      apikey: "server",
    }],
  ]);
});

Deno.test("shortens a long line, and keeps both ends", async () => {
  const line = Array.from({ length: 2501 }, (_, i) => ({ lat: i / 100000, lon: 31.1234567 }));
  const { handler } = setup({}, { route: () => Promise.resolve({ ...route, line }) });
  const answer = await (await handler(request({ pickup, destination }))).json();
  assertEquals(answer.route.length, 835);
  assertEquals([answer.route[0], answer.route.at(-1)], [[0, 31.12346], [0.025, 31.12346]]);
});

Deno.test("passes on refusals, and asks for no route", async () => {
  let asked = 0;
  for (
    const [error, status] of [
      ["not_authenticated", 401],
      ["not_a_rider", 403],
      ["account_suspended", 403],
      ["pickup_outside_area", 422],
      ["destination_outside_area", 422],
      ["places_too_close", 422],
      ["rate_limited", 429],
    ] as const
  ) {
    const { handler } = setup({ start_quote: { error } }, {
      route: () => {
        asked++;
        return Promise.resolve(route);
      },
    });
    const response = await handler(request({ pickup, destination }));
    assertEquals([response.status, await response.json()], [status, { error }]);
  }
  assertEquals(asked, 0);
});

Deno.test("no road and no price are their own answers", async () => {
  const noRoute = setup({}, { route: () => Promise.resolve(null) });
  const first = await noRoute.handler(request({ pickup, destination }));
  assertEquals([first.status, await first.json()], [422, { error: "no_route" }]);
  assertEquals(noRoute.calls.length, 1);
  const second = await setup({ save_quotes: { error: "no_prices" } }).handler(
    request({ pickup, destination }),
  );
  assertEquals([second.status, await second.json()], [422, { error: "no_prices" }]);
});

Deno.test("never guesses a fare, and logs only the step", async () => {
  for (
    const { handler, logs } of [
      setup({ start_quote: { error: "relation app.x does not exist" } }),
      setup({ save_quotes: { error: "boom" } }),
      // The server's own key was refused. The rider must not be signed out for that.
      setup({ save_quotes: { error: "not_authenticated" } }),
      setup({}, { route: () => Promise.reject(new Error("29.96,31.25")) }),
    ]
  ) {
    const response = await handler(request({ pickup, destination }));
    assertEquals([response.status, await response.json()], [503, { error: "unavailable" }]);
    assertEquals(logs.length, 1);
    assertFalse(/29\.|relation|boom/.test(logs[0]));
  }
});

Deno.test("refuses anything else before it asks the database", async () => {
  const { handler, calls } = setup();
  for (
    const body of [
      "not json",
      "null",
      {},
      { pickup },
      { pickup, destination: { lat: "30", lon: 31 } },
      { pickup, destination: { lat: 30, lon: 181 } },
      { pickup, destination: null },
      { pickup, destination, more: "x".repeat(1000) },
    ]
  ) {
    assertEquals((await handler(request(body))).status, 400, JSON.stringify(body));
  }
  const anonymous = new Request("http://localhost", { method: "POST", body: "{}" });
  assertEquals((await handler(anonymous)).status, 401);
  assertEquals((await handler(new Request("http://localhost"))).status, 405);
  assertEquals(calls, []);
});
