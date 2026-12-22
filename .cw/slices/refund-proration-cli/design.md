# Early Cancellation Refund Proration CLI

## Goal & Scope

This slice delivers a small local Ruby CLI that calculates a customer's prorated refund when they cancel a monthly prepaid subscription early. The user passes a monthly price and an optional cancellation date, and the tool prints a clear breakdown either as readable terminal text or as compact JSON with `--json`. It runs purely on the Ruby standard library with no external gems or network calls.

<details>
<summary>Agent Guardrails: Out of Scope / Non-Goals (Not Required for Human Review)</summary>

- Do not implement custom billing cycle days (BCD) or end-of-month (EOM) anniversary rules.
- Do not implement plan upgrades or downgrades.
- Do not implement coupons, discounts, or account credits.
- Do not implement taxes.
- Do not implement multi-currency support or currency symbols/codes.
- Do not implement multi-month or annual billing cycles.
- Do not add external Ruby gems, API calls, config files, or persisted state.

</details>

## Usage

```text
# Happy path (human-readable output for 29.99 cancelled on 2026-12-22)
$ ruby bin/prorate --price 29.99 --date 2026-12-22
Billing Cycle:   2026-12-01 to 2026-12-31
Total Days:      31
Days Used:       22
Refundable Days: 9
Refund Amount:   8.71

# Happy path (compact JSON output with --json)
$ ruby bin/prorate --price 29.99 --date 2026-12-22 --json
{"billing_cycle_start":"2026-12-01","billing_cycle_end":"2026-12-31","total_days":31,"days_used":22,"refundable_days":9,"refund_amount":"8.71"}

# Happy path (cancellation date omitted — defaults to today's local date)
$ ruby bin/prorate --price 29.99

# Happy path (cancelling on the last day of the month)
$ ruby bin/prorate --price 29.99 --date 2026-12-31
Billing Cycle:   2026-12-01 to 2026-12-31
Total Days:      31
Days Used:       31
Refundable Days: 0
Refund Amount:   0.00

# Failure path (negative price -> stderr only, stdout empty, exit code 1)
$ ruby bin/prorate --price -10.00 --date 2026-12-22
Error: price must be a non-negative decimal number with at most 2 decimal places (got "-10.00").
# exit code: 1, stdout: (empty)

# Failure path (invalid date -> stderr only, stdout empty, exit code 1)
$ ruby bin/prorate --price 29.99 --date 2026-02-30
Error: invalid cancellation date (expected YYYY-MM-DD, got "2026-02-30").
# exit code: 1, stdout: (empty)
```

## Architecture & Data

```text
CLI.run(argv, stdout:, stderr:, today:)
  Responsibility: Parse named flags (--price, --date, --json), invoke calculation and formatting, print one result or error, and return exit code.
  Input: CLI arguments and streams — e.g., ["--price", "29.99", "--date", "2026-12-22", "--json"], today: Date.new(2026, 12, 22)
  Output: Process exit status (0 on success, 1 on error) — e.g., 0 (with JSON written to stdout)

RefundCalculator.calculate(price_str, date_str = nil, today: Date.today)
  Responsibility: Parse price to integer cents, validate date, derive the natural calendar month cycle, and compute refund cents with exact integer half-up math.
  Input: Price string, optional YYYY-MM-DD date string, fallback today date — e.g., "29.99", "2026-12-22", today: Date.new(2026, 12, 22)
  Output: RefundBreakdown struct (or ArgumentError with single-line message) — e.g., RefundBreakdown(billing_cycle_start: "2026-12-01", billing_cycle_end: "2026-12-31", total_days: 31, days_used: 22, refundable_days: 9, refund_cents: 871)

Formatter.format(breakdown, json: false)
  Responsibility: Render a RefundBreakdown (converting refund_cents to 2-decimal dollars) as aligned terminal lines or compact single-line JSON.
  Input: RefundBreakdown struct and output mode flag — e.g., breakdown, json: true
  Output: Formatted string ready to write to stdout — e.g., '{"billing_cycle_start":"2026-12-01","billing_cycle_end":"2026-12-31","total_days":31,"days_used":22,"refundable_days":9,"refund_amount":"8.71"}'
```

```mermaid
flowchart LR
  User["User / Terminal"] --> CLI["CLI.run"]
  CLI --> Calc["RefundCalculator.calculate"]
  Calc --> Fmt["Formatter.format"]
  Fmt --> CLI
```

### Blast Radius

None — greenfield module with no edits to existing files.

<details>
<summary>Agent Guardrails: Detailed Schemas, Templates & File Layouts (Not Required for Human Review)</summary>

```text
# Proposed file layout
bin/prorate                         # Executable Ruby entry point (#!/usr/bin/env ruby)
lib/refund_proration/calculator.rb  # RefundBreakdown Data/Struct + RefundCalculator
lib/refund_proration/formatter.rb   # Formatter (text and compact JSON)
lib/refund_proration/cli.rb         # CLI.run (OptionParser + exit codes)
test/calculator_test.rb             # Minitest unit tests (stdlib)
test/cli_test.rb                    # Minitest CLI integration tests (stdout/stderr/exit code)

# RefundBreakdown fields (exact order and types)
billing_cycle_start : String  # "YYYY-MM-DD", 1st of cancellation month
billing_cycle_end   : String  # "YYYY-MM-DD", last day of cancellation month
total_days          : Integer # 28, 29, 30, or 31
days_used           : Integer # 1..total_days (cancellation_date.day)
refundable_days     : Integer # 0..(total_days - 1) (total_days - days_used)
refund_cents        : Integer # exact non-negative integer cents after half-up rounding

# Arithmetic detail (exact integer cents — zero floats, no BigDecimal needed)
# price_cents  = dollars * 100 + cents  # parsed from /\A(\d+)(?:\.(\d{1,2}))?\z/
# numerator    = price_cents * refundable_days
# refund_cents = (2 * numerator + total_days) / (2 * total_days)  # exact half-up for numerator >= 0
# Format dollars: format("%d.%02d", refund_cents / 100, refund_cents % 100)
```

