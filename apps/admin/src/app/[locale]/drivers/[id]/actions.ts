"use server";

import { redirect } from "next/navigation";

import {
  type Review,
  type ReviewError,
  readReview,
  toReviewError,
} from "../../../../lib/drivers";
import { toAccess } from "../../../../lib/errors";
import { safeLocale } from "../../../../lib/locale";
import { requireReviewer } from "../../../../lib/staff";
import { createClient } from "../../../../lib/supabase";

export interface ReviewState {
  error?: ReviewError;
  /** What was typed, because the form empties itself after every attempt. */
  reason?: string;
}

async function save({ target, id, decision, reason }: Review) {
  const supabase = await createClient();
  // The generated types don't know that the reason can be null.
  const args = { decision, reason: reason as string };
  switch (target) {
    case "vehicle":
      return supabase.rpc("admin_review_vehicle", { vehicle_id: id, ...args });
    case "document":
      return supabase.rpc("admin_review_document", {
        document_id: id,
        ...args,
      });
    case "driver":
      return supabase.rpc("admin_review_driver", { user_id: id, ...args });
  }
}

export async function decide(
  _previous: ReviewState,
  form: FormData,
): Promise<ReviewState> {
  const locale = safeLocale(form.get("locale"));
  const review = readReview(form);
  const reason = review?.reason ?? undefined;
  if (!review || !(await requireReviewer(locale))) {
    return { error: "unavailable", reason };
  }
  const { error } = await save(review);
  if (error) {
    // Access was lost a moment ago. Home sends the visitor to the right page.
    if (toAccess(error) !== "unavailable") redirect(`/${locale}`);
    return { error: toReviewError(error.message), reason };
  }
  redirect(`/${locale}/drivers/${review.driverId}?saved=1`);
}
