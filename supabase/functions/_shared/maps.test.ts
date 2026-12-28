// The map service behind MapsProvider: what is asked, what is read, and what never leaks.
import { assert, assertEquals, assertFalse, assertRejects, assertThrows } from "@std/assert";

import { fakeMaps } from "./fake_maps.ts";
import { createGeoapify } from "./geoapify.ts";
import { cached, type MapsProvider } from "./maps.ts";
import { chooseMaps } from "./provider.ts";

const key = "very-secret-key";
const maadi = { lat: 29.9602, lon: 31.2569 };
const tahrir = { lat: 30.0444, lon: 31.2357 };

function geoapify(reply: (url: URL) => Response | Promise<Response>) {
  const asked: URL[] = [];
  const maps = createGeoapify({
    key,
    fetch: (input) => {
      const url = new URL(`${input}`);
      asked.push(url);
      return Promise.resolve(reply(url));
    },
  });
  return { maps, asked };
}
const results = (...list: unknown[]) => Response.json({ results: list });
const square = {
  name: "Tahrir Square",
  address_line1: "Tahrir Square",
  address_line2: "Bab al Luq, Cairo, 11519, Egypt",
  suburb: "Bab al Luq",
  city: "Cairo",
  result_type: "amenity",
  place_id: "51abc",
  ...tahrir,
};

Deno.test("asks for Cairo first, then a few places in the rest of Egypt", async () => {
  const sokhna = {
    ...square,
    name: "Ain Sokhna",
    address_line1: "Ain Sokhna",
    city: "Ain Sokhna",
    suburb: undefined,
  };
  const { maps, asked } = geoapify((url) =>
    url.searchParams.get("filter")!.startsWith("rect:")
      ? results(square, square, { ...square, result_type: "country" })
      : results(square, sokhna, { ...sokhna, city: "Suez" }, { ...sokhna, city: "Third" })
  );
  assertEquals(await maps.autocomplete("tahr", "en", maadi), [
    {
      placeId: "51abc",
      name: "Tahrir Square",
      address: "Bab al Luq, Cairo",
      ...tahrir,
    },
    { placeId: "51abc", name: "Ain Sokhna", address: "", ...tahrir },
    { placeId: "51abc", name: "Ain Sokhna", address: "Suez", ...tahrir },
  ]);
  assertEquals(asked.map((url) => url.searchParams.get("filter")), [
    "rect:30.75,29.70,31.85,30.35",
    "countrycode:eg",
  ]);
  for (const { origin, pathname, searchParams } of asked) {
    assertEquals(origin + pathname, "https://api.geoapify.com/v1/geocode/autocomplete");
    assertEquals(searchParams.get("bias"), "proximity:31.2569,29.9602");
    assertEquals(searchParams.get("lang"), "en");
  }
});

Deno.test("still finds places in Cairo when the second question fails", async () => {
  const { maps } = geoapify((url) =>
    url.searchParams.get("filter")!.startsWith("rect:")
      ? results(square)
      : Response.json({}, { status: 429 })
  );
  assertEquals((await maps.autocomplete("tahr", "ar")).length, 1);
});

Deno.test("asks again after half an answer", async () => {
  let broken = true;
  const { maps, asked } = geoapify((url) =>
    broken && !url.searchParams.get("filter")!.startsWith("rect:")
      ? Response.json({}, { status: 429 })
      : results(square)
  );
  const remembered = cached(maps);
  await remembered.autocomplete("tahr", "en");
  broken = false;
  await remembered.autocomplete("tahr", "en");
  assertEquals(asked.length, 4);
  await remembered.autocomplete("tahr", "en");
  assertEquals(asked.length, 4);
});

Deno.test("text can't add parameters to the address that is called", async () => {
  const { maps, asked } = geoapify(() => results());
  await maps.autocomplete("a&apiKey=x#y/../", "en");
  assertEquals(asked[0].searchParams.getAll("apiKey"), [key]);
  assertEquals(asked[0].searchParams.get("text"), "a&apiKey=x#y/../");
});

Deno.test("removes hidden characters, and skips results without a place", async () => {
  const { maps } = geoapify(() =>
    results({ ...square, address_line1: "Tah\u202erir\u200b  Square" }, { name: "x" }, {
      ...square,
      lat: "30",
    })
  );
  assertEquals((await maps.autocomplete("tahr", "en")).map((p) => p.name), ["Tahrir Square"]);
});

