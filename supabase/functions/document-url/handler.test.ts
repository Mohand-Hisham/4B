// T-DOC-1: who gets a signed link, for which file, and what never leaves the function.
import { assertEquals, assertFalse } from "@std/assert";

import { createHandler, type Dependencies } from "./handler.ts";

const id = "00000000-0000-4000-8000-000000000001";
const file = { bucket: "driver-documents", path: `${id}/file` };

function setup(overrides: Partial<Dependencies> = {}) {
  const calls: unknown[][] = [];
  const signed: unknown[][] = [];
  const logs: string[] = [];
  const handler = createHandler({
    callAsUser: (...args) => {
      calls.push(args);
      return Promise.resolve({ data: file });
    },
    signUpload: (...args) => {
      signed.push(["upload", ...args]);
      return Promise.resolve("upload-token");
    },
    signView: (...args) => {
      signed.push(["view", ...args]);
      return Promise.resolve("/object/sign/x?token=view-token");
    },
    log: (line) => logs.push(line),
    ...overrides,
  });
  return { handler, calls, signed, logs };
}

function request(body: unknown, headers: Record<string, string> = {}) {
  return new Request("http://localhost/document-url", {
    method: "POST",
    headers: { Authorization: "Bearer user", apikey: "key", ...headers },
    body: typeof body === "string" ? body : JSON.stringify(body),
  });
}

Deno.test("signs an upload for the path that the database picked, as the caller", async () => {
  const { handler, calls, signed } = setup();
  const response = await handler(
    request({ action: "upload", kind: "photo", path: "someone/else" }),
  );
  assertEquals(response.status, 200);
  assertEquals(response.headers.get("cache-control"), "no-store");
  assertEquals(await response.json(), { ...file, token: "upload-token" });
  assertEquals(calls, [[
    "start_document_upload",
    { kind: "photo" },
    { authorization: "Bearer user", apikey: "key" },
  ]]);
  assertEquals(signed, [["upload", file.bucket, file.path]]);
});

Deno.test("signs a view only after the database recorded it", async () => {
  const { handler, calls, signed } = setup();
  const response = await handler(request({ action: "view", document_id: id, side: "back" }));
  assertEquals(await response.json(), { url: "/object/sign/x?token=view-token" });
  assertEquals(calls[0]?.slice(0, 2), ["admin_open_document", { document_id: id, side: "back" }]);
  assertEquals(signed, [["view", file.bucket, file.path]]);
});

Deno.test("passes on refusals, and signs nothing", async () => {
  for (
    const [error, status] of [
      ["not_authenticated", 401],
      ["mfa_required", 403],
      ["not_allowed", 403],
      ["not_a_driver", 403],
      ["account_suspended", 403],
      ["invalid_state", 409],
      ["invalid_target", 404],
      ["rate_limited", 429],
      ["invalid_input", 400],
    ] as const
  ) {
    const { handler, signed } = setup({ callAsUser: () => Promise.resolve({ error }) });
    const response = await handler(request({ action: "upload", kind: "photo" }));
    assertEquals([response.status, await response.json()], [status, { error }]);
    assertEquals(signed, []);
  }
});

Deno.test("hides unexpected errors", async () => {
  const { handler, signed, logs } = setup({
    callAsUser: () => Promise.resolve({ error: "relation app.secret does not exist" }),
  });
  const response = await handler(request({ action: "upload", kind: "photo" }));
  assertEquals([response.status, await response.json()], [503, { error: "unavailable" }]);
  assertEquals(signed, []);
  assertEquals(logs, ["document-url: start_document_upload failed"]);
});

Deno.test("answers when the database or Storage can't be reached, without details in the log", async () => {
  const fail = () => Promise.reject(new Error(`no route to ${file.path}?token=secret`));
  for (const overrides of [{ callAsUser: fail }, { signUpload: fail }]) {
    const { handler, logs } = setup(overrides);
    const response = await handler(request({ action: "upload", kind: "photo" }));
    assertEquals([response.status, await response.json()], [503, { error: "unavailable" }]);
    assertFalse(logs.join().includes(id) || logs.join().includes("secret"));
  }
});

Deno.test("refuses anything else before it asks the database", async () => {
  const { handler, calls } = setup();
  for (
    const body of [
      "not json",
      "null",
      "[]",
      {},
      { action: "delete", document_id: id },
      { action: "upload" },
      { action: "upload", kind: 5 },
      { action: "view", document_id: id },
      { action: "view", document_id: "1; drop table", side: "front" },
      "x".repeat(5000),
    ]
  ) {
    assertEquals((await handler(request(body))).status, 400);
  }
  const anonymous = new Request("http://localhost", { method: "POST", body: "{}" });
  assertEquals((await handler(anonymous)).status, 401);
  assertEquals((await handler(new Request("http://localhost"))).status, 405);
  assertEquals(calls, []);
});
