"use client";

import type { Locale } from "@4b/web-common/locale";
import type { Text } from "@4b/web-common/text";
import { useActionState } from "react";

import { signIn } from "./actions";

export function SignInForm({ locale, text }: { locale: Locale; text: Text }) {
  const [error, action, pending] = useActionState(signIn, null);
  const describedBy = error ? "form-error" : undefined;
  return (
    <form action={action}>
      <input type="hidden" name="locale" value={locale} />
      <label htmlFor="email">{text.email}</label>
      <input
        id="email"
        name="email"
        type="email"
        dir="ltr"
        autoComplete="username"
        required
        aria-describedby={describedBy}
      />
      <label htmlFor="password">{text.password}</label>
      <input
        id="password"
        name="password"
        type="password"
        dir="ltr"
        autoComplete="current-password"
        required
        aria-describedby={describedBy}
      />
      {error && (
        <p id="form-error" role="alert">
          {text[`error_${error}`]}
        </p>
      )}
      <button type="submit" disabled={pending}>
        {text.signIn}
      </button>
    </form>
  );
}
