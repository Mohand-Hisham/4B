import type { FoundPlace, Language, MapsProvider, Point } from "./maps.ts";

// A made-up map service for tests and CI: a few places in Cairo and straight roads. It is
// used only where MAPS_PROVIDER is "fake", which must never be set in production.
const places = [
  ["Tahrir Square", "ميدان التحرير", "Downtown, Cairo", "وسط البلد، القاهرة", 30.0444, 31.2357],
  ["Tahrir Street", "شارع التحرير", "Dokki, Giza", "الدقي، الجيزة", 30.0383, 31.2118],
  ["Road 9", "شارع 9", "Maadi, Cairo", "المعادي، القاهرة", 29.9602, 31.2569],
  ["City Stars", "سيتي ستارز", "Nasr City, Cairo", "مدينة نصر، القاهرة", 30.0733, 31.3457],
  ["Ain Sokhna", "العين السخنة", "Suez", "السويس", 29.6396, 32.3057],
] as const;

const read = (place: typeof places[number], language: Language): FoundPlace => ({
  placeId: `fake${places.indexOf(place)}`,
  name: place[language === "ar" ? 1 : 0],
  address: place[language === "ar" ? 3 : 2],
  lat: place[4],
  lon: place[5],
});

function meters(a: Point, b: Point): number {
  const rad = Math.PI / 180;
  const x = (b.lon - a.lon) * rad * Math.cos((a.lat + b.lat) / 2 * rad);
  return Math.hypot(x, (b.lat - a.lat) * rad) * 6371000;
}

export const fakeMaps: MapsProvider = {
  autocomplete: (text, language) =>
    Promise.resolve(
      places.filter((p) => `${p[0]} ${p[1]}`.toLowerCase().includes(text.toLowerCase()))
        .map((p) => read(p, language)),
    ),
  geocode: async (address, language) => (await fakeMaps.autocomplete(address, language))[0] ?? null,
  reverseGeocode(point, language) {
    const nearest =
      places.toSorted((a, b) =>
        meters(point, { lat: a[4], lon: a[5] }) - meters(point, { lat: b[4], lon: b[5] })
      )[0];
    return Promise.resolve({ ...read(nearest, language), placeId: null, ...point });
  },
  route(from, to) {
    const corner = { lat: from.lat, lon: to.lon };
    const distanceM = Math.round(meters(from, corner) + meters(corner, to));
    // About 25 km/h.
    return Promise.resolve({
      distanceM,
      durationS: Math.round(distanceM / 7),
      line: [from, corner, to],
    });
  },
};
