"use server";

import { redirect } from "next/navigation";

import { safeLocale } from "../../lib/locale";
import { createClient, forgetSession } from "../../lib/supabase";

export async function signOut(form: FormData) {
  const supabase = await createClient();
  await supabase.auth.signOut({ scope: "local" });
  await forgetSession();
  redirect(`/${safeLocale(form.get("locale"))}/sign-in`);
}
