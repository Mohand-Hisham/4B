import "server-only";

import { randomInt } from "node:crypto";

import { createClient as createSupabaseClient } from "@supabase/supabase-js";

import { readConfig } from "./config";
import type { Database } from "./database.types";
import { type Driver, documentKinds } from "./drivers";
import type { createClient } from "./supabase";
import {
  type TestDriver,
  type TestNumbers,
  vehicles,
} from "./test_driver_form";

type StaffClient = Awaited<ReturnType<typeof createClient>>;

/** Fails with the name of the step only, because an answer can hold a code or a token. */
function check<T>(
  step: string,
  { data, error }: { data: T; error: unknown },
): NonNullable<T> {
  if (error) throw new Error(`test driver: ${step} failed`);
  return data as NonNullable<T>;
}

/** A client for the new driver, apart from the staff session in the cookies. */
function driverClient() {
  const { url, publishableKey } = readConfig(process.env);
  return createSupabaseClient<Database, "api">(url, publishableKey, {
    db: { schema: "api" },
    auth: {
      persistSession: false,
      autoRefreshToken: false,
      detectSessionInUrl: false,
    },
  });
}

/** Signs in with a test number that nobody has used, the way the app does. */
async function signInAsNewDriver({ prefix, code }: TestNumbers) {
  for (let attempt = 0; attempt < 5; attempt++) {
    const digits = 12 - prefix.length;
    const suffix = `${randomInt(10 ** digits)}`.padStart(digits, "0");
    const phone = prefix + suffix;
    const client = driverClient();
    check("code request", await client.auth.signInWithOtp({ phone }));
    const { token } = check(
      "code",
      await client.rpc("redeem_login_code", { phone, code }),
    ) as { token: string };
    check(
      "sign-in",
      await client.auth.verifyOtp({ phone, token, type: "sms" }),
    );
    const account = check("account", await client.rpc("get_account")) as {
      display_name: string | null;
      terms_version: string;
      privacy_version: string;
    };
    if (account.display_name === null)
      return { client, phone, suffix, account };
    await client.auth.signOut({ scope: "local" });
  }
  throw new Error("test driver: no free number");
}

function randomPlate() {
  const letters = "ابجدرسصطعفقلمنهوي";
  const letter = () => letters[randomInt(letters.length)];
  return `${letter()} ${letter()} ${letter()} ${randomInt(1000, 10_000)}`;
}

const yearsLater = (date: string, years: number) =>
  // The 28th exists in every month.
  `${Number(date.slice(0, 4)) + years}${date.slice(4, 8)}${date.slice(8) > "28" ? "28" : date.slice(8)}`;

/**
 * Makes a driver by taking the same steps as the app, then reviews it as the staff
 * member who asked. It has no rights of its own: every rule of the database applies,
 * and the audit log shows who approved what.
 */
export async function createTestDriver(
  staff: StaffClient,
  numbers: TestNumbers,
  { name, vehicle, approve, photos }: TestDriver,
): Promise<{ id: string; name: string; phone: string }> {
  const { client, phone, suffix, account } = await signInAsNewDriver(numbers);
  try {
    const fullName = name ?? `Test Driver ${suffix}`;
    check(
      "registration",
      await client.rpc("save_account", {
        app: "driver",
        display_name: fullName.slice(0, 60),
        locale: "en",
        terms_version: account.terms_version,
        privacy_version: account.privacy_version,
      }),
    );
    const setup = check(
      "details",
      await client.rpc("save_driver_details", {
        full_name: fullName,
        date_of_birth: "1990-01-01",
        area: "maadi",
      }),
    ) as { today: string };
    check(
      "vehicle",
      await client.rpc("save_vehicle", {
        type: vehicle,
        ...vehicles[vehicle],
        colour: "White",
        plate: randomPlate(),
      }),
    );

    const upload = async (kind: string, photo: File) => {
      const link = check(
        "upload link",
        await client.functions.invoke<{
          bucket: string;
          path: string;
          token: string;
        }>("document-url", { body: { action: "upload", kind } }),
      );
      check(
        "upload",
        await client.storage
          .from(link.bucket)
          .uploadToSignedUrl(link.path, link.token, photo, {
            contentType: "image/jpeg",
          }),
      );
      return link.path;
    };
    await Promise.all(
      documentKinds.map(async (kind) => {
        const back = photos[`${kind}_back`];
        const front = photos[back ? `${kind}_front` : kind]!;
        check(
          "document",
          await client.rpc("save_document", {
            kind,
            front_path: await upload(kind, front),
            // The generated types don't know that these can be null.
            back_path: (back ? await upload(kind, back) : null) as string,
            document_date: (kind === "photo"
              ? null
              : kind === "criminal_record"
                ? setup.today
                : yearsLater(setup.today, 2)) as string,
          }),
        );
      }),
    );
    check("submission", await client.rpc("submit_onboarding"));

    const { data } = await client.auth.getUser();
    const id = data.user!.id;
    if (approve) await approveAll(staff, id);
    return { id, name: fullName, phone };
  } finally {
    await client.auth.signOut({ scope: "local" });
  }
}

async function approveAll(staff: StaffClient, id: string) {
  const driver = check(
    "review",
    await staff.rpc("admin_get_driver", { user_id: id }),
  ) as unknown as Driver;
  // The generated types don't know that the reason can be null.
  const approval = { decision: "approved", reason: null as unknown as string };
  check(
    "vehicle approval",
    await staff.rpc("admin_review_vehicle", {
      vehicle_id: driver.vehicle!.id,
      ...approval,
    }),
  );
  for (const document of driver.documents) {
    check(
      "document approval",
      await staff.rpc("admin_review_document", {
        document_id: document.id,
        ...approval,
      }),
    );
  }
  check(
    "driver approval",
    await staff.rpc("admin_review_driver", { user_id: id, ...approval }),
  );
}
