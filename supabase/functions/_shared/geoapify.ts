import {
  type FoundPlace,
  incomplete,
  type Language,
  type MapsProvider,
  type Point,
  type Route,
} from "./maps.ts";

const host = "https://api.geoapify.com/v1";
/** Greater Cairo, a little wider than the service area. */
const cairo = "rect:30.75,29.70,31.85,30.35";
const center = { lat: 30.04, lon: 31.24 };
const mostNearby = 5;
const mostElsewhere = 2;
/** An address further away than this doesn't describe the point. */
const nearbyM = 250;

type Json = Record<string, unknown>;

// Text from the map can hold characters that change the direction or hide something.
const hidden = /[\p{Cc}\p{Cf}]/gu;
const tidy = (value: unknown) =>
  typeof value === "string"
    ? value.replace(/\s+/g, " ").replace(hidden, "").replace(/ +/g, " ").trim()
    : "";

function readPlace(json: Json, language: Language): FoundPlace | null {
  const { lat, lon } = json;
  const name = tidy(json.address_line1).slice(0, 120);
  if (typeof lat !== "number" || typeof lon !== "number" || !name) return null;
  // The service's own second line ends with a postcode and the country, which say nothing here.
  const parts = [json.name ? json.street : null, json.suburb, json.city]
    .map(tidy).filter((part, i, all) => part && part !== name && all.indexOf(part) === i);
  return {
    placeId: typeof json.place_id === "string" && json.place_id.length <= 500
      ? json.place_id
      : null,
    name,
    address: parts.join(language === "ar" ? "، " : ", ").slice(0, 160),
    lat,
    lon,
  };
}

/**
 * Geoapify. The key is part of every address it calls, so no error from here may carry one:
 * each says only which call failed.
 */
export function createGeoapify(
  { key, fetch = globalThis.fetch, timeoutMs = 5000 }: {
    key: string;
    fetch?: typeof globalThis.fetch;
    timeoutMs?: number;
  },
): MapsProvider {
  async function get(
    path: string,
    parameters: Record<string, string>,
  ): Promise<{ status: number; results: Json[] }> {
    let status = 0;
    try {
      const query = new URLSearchParams({ ...parameters, format: "json", apiKey: key });
      const response = await fetch(`${host}/${path}?${query}`, {
        signal: AbortSignal.timeout(timeoutMs),
      });
      status = response.status;
      const body = await response.json();
      if (response.ok && Array.isArray(body?.results)) return { status, results: body.results };
      if (status === 400) return { status, results: [] };
    } catch {
      // The original error can hold the address, and with it the key.
    }
    throw new Error(`geoapify ${path} failed with ${status}`);
  }

  async function search(
    text: string,
    language: Language,
    filter: string,
    near: Point,
    limit: number,
  ): Promise<FoundPlace[]> {
    const { results } = await get("geocode/autocomplete", {
      text,
      lang: language,
      filter,
      bias: `proximity:${near.lon},${near.lat}`,
      limit: `${limit}`,
    });
    return results
      // Nobody can be driven to a whole country, region or postcode.
      .filter((r) => !["country", "state", "county", "postcode"].includes(`${r.result_type}`))
      .map((r) => readPlace(r, language)).filter((p) => p !== null);
  }

  return {
    // Two questions, because one for all of Egypt puts villages before streets in Cairo, and
    // one for Cairo hides the places that 4B should say it doesn't reach.
    async autocomplete(text, language, near = center) {
      const [nearby, elsewhere] = await Promise.all([
        search(text, language, cairo, near, mostNearby),
        search(text, language, "countrycode:eg", near, mostNearby).catch(() => null),
      ]);
      const seen = new Set<string>();
      const isNew = (p: FoundPlace) => {
        const label = `${p.name}|${p.address}`;
        return !seen.has(label) && seen.add(label);
      };
      const places = [
        ...nearby.filter(isNew),
        ...(elsewhere ?? []).filter(isNew).slice(0, mostElsewhere),
      ];
      if (!elsewhere) incomplete.add(places);
      return places;
    },

    async geocode(address, language) {
      const { results } = await get("geocode/search", {
        text: address,
        lang: language,
        filter: "countrycode:eg",
        bias: `proximity:${center.lon},${center.lat}`,
        limit: "1",
      });
      return results[0] ? readPlace(results[0], language) : null;
    },

    async reverseGeocode(point, language) {
      const { results } = await get("geocode/reverse", {
        lat: `${point.lat}`,
        lon: `${point.lon}`,
        lang: language,
      });
      const [first] = results;
      const found = first && Number(first.distance ?? 0) <= nearbyM
        ? readPlace(first, language)
        : null;
      return { ...(found ?? { placeId: null, name: "", address: "" }), ...point };
    },

    async route(from, to) {
      // Every vehicle gets the route of a car. "approximated" slows down busy roads: it isn't
      // live traffic.
      const { results } = await get("routing", {
        waypoints: `${from.lat},${from.lon}|${to.lat},${to.lon}`,
        mode: "drive",
        traffic: "approximated",
      });
      const [first] = results as { distance?: unknown; time?: unknown; geometry?: unknown }[];
      if (!first) return null;
      const distanceM = Math.round(Number(first.distance));
      const durationS = Math.round(Number(first.time));
      const line = (Array.isArray(first.geometry) ? first.geometry.flat() : []) as Point[];
      if (
        !(distanceM > 0 && durationS > 0) || line.length < 2 ||
        !line.every((p) => typeof p?.lat === "number" && typeof p?.lon === "number")
      ) {
        throw new Error("geoapify routing gave an unusable route");
      }
      return { distanceM, durationS, line } satisfies Route;
    },
  };
}
