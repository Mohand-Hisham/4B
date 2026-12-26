import type { CookieOptions } from "@supabase/ssr";

/** Staff stay signed in for up to this long without opening the site. */
export const maxAgeSeconds = 12 * 60 * 60;

/** The session never reaches page scripts, and doesn't outlive the working day. */
export function sessionCookie(
  options: CookieOptions,
  secure: boolean,
): CookieOptions {
  return {
    ...options,
    path: "/",
    httpOnly: true,
    sameSite: "lax",
    secure,
    // Zero means delete, so only a longer life is shortened.
    maxAge: Math.min(options.maxAge ?? maxAgeSeconds, maxAgeSeconds),
  };
}
