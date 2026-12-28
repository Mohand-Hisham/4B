// Formats, lints and tests every Edge Function. A new function is picked up by itself.
import { execSync } from "node:child_process";
import { existsSync, readdirSync } from "node:fs";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../supabase/functions/", import.meta.url));
const functions = readdirSync(root).filter((name) =>
  existsSync(`${root}${name}/deno.json`),
);
if (functions.length === 0) throw new Error("No Edge Functions found");
for (const name of functions) {
  console.log(`\n${name}`);
  for (const step of [
    "fmt --check",
    "lint",
    "test --frozen --allow-env",
    // _shared has no index.ts: the functions that import it check it.
    ...(existsSync(`${root}${name}/index.ts`)
      ? ["check --frozen index.ts"]
      : []),
  ]) {
    execSync(`deno ${step}`, { cwd: `${root}${name}`, stdio: "inherit" });
  }
}
