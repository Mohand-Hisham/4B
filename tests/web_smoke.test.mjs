// Starts the built admin and share sites and checks what a browser receives.
// Run `pnpm web:build` first.
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { createRequire } from "node:module";
import { after, before, describe, it } from "node:test";
import { fileURLToPath } from "node:url";

const sites = [
  {
    name: "admin",
    port: 4310,
    titles: { ar: "لوحة التشغيل", en: "Operations dashboard" },
  },
  {
    name: "share",
    port: 4311,
    titles: { ar: "تابع مشوار", en: "Follow a trip" },
  },
];

for (const { name, port, titles } of sites) {
  describe(name, () => {
    const origin = `http://127.0.0.1:${port}`;
    let server;

    before(async () => {
      const cwd = fileURLToPath(new URL(`../apps/${name}/`, import.meta.url));
      const next = createRequire(`${cwd}package.json`).resolve(
        "next/dist/bin/next",
      );
      server = spawn(
        process.execPath,
        [next, "start", "--port", `${port}`, "--hostname", "127.0.0.1"],
        { cwd, stdio: "inherit" },
      );
      for (let attempt = 0; attempt < 60; attempt++) {
        assert.equal(server.exitCode, null, "the server stopped early");
        try {
          await fetch(`${origin}/en`);
          return;
        } catch {
          await new Promise((resolve) => setTimeout(resolve, 500));
        }
      }
      assert.fail("the server did not start");
    });

    after(() => server?.kill());

    for (const [locale, dir] of [
      ["ar", "rtl"],
      ["en", "ltr"],
    ]) {
      it(`serves ${locale} as ${dir}`, async () => {
        const response = await fetch(`${origin}/${locale}`);
        const html = await response.text();
        assert.equal(response.status, 200);
        assert.match(html, new RegExp(`<html lang="${locale}" dir="${dir}"`));
        assert.ok(html.includes(`<h1>${titles[locale]}</h1>`));
      });

      it(`sends the bare address to ${locale}`, async () => {
        const response = await fetch(origin, {
          headers: { "accept-language": locale },
          redirect: "manual",
        });
        assert.equal(response.status, 307);
        const location = response.headers.get("location");
        assert.equal(new URL(location, origin).pathname, `/${locale}`);
      });
    }

    it("returns 404 for an unknown language", async () => {
      assert.equal((await fetch(`${origin}/fr`)).status, 404);
    });

    it("sends the security headers, and sets no cookie", async () => {
      const { headers } = await fetch(`${origin}/en`);
      const policy = headers.get("content-security-policy");
      assert.match(policy, /frame-ancestors 'none'/);
      assert.doesNotMatch(policy, /unsafe-eval/);
      assert.equal(headers.get("x-content-type-options"), "nosniff");
      assert.equal(headers.get("referrer-policy"), "no-referrer");
      assert.match(headers.get("x-robots-tag"), /noindex/);
      assert.equal(headers.get("x-powered-by"), null);
      assert.equal(headers.get("set-cookie"), null);
    });
  });
}
