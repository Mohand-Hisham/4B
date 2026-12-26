import "server-only";

import { createServerClient } from "@supabase/ssr";
import { cookies } from "next/headers";

import { readConfig } from "./config";
import { sessionCookie } from "./cookies";
import type { Database } from "./database.types";

/** A client for this request only, acting as the signed-in staff member. */
export async function createClient() {
  const store = await cookies();
  const config = readConfig(process.env);
  return createServerClient<Database, "api">(
    config.url,
    config.publishableKey,
    {
      db: { schema: "api" },
      cookies: {
        getAll: () => store.getAll(),
        setAll: (changes) => {
          try {
            for (const { name, value, options } of changes) {
              store.set(
                name,
                value,
                sessionCookie(options, config.secureCookies),
              );
            }
          } catch {
            // Pages can't write cookies. proxy.ts already refreshed the session.
          }
        },
      },
    },
  );
}

/** Removes the session from this browser, even if the server can't be reached. */
export async function forgetSession() {
  const store = await cookies();
  for (const { name } of store.getAll()) {
    if (name.startsWith("sb-")) store.delete(name);
  }
}
