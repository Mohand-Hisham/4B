import { answer, type CallAsUser, readBody, readCaller } from "../_shared/database.ts";
import {
  type FoundPlace,
  type Language,
  type MapsProvider,
  type Point,
  readLanguage,
  readPoint,
} from "../_shared/maps.ts";

export interface Dependencies {
  callAsUser: CallAsUser;
  maps: MapsProvider;
  log(line: string): void;
}

const statuses: Record<string, number> = {
  invalid_input: 400,
  not_authenticated: 401,
  not_a_rider: 403,
  account_suspended: 403,
  rate_limited: 429,
  unavailable: 503,
};
const refuse = (error: string) => answer({ error }, statuses[error]);

type Question =
  | { action: "search"; text: string; language: Language; near?: Point }
  | { action: "reverse"; point: Point; language: Language };

function read(body: Record<string, unknown> | null): Question | null {
  const language = readLanguage(body?.language);
  if (!body || !language) return null;
  if (body.action === "search" && typeof body.text === "string") {
    const text = body.text.trim();
    const near = body.near == null ? undefined : readPoint(body.near);
    return text.length < 2 || text.length > 100 || near === null
      ? null
      : { action: "search", text, language, near };
  }
  const point = readPoint(body);
  return body.action === "reverse" && point ? { action: "reverse", point, language } : null;
}

/** Finds places for a rider, and says for each one whether 4B goes there. */
export function createHandler(deps: Dependencies): (request: Request) => Promise<Response> {
  return async (request) => {
    if (request.method !== "POST") return new Response(null, { status: 405 });
    const caller = readCaller(request);
    if (!caller) return refuse("not_authenticated");
    const question = read(await readBody(request));
    if (!question) return refuse("invalid_input");

    // Neither the text nor the position may reach a log, so only the step does.
    let step = "start";
    try {
      const allowed = await deps.callAsUser("start_place_search", {}, caller);
      if ("error" in allowed) {
        if (Object.hasOwn(statuses, allowed.error)) return refuse(allowed.error);
        throw new Error("unexpected answer");
      }
      step = question.action;
      const found: FoundPlace[] = question.action === "search"
        ? await deps.maps.autocomplete(question.text, question.language, question.near)
        : [await deps.maps.reverseGeocode(question.point, question.language)];
      if (found.length === 0) return answer({ places: [] });
      step = "points_in_area";
      const inArea = await deps.callAsUser(
        "points_in_area",
        { points: found.map(({ lat, lon }) => ({ lat, lon })) },
        caller,
      );
      if ("error" in inArea) throw new Error("unexpected answer");
      return answer({
        places: found.map(({ placeId, name, address, lat, lon }, i) => ({
          place_id: placeId,
          name,
          address,
          lat,
          lon,
          in_area: (inArea.data as boolean[])[i] === true,
        })),
      });
    } catch {
      deps.log(`places-search: ${step} failed`);
      return refuse("unavailable");
    }
  };
}
