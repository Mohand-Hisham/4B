import { describe, expect, it } from "vitest";

import {
  formatDate,
  isUuid,
  listPath,
  readList,
  readSearch,
  readPage,
  readReview,
  toReviewError,
} from "./drivers";

const id = "00000000-0000-4000-8000-000000000001";
const driverId = "00000000-0000-4000-8000-000000000002";

describe("list address", () => {
  it.each([
    ["waiting", "waiting"],
    ["approved", "approved"],
    [undefined, "review"],
    ["draft", "review"],
    ["constructor", "review"],
    [["approved", "rejected"], "review"],
  ])("%o opens the %s list", (value, expected) => {
    expect(readList(value)).toBe(expected);
  });

  it.each([
    ["1", 1],
    ["12", 12],
    ["10000", 10_000],
    [undefined, 1],
    ["10001", 1],
    ["0", 1],
    ["-1", 1],
    ["1.5", 1],
    ["1e3", 1],
    [" 2", 1],
    [["2", "3"], 1],
  ])("%o opens page %i", (value, expected) => {
    expect(readPage(value)).toBe(expected);
  });

  it("keeps the first page short", () => {
    expect(listPath("waiting")).toBe("/drivers?list=waiting");
    expect(listPath("waiting", 2)).toBe("/drivers?list=waiting&page=2");
  });

  it.each([
    ["  Mona   Ali ", "Mona Ali"],
    ["منى", "منى"],
    ["a\u0000b", "a b"],
    ["\ud800", ""],
    ["   ", ""],
    [undefined, ""],
    [["a", "b"], ""],
    ["😀".repeat(101), "😀".repeat(100)],
  ])("%o searches for %o", (value, expected) => {
    expect(readSearch(value)).toBe(expected);
  });

  it("keeps a search, in place of the list", () => {
    expect(listPath("waiting", 1, "a&b")).toBe("/drivers?search=a%26b");
    expect(listPath("waiting", 2, "منى علي")).toBe(
      `/drivers?search=${encodeURIComponent("منى علي")}&page=2`,
    );
  });
});

it("knows a uuid", () => {
  expect(isUuid(id)).toBe(true);
  for (const value of ["", "x", `${id}\n`, `${id}/..`, null, [id]]) {
    expect(isUuid(value)).toBe(false);
  }
});

describe("dates", () => {
  it("shows a moment as the day in Cairo, with Western digits", () => {
    // 22:30 UTC in December is already the next day in Cairo.
    expect(formatDate("en", "2026-12-25T22:30:00+00:00")).toBe("26 Dec 2026");
    expect(formatDate("ar", "2026-12-25T22:30:00+00:00")).toMatch(
      /^\D*26\D+2026\D*$/,
    );
  });

  it("never moves a plain date", () => {
    expect(formatDate("en", "1994-03-14")).toBe("14 Mar 1994");
    expect(formatDate("ar", "1994-03-14")).toMatch(/^\D*14\D+1994\D*$/);
  });
});

describe("review form", () => {
  const read = (fields: Record<string, string | Blob>) => {
    const form = new FormData();
    const valid = { target: "document", id, driverId, decision: "approved" };
    for (const [name, value] of Object.entries({ ...valid, ...fields })) {
      form.set(name, value);
    }
    return readReview(form);
  };

  it("reads a decision, and tidies the reason", () => {
    expect(read({})).toEqual({
      target: "document",
      id,
      driverId,
      decision: "approved",
      reason: null,
    });
    // Browsers send line breaks as two characters. The limit counts one.
    expect(
      read({ decision: "rejected", reason: " Too dark\r\nTry again " })?.reason,
    ).toBe("Too dark\nTry again");
    expect(read({ reason: " \r\n\t " })?.reason).toBeNull();
  });

  it("sends back a whole application only", () => {
    expect(read({ target: "driver", decision: "returned" })).not.toBeNull();
    expect(read({ target: "vehicle", decision: "returned" })).toBeNull();
    expect(read({ decision: "returned" })).toBeNull();
  });

  it.each<Record<string, string | Blob>>([
    { target: "staff" },
    { target: "constructor" },
    { id: "1" },
    { id: "" },
    { driverId: "../sign-in" },
    { decision: "replaced" },
    { decision: "" },
    { id: new Blob([id]) },
  ])("refuses %o", (fields) => {
    expect(read(fields)).toBeNull();
  });
});

it("shows only the errors that staff can act on", () => {
  expect(toReviewError("plate_in_use")).toBe("plate_in_use");
  for (const message of ["invalid_input", "relation app.x", "toString", ""]) {
    expect(toReviewError(message)).toBe("unavailable");
  }
});
