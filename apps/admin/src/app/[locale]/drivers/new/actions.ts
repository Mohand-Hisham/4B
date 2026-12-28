"use server";

import { safeLocale } from "../../../../lib/locale";
import { requireReviewer } from "../../../../lib/staff";
import { createClient } from "../../../../lib/supabase";
import { createTestDriver } from "../../../../lib/test_driver";
import {
  readTestDriver,
  readTestNumbers,
} from "../../../../lib/test_driver_form";

export interface NewDriverState {
  error?: "testDriver" | "photo";
  created?: {
    id: string;
    name: string;
    /** As the driver app expects it. */
    phone: string;
    code: string;
    approved: boolean;
  };
}

export async function createDriver(form: FormData): Promise<NewDriverState> {
  const numbers = readTestNumbers(process.env);
  if (!numbers || !(await requireReviewer(safeLocale(form.get("locale"))))) {
    return { error: "testDriver" };
  }
  const driver = await readTestDriver(form);
  if (!driver) return { error: "testDriver" };
  try {
    const { id, name, phone } = await createTestDriver(
      await createClient(),
      numbers,
      driver,
    );
    return {
      created: {
        id,
        name,
        phone: phone.slice(1),
        code: numbers.code,
        approved: driver.approve,
      },
    };
  } catch (error) {
    // Only the step that failed. Anything else could hold a code or a token.
    const known = error instanceof Error && error.message.startsWith("test ");
    console.error(known ? error.message : "test driver: could not finish");
    return { error: "testDriver" };
  }
}
