"use client";

import type { Locale } from "@4b/web-common/locale";
import type { Text } from "@4b/web-common/text";
import Image from "next/image";
import { useActionState } from "react";

import { confirmCode, startSetUp } from "./actions";

type Props = { locale: Locale; text: Text };

export function CodeForm({
  locale,
  text,
  factorId,
}: Props & { factorId?: string }) {
  const [error, action, pending] = useActionState(confirmCode, null);
  return (
    <form action={action}>
      <input type="hidden" name="locale" value={locale} />
      {factorId && <input type="hidden" name="factorId" value={factorId} />}
      <label htmlFor="code">{text.code}</label>
      <input
        id="code"
        name="code"
        dir="ltr"
        inputMode="numeric"
        autoComplete="one-time-code"
        pattern="[0-9]{6}"
        maxLength={6}
        required
        aria-describedby={error ? "form-error" : undefined}
      />
      {error && (
        <p id="form-error" role="alert">
          {text[`error_${error}`]}
        </p>
      )}
      <button type="submit" disabled={pending}>
        {text.confirm}
      </button>
    </form>
  );
}

export function SetUpForm({ locale, text }: Props) {
  const [setUp, action, pending] = useActionState(startSetUp, {});
  if (!setUp.factorId || !setUp.qrCode) {
    return (
      <form action={action}>
        {setUp.error && <p role="alert">{text[`error_${setUp.error}`]}</p>}
        <button type="submit" disabled={pending}>
          {text.mfaSetupStart}
        </button>
      </form>
    );
  }
  return (
    <>
      <p>{text.mfaScan}</p>
      <Image
        className="qr"
        src={setUp.qrCode}
        alt={text.mfaQrLabel}
        width={220}
        height={220}
        unoptimized
      />
      <p>
        {text.mfaSecretLabel}
        <code dir="ltr" data-testid="totp-secret">
          {setUp.secret}
        </code>
      </p>
      <CodeForm locale={locale} text={text} factorId={setUp.factorId} />
    </>
  );
}
