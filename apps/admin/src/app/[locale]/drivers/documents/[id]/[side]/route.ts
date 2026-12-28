import { isLocale } from "@4b/web-common/locale";
import { FunctionsHttpError } from "@supabase/supabase-js";

import { readConfig } from "../../../../../../lib/config";
import { isUuid } from "../../../../../../lib/drivers";
import { createClient } from "../../../../../../lib/supabase";

const refuse = (status: number) => new Response(null, { status });

/**
 * Shows one side of a document. The function checks the caller and records the view in
 * the audit log. The file passes through here, so the browser never learns where it is
 * stored or gets a link that works for somebody else. proxy.ts sets the script policy,
 * because its headers replace the ones from here.
 */
export async function GET(
  _request: Request,
  { params }: RouteContext<"/[locale]/drivers/documents/[id]/[side]">,
) {
  const { locale, id, side } = await params;
  if (!isLocale(locale) || !isUuid(id) || !["front", "back"].includes(side)) {
    return refuse(404);
  }
  const supabase = await createClient();
  const { data, error } = await supabase.functions.invoke<{ url?: unknown }>(
    "document-url",
    { body: { action: "view", document_id: id, side }, timeout: 15_000 },
  );
  if (error) {
    const status =
      error instanceof FunctionsHttpError
        ? (error.context as Response).status
        : 503;
    return refuse([401, 403, 404].includes(status) ? status : 503);
  }
  const link = data?.url;
  if (typeof link !== "string" || !link.startsWith("/object/sign/")) {
    return refuse(503);
  }

  try {
    const file = await fetch(
      `${readConfig(process.env).url}/storage/v1${link}`,
      {
        cache: "no-store",
        redirect: "error",
        signal: AbortSignal.timeout(15_000),
      },
    );
    // Drivers choose what they upload. Only a photo may reach a staff browser.
    if (!file.ok || file.headers.get("content-type") !== "image/jpeg") {
      await file.body?.cancel();
      return refuse(503);
    }
    return new Response(file.body, {
      headers: {
        "Content-Type": "image/jpeg",
        "Content-Disposition": "inline",
        "Cache-Control": "private, no-store",
        "X-Content-Type-Options": "nosniff",
      },
    });
  } catch {
    // The error can hold the signed link, so it isn't logged.
    return refuse(503);
  }
}
