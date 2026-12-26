import { renderToStaticMarkup } from "react-dom/server";
import { describe, expect, it } from "vitest";

import { contentSecurityPolicy, securityHeaders } from "./headers";
import { direction, isLocale, negotiateLocale } from "./locale";
import { Shell } from "./shell";
import { getText } from "./text";

describe("locale", () => {
  it.each([
    ["ar-EG,ar;q=0.9,en;q=0.8", "ar"],
    ["en-GB,en;q=0.9", "en"],
    ["fr-FR,ar;q=0.5", "ar"],
    ["en;q=0.4, ar;q=0.7", "ar"],
    ["ar;q=0, en;q=0.1", "en"],
    ["fr-FR", "en"],
    ["*", "en"],
    ["", "en"],
    [";;;q=abc,,", "en"],
    [null, "en"],
  ])("negotiates %s as %s", (header, expected) => {
    expect(negotiateLocale(header)).toBe(expected);
  });

  it("knows its languages and their direction", () => {
    expect(isLocale("ar")).toBe(true);
    expect(isLocale("fr")).toBe(false);
    expect(direction("ar")).toBe("rtl");
    expect(direction("en")).toBe("ltr");
  });
});

describe("Shell", () => {
  it.each([
    ["ar", "en", "English"],
    ["en", "ar", "العربية"],
  ] as const)("links from %s to %s", (locale, other, label) => {
    const html = renderToStaticMarkup(
      <Shell
        locale={locale}
        name="n"
        title={getText(locale).adminTitle}
        body="b"
      />,
    );
    expect(html).toContain(`href="/${other}"`);
    expect(html).toContain(label);
    expect(html).toContain(`<h1>${getText(locale).adminTitle}</h1>`);
  });
});

it("Shell keeps the page when switching language, and shows its content", () => {
  const html = renderToStaticMarkup(
    <Shell locale="ar" name="n" title="t" body="b" path="/sign-in">
      <form />
    </Shell>,
  );
  expect(html).toContain('href="/en/sign-in"');
  expect(html).toContain("<form></form>");
});

describe("security headers", () => {
  const value = (development: boolean, key: string) =>
    securityHeaders(development).find((header) => header.key === key)?.value;

  it("allows eval only in development", () => {
    expect(value(false, "Content-Security-Policy")).not.toContain(
      "unsafe-eval",
    );
    expect(value(true, "Content-Security-Policy")).toContain("unsafe-eval");
  });

  it("with a nonce, allows no other inline script", () => {
    const policy = contentSecurityPolicy({ development: false, nonce: "abc" });
    expect(policy).toContain("script-src 'self' 'nonce-abc' 'strict-dynamic';");
  });

  it("blocks framing, referrers and indexing", () => {
    expect(value(false, "Content-Security-Policy")).toContain(
      "frame-ancestors 'none'",
    );
    expect(value(false, "Referrer-Policy")).toBe("no-referrer");
    expect(value(false, "X-Robots-Tag")).toContain("noindex");
  });
});
