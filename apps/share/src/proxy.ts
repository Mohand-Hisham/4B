import { negotiateLocale } from "@4b/web-common/locale";
import { type NextRequest, NextResponse } from "next/server";

/** Sends the bare address to the visitor's language. */
export function proxy(request: NextRequest) {
  const locale = negotiateLocale(request.headers.get("accept-language"));
  const response = NextResponse.redirect(new URL(`/${locale}`, request.url));
  response.headers.set("Vary", "Accept-Language");
  return response;
}

export const config = { matcher: "/" };
