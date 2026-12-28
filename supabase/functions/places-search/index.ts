// Place search and the address of a pin. The map service's key stays here.
import { databaseAt, required } from "../_shared/database.ts";
import { chooseMaps } from "../_shared/provider.ts";
import { createHandler } from "./handler.ts";

Deno.serve(createHandler({
  callAsUser: databaseAt(required("SUPABASE_URL")),
  maps: chooseMaps((name) => Deno.env.get(name)),
  log: (line) => console.error(line),
}));
