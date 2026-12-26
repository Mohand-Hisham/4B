import { describe, expect, it } from "vitest";

import { readConfig } from "./config";
import { maxAgeSeconds, sessionCookie } from "./cookies";
import { toAccess, toFormError } from "./errors";

describe("config", () => {
  const read = (url?: string, key = "sb_publishable_x") =>
    readConfig({ SUPABASE_URL: url, SUPABASE_PUBLISHABLE_KEY: key });

  it("uses secure cookies everywhere except on this computer", () => {
    expect(read("https://example.test").secureCookies).toBe(true);
    expect(read("http://127.0.0.1:54321").secureCookies).toBe(false);
  });

  it.each([
    [undefined, "sb_publishable_x"],
    ["not a url", "sb_publishable_x"],
    ["http://example.test", "sb_publishable_x"],
    ["ftp://localhost", "sb_publishable_x"],
    ["https://example.test", ""],
    ["https://example.test", "sb_secret_do_not_print"],
  ])("rejects %s", (url, key) => {
    expect(() => read(url, key)).toThrow();
    expect(() => read(url, key)).not.toThrow(/do_not_print/);
  });
});

describe("session cookies", () => {
  it("are hidden from scripts and end within half a day", () => {
    const cookie = sessionCookie(
      { maxAge: 34_560_000, httpOnly: false, sameSite: "none" },
      true,
    );
    expect(cookie).toEqual({
      path: "/",
      httpOnly: true,
      sameSite: "lax",
      secure: true,
      maxAge: maxAgeSeconds,
    });
    expect(sessionCookie({}, true).maxAge).toBe(maxAgeSeconds);
  });

  it("can still be deleted", () => {
    expect(sessionCookie({ maxAge: 0 }, false).maxAge).toBe(0);
  });
});

describe("errors", () => {
  it.each([
    [{ status: 400, code: "invalid_credentials" }, "credentials"],
    [{ status: 403, code: "sign_in_not_allowed" }, "credentials"],
    [{ status: 429 }, "rate_limited"],
    [{ status: 503 }, "unavailable"],
    [{ status: 0 }, "unavailable"],
    [{}, "unavailable"],
  ] as const)("%o becomes %s", (failure, expected) => {
    expect(toFormError(failure, "credentials")).toBe(expected);
  });

  it.each([
    [null, "ready"],
    [{ message: "mfa_required" }, "mfa"],
    [{ message: "not_allowed" }, "signed_out"],
    [{ message: "not_authenticated" }, "signed_out"],
    [{ message: "fetch failed" }, "unavailable"],
  ])("%o means %s", (error, expected) => {
    expect(toAccess(error)).toBe(expected);
  });
});
