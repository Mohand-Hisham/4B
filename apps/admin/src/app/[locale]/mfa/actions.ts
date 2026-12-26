"use server";

import { redirect } from "next/navigation";

import { type FormError, toFormError } from "../../../lib/errors";
import { safeLocale } from "../../../lib/locale";
import { createClient } from "../../../lib/supabase";

export interface SetUp {
  factorId?: string;
  qrCode?: string;
  secret?: string;
  error?: FormError;
}

/** Starts a set-up. Unfinished ones are removed first, because only one can exist. */
export async function startSetUp(): Promise<SetUp> {
  const supabase = await createClient();
  const { data: factors, error: listError } =
    await supabase.auth.mfa.listFactors();
  if (listError) return { error: toFormError(listError, "code") };
  // Supabase Auth refuses this too: a password alone can't replace the second step.
  if (factors.totp.length > 0) return { error: "code" };
  for (const factor of factors.all) {
    if (factor.status !== "unverified") continue;
    await supabase.auth.mfa.unenroll({ factorId: factor.id });
  }
  const { data, error } = await supabase.auth.mfa.enroll({
    factorType: "totp",
    friendlyName: "4B",
    issuer: "4B",
  });
  if (error) return { error: toFormError(error, "code") };
  return {
    factorId: data.id,
    // It ends with a line break, which next/image refuses in development.
    qrCode: data.totp.qr_code.trim(),
    secret: data.totp.secret,
  };
}

export async function confirmCode(
  _previous: FormError | null,
  form: FormData,
): Promise<FormError | null> {
  const code = form.get("code");
  if (typeof code !== "string" || !/^\d{6}$/.test(code)) return "code";
  const supabase = await createClient();
  const { data: factors, error: listError } =
    await supabase.auth.mfa.listFactors();
  if (listError) return toFormError(listError, "code");
  // Only this person's own factors are ever used. A finished one always wins.
  const factor =
    factors.totp[0] ??
    factors.all.find((candidate) => candidate.id === form.get("factorId"));
  if (!factor) return "code";
  const { error } = await supabase.auth.mfa.challengeAndVerify({
    factorId: factor.id,
    code,
  });
  if (error) return toFormError(error, "code");
  redirect(`/${safeLocale(form.get("locale"))}`);
}
