import { Shell } from "@4b/web-common/shell";
import { getText } from "@4b/web-common/text";

import { type LocaleParams, readLocale } from "../../lib/locale";
import { getAccess, route } from "../../lib/staff";
import { signOut } from "./actions";
import { Unavailable } from "./unavailable";

export default async function Page({ params }: LocaleParams) {
  const locale = await readLocale(params);
  const { access, staff } = await getAccess();
  route(locale, access, "home");
  if (!staff) return <Unavailable locale={locale} path="" />;
  const text = getText(locale);
  return (
    <Shell
      locale={locale}
      name={text.adminName}
      title={text.adminTitle}
      body={text.homeBody}
    >
      <dl>
        <dt>{text.signedInAs}</dt>
        <dd>
          <bdi>{staff.email}</bdi>
        </dd>
        <dt>{text.role}</dt>
        <dd>{text[`role_${staff.role}`]}</dd>
      </dl>
      <form action={signOut}>
        <input type="hidden" name="locale" value={locale} />
        <button type="submit">{text.signOut}</button>
      </form>
    </Shell>
  );
}
