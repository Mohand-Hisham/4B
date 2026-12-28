export type Result = { data: unknown } | { error: string };
export interface Caller {
  authorization: string;
  apikey: string;
}
export type CallAsUser = (
  name: string,
  parameters: Record<string, unknown>,
  caller: Caller,
) => Promise<Result>;

export function required(name: string): string {
  const value = Deno.env.get(name);
  if (!value) throw new Error(`${name} is not set`);
  return value;
}

/** Calls `api` functions with the rights of [caller]. An error is the code that Postgres raised. */
export const databaseAt = (url: string): CallAsUser => async (name, parameters, caller) => {
  const response = await fetch(`${url}/rest/v1/rpc/${name}`, {
    method: "POST",
    headers: {
      apikey: caller.apikey,
      Authorization: caller.authorization,
      "Content-Type": "application/json",
      "Content-Profile": "api",
    },
    body: JSON.stringify(parameters),
    signal: AbortSignal.timeout(5000),
  });
  // A function that returns nothing answers without a body.
  const text = await response.text();
  const body = text ? JSON.parse(text) : null;
  if (response.ok) return { data: body };
  // The token was refused, or its role may not call this function.
  if (response.status === 401 || body?.code === "42501") return { error: "not_authenticated" };
  return { error: `${body?.message}` };
};

/** The caller's own credentials, or null without them. */
export function readCaller(request: Request): Caller | null {
  const authorization = request.headers.get("Authorization");
  const apikey = request.headers.get("apikey");
  return authorization && apikey ? { authorization, apikey } : null;
}

/** A small JSON object, or null. */
export async function readBody(request: Request): Promise<Record<string, unknown> | null> {
  const text = await request.text();
  if (text.length > 1000) return null;
  try {
    const value = JSON.parse(text);
    return typeof value === "object" ? value : null;
  } catch {
    return null;
  }
}

export const answer = (body: unknown, status = 200): Response =>
  Response.json(body, { status, headers: { "Cache-Control": "no-store" } });
