import { Shell } from "@4b/web-common/shell";
import { getText } from "@4b/web-common/text";
import { notFound } from "next/navigation";

import { type LocaleParams, readLocale } from "../../../../lib/locale";
import { requireReviewer } from "../../../../lib/staff";
import { readTestNumbers } from "../../../../lib/test_driver_form";
import { Unavailable } from "../../unavailable";
import { NewDriverForm } from "./form";

/** Creates drivers for testing. The page doesn't exist where test numbers are off. */
export default async function Page({ params }: LocaleParams) {
  const locale = await readLocale(params);
  if (!readTestNumbers(process.env)) notFound();
  const path = "/drivers/new";
  if (!(await requireReviewer(locale))) {
    return <Unavailable locale={locale} path={path} />;
  }
  const text = getText(locale);
  return (
    <Shell
      locale={locale}
      name={text.adminName}
      title={text.newTestDriver}
      body={text.newTestDriverBody}
      path={path}
    >
      <a className="link" href={`/${locale}/drivers`}>
        {text.backToDrivers}
      </a>
      <NewDriverForm locale={locale} text={text} />
    </Shell>
  );
}
