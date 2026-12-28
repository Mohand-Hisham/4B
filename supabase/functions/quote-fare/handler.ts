import { answer, type CallAsUser, type Caller, readBody, readCaller } from "../_shared/database.ts";
import { type MapsProvider, type Point, readPoint } from "../_shared/maps.ts";

export interface Dependencies {
  callAsUser: CallAsUser;
  /** The key that may save quotes. It never leaves the server. */
  server: Caller;
  maps: MapsProvider;
  log(line: string): void;
}

const statuses: Record<string, number> = {
  invalid_input: 400,
  not_authenticated: 401,
  not_a_rider: 403,
  account_suspended: 403,
  pickup_outside_area: 422,
  destination_outside_area: 422,
  places_too_close: 422,
  no_route: 422,
  no_prices: 422,
  rate_limited: 429,
  unavailable: 503,
};
const refuse = (error: string) => answer({ error }, statuses[error]);

/** Enough to draw a line across the city. */
const mostPoints = 1000;

function shorten(line: Point[]): [number, number][] {
  const every = Math.ceil(line.length / mostPoints);
  return line
    .filter((_, i) => i % every === 0 || i === line.length - 1)
    .map(({ lat, lon }) => [Number(lat.toFixed(5)), Number(lon.toFixed(5))]);
}

/**
 * Prices a trip. The distance comes from the map service and the fare from the database: the
 * rider sends two points and nothing else.
 */
export function createHandler(deps: Dependencies): (request: Request) => Promise<Response> {
  return async (request) => {
    if (request.method !== "POST") return new Response(null, { status: 405 });
    const caller = readCaller(request);
    if (!caller) return refuse("not_authenticated");
    const body = await readBody(request);
    const pickup = readPoint(body?.pickup);
    const destination = readPoint(body?.destination);
    if (!pickup || !destination) return refuse("invalid_input");
    const trip = {
      pickup_lat: pickup.lat,
      pickup_lon: pickup.lon,
      destination_lat: destination.lat,
      destination_lon: destination.lon,
    };

    // No position may reach a log, so only the step does.
    let step = "start_quote";
    try {
      const rider = await deps.callAsUser("start_quote", trip, caller);
      if ("error" in rider) {
        if (Object.hasOwn(statuses, rider.error)) return refuse(rider.error);
        throw new Error("unexpected answer");
      }
      step = "route";
      const route = await deps.maps.route(pickup, destination);
      if (!route) return refuse("no_route");
      step = "save_quotes";
      const saved = await deps.callAsUser("save_quotes", {
        rider_id: rider.data,
        ...trip,
        distance_m: route.distanceM,
        duration_s: route.durationS,
      }, deps.server);
      if ("error" in saved) {
        // Not the answers about credentials: those would be about the server's own key.
        if (saved.error !== "not_authenticated" && Object.hasOwn(statuses, saved.error)) {
          return refuse(saved.error);
        }
        throw new Error("unexpected answer");
      }
      return answer({
        ...saved.data as Record<string, unknown>,
        distance_m: route.distanceM,
        duration_s: route.durationS,
        route: shorten(route.line),
      });
    } catch {
      deps.log(`quote-fare: ${step} failed`);
      return refuse("unavailable");
    }
  };
}
