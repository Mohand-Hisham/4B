"use client";

import type { Locale } from "@4b/web-common/locale";
import type { Text } from "@4b/web-common/text";
import { useActionState, useId } from "react";

import type { Decision, Target } from "../../../../lib/drivers";
import { decide } from "./actions";

/** One decision about one thing. With `hint`, it opens first and asks for a reason. */
export function DecisionForm(props: {
  locale: Locale;
  text: Text;
  target: Target;
  id: string;
  driverId: string;
  decision: Decision;
  label: string;
  /** What the decision is about, for people who hear the buttons one by one. */
  subject: string;
  hint?: string;
}) {
  const { text, label, subject, hint } = props;
  const [state, action, pending] = useActionState(decide, {});
  const id = useId();
  const error = state.error && (
    <p id={`${id}-error`} role="alert">
      {text[`error_${state.error}`]}
    </p>
  );
  const button = (
    <button
      type="submit"
      className={props.decision === "approved" ? undefined : "quiet"}
      disabled={pending}
      aria-label={`${label}: ${subject}`}
    >
      {label}
    </button>
  );
  const form = (
    <form action={action}>
      <input type="hidden" name="locale" value={props.locale} />
      <input type="hidden" name="target" value={props.target} />
      <input type="hidden" name="id" value={props.id} />
      <input type="hidden" name="driverId" value={props.driverId} />
      <input type="hidden" name="decision" value={props.decision} />
      {hint && (
        <>
          <label htmlFor={`${id}-reason`}>{text.reason}</label>
          <p id={`${id}-hint`} className="hint">
            {hint}
          </p>
          <textarea
            id={`${id}-reason`}
            name="reason"
            dir="auto"
            rows={3}
            maxLength={500}
            required
            defaultValue={state.reason}
            aria-describedby={
              state.error ? `${id}-hint ${id}-error` : `${id}-hint`
            }
          />
        </>
      )}
      {error}
      {button}
    </form>
  );
  if (!hint) return form;
  return (
    <details>
      <summary aria-label={`${label}: ${subject}`}>{label}</summary>
      {form}
    </details>
  );
}
