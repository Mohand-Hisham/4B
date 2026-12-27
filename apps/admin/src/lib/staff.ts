import "server-only";

import type { Locale } from "@4b/web-common/locale";
import { redirect } from "next/navigation";
import { cache } from "react";

import { type Access, toAccess } from "./errors";
import { createClient } from "./supabase";

const roles = ["super_admin", "operations", "support", "finance"] as const;
export type Role = (typeof roles)[number];
export interface Staff {
  email: string;
  role: Role;
}

/**
 * Asks the database who is calling. It checks the session, the staff role and MFA on
 * every request, so revoked staff lose access at once. The cookie alone proves nothing.
 */
export const getAccess = cache(
  async (): Promise<{ access: Access; staff?: Staff }> => {
    const supabase = await createClient();
    const { data: verified, error: invalid } = await supabase.auth.getClaims();
    if (!verified) {
      const outage = invalid?.name === "AuthRetryableFetchError";
      return { access: outage ? "unavailable" : "signed_out" };
    }
    const { data, error } = await supabase.rpc("admin_get_me");
    const access = toAccess(error);
    if (access !== "ready") return { access };
    const { email, role } = data as Partial<Staff>;
    if (!email || !role || !roles.includes(role)) {
      return { access: "unavailable" };
    }
    return { access, staff: { email, role } };
  },
);

/** Sends the visitor to the page for their state, unless this is that page. */
export function route(
  locale: Locale,
  access: Access,
  here: "home" | "mfa" | "sign-in",
) {
  const target = { ready: "home", mfa: "mfa", signed_out: "sign-in" } as const;
  if (access === "unavailable" || target[access] === here) return;
  redirect(access === "ready" ? `/${locale}` : `/${locale}/${target[access]}`);
}

/** Who may review drivers. The database checks this again on every call. */
export function canReviewDrivers({ role }: Staff): boolean {
  return role === "operations" || role === "super_admin";
}

/** Sends everyone else to the page for their state. False means the server is down. */
export async function requireReviewer(locale: Locale): Promise<boolean> {
  const { access, staff } = await getAccess();
  route(locale, access, "home");
  if (staff && !canReviewDrivers(staff)) redirect(`/${locale}`);
  return staff !== undefined;
}
