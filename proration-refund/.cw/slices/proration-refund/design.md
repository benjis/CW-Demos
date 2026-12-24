# Early Cancellation Refund Proration

## Goal & Scope

This slice delivers a pure TypeScript library function that calculates a subscriber's prorated refund when they cancel a $29.99 monthly subscription mid-month. Given a calendar cancellation date, it computes the refund in integer cents for the remaining unused days of that calendar month with zero runtime dependencies.

<details>
<summary>Agent Guardrails: Out of Scope / Non-Goals (Not Required for Human Review)</summary>

- No CLI, HTTP API, database, file I/O, or payment gateway integration.
- No multi-tier pricing, custom billing anchor dates (e.g., billing on the 15th), promo/coupon discounts, taxes, or currency formatting.
- No cancellation scheduling, subscription state management, or partial-day/hourly proration.

</details>

## Usage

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

## Business Rules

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

<details>
<summary>Agent Guardrails: Technical-Defensive Edge Cases & Test Checklist (Not Required for Human Review)</summary>

- [ ] Strict format check: reject anything not matching `/^\d{4}-\d{2}-\d{2}$/` (e.g., `"2026-4-5"`, `"2026-04-15T00:00:00Z"`, `""`, whitespace-padded strings) by throwing `RangeError`.
- [ ] Strict calendar validity check: reject month `< 1` or `> 12`, day `< 1` or `> daysInMonth(year, month)` (including `"2025-02-29"`, `"2026-04-31"`, `"2026-00-10"`), and year `< 1` (`"0000-01-01"`) by throwing `RangeError`. Never rely on `Date` rollover (e.g., `new Date("2025-02-29")` silently becoming March 1).
- [ ] Exact integer rounding: compute `Math.floor((2999 * unusedDays * 2 + daysInMonth) / (2 * daysInMonth))` to avoid IEEE-754 floating-point drift on `.5` boundaries (like `2999 * 15 / 30` or `2999 * 14 / 28`).
- [ ] Gregorian leap year rule: `year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0)` — verify 2000 (leap), 1900 (non-leap), 2024 (leap), 2025 (non-leap).
- [ ] Zero runtime dependencies in `package.json`; TypeScript strict mode enabled.

</details>

## Assumptions & Trade-offs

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

## Architecture & Data

```ts
export function calculateProrationRefund(cancellationDate: string): number
  // Responsibility: Validate a "YYYY-MM-DD" calendar date and return the half-up prorated refund in integer cents for the remaining unused days of that month.
  // Input: Calendar date string in "YYYY-MM-DD" format — e.g., "2026-04-15"
  // Output: Prorated refund in integer cents (0..2902) — e.g., 1500; throws RangeError on invalid format or nonexistent calendar date
```

### Blast Radius

None — greenfield module with no edits to existing files.

<details>
<summary>Agent Guardrails: Mechanical Details & File Layouts (Not Required for Human Review)</summary>

```text
proration-refund/
├── package.json              # Zero runtime dependencies; TypeScript + test runner in devDependencies only
├── tsconfig.json             # Strict TypeScript config
├── src/
│   └── proration-refund.ts   # Exports calculateProrationRefund(cancellationDate: string): number
└── tests/
    └── proration-refund.test.ts  # Unit tests covering core rules, leap years, rounding boundaries, and invalid dates
```

</details>
