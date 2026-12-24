# Early Cancellation Refund Proration

- **Approved Design**: `revision 1`
- **Source Commit**: `b247e38083bedb44fe5534683ad5b81283ac679e`

## Structural Delta

None — implementation matches Approved Design (revision 1) with no structural delta.

## Verification & Coverage

Coverage: N/A (no coverage tool configured)

### Core Rules

- ✅ **Fixed Monthly Price ($29.99 / 2,999 cents per billing cycle)**
  - `tests/proration-refund.test.ts`
    - `rounds half-up to the nearest cent on an exact .5 boundary in a 30-day month`
    - `charges day 1 and refunds the remaining 30 of 31 days when canceling on the 1st`
    - `satisfies integer bounds, strict monotonicity, and end-of-month zero across all days of 2024`
    - `satisfies integer bounds, strict monotonicity, and end-of-month zero across all days of 2025`
- ✅ **Natural Calendar Month Basis (28/29/30/31 days with Gregorian leap year rules)**
  - `tests/proration-refund.test.ts`
    - `uses 29 days for February in a leap year (2024)`
    - `uses 28 days for February in a non-leap year and rounds half-up on day 14`
    - `handles century leap year rules (2000 is leap, 1900 is non-leap)`
    - `satisfies integer bounds, strict monotonicity, and end-of-month zero across all days of 2024`
    - `satisfies integer bounds, strict monotonicity, and end-of-month zero across all days of 2025`
- ✅ **Cancellation Day Is Used (`unusedDays = daysInMonth - cancellationDay`, returning `0` on the last day)**
  - `tests/proration-refund.test.ts`
    - `returns 0 when canceling on the last day of a 31-day month`
    - `charges day 1 and refunds the remaining 30 of 31 days when canceling on the 1st`
    - `returns 0 when canceling on Feb 29 of a leap year`
- ✅ **Half-Up Cent Rounding (`2999 * unusedDays / daysInMonth` rounded half-up in integer math)**
  - `tests/proration-refund.test.ts`
    - `rounds half-up to the nearest cent on an exact .5 boundary in a 30-day month`
    - `uses 28 days for February in a non-leap year and rounds half-up on day 14`
- ✅ **Timezone-Free `"YYYY-MM-DD"` Input (strict format and calendar validation throwing `RangeError`)**
  - `tests/proration-refund.test.ts`
    - `throws RangeError for a nonexistent leap day in a non-leap year`
    - `throws RangeError for malformed format "2026-04-15T00:00:00Z"`
    - `throws RangeError for nonexistent calendar date "2026-04-31"`

### Product Edge Cases

- ✅ **Cancel on the 1st of a month (`"2026-03-01"`) refunds 30 of 31 days (`2902` cents)**
  - `tests/proration-refund.test.ts`
    - `charges day 1 and refunds the remaining 30 of 31 days when canceling on the 1st`
- ✅ **Cancel in February of a leap year (`"2024-02-15"`) refunds 14 of 29 days (`1448` cents)**
  - `tests/proration-refund.test.ts`
    - `uses 29 days for February in a leap year (2024)`
- ✅ **Cancel on Feb 29 of a leap year (`"2024-02-29"`) returns `0`**
  - `tests/proration-refund.test.ts`
    - `returns 0 when canceling on Feb 29 of a leap year`
- ✅ **Cancel in February of a non-leap year (`"2025-02-14"`) refunds 14 of 28 days (`1500` cents)**
  - `tests/proration-refund.test.ts`
    - `uses 28 days for February in a non-leap year and rounds half-up on day 14`

<details>
<summary>Machine-Verified Evidence (Not Required for Human Review)</summary>

- **Typecheck**: `npm run typecheck` (`tsc --noEmit`) — exit `0`, 0 errors (`strict: true`).
- **Test Suite**: `npm test` (`node --test tests/proration-refund.test.ts`) — exit `0`, 25/25 passed across 4 suites (0 failed, 0 skipped):
  - Acceptance contract: 3 tests
  - Product edge cases & calendar rules: 5 tests
  - Defensive input validation: 15 tests (7 malformed formats, 8 nonexistent calendar dates)
  - Billing & math invariants (PBT): 2 tests covering all days of 2024 and 2025
- **Blast Radius Gate**: `exit 0` (`is_greenfield: true`, `out_of_bounds: []`, `modified: []`, `deleted: []`).
- **Dependencies**: Zero runtime dependencies in `package.json`.

</details>

## Delivered Files

- 🟢 **Added**
  - `proration-refund/.gitignore`
  - `proration-refund/package-lock.json`
  - `proration-refund/package.json`
  - `proration-refund/src/proration-refund.ts`
  - `proration-refund/tests/proration-refund.test.ts`
  - `proration-refund/tsconfig.json`

