# Walkthrough: `calculateProrationRefund` (`src/proration-refund.ts`)

> Concrete trace values below come from real test cases in `tests/proration-refund.test.ts` (e.g., `"2026-04-15"` → `1500`).

## Mainline Entry Point (`src/proration-refund.ts:19-36`)

```ts
// [TypeScript→Ruby] `export function` is a public module method; `: string` and `: number` are compile-time type annotations (like RBS/Sorbet) erased at runtime.
export function calculateProrationRefund(cancellationDate: string): number {
  const parsedDate = parseCalendarDate(cancellationDate);
  // ↳ "2026-04-15" → { year: 2026, month: 4, day: 15 }
```

<details>
<summary>↳ Peek `parseCalendarDate` (src/proration-refund.ts:38-58)</summary>

```ts
// [TypeScript→Ruby] `type ParsedCalendarDate = { ... }` is a compile-time shape alias (like `Data.define(:year, :month, :day)`), with zero runtime class overhead.
function parseCalendarDate(dateString: string): ParsedCalendarDate {
  // [TypeScript→Ruby] `regex.exec(str)` mirrors Ruby's `regex.match(str)`: returns `null` (`nil`) on mismatch, or an array where `[1]`, `[2]`, `[3]` are capture groups.
  const matchResult = CALENDAR_DATE_PATTERN.exec(dateString);
  // ↳ "2026-04-15" → ["2026-04-15", "2026", "04", "15"]
  // ↳ "2026-04-15T00:00:00Z" → null

  // [TypeScript→Ruby] `===` is strict equality without type coercion (like Ruby's `==`, NOT Ruby's `===` case-equality).
  if (matchResult === null) {
    // [TypeScript→Ruby] Backticks with `${...}` are string interpolation (like Ruby's `"Invalid cancellation date: #{date_string}"`).
    throw new RangeError(`Invalid cancellation date: ${dateString}`);
  }

  // [TypeScript→Ruby] `Number(...)` parses digits into JS's single `number` type (IEEE-754 float), analogous to `.to_i` here because the regex already guaranteed digits.
  const year = Number(matchResult[1]);
  const month = Number(matchResult[2]);
  const day = Number(matchResult[3]);

  // ! Rejects "0000-01-01" explicitly; without this check, year 0 would be treated as a leap year (`0 % 400 === 0`) instead of failing fast.
  if (year < MINIMUM_CALENDAR_YEAR) {
    throw new RangeError(`Invalid cancellation date: ${dateString}`);
  }

  // ! Validates month bounds before indexing `DAYS_IN_NON_LEAP_MONTHS`; removing this would return `undefined` for month 0 or 13.
  if (month < MINIMUM_MONTH || month > MAXIMUM_MONTH) {
    throw new RangeError(`Invalid cancellation date: ${dateString}`);
  }

  return { year, month, day };
}
```

</details>

```ts
  const daysInBillingMonth = getDaysInCalendarMonth(parsedDate.year, parsedDate.month);
  // ↳ (2026, 4) → 30  |  (2024, 2) → 29  |  (2025, 2) → 28
```

<details>
<summary>↳ Peek `getDaysInCalendarMonth` (src/proration-refund.ts:60-73)</summary>

```ts
function getDaysInCalendarMonth(year: number, month: number): number {
  if (month === FEBRUARY_MONTH) {
    const isCalendarLeapYear = isLeapYear(year);
    // ↳ 2024 → true  |  2025 → false  |  2000 → true  |  1900 → false
    if (isCalendarLeapYear) {
      return LEAP_YEAR_FEBRUARY_DAYS;
    } else {
      return STANDARD_FEBRUARY_DAYS;
    }
  }

  const monthIndex = month - 1;
  const daysInMonth = DAYS_IN_NON_LEAP_MONTHS[monthIndex];
  return daysInMonth;
}
```

<details>
<summary>↳ Peek `isLeapYear` (src/proration-refund.ts:75-89)</summary>

```ts
function isLeapYear(year: number): boolean {
  const isDivisibleBy4 = year % 4 === 0;
  const isDivisibleBy100 = year % 100 === 0;
  const isDivisibleBy400 = year % 400 === 0;

  // ! Order matters: checking `% 400` before `% 100` ensures century leap years like 2000 return `true`, while 1900 falls through to the `% 100` check and returns `false`.
  if (isDivisibleBy400) {
    return true;
  }

  if (isDivisibleBy100) {
    return false;
  }

  return isDivisibleBy4;
}
```

</details>

</details>

```ts
  // ! Manual calendar-day check instead of `new Date(...)`: JS `Date` silently rolls nonexistent dates like "2025-02-29" into March 1 and introduces timezone shifts.
  if (parsedDate.day < MINIMUM_DAY || parsedDate.day > daysInBillingMonth) {
    throw new RangeError(`Invalid cancellation date: ${cancellationDate}`);
  }

  const unusedDays = daysInBillingMonth - parsedDate.day;
  // ↳ 30 - 15 → 15  (cancellation day itself is counted as used)
  const refundNumerator = MONTHLY_SUBSCRIPTION_PRICE_CENTS * unusedDays;
  // ↳ 2999 * 15 → 44985

  // ! Integer half-up rounding: `(2 * N + D) / (2 * D)` floored equals `round_half_up(N / D)` with zero floating-point drift on exact `.5` boundaries (e.g. `1499.5` → `1500`).
  // [TypeScript→Ruby] JS `/` always produces a float (unlike Ruby's `Integer / Integer` floor division), so `Math.floor(...)` is required to truncate to an integer.
  const scaledNumerator = refundNumerator * HALF_UP_SCALE_FACTOR + daysInBillingMonth;
  // ↳ 44985 * 2 + 30 → 90000
  const scaledDenominator = daysInBillingMonth * HALF_UP_SCALE_FACTOR;
  // ↳ 30 * 2 → 60
  const refundCents = Math.floor(scaledNumerator / scaledDenominator);
  // ↳ Math.floor(90000 / 60) → 1500

  return refundCents;
}
```

## Step Into (On-Demand Follow-Ups)

1. **Exhaustive billing invariants (`tests/proration-refund.test.ts:95-128`)**: Step into the property-based test loop verifying integer bounds, strict daily monotonicity, and end-of-month zero across all 366 days of 2024 and 365 days of 2025.
2. **Rounding boundary proof**: Step into how `Math.floor((2 * N + D) / (2 * D))` behaves on non-half boundaries (e.g., `"2026-03-01"` → `2902.258...` → `2902` and `"2024-02-15"` → `1447.793...` → `1448`).
3. **Defensive rejection matrix (`tests/proration-refund.test.ts:55-93`)**: Step into all 15 rejected format and calendar-boundary inputs (e.g., `"2026-4-5"`, `"2026-04-15T00:00:00Z"`, `"1900-02-29"`, `"2026-04-31"`).
