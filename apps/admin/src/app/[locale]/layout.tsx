import "@4b/web-common/shell.css";
import "../admin.css";

import { direction, isLocale } from "@4b/web-common/locale";
import { getText } from "@4b/web-common/text";
import type { Metadata } from "next";
import type { ReactNode } from "react";

import { type LocaleParams, readLocale } from "../../lib/locale";

// Every page depends on who is asking, and needs its own script nonce.
export const dynamic = "force-dynamic";

export async function generateMetadata({
  params,
}: LocaleParams): Promise<Metadata> {
  const { locale } = await params;
  return isLocale(locale) ? { title: getText(locale).adminName } : {};
}

export default async function Layout({
  children,
  params,
}: LocaleParams & { children: ReactNode }) {
  const locale = await readLocale(params);
  return (
    <html lang={locale} dir={direction(locale)}>
      <body>{children}</body>
    </html>
  );
}
