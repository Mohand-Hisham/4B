/** Connection settings. Read on the server only, and never sent to a browser. */
export interface AdminConfig {
  url: string;
  publishableKey: string;
  /** Cookies need HTTPS everywhere except on this computer. */
  secureCookies: boolean;
}

export function readConfig(
  env: Record<string, string | undefined>,
): AdminConfig {
  const { SUPABASE_URL: url, SUPABASE_PUBLISHABLE_KEY: publishableKey } = env;
  if (!url || !URL.canParse(url)) {
    throw new Error("SUPABASE_URL is missing or invalid.");
  }
  if (!publishableKey?.startsWith("sb_publishable_")) {
    throw new Error("SUPABASE_PUBLISHABLE_KEY must be a publishable key.");
  }
  const { protocol, hostname } = new URL(url);
  const isLocal = hostname === "127.0.0.1" || hostname === "localhost";
  if (protocol !== "https:" && !(protocol === "http:" && isLocal)) {
    throw new Error("SUPABASE_URL must use HTTPS.");
  }
  return { url, publishableKey, secureCookies: protocol === "https:" };
}
