import { type Locale, isLocale } from "@4b/web-common/locale";
import { notFound } from "next/navigation";

export type LocaleParams = { params: Promise<{ locale: string }> };

export async function readLocale(
  params: LocaleParams["params"],
): Promise<Locale> {
  const { locale } = await params;
  if (!isLocale(locale)) notFound();
  return locale;
}

/** Actions get the language from the page, but anyone can call them with anything. */
export function safeLocale(value: unknown): Locale {
  return typeof value === "string" && isLocale(value) ? value : "ar";
}
