import { documentKinds } from "./drivers";

/** Numbers that sign in with a fixed code. */
export interface TestNumbers {
  /** With the country code and without a plus, such as 2010000. */
  prefix: string;
  code: string;
}

/**
 * Null unless both settings are there, so a missing one turns test drivers off. They
 * must never be set in production. The server has its own copy of both settings, and
 * refuses the code without it.
 */
export function readTestNumbers(
  env: Record<string, string | undefined>,
): TestNumbers | null {
  const { TEST_PHONE_PREFIX: prefix, TEST_SIGN_IN_CODE: code } = env;
  if (!prefix || !/^201\d{4,7}$/.test(prefix)) return null;
  return code && /^\d{6}$/.test(code) ? { prefix, code } : null;
}

interface PhotoField {
  kind: (typeof documentKinds)[number];
  side: "front" | "back";
  name: string;
}

/** Every photo a driver needs. The form has one field for each. */
export const photoFields: PhotoField[] = documentKinds.flatMap((kind) =>
  kind === "criminal_record" || kind === "photo"
    ? ([{ kind, side: "front", name: kind }] satisfies PhotoField[])
    : (["front", "back"] as const).map((side): PhotoField => ({
        kind,
        side,
        name: `${kind}_${side}`,
      })),
);

export const vehicles = {
  economy: { make_model: "Toyota Corolla", year: 2019 },
  comfort: { make_model: "Kia Sportage", year: 2022 },
  motorbike: { make_model: "Honda CB125", year: 2021 },
} as const;
export type VehicleType = keyof typeof vehicles;
export const vehicleTypes = Object.keys(vehicles) as VehicleType[];

export interface TestDriver {
  /** Null to name the driver after the number. */
  name: string | null;
  vehicle: VehicleType;
  approve: boolean;
  /** By the names in `photoFields`. */
  photos: Record<string, File>;
}

const maxPhotoBytes = 2_000_000;

/** Null if the form isn't one that this site makes. */
export async function readTestDriver(
  form: FormData,
): Promise<TestDriver | null> {
  const name = form.get("name");
  const vehicle = vehicleTypes.find((type) => type === form.get("vehicle"));
  if (typeof name !== "string" || name.length > 100 || !vehicle) return null;
  const photos: Record<string, File> = {};
  for (const { name: field } of photoFields) {
    const file = form.get(field);
    if (!(file instanceof File) || file.size > maxPhotoBytes) return null;
    const start = new Uint8Array(await file.slice(0, 3).arrayBuffer());
    if (start.join() !== "255,216,255") return null;
    photos[field] = file;
  }
  return {
    name: name.trim() || null,
    vehicle,
    approve: form.get("approve") === "on",
    photos,
  };
}
