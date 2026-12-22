# Early Cancellation Refund Proration CLI

## Scope
Build a minimal, local Ruby CLI tool that calculates the prorated refund when a customer cancels a monthly prepaid subscription early.

- **Inputs:**
  - Monthly subscription price (required, e.g., `29.99`)
  - Cancellation date (optional, `YYYY-MM-DD`; defaults to today if omitted, and can be explicitly passed for testing)
  - Output format flag (optional `--json` for machine-readable output)
- **Outputs:**
  - Print a clear, human-readable refund breakdown in the terminal: billing cycle (`start` to `end`), total days in the month, days used, remaining refundable days, and the final refund amount.
  - When `--json` is passed, print the same fields as compact JSON.
- **Tech Stack:**
  - **Ruby** (pure local CLI using Ruby standard library only; zero external gems or API dependencies).

## Business Rules
- **Natural Calendar Month Only:** Every subscription runs strictly from the **1st** to the **last day** of the calendar month containing the cancellation date (automatically handling 28, 29, 30, or 31 days, including leap years). Customers can only cancel within their current billing month.
- **Cancellation Day Counts as Used (Inclusive):** Service continues until midnight at the end of the cancellation day, so the cancellation date always counts as a **used** day.
  - Example 1: Cancelling on `2026-12-01` (31-day month) → 1 day used, 30 refundable days.
  - Example 2: Cancelling on `2026-12-22` (31-day month) → 22 days used, 9 refundable days.
  - Example 3: Cancelling on `2026-12-31` (last day of the month) → 31 days used, 0 refundable days, refund `0.00`.
- **Exact Money Math:** Never use binary floating-point math. Calculate `price * refundable_days / total_days` with exact decimal arithmetic, and round once at the end to 2 decimal places (half-up).
- **Error Handling:** Invalid prices (negative, non-numeric) or invalid dates exit with code `1` and print a single clear error message to `stderr` (with empty `stdout`).

## Out of Scope (Non-Goals)
- No custom billing cycle days (BCD) or end-of-month (EOM) anniversary rules
- No plan upgrades or downgrades
- No coupons, discounts, or account credits
- No taxes
- No multi-currency support
- No multi-month or annual billing cycles
