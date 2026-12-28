import { execFileSync } from "node:child_process";

/** Reads the running local stack's address and its own throwaway keys. */
export function localStack() {
  let output;
  try {
    output = execFileSync(
      "pnpm",
      ["exec", "supabase", "status", "-o", "json"],
      {
        encoding: "utf8",
        shell: process.platform === "win32",
        stdio: ["ignore", "pipe", "ignore"],
      },
    );
  } catch {
    throw new Error(
      "The local stack is not running. Open Docker Desktop, wait until it is ready, then run: pnpm db:start",
    );
  }
  const status = JSON.parse(output.slice(output.indexOf("{")));
  if (!status.API_URL || !status.PUBLISHABLE_KEY || !status.SECRET_KEY) {
    throw new Error("The local stack did not report its URL and keys.");
  }
  return {
    url: status.API_URL,
    publishableKey: status.PUBLISHABLE_KEY,
    secretKey: status.SECRET_KEY,
  };
}
