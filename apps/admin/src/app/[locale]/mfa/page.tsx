import { Shell } from "@4b/web-common/shell";
import { getText } from "@4b/web-common/text";

import { type LocaleParams, readLocale } from "../../../lib/locale";
import { getAccess, route } from "../../../lib/staff";
import { createClient } from "../../../lib/supabase";
import { signOut } from "../actions";
import { Unavailable } from "../unavailable";
import { CodeForm, SetUpForm } from "./form";

export default async function Page({ params }: LocaleParams) {
  const locale = await readLocale(params);
  const { access } = await getAccess();
  route(locale, access, "mfa");
  const supabase = await createClient();
  const { data: factors } = await supabase.auth.mfa.listFactors();
  if (access === "unavailable" || !factors) {
    return <Unavailable locale={locale} path="/mfa" />;
  }
  const text = getText(locale);
  const enrolled = factors.totp.length > 0;
  return (
    <Shell
      locale={locale}
      name={text.adminName}
      title={enrolled ? text.mfaTitle : text.mfaSetupTitle}
      body={enrolled ? text.mfaBody : text.mfaSetupBody}
      path="/mfa"
    >
      {enrolled ? (
        <CodeForm locale={locale} text={text} />
      ) : (
        <SetUpForm locale={locale} text={text} />
      )}
      <form action={signOut}>
        <input type="hidden" name="locale" value={locale} />
        <button type="submit" className="quiet">
          {text.signOut}
        </button>
      </form>
    </Shell>
  );
}
