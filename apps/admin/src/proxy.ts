import { contentSecurityPolicy } from "@4b/web-common/headers";
import { negotiateLocale } from "@4b/web-common/locale";
import { createServerClient } from "@supabase/ssr";
import { type NextRequest, NextResponse } from "next/server";

import { readConfig } from "./lib/config";
import { sessionCookie } from "./lib/cookies";

type SetAll = NonNullable<
  Parameters<typeof createServerClient>[2]["cookies"]["setAll"]
>;

/** Driver photos come from strangers, so they may load and run nothing. */
const photoPolicy = "default-src 'none'; sandbox";
const photoPath = /^\/[^/]+\/drivers\/documents\//;

/**
 * Sends the bare address to the visitor's language. For every page, it refreshes the
 * session and sets the script policy. Pages decide who may see them, not this file.
 */
export async function proxy(request: NextRequest) {
  const nonce = Buffer.from(crypto.randomUUID()).toString("base64");
  const policy = photoPath.test(request.nextUrl.pathname)
    ? photoPolicy
    : contentSecurityPolicy({
        development: process.env.NODE_ENV === "development",
        nonce,
      });
  let changes: Parameters<SetAll>[0] = [];

  if (request.nextUrl.pathname === "/") {
    const locale = negotiateLocale(request.headers.get("accept-language"));
    const response = NextResponse.redirect(new URL(`/${locale}`, request.url));
    response.headers.set("Vary", "Accept-Language");
    response.headers.set("Content-Security-Policy", policy);
    return response;
  }

  const config = readConfig(process.env);
  if (request.cookies.getAll().some(({ name }) => name.startsWith("sb-"))) {
    const supabase = createServerClient(config.url, config.publishableKey, {
      cookies: {
        getAll: () => request.cookies.getAll(),
        setAll: (updates) => {
          changes = [...changes, ...updates];
          // The page must see the new session, or it would refresh a second time.
          for (const { name, value } of updates) {
            request.cookies.set(name, value);
          }
        },
      },
    });
    await supabase.auth.getClaims();
  }

  const headers = new Headers(request.headers);
  // Next.js reads the nonce from here and puts it on its own scripts.
  headers.set("Content-Security-Policy", policy);
  const response = NextResponse.next({ request: { headers } });
  for (const { name, value, options } of changes) {
    response.cookies.set(
      name,
      value,
      sessionCookie(options, config.secureCookies),
    );
  }
  response.headers.set("Content-Security-Policy", policy);
  response.headers.set("Cache-Control", "private, no-store");
  return response;
}

export const config = { matcher: "/((?!_next/static|icon.svg).*)" };
