import { type Locale, otherLocale } from "./locale";
import { getText } from "./text";

/** Placeholder page used until each site gets its real content. */
export function Shell(props: {
  locale: Locale;
  name: string;
  title: string;
  body: string;
}) {
  const other = otherLocale(props.locale);
  return (
    <>
      <header>
        <strong>{props.name}</strong>
        <a href={`/${other}`} hrefLang={other} lang={other}>
          {getText(props.locale).switchLanguage}
        </a>
      </header>
      <main>
        <h1>{props.title}</h1>
        <p>{props.body}</p>
      </main>
    </>
  );
}
