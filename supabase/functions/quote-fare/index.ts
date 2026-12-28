// The price of a trip for each vehicle type. The map service's key stays here.
import { databaseAt, required } from "../_shared/database.ts";
import { chooseMaps } from "../_shared/provider.ts";
import { createHandler } from "./handler.ts";

const key = required("SUPABASE_SERVICE_ROLE_KEY");

Deno.serve(createHandler({
  callAsUser: databaseAt(required("SUPABASE_URL")),
  server: { authorization: `Bearer ${key}`, apikey: key },
  maps: chooseMaps((name) => Deno.env.get(name)),
  log: (line) => console.error(line),
}));