Deno.test("describes a pin, and keeps the pin where it is", async () => {
  const building = {
    address_line1: "12 Road 9",
    suburb: "Maadi",
    city: "Cairo",
    street: "Road 9",
    distance: 20,
    lat: 1,
    lon: 1,
  };
  const { maps } = geoapify(() => results(building));
  assertEquals(await maps.reverseGeocode(maadi, "en"), {
    placeId: null,
    name: "12 Road 9",
    address: "Maadi, Cairo",
    ...maadi,
  });
  for (const reply of [() => results(), () => results({ ...building, distance: 251 })]) {
    assertEquals(await geoapify(reply).maps.reverseGeocode(maadi, "ar"), {
      placeId: null,
      name: "",
      address: "",
      ...maadi,
    });
  }
});

Deno.test("finds one address, or none", async () => {
  assertEquals(
    (await geoapify(() => results(square)).maps.geocode("Tahrir", "ar"))?.address,
    "Bab al Luq، Cairo",
  );
  assertEquals(await geoapify(() => results()).maps.geocode("?", "ar"), null);
});

Deno.test("reads a route", async () => {
  const { maps, asked } = geoapify(() =>
    results({ distance: 11309.4, time: 2688.791, geometry: [[maadi, tahrir], [tahrir]] })
  );
  assertEquals(await maps.route(maadi, tahrir), {
    distanceM: 11309,
    durationS: 2689,
    line: [maadi, tahrir, tahrir],
  });
  assertEquals(asked[0].searchParams.get("waypoints"), "29.9602,31.2569|30.0444,31.2357");
});

Deno.test("no road is an answer, and a strange route is an error", async () => {
  const none = geoapify(() => Response.json({ message: "No suitable edges" }, { status: 400 }));
  assertEquals(await none.maps.route(maadi, tahrir), null);
  for (
    const bad of [
      { distance: 0, time: 1, geometry: [[maadi, tahrir]] },
      { distance: "x", time: 1, geometry: [[maadi, tahrir]] },
      { distance: 1, time: 1, geometry: [] },
      { distance: 1, time: 1, geometry: [[maadi, { lat: "x" }]] },
      { distance: 1, time: 1 },
    ]
  ) {
    await assertRejects(() => geoapify(() => results(bad)).maps.route(maadi, tahrir));
  }
});

Deno.test("an error never carries the key or the place", async () => {
  for (
    const reply of [
      (url: URL): Response => {
        throw new Error(`could not reach ${url}`);
      },
      () => Response.json({ error: key }, { status: 401 }),
      () => new Response("<html>", { status: 200 }),
      () => Response.json({ results: "x" }),
    ]
  ) {
    const error = await assertRejects(() => geoapify(reply).maps.route(maadi, tahrir), Error);
    assertFalse(/secret|29\.96|http/.test(`${error.message}${error.cause ?? ""}`));
  }
});

Deno.test("remembers answers for a while, but not failures", async () => {
  let asked: unknown[][] = [];
  let time = 0;
  let broken = true;
  const maps = cached({
    ...fakeMaps,
    autocomplete: (...args) => {
      asked.push(args);
      return broken ? Promise.reject(new Error("down")) : Promise.resolve([]);
    },
  } as MapsProvider, { seconds: 10, size: 2, now: () => time });

  await assertRejects(() => maps.autocomplete("tahrir", "en", maadi));
  broken = false;
  await maps.autocomplete("tahrir", "en", maadi);
  await maps.autocomplete("  TAHRIR ", "en", { lat: 29.9611, lon: 31.2571 });
  // The position is blurred to about a kilometre before it leaves the server.
  assertEquals(asked, [
    ["tahrir", "en", { lat: 29.96, lon: 31.26 }],
    ["tahrir", "en", { lat: 29.96, lon: 31.26 }],
  ]);
  await maps.autocomplete("tahrir", "ar", maadi);
  assertEquals(asked.length, 3);

  asked = [];
  time = 10_000;
  await maps.autocomplete("tahrir", "en", maadi);
  assertEquals(asked.length, 1);
  // Only the newest two are kept.
  await maps.autocomplete("b", "en");
  await maps.autocomplete("c", "en");
  await maps.autocomplete("tahrir", "en", maadi);
  assertEquals(asked.length, 4);
});

Deno.test("needs a key, and is fake only when asked", async () => {
  assertThrows(() => chooseMaps(() => undefined), Error, "GEOAPIFY_KEY");
  assertThrows(() => chooseMaps((name) => name === "MAPS_PROVIDER" ? "FAKE" : undefined));
  const fake = chooseMaps((name) => name === "MAPS_PROVIDER" ? "fake" : undefined);
  assertEquals((await fake.autocomplete("tahrir", "en")).map((p) => p.name), [
    "Tahrir Square",
    "Tahrir Street",
  ]);
  assertEquals((await fake.geocode("السخنة", "ar"))?.name, "العين السخنة");
  assertEquals((await fake.reverseGeocode(maadi, "en")).name, "Road 9");
  const route = await fake.route(maadi, tahrir);
  assert(route && route.distanceM > 9000 && route.distanceM < 14000);
});