## Goal & Scope

<details>
<summary>Unchanged from Approved Design</summary>

This slice delivers a pure TypeScript library function that calculates a subscriber's prorated refund when they cancel a $29.99 monthly subscription mid-month. Given a calendar cancellation date, it computes the refund in integer cents for the remaining unused days of that calendar month with zero runtime dependencies.

</details>

## Usage

<details>
<summary>Unchanged from Approved Design</summary>

```ts
import { calculateProrationRefund } from "./proration-refund";

// Happy path: cancel on April 15 (30-day month -> 15 unused days -> $14.995 -> rounds half-up to $15.00)
const aprilRefund = calculateProrationRefund("2026-04-15");
// => 1500

// Happy path: cancel on the last day of the month (0 unused days -> no refund)
const lastDayRefund = calculateProrationRefund("2026-03-31");
// => 0

// Key failure path: invalid calendar date (2025 is not a leap year)
calculateProrationRefund("2025-02-29");
// => throws RangeError("Invalid cancellation date: 2025-02-29")
```

</details>

## Business Rules

<details>
<summary>Unchanged from Approved Design</summary>

> Caution: Core business laws and edge cases below—if anything looks wrong, push back here before continuing.

### Core Rules

- **Fixed Monthly Price**: Every billing cycle is priced at $29.99 (2,999 cents).
- **Natural Calendar Month Basis**: Each billing cycle runs from the 1st through the last calendar day of that month (28, 29, 30, or 31 days, accounting for leap years).
- **Cancellation Day Is Used**: Service stays active until the end of the cancellation day, so unused days equal `(days in month) - (cancellation day)`.
- **Half-Up Cent Rounding**: The refund equals `2999 * unusedDays / daysInMonth`, rounded half-up to the nearest integer cent (e.g., `1499.5` cents rounds to `1500` cents).
- **Timezone-Free Date Input**: Callers pass a calendar date string `"YYYY-MM-DD"`, so the refund depends only on the calendar date and never shifts across timezones.

### Product Edge Cases

| Scenario / Condition | Expected Behavior |
| --- | --- |
| Subscriber cancels on the 1st of a month (e.g., `"2026-03-01"`) | The 1st is counted as used; refund covers the remaining 30 of 31 days (`2902` cents). |
| Subscriber cancels in February of a leap year (e.g., `"2024-02-15"`) | Month length is 29 days; refund covers 14 of 29 days (`1448` cents). |
| Subscriber cancels on Feb 29 of a leap year (`"2024-02-29"`) | Last day of the month; 0 unused days, returns `0`. |
| Subscriber cancels in February of a non-leap year (e.g., `"2025-02-14"`) | Month length is 28 days; refund covers 14 of 28 days (`1499.5` -> `1500` cents). |

</details>

## Assumptions & Trade-offs

<details>
<summary>Unchanged from Approved Design</summary>

> Caution: Review these defaults and irreversible choices first—if you disagree, stop and push back before reading Architecture.

### Assumptions

| Assumption (Defaulted To) | Alternative Considered | Impact if Wrong |
| --- | --- | --- |
| Proration uses the actual number of days in that calendar month (28/29/30/31) | Fixed 30-day month denominator for all months | Refunds in 28-, 29-, and 31-day months would differ by up to ~$1.00. |
| Monthly price is fixed at $29.99 with no price parameter | Accepting an optional `monthlyPriceCents` parameter | Adding another plan tier later requires extending the function signature. |
| Invalid date inputs throw `RangeError` | Returning `null` or a `{ ok, value, error }` result object | Callers expecting non-throwing error handling would need to wrap calls or change the signature. |

### Irreversible Trade-offs

| Decision | Chosen | Alternative | Rationale / Cost |
| --- | --- | --- | --- |
| Public API input & return contract | `calculateProrationRefund(cancellationDate: string): number` (`"YYYY-MM-DD"` in, integer cents out) | `Date` input or dollar float output | Eliminates timezone bugs and floating-point money drift at the module boundary; changing the parameter or return unit later is a breaking API change for consumers. |

</details>

## Architecture & Data

<details>
<summary>Unchanged from Approved Design</summary>

```ts
export function calculateProrationRefund(cancellationDate: string): number
  // Responsibility: Validate a "YYYY-MM-DD" calendar date and return the half-up prorated refund in integer cents for the remaining unused days of that month.
  // Input: Calendar date string in "YYYY-MM-DD" format — e.g., "2026-04-15"
  // Output: Prorated refund in integer cents (0..2902) — e.g., 1500; throws RangeError on invalid format or nonexistent calendar date
```

### Blast Radius

None — greenfield module with no edits to existing files.

</details>