</details>

## Rules & Edge Cases

### Core Rules

- **Natural calendar month only:** Every cycle runs from the 1st to the last day of the calendar month containing the cancellation date, automatically handling 28, 29, 30, and 31 days including leap years.
- **Cancellation day counts as used:** The cancellation date is inclusive, so `days_used` equals the day of the month and `refundable_days` equals `total_days - days_used`.
- **Exact decimal math rounded once:** Calculate `price * refundable_days / total_days` with decimal arithmetic (never binary floating-point) and round only once at the end to 2 decimal places using half-up rounding.
- **Single clear error on failure:** When inputs are invalid, write one line starting with `Error: ` to `stderr`, keep `stdout` empty, and exit with status `1`.

### Product Edge Cases

| Scenario / Condition | Expected Behavior |
| --- | --- |
| Monthly price is `0` or `0.00` | Accepted as valid; prints full cycle breakdown with refund `0.00`. |
| Monthly price has more than 2 decimal places (e.g., `29.995`) | Rejected with exit code `1` and an error message on `stderr`. |
| Cancellation date is on a leap-year February (e.g., `2024-02-15`) | Uses 29 total days: 15 days used, 14 refundable days. |
| Cancellation date is in a different month from today's clock | Accepted for testing; uses the passed date's own calendar month as the billing cycle. |
| Cancellation date is the 1st of the month (e.g., `2026-12-01`) | Counts 1 day used and `total_days - 1` refundable days (30 for December). |

<details>
<summary>Agent Guardrails: Technical-Defensive Edge Cases & Test Checklist (Not Required for Human Review)</summary>

- [ ] Missing `--price` flag (or missing value for `--price` / `--date`) fails fast with exit code `1`, empty `stdout`, and a clear usage/error message on `stderr`.
- [ ] Unexpected positional arguments fail fast with exit code `1`.
- [ ] Unknown CLI flags (e.g., `--foo`) fail fast with exit code `1` instead of being silently ignored.
- [ ] Non-numeric price strings (`abc`, `""`, `NaN`, `Infinity`, `1e2`, `29.99.0`, `$29.99`) fail fast with exit code `1`.
- [ ] Negative prices (`-0.01`, `-10`) fail fast with exit code `1`.
- [ ] Invalid calendar dates (`2026-02-29`, `2026-02-30`, `2026-13-01`, `22-12-2026`, `2026/12/22`, `2026-12-22T10:00:00`) fail fast with strict `/\A\d{4}-\d{2}-\d{2}\z/` match plus `Date.iso8601`.
- [ ] Half-up tie-breaking test: verify an exact `.xx5` intermediate result rounds up to `.x(x+1)` (e.g., `price=0.05`, `refundable_days=1`, `total_days=2` → `0.03`).
- [ ] Floating-point regression test: verify values like `29.99` on `2026-12-22` (`29.99 * 9 / 31 = 8.706774...` → `"8.71"`) and `10.00` on `2026-12-10` (`10.00 * 21 / 31 = 6.774193...` → `"6.77"`) match exact decimal math.
- [ ] Pure stdlib check: requires only `date`, `json`, `optparse` (and `minitest/autorun` for tests).

</details>

## Assumptions & Trade-offs

### Assumptions

| Assumption (Defaulted To) | Alternative Considered | Impact if Wrong |
| --- | --- | --- |
| Omitted `--date` defaults to the machine's local `Date.today` | UTC date (`Time.now.utc.to_date`) | Cancelling near midnight in a non-UTC timezone could shift the billing day by 1. |
| Monthly price allows at most 2 decimal places (converted to integer cents) | Allowing arbitrary decimal precision with `BigDecimal` | Prices like `29.995` would be rejected even if a caller uses sub-cent pricing. |
| JSON uses snake_case field names (`billing_cycle_start`, `billing_cycle_end`, `total_days`, `days_used`, `refundable_days`, `refund_amount`) | Nested `billing_cycle: { start, end }` object | Downstream JSON consumers would fail to look up the expected keys. |

### Irreversible Trade-offs

| Decision | Chosen | Alternative | Rationale / Cost |
| --- | --- | --- | --- |
| Public CLI & JSON contract | Named flags (`--price`, `--date`, `--json`) + flat JSON object with `refund_amount` as a 2-decimal string (`"8.71"`) | Positional args and/or integer cents in JSON (`refund_amount_cents: 871`) | Named flags make tests and calls self-documenting; string dollars match terminal output and avoid float drift in JSON parsers. Changing the contract later breaks scripts. |

<details>
<summary>Agent Guardrails: Reversible / Local Implementation Choices (Not Required for Human Review)</summary>

- Internal module layout (`bin/prorate` + `lib/refund_proration/{calculator,formatter,cli}.rb`) can be reorganized freely without changing CLI behavior.
- Exact whitespace padding in the human-readable terminal table can be adjusted as long as all five fields remain clearly labeled and readable.
- Use integer cents math + `Date` + `OptionParser` + `JSON` from Ruby stdlib; `minitest` for automated tests.

</details>
