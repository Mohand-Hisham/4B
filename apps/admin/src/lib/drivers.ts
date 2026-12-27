import type { Locale } from "@4b/web-common/locale";
import type { Text } from "@4b/web-common/text";

export const lists = ["review", "waiting", "approved", "rejected"] as const;
export type List = (typeof lists)[number];

type Suffix<Prefix extends string> =
  Extract<keyof Text, `${Prefix}_${string}`> extends `${Prefix}_${infer Rest}`
    ? Rest
    : never;
type Area = Suffix<"area">;
type ItemStatus = "pending" | "approved" | "rejected";
type DriverStatus =
  "draft" | "submitted" | "approved" | "rejected" | "suspended";

export const documentKinds = [
  "national_id",
  "driving_licence",
  "vehicle_licence",
  "criminal_record",
  "photo",
] as const;

/** What `admin_list_drivers` returns. */
export interface DriverList {
  page_size: number;
  total: number;
  drivers: {
    user_id: string;
    full_name: string | null;
    display_name: string;
    status: DriverStatus;
    area: Area | null;
    pending: number;
    waiting_since: string | null;
  }[];
}

export interface Vehicle {
  id: string;
  type: Suffix<"vehicleType">;
  make_model: string;
  year: number;
  colour: string;
  plate: string;
  status: ItemStatus;
  reject_reason: string | null;
}

export interface DriverDocument {
  id: string;
  kind: (typeof documentKinds)[number];
  status: ItemStatus;
  has_back: boolean;
  issued_on: string | null;
  expires_on: string | null;
  expired: boolean;
  reject_reason: string | null;
  created_at: string;
}

/** What `admin_get_driver` returns. */
export interface Driver {
  id: string;
  status: DriverStatus;
  full_name: string | null;
  display_name: string | null;
  date_of_birth: string | null;
  area: Area | null;
  submitted_at: string | null;
  review_note: string | null;
  vehicle: Vehicle | null;
  /** Another driver whose approved vehicle has this plate. */
  plate_holder: string | null;
  documents: DriverDocument[];
  can_approve: boolean;
}

export function readList(value: unknown): List {
  return lists.find((list) => list === value) ?? "review";
}

/** The database accepts pages 1 to 10000. */
export function readPage(value: unknown): number {
  if (typeof value !== "string" || !/^[1-9]\d{0,4}$/.test(value)) return 1;
  return Number(value) <= 10_000 ? Number(value) : 1;
}

export const searchLength = 100;

/** Empty if there is nothing to search for. The database accepts 100 characters. */
export function readSearch(value: unknown): string {
  if (typeof value !== "string") return "";
  const tidy = value.replace(/[\s\p{Cc}\p{Cs}]+/gu, " ").trim();
  return [...tidy].slice(0, searchLength).join("").trim();
}

/** A search looks in every list, so its address names none. */
export function listPath(list: List, page = 1, search = ""): string {
  const query = search
    ? `search=${encodeURIComponent(search)}`
    : `list=${list}`;
  return `/drivers?${query}${page > 1 ? `&page=${page}` : ""}`;
}

export function isUuid(value: unknown): value is string {
  return (
    typeof value === "string" &&
    /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(value)
  );
}

/** A moment becomes the day it was in Cairo. A plain date stays as it is. */
export function formatDate(locale: Locale, value: string): string {
  const isPlainDate = value.length === 10;
  return new Intl.DateTimeFormat(
    locale === "ar" ? "ar-EG-u-nu-latn" : "en-GB",
    {
      day: "numeric",
      month: "short",
      year: "numeric",
      timeZone: isPlainDate ? "UTC" : "Africa/Cairo",
    },
  ).format(new Date(value));
}

const decisions = {
  vehicle: ["approved", "rejected", "withdrawn", "restored"],
  document: ["approved", "rejected", "withdrawn", "restored"],
  driver: ["approved", "returned", "rejected"],
} as const;
export type Target = keyof typeof decisions;
export type Decision = (typeof decisions)[Target][number];

export interface Review {
  target: Target;
  id: string;
  /** Whose page to show afterwards. */
  driverId: string;
  decision: Decision;
  reason: string | null;
}

/** Null if the form isn't one that this site makes. The database decides the rest. */
export function readReview(form: FormData): Review | null {
  const [target, id, driverId, decision, reason] = [
    "target",
    "id",
    "driverId",
    "decision",
    "reason",
  ].map((name) => form.get(name));
  if (target !== "vehicle" && target !== "document" && target !== "driver") {
    return null;
  }
  const allowed = decisions[target].find((value) => value === decision);
  if (!allowed || !isUuid(id) || !isUuid(driverId)) return null;
  const tidy =
    typeof reason === "string" ? reason.replaceAll("\r\n", "\n").trim() : "";
  return { target, id, driverId, decision: allowed, reason: tidy || null };
}

const reviewErrors = [
  "reason_required",
  "already_reviewed",
  "plate_in_use",
  "document_expired",
  "review_incomplete",
  "invalid_state",
] as const;
export type ReviewError = (typeof reviewErrors)[number] | "unavailable";

export function toReviewError(message: string): ReviewError {
  return reviewErrors.find((error) => error === message) ?? "unavailable";
}
