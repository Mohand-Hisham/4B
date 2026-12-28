import { describe, expect, it } from "vitest";

import {
  photoFields,
  readTestDriver,
  readTestNumbers,
} from "./test_driver_form";

describe("readTestNumbers", () => {
  const on = { TEST_PHONE_PREFIX: "2010000", TEST_SIGN_IN_CODE: "123456" };

  it("needs both settings", () => {
    expect(readTestNumbers(on)).toEqual({ prefix: "2010000", code: "123456" });
    for (const env of [
      {},
      { ...on, TEST_PHONE_PREFIX: undefined },
      { ...on, TEST_PHONE_PREFIX: "" },
      { ...on, TEST_SIGN_IN_CODE: undefined },
      { ...on, TEST_SIGN_IN_CODE: "" },
    ]) {
      expect(readTestNumbers(env)).toBeNull();
    }
  });

  it("refuses a prefix that could cover real people, and an odd code", () => {
    for (const prefix of ["20", "201", "201000", "4410000", "+2010000"]) {
      expect(readTestNumbers({ ...on, TEST_PHONE_PREFIX: prefix })).toBeNull();
    }
    expect(readTestNumbers({ ...on, TEST_SIGN_IN_CODE: "12345" })).toBeNull();
  });
});

describe("readTestDriver", () => {
  const jpeg = (size = 10) => {
    const bytes = new Uint8Array(size);
    bytes.set([0xff, 0xd8, 0xff]);
    return new File([bytes], "photo.jpg", { type: "image/jpeg" });
  };
  const form = (changes: Record<string, string | File | null> = {}) => {
    const data = new FormData();
    const fields = {
      name: " Mona Ali ",
      vehicle: "comfort",
      approve: "on",
      ...Object.fromEntries(photoFields.map(({ name }) => [name, jpeg()])),
      ...changes,
    };
    for (const [name, value] of Object.entries(fields)) {
      if (value !== null) data.set(name, value);
    }
    return data;
  };

  it("reads a complete form", async () => {
    const driver = await readTestDriver(form());
    expect(driver).toMatchObject({
      name: "Mona Ali",
      vehicle: "comfort",
      approve: true,
    });
    expect(Object.keys(driver!.photos)).toEqual([
      "national_id_front",
      "national_id_back",
      "driving_licence_front",
      "driving_licence_back",
      "vehicle_licence_front",
      "vehicle_licence_back",
      "criminal_record",
      "photo",
    ]);
    expect(
      await readTestDriver(form({ name: " ", approve: null })),
    ).toMatchObject({ name: null, approve: false });
  });

  it("refuses anything else", async () => {
    const changed: Record<string, string | File | null>[] = [
      { vehicle: "tuktuk" },
      { name: null },
      { name: "x".repeat(101) },
      { photo: null },
      { photo: "text" },
      { photo: new File(["<script>"], "a.jpg", { type: "image/jpeg" }) },
      { photo: jpeg(2_000_001) },
    ];
    for (const changes of changed) {
      expect(await readTestDriver(form(changes))).toBeNull();
    }
  });
});
