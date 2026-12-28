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

const sokhna = {
  name: "Ain Sokhna",
  address_line1: "Ain Sokhna",
  city: "Ain Sokhna",
  result_type: "city",
  place_id: "51def",
  lat: 29.6396,
  lon: 32.3057,
};
const isNearby = (url: URL) => url.searchParams.get("filter")!.startsWith("rect:");
/** Places called [name], each a little further north of Maadi than the one before. */
const branches = (name: string, count: number) =>
  Array.from({ length: count }, (_, i) => ({
    ...square,
    name,
    address_line1: name,
    street: `Street ${i}`,
    lat: maadi.lat + i / 100,
    lon: maadi.lon,
  }));

Deno.test("asks for Cairo first, then a few places in the rest of Egypt", async () => {
  const { maps, asked } = geoapify((url) =>
    isNearby(url)
      ? results(...branches("Sokhna Cafe", 4), { ...square, result_type: "country" })
      : results(square, sokhna, { ...sokhna, city: "Suez", lat: 29.4 }, {
        ...sokhna,
        city: "Third",
      })
  );
  const found = await maps.autocomplete("sokhna", "en", maadi);
  assertEquals(found.length, 7);
  assertEquals(found[0], {
    placeId: "51abc",
    name: "Sokhna Cafe",
    address: "Street 0, Bab al Luq, Cairo",
    ...maadi,
  });
  const point = { lat: sokhna.lat, lon: sokhna.lon };
  assertEquals(found.slice(4), [
    { placeId: "51abc", name: "Tahrir Square", address: "Bab al Luq, Cairo", ...tahrir },
    { placeId: "51def", name: "Ain Sokhna", address: "", ...point },
    { placeId: "51def", name: "Ain Sokhna", address: "Suez", ...point, lat: 29.4 },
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

Deno.test("names the place that was found, not the city around it", async () => {
  // What Geoapify really answers for this district.
  const { maps } = geoapify(() =>
    results({
      ...maadi,
      name: "التجمع الخامس",
      district: "التجمع الخامس",
      city: "مدينة القاهرة الجديدة",
      address_line1: "مدينة القاهرة الجديدة",
      address_line2: "التجمع الخامس, مصر",
      result_type: "suburb",
    })
  );
  const [place] = await maps.autocomplete("التجمع الخامس", "ar");
  assertEquals([place.name, place.address], ["التجمع الخامس", "مدينة القاهرة الجديدة"]);
});

Deno.test("puts the nearest branch first, and shows at most eight around Cairo", async () => {
  const { maps } = geoapify((url) =>
    isNearby(url) ? results(...branches("Starbucks", 12).reverse()) : results()
  );
  const found = await maps.autocomplete("starb", "en", maadi);
  assertEquals(
    found.map((p) => p.address.split(",")[0]),
    [
      ...Array(8).keys(),
    ].map((i) => `Street ${i}`),
  );
});

Deno.test("puts names that match before nearer places that don't", async () => {
  const at = (name: string, lat: number) => ({
    ...square,
    name,
    address_line1: name,
    lat,
    lon: maadi.lon,
  });
  const { maps } = geoapify((url) =>
    isNearby(url)
      ? results(
        at("Something else", 29.961),
        at("Burger - City Stars", 29.962),
        at("City Stars Mall", 30.07),
        // An exact name is worth a few kilometres.
        at("El CityStars", 30.09),
      )
      : results()
  );
  assertEquals((await maps.autocomplete("city stars", "en", maadi)).map((p) => p.name), [
    "El CityStars",
    "City Stars Mall",
    "Burger - City Stars",
    "Something else",
  ]);
});

Deno.test("shows a place once when the map has it twice", async () => {
  const twice = { ...square, street: "Other Street", lat: tahrir.lat + 0.0005 };
  const { maps } = geoapify(() => results(square, twice, { ...twice, lat: tahrir.lat + 0.02 }));
  assertEquals((await maps.autocomplete("tahrir", "en")).length, 2);
});

Deno.test("asks in other ways when few names match, and keeps only names that match", async () => {
  const named = (name: string, lat: number) => ({ ...square, name, address_line1: name, lat });
  const { maps, asked } = geoapify((url) => {
    if (!isNearby(url)) return results();
    if (url.pathname.endsWith("/search")) {
      return results(named("زهراء المعادي", 29.97), named("حلوان", 29.85));
    }
    return url.searchParams.get("text") === "المعادى"
      ? results(named("مترو المعادى", 29.96), named("السعادة", 30.01))
      : results(named("المعادي الجديدة", 29.98));
  });
  assertEquals((await maps.autocomplete("المعادي", "ar", maadi)).map((p) => p.name), [
    "المعادي الجديدة",
    "مترو المعادى",
    "زهراء المعادي",
  ]);
  assertEquals(
    asked.map((url) => [url.pathname.split("/").at(-1), url.searchParams.get("text")]),
    [
      ["autocomplete", "المعادي"],
      ["autocomplete", "المعادي"],
      ["search", "المعادي"],
      ["autocomplete", "المعادى"],
    ],
  );
});

Deno.test("still finds places in Cairo when the other questions fail", async () => {
  let first = true;
  const { maps, asked } = geoapify((url) => {
    if (!isNearby(url) || !first) return Response.json({}, { status: 429 });
    first = false;
    return results(square);
  });
  assertEquals((await maps.autocomplete("tahr", "ar")).length, 1);
  assertEquals(asked.length, 3);
});

Deno.test("asks again after half an answer", async () => {
  for (
    const fails of [(url: URL) => !isNearby(url), (url: URL) => url.pathname.endsWith("/search")]
  ) {
    let broken = true;
    const { maps, asked } = geoapify((url) =>
      broken && fails(url) ? Response.json({}, { status: 429 }) : results(square)
    );
    const remembered = cached(maps);
    await remembered.autocomplete("tahr", "en");
    broken = false;
    await remembered.autocomplete("tahr", "en");
    assertEquals(asked.length, 6);
    await remembered.autocomplete("tahr", "en");
    assertEquals(asked.length, 6);
  }
});

Deno.test("text can't add parameters to the address that is called", async () => {
  const { maps, asked } = geoapify(() => results());
  await maps.autocomplete("a&apiKey=x#y/../", "en");
  assertEquals(asked[0].searchParams.getAll("apiKey"), [key]);
  assertEquals(asked[0].searchParams.get("text"), "a&apiKey=x#y/../");
});

Deno.test("removes hidden characters, and skips results without a place", async () => {
  const { maps } = geoapify(() =>
    results({ ...square, name: "Tah\u202erir\u200b  Square" }, { name: "x", address_line1: "x" }, {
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
