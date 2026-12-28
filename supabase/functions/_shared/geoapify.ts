import {
  type FoundPlace,
  incomplete,
  type Language,
  type MapsProvider,
  metersBetween,
  type Point,
  type Route,
} from "./maps.ts";

const host = "https://api.geoapify.com/v1";
/** Greater Cairo, a little wider than the service area. */
const [west, south, east, north] = [30.75, 29.7, 31.85, 30.35];
const cairo = "rect:30.75,29.70,31.85,30.35";
const inCairo = ({ lat, lon }: Point) => lat >= south && lat <= north && lon >= west && lon <= east;
const center = { lat: 30.04, lon: 31.24 };
/** Enough answers to find the nearest branches of a chain among them. */
const mostAsked = 20;
const mostNearby = 8;
const mostElsewhere = 2;
/** With fewer names that match, it is worth asking in other ways. */
const enoughMatches = 3;
/** How much further away an exact name may be than one that only starts the same. */
const exactNameM = 3000;
/** Two places with one name this close together are the same place. */
const samePlaceM = 200;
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
  // For a district, the first line of the address is the city and not the district.
  const name = (tidy(json.name) || tidy(json.address_line1)).slice(0, 120);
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

/** Words without what people often leave out or write differently, in both languages. */
const words = (text: string) =>
  text.normalize("NFKD").replace(/[\p{M}'’`]/gu, "").toLowerCase()
    .replace(/ى/g, "ي").replace(/ة/g, "ه")
    .split(/[^\p{L}\p{N}]+/u)
    .map((word) => word.replace(/^ال(?=.{3})/, ""))
    .filter((word) => word && word !== "el" && word !== "al");

const endings: Record<string, string> = { "ى": "ي", "ي": "ى", "ة": "ه", "ه": "ة" };
/** The other common way to write Arabic words that end in one of these letters. */
const otherSpelling = (text: string) =>
  text.replace(/[ىيةه](?!\p{L})/gu, (letter) => endings[letter]);

/** How well a place fits the text: 0 is best, and 3 means only the service sees a link. */
function fit(place: FoundPlace, asked: string[]): number {
  const name = words(place.name);
  if (name.join("").startsWith(asked.join(""))) return 0;
  const has = (text: string) => asked.every((word) => text.includes(word));
  if (has(name.join(" "))) return 1;
  return has([...name, ...words(place.address)].join(" ")) ? 2 : 3;
}

/** Names that match first, and the nearest of those first. Each place once. */
function rank(places: FoundPlace[], asked: string[], near: Point): FoundPlace[] {
  const exact = asked.join("");
  const kept: { place: FoundPlace; name: string }[] = [];
  const ordered = places.map((place) => {
    const step = fit(place, asked);
    const bonus = words(place.name).join("") === exact ? exactNameM : 0;
    // Without a match, only the order of the service says anything.
    return { place, step, distance: step === 3 ? 0 : metersBetween(place, near) - bonus };
  }).sort((a, b) => a.step - b.step || a.distance - b.distance);
  for (const { place } of ordered) {
    const name = words(place.name).join(" ") || place.name;
    const known = kept.some((other) =>
      other.name === name &&
      (other.place.address === place.address ||
        metersBetween(other.place, place) < samePlaceM)
    );
    if (!known) kept.push({ place, name });
  }
  return kept.map(({ place }) => place);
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
    path: "autocomplete" | "search",
    text: string,
    language: Language,
    filter: string,
    near: Point,
  ): Promise<FoundPlace[]> {
    const { results } = await get(`geocode/${path}`, {
      text,
      lang: language,
      filter,
      bias: `proximity:${near.lon},${near.lat}`,
      limit: `${mostAsked}`,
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
      let failed = false;
      const orNothing = (places: Promise<FoundPlace[]>) =>
        places.catch(() => {
          failed = true;
          return [];
        });
      const asked = words(text);
      const [nearby, everywhere] = await Promise.all([
        search("autocomplete", text, language, cairo, near),
        orNothing(search("autocomplete", text, language, "countrycode:eg", near)),
      ]);
      const found = [...nearby, ...everywhere.filter(inCairo)];
      // Suggestions miss names that the complete search or another spelling finds. Those also
      // bring places that have nothing to do with the text, so only matches count.
      if (rank(found, asked, near).filter((p) => fit(p, asked) < 2).length < enoughMatches) {
        const other = otherSpelling(text);
        const more = await Promise.all([
          orNothing(search("search", text, language, cairo, near)),
          other === text ? [] : orNothing(search("autocomplete", other, language, cairo, near)),
        ]);
        found.push(...more.flat().filter((p) => fit(p, asked) < 3));
      }
      const places = [
        ...rank(found, asked, near).slice(0, mostNearby),
        ...rank(everywhere.filter((p) => !inCairo(p)), asked, near).slice(0, mostElsewhere),
      ];
      if (failed) incomplete.add(places);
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
