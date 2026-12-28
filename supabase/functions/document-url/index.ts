// Signed links for driver documents: uploads for drivers, and views for reviewers.
import { databaseAt, required } from "../_shared/database.ts";
import { createHandler } from "./handler.ts";

const url = required("SUPABASE_URL");
const key = required("SUPABASE_SERVICE_ROLE_KEY");
const viewSeconds = 60;

async function sign(address: string, body: unknown): Promise<Record<string, unknown>> {
  const response = await fetch(`${url}/storage/v1/object/${address}`, {
    method: "POST",
    headers: { apikey: key, Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(5000),
  });
  const result = await response.json();
  if (!response.ok) throw new Error("Storage refused to sign");
  return result;
}

Deno.serve(createHandler({
  callAsUser: databaseAt(url),
  // Without x-upsert, the link can add a file but never replace one that staff may have seen.
  signUpload: async (bucket, path) => {
    const { url: signed } = await sign(`upload/sign/${bucket}/${path}`, {});
    const token = new URL(`${signed}`, url).searchParams.get("token");
    if (!token) throw new Error("no token");
    return token;
  },
  signView: async (bucket, path) => {
    const { signedURL } = await sign(`sign/${bucket}/${path}`, { expiresIn: viewSeconds });
    if (typeof signedURL !== "string") throw new Error("no address");
    return signedURL;
  },
  log: (line) => console.error(line),
}));
