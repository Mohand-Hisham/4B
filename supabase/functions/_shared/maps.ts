// What 4B needs from a map service. Everything else depends on this and not on one company,
// so changing the service means writing one more implementation.

export type Language = "ar" | "en";
export interface Point {
  lat: number;
  lon: number;
}
export interface FoundPlace extends Point {
  /** The service's own id, or null. */
  placeId: string | null;
  /** Empty when nothing nearby has a name. */
  name: string;
  /** Where that is, such as a district and a city. Can be empty. */
  address: string;
}
export interface Route {
  distanceM: number;
  durationS: number;
  line: Point[];
}

export interface MapsProvider {
  /** Suggestions for a few typed letters, near [near] first. */
  autocomplete(text: string, language: Language, near?: Point): Promise<FoundPlace[]>;
  /** The best match for a complete address, or null. */
  geocode(address: string, language: Language): Promise<FoundPlace | null>;
  /** What is at this point. The answer keeps the point itself. */
  reverseGeocode(point: Point, language: Language): Promise<FoundPlace>;
  /** The way by car, or null when there is none. */
  route(from: Point, to: Point): Promise<Route | null>;
}

/** Answers that miss a part because something failed. They are used once and not kept. */
export const incomplete = new WeakSet<object>();

/** Close enough for the size of a city. */
export function metersBetween(a: Point, b: Point): number {
  const rad = Math.PI / 180;
  const x = (b.lon - a.lon) * rad * Math.cos((a.lat + b.lat) / 2 * rad);
  return Math.hypot(x, (b.lat - a.lat) * rad) * 6371000;
}

export function readPoint(value: unknown): Point | null {
  const { lat, lon } = (value ?? {}) as Record<string, unknown>;
  return typeof lat === "number" && typeof lon === "number" && Math.abs(lat) <= 90 &&
      Math.abs(lon) <= 180
    ? { lat, lon }
    : null;
}

export const readLanguage = (value: unknown): Language | null =>
  value === "ar" || value === "en" ? value : null;

const round = (value: number, digits: number) => Number(value.toFixed(digits));

/**
 * Remembers answers for a while, in the memory of this worker only. Failures are not kept.
 *
 * It also blurs the position that a search sends to about a kilometre: that is enough to put
 * nearby places first, and more people share an answer.
 */
export function cached(
  maps: MapsProvider,
  { seconds = 600, size = 500, now = Date.now }: {
    seconds?: number;
    size?: number;
    now?: () => number;
  } = {},
): MapsProvider {
  const answers = new Map<string, { until: number; answer: unknown }>();
  async function remember<T>(key: unknown[], ask: () => Promise<T>): Promise<T> {
    const name = JSON.stringify(key);
    const known = answers.get(name);
    if (known && known.until > now()) return known.answer as T;
    const answer = await ask();
    answers.delete(name);
    if (typeof answer === "object" && answer && incomplete.has(answer)) return answer;
    answers.set(name, { until: now() + seconds * 1000, answer });
    // A Map keeps the order of insertion, so the first one is the oldest.
    if (answers.size > size) answers.delete(answers.keys().next().value!);
    return answer;
  }
  const exact = (p: Point) => ({ lat: round(p.lat, 5), lon: round(p.lon, 5) });
  return {
    autocomplete(text, language, near) {
      const about = near && { lat: round(near.lat, 2), lon: round(near.lon, 2) };
      const tidy = text.trim().replace(/\s+/g, " ").toLowerCase();
      return remember(
        ["search", tidy, language, about],
        () => maps.autocomplete(tidy, language, about),
      );
    },
    geocode: (address, language) =>
      remember(["address", address, language], () => maps.geocode(address, language)),
    reverseGeocode(point, language) {
      const p = exact(point);
      return remember(["point", p, language], () => maps.reverseGeocode(p, language));
    },
    route(from, to) {
      const [a, b] = [exact(from), exact(to)];
      return remember(["route", a, b], () => maps.route(a, b));
    },
  };
}
