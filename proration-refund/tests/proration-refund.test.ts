import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { calculateProrationRefund } from "../src/proration-refund.ts";

describe("calculateProrationRefund — acceptance contract", () => {
  it("rounds half-up to the nearest cent on an exact .5 boundary in a 30-day month", () => {
    const refundCents = calculateProrationRefund("2026-04-15");
    assert.equal(refundCents, 1500);
  });

  it("returns 0 when canceling on the last day of a 31-day month", () => {
    const refundCents = calculateProrationRefund("2026-03-31");
    assert.equal(refundCents, 0);
  });

  it("throws RangeError for a nonexistent leap day in a non-leap year", () => {
    assert.throws(
      () => calculateProrationRefund("2025-02-29"),
      (error: unknown) => {
        assert.ok(error instanceof RangeError);
        assert.match(error.message, /2025-02-29/);
        return true;
      }
    );
  });
});

describe("calculateProrationRefund — product edge cases & calendar rules", () => {
  it("charges day 1 and refunds the remaining 30 of 31 days when canceling on the 1st", () => {
    const refundCents = calculateProrationRefund("2026-03-01");
    assert.equal(refundCents, 2902);
  });

  it("uses 29 days for February in a leap year (2024)", () => {
    const refundCents = calculateProrationRefund("2024-02-15");
    assert.equal(refundCents, 1448);
  });

  it("returns 0 when canceling on Feb 29 of a leap year", () => {
    const refundCents = calculateProrationRefund("2024-02-29");
    assert.equal(refundCents, 0);
  });

  it("uses 28 days for February in a non-leap year and rounds half-up on day 14", () => {
    const refundCents = calculateProrationRefund("2025-02-14");
    assert.equal(refundCents, 1500);
  });

  it("handles century leap year rules (2000 is leap, 1900 is non-leap)", () => {
    const year2000Feb29Refund = calculateProrationRefund("2000-02-29");
    assert.equal(year2000Feb29Refund, 0);

    const year1900Feb28Refund = calculateProrationRefund("1900-02-28");
    assert.equal(year1900Feb28Refund, 0);

    assert.throws(() => calculateProrationRefund("1900-02-29"), RangeError);
  });
});

describe("calculateProrationRefund — defensive input validation", () => {
  const malformedInputs = [
    "",
    "2026-4-5",
    "2026-04-15T00:00:00Z",
    " 2026-04-15",
    "2026-04-15 ",
    "2026/04/15",
    "abcd-ef-gh",
  ];

  for (const invalidInput of malformedInputs) {
    it(`throws RangeError for malformed format "${invalidInput}"`, () => {
      assert.throws(() => calculateProrationRefund(invalidInput), RangeError);
    });
  }

  const nonexistentDates = [
    "0000-01-01",
    "2026-00-10",
    "2026-13-01",
    "2026-01-00",
    "2026-04-31",
    "2026-06-31",
    "2025-02-29",
    "2024-02-30",
  ];

  for (const invalidDate of nonexistentDates) {
    it(`throws RangeError for nonexistent calendar date "${invalidDate}"`, () => {
      assert.throws(() => calculateProrationRefund(invalidDate), RangeError);
    });
  }
});

describe("calculateProrationRefund — billing & math invariants (PBT)", () => {
  const monthLengthsForYear = (year: number): number[] => {
    const isLeap = year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0);
    let februaryDays = 28;
    if (isLeap) {
      februaryDays = 29;
    }
    return [31, februaryDays, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  };

  for (const year of [2024, 2025]) {
    it(`satisfies integer bounds, strict monotonicity, and end-of-month zero across all days of ${year}`, () => {
      const monthLengths = monthLengthsForYear(year);

      for (let monthIndex = 0; monthIndex < monthLengths.length; monthIndex += 1) {
        const month = monthIndex + 1;
        const daysInMonth = monthLengths[monthIndex];
        let previousRefund = 3000;

        for (let day = 1; day <= daysInMonth; day += 1) {
          const monthString = String(month).padStart(2, "0");
          const dayString = String(day).padStart(2, "0");
          const dateString = `${year}-${monthString}-${dayString}`;
          const refundCents = calculateProrationRefund(dateString);

          assert.equal(Number.isInteger(refundCents), true);
          assert.ok(refundCents >= 0 && refundCents < 2999);
          assert.ok(refundCents < previousRefund);

          if (day === daysInMonth) {
            assert.equal(refundCents, 0);
          }

          previousRefund = refundCents;
        }
      }
    });
  }
});
