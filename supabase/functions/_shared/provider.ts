import { fakeMaps } from "./fake_maps.ts";
import { createGeoapify } from "./geoapify.ts";
import { cached, type MapsProvider } from "./maps.ts";

/** The map service that this server uses. Without a setting there is none, not a fake one. */
export function chooseMaps(setting: (name: string) => string | undefined): MapsProvider {
  if (setting("MAPS_PROVIDER") === "fake") return fakeMaps;
  const key = setting("GEOAPIFY_KEY");
  if (!key) throw new Error("GEOAPIFY_KEY is not set");
  return cached(createGeoapify({ key }));
}
