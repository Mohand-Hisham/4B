export type FormError = "credentials" | "code" | "rate_limited" | "unavailable";

/** The parts of a Supabase error that decide the message. The rest may hold details. */
interface Failure {
  status?: number;
  code?: string;
}

/**
 * Turns a failed attempt into a message the visitor may see. Everything except a rate
 * limit or an outage gets the same answer, so it never says whether an account exists.
 */
export function toFormError(
  failure: Failure,
  rejected: "credentials" | "code",
): FormError {
  if (failure.status === 429) return "rate_limited";
  // Network failures have no status, or 0.
  if (!failure.status || failure.status >= 500) return "unavailable";
  return rejected;
}

/** What `admin_get_me` says about the caller. */
export type Access = "ready" | "mfa" | "signed_out" | "unavailable";

export function toAccess(error: { message: string } | null): Access {
  if (!error) return "ready";
  switch (error.message) {
    case "mfa_required":
      return "mfa";
    case "not_authenticated":
    case "not_allowed":
      return "signed_out";
    default:
      return "unavailable";
  }
}
