export type Result = { data: unknown } | { error: string };
export interface Caller {
  authorization: string;
  apikey: string;
}

export interface Dependencies {
  /** Calls an `api` function as the person who asked, so the database decides. */
  callAsUser(name: string, parameters: Record<string, string>, caller: Caller): Promise<Result>;
  /** Returns a token that accepts one new file at this path. */
  signUpload(bucket: string, path: string): Promise<string>;
  /** Returns an address, relative to Storage, that shows this file for a minute. */
  signView(bucket: string, path: string): Promise<string>;
  log(line: string): void;
}

const statuses: Record<string, number> = {
  invalid_input: 400,
  not_authenticated: 401,
  mfa_required: 403,
  not_allowed: 403,
  not_a_driver: 403,
  account_suspended: 403,
  invalid_target: 404,
  invalid_state: 409,
  rate_limited: 429,
  unavailable: 503,
};

function answer(body: Record<string, string>, status = 200): Response {
  return Response.json(body, { status, headers: { "Cache-Control": "no-store" } });
}

const refuse = (error: string) => answer({ error }, statuses[error]);

const uuid = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

/** The database call for this request, or null if the request makes no sense. */
function read(body: string): { name: string; parameters: Record<string, string> } | null {
  if (body.length > 1000) return null;
  let value: Record<string, unknown> | null;
  try {
    value = JSON.parse(body);
  } catch {
    return null;
  }
  const { action, kind, document_id, side } = value ?? {};
  if (action === "upload" && typeof kind === "string") {
    return { name: "start_document_upload", parameters: { kind } };
  }
  if (
    action === "view" && typeof document_id === "string" && uuid.test(document_id) &&
    typeof side === "string"
  ) {
    return { name: "admin_open_document", parameters: { document_id, side } };
  }
  return null;
}

/**
 * Signs links to driver documents. It holds the key that opens every file, so it never
 * takes a path from the caller: the database checks the caller and names the file.
 */
export function createHandler(deps: Dependencies): (request: Request) => Promise<Response> {
  return async (request) => {
    if (request.method !== "POST") return new Response(null, { status: 405 });
    const authorization = request.headers.get("Authorization");
    const apikey = request.headers.get("apikey");
    if (!authorization || !apikey) return refuse("not_authenticated");
    const call = read(await request.text());
    if (!call) return refuse("invalid_input");

    try {
      const result = await deps.callAsUser(call.name, call.parameters, { authorization, apikey });
      if ("error" in result) {
        if (Object.hasOwn(statuses, result.error)) return refuse(result.error);
        deps.log(`document-url: ${call.name} failed`);
        return refuse("unavailable");
      }
      const { bucket, path } = result.data as { bucket: string; path: string };
      if (call.name === "admin_open_document") {
        return answer({ url: await deps.signView(bucket, path) });
      }
      return answer({ bucket, path, token: await deps.signUpload(bucket, path) });
    } catch {
      // The error can hold a path or a token, so only the step is logged.
      deps.log(`document-url: ${call.name} could not finish`);
      return refuse("unavailable");
    }
  };
}
