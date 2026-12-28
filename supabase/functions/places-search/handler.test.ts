// RID-1: who can search, what is asked, and what never leaves the function.
import { assertEquals, assertFalse } from "@std/assert";

import type { Result } from "../_shared/database.ts";
import { fakeMaps } from "../_shared/fake_maps.ts";
import type { MapsProvider } from "../_shared/maps.ts";
import { createHandler } from "./handler.ts";

function setup(
  answers: Record<string, Result> = {},
  maps: Partial<MapsProvider> = {},
) {
  const calls: unknown[][] = [];
  const logs: string[] = [];
  const handler = createHandler({
    callAsUser: (...args) => {
      calls.push(args);
      const points = (args[1].points ?? []) as { lat: number }[];
      return Promise.resolve(answers[args[0]] ?? { data: points.map((p) => p.lat > 29.7) });
    },
    maps: { ...fakeMaps, ...maps },
    log: (line) => logs.push(line),
  });
  return { handler, calls, logs };
}
const request = (body: unknown) =>
  new Request("http://localhost/places-search", {
    method: "POST",
    headers: { Authorization: "Bearer user", apikey: "key" },
    body: typeof body === "string" ? body : JSON.stringify(body),
  });
const search = { action: "search", text: " Ain Sokhna ", language: "en" };

Deno.test("finds places as the caller, and says whether 4B goes there", async () => {
  const { handler, calls } = setup();
  const response = await handler(request(search));
  assertEquals(response.headers.get("cache-control"), "no-store");
  assertEquals(await response.json(), {
    places: [{
      place_id: "fake4",
      name: "Ain Sokhna",
      address: "Suez",
      lat: 29.6396,
      lon: 32.3057,
      in_area: false,
    }],
  });
  const caller = { authorization: "Bearer user", apikey: "key" };
  assertEquals(calls, [
    ["start_place_search", {}, caller],
    ["points_in_area", { points: [{ lat: 29.6396, lon: 32.3057 }] }, caller],
  ]);
});

Deno.test("describes a pin", async () => {
  const { handler } = setup();
  const response = await handler(
    request({ action: "reverse", lat: 29.961, lon: 31.257, language: "ar" }),
  );
  const { places } = await response.json();
  assertEquals([places.length, places[0].name, places[0].lat, places[0].in_area], [
    1,
    "شارع 9",
    29.961,
    true,
  ]);
});

Deno.test("nothing found is an empty list", async () => {
  const { handler, calls } = setup();
  const response = await handler(request({ ...search, text: "zzz" }));
  assertEquals(await response.json(), { places: [] });
  assertEquals(calls.length, 1);
});

Deno.test("a refusal comes before the map service is asked", async () => {
  let asked = 0;
  for (
    const [error, status] of [
      ["not_authenticated", 401],
      ["not_a_rider", 403],
      ["account_suspended", 403],
      ["rate_limited", 429],
    ] as const
  ) {
    const { handler } = setup({ start_place_search: { error } }, {
      autocomplete: () => {
        asked++;
        return Promise.resolve([]);
      },
    });
    const response = await handler(request(search));
    assertEquals([response.status, await response.json()], [status, { error }]);
  }
  assertEquals(asked, 0);
});

Deno.test("hides unexpected errors, and logs only the step", async () => {
  const down = () => Promise.reject(new Error("Ain Sokhna 29.6"));
  for (
    const { handler, logs } of [
      setup({ start_place_search: { error: "relation app.x does not exist" } }),
      setup({ points_in_area: { error: "boom" } }),
      setup({}, { autocomplete: down }),
    ]
  ) {
    const response = await handler(request(search));
    assertEquals([response.status, await response.json()], [503, { error: "unavailable" }]);
    assertEquals(logs.length, 1);
    assertFalse(/Sokhna|29\.|relation|boom/.test(logs[0]));
  }
});

Deno.test("refuses anything else before it asks the database", async () => {
  const { handler, calls } = setup();
  for (
    const body of [
      "not json",
      "null",
      "[]",
      "5",
      {},
      { ...search, language: "fr" },
      { ...search, text: "a" },
      { ...search, text: 5 },
      { ...search, text: "a".repeat(101) },
      { ...search, near: { lat: 91, lon: 0 } },
      { ...search, near: 5 },
      { action: "reverse", language: "en" },
      { action: "reverse", language: "en", lat: "29", lon: 31 },
      { action: "delete", language: "en", lat: 29, lon: 31 },
      { ...search, more: "x".repeat(1000) },
    ]
  ) {
    assertEquals((await handler(request(body))).status, 400, JSON.stringify(body));
  }
  const anonymous = new Request("http://localhost", { method: "POST", body: "{}" });
  assertEquals((await handler(anonymous)).status, 401);
  assertEquals((await handler(new Request("http://localhost"))).status, 405);
  assertEquals(calls, []);
});
