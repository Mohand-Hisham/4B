import type { Locale } from "@4b/web-common/locale";
import { Shell } from "@4b/web-common/shell";
import { getText } from "@4b/web-common/text";

/** Shown when the server can't be reached, so nobody is signed out by an outage. */
export function Unavailable({
  locale,
  path,
}: {
  locale: Locale;
  path: string;
}) {
  const text = getText(locale);
  return (
    <Shell
      locale={locale}
      name={text.adminName}
      title={text.adminTitle}
      body={text.error_unavailable}
      path={path}
    >
      <a className="button" href={`/${locale}${path}`}>
        {text.tryAgain}
      </a>
    </Shell>
  );
}
