import type { ReactNode } from "react";

import { type Locale, otherLocale } from "./locale";
import { getText } from "./text";

/** The page frame: site name, language switch, heading and content. */
export function Shell(props: {
  locale: Locale;
  name: string;
  title: string;
  body: string;
  /** The address after the language, so switching stays on this page. */
  path?: string;
  children?: ReactNode;
}) {
  const other = otherLocale(props.locale);
  return (
    <>
      <header>
        <strong>{props.name}</strong>
        <a href={`/${other}${props.path ?? ""}`} hrefLang={other} lang={other}>
          {getText(props.locale).switchLanguage}
        </a>
      </header>
      <main>
        <h1>{props.title}</h1>
        <p>{props.body}</p>
        {props.children}
      </main>
    </>
  );
}
