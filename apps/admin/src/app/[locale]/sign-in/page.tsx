import { Shell } from "@4b/web-common/shell";
import { getText } from "@4b/web-common/text";

import { type LocaleParams, readLocale } from "../../../lib/locale";
import { getAccess, route } from "../../../lib/staff";
import { SignInForm } from "./form";

export default async function Page({ params }: LocaleParams) {
  const locale = await readLocale(params);
  route(locale, (await getAccess()).access, "sign-in");
  const text = getText(locale);
  return (
    <Shell
      locale={locale}
      name={text.adminName}
      title={text.signInTitle}
      body={text.signInBody}
      path="/sign-in"
    >
      <SignInForm locale={locale} text={text} />
    </Shell>
  );
}
