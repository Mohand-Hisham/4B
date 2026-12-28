"use server";

import { redirect } from "next/navigation";

import { type FormError, toFormError } from "../../../lib/errors";
import { safeLocale } from "../../../lib/locale";
import { createClient } from "../../../lib/supabase";

export async function signIn(
  _previous: FormError | null,
  form: FormData,
): Promise<FormError | null> {
  const email = form.get("email");
  const password = form.get("password");
  if (typeof email !== "string" || typeof password !== "string") {
    return "credentials";
  }
  const supabase = await createClient();
  const { error } = await supabase.auth.signInWithPassword({
    email: email.trim(),
    password,
  });
  if (error) return toFormError(error, "credentials");
  redirect(`/${safeLocale(form.get("locale"))}/mfa`);
}
