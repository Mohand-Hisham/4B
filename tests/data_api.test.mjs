// Asks the running local Data API what it exposes. Needs `pnpm db:start`.
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { before, describe, it } from "node:test";

describe("Data API", () => {
  let url;
  let key;

  before(() => {
    // The local stack prints its own throwaway keys, so none are stored in git.
    const output = execFileSync(
      "pnpm",
      ["exec", "supabase", "status", "-o", "json"],
      {
        encoding: "utf8",
        shell: process.platform === "win32",
        stdio: ["ignore", "pipe", "ignore"],
      },
    );
    const status = JSON.parse(output.slice(output.indexOf("{")));
    url = status.API_URL;
    key = status.PUBLISHABLE_KEY;
    assert.ok(url && key, "the local stack did not report its URL and key");
  });

  const get = (schema) =>
    fetch(`${url}/rest/v1/anything`, {
      headers: { apikey: key, "Accept-Profile": schema },
    });

  it("serves the api schema", async () => {
    const response = await get("api");
    // PGRST205: the schema is exposed but has no such table.
    assert.equal((await response.json()).code, "PGRST205");
  });

  for (const schema of ["public", "app", "private", "graphql_public", "auth"]) {
    it(`refuses the ${schema} schema`, async () => {
      const response = await get(schema);
      assert.equal(response.status, 406);
      // PGRST106: the schema isn't in the list of exposed schemas.
      assert.equal((await response.json()).code, "PGRST106");
    });
  }
});
