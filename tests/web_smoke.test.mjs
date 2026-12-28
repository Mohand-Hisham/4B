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
    // Home needs a signed-in staff member. tests/admin covers it with a real stack.
    page: "/sign-in",
    titles: { ar: "دخول الموظفين", en: "Staff sign-in" },
    // Signed-out pages never contact the stack, so an unreachable address is enough.
    env: {
      SUPABASE_URL: "http://127.0.0.1:1",
      SUPABASE_PUBLISHABLE_KEY: "sb_publishable_smoke",
    },
  },
  {
    name: "share",
    port: 4311,
    page: "",
    titles: { ar: "تابع مشوار", en: "Follow a trip" },
  },
];

for (const { name, port, page, titles, env } of sites) {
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
        { cwd, stdio: "inherit", env: { ...process.env, ...env } },
      );
      for (let attempt = 0; attempt < 60; attempt++) {
        assert.equal(server.exitCode, null, "the server stopped early");
        try {
          await fetch(`${origin}/en${page}`);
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
        const response = await fetch(`${origin}/${locale}${page}`);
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
      const { headers } = await fetch(`${origin}/en${page}`);
      const policy = headers.get("content-security-policy");
      assert.match(policy, /frame-ancestors 'none'/);
      assert.doesNotMatch(policy, /unsafe-eval/);
      assert.equal(headers.get("x-content-type-options"), "nosniff");
      assert.equal(headers.get("referrer-policy"), "no-referrer");
      assert.match(headers.get("x-robots-tag"), /noindex/);
      assert.equal(headers.get("x-powered-by"), null);
      assert.equal(headers.get("set-cookie"), null);
    });

    if (page) {
      it("sends signed-out visitors from home to sign-in", async () => {
        for (const locale of ["ar", "en"]) {
          const response = await fetch(`${origin}/${locale}`, {
            redirect: "manual",
          });
          assert.equal(response.status, 307);
          const location = response.headers.get("location");
          assert.equal(new URL(location, origin).pathname, `/${locale}${page}`);
        }
      });

      it("allows only scripts with this response's nonce", async () => {
        const response = await fetch(`${origin}/en${page}`);
        const policy = response.headers.get("content-security-policy");
        assert.doesNotMatch(policy, /script-src[^;]*unsafe/);
        const [, nonce] = policy.match(/'nonce-([^']+)'/);
        const scripts = (await response.text()).match(/<script\b[^>]*>/g);
        assert.ok(scripts.length > 0);
        for (const script of scripts) {
          assert.ok(script.includes(`nonce="${nonce}"`), script);
        }
      });
    }
  });
}
