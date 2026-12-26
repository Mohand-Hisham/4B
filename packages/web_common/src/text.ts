import ar from "../../l10n/web/ar.json";
import en from "../../l10n/web/en.json";

import type { Locale } from "./locale";

export type Text = typeof en;

const text: Record<Locale, Text> = { ar, en };

export function getText(locale: Locale): Text {
  return text[locale];
}
