# Walkthrough: Early Cancellation Refund Proration CLI (`refund-proration-cli`)

> **Context:** Verified via `load_context.mjs` (`status: "completed"`, `source_commit: 91d7d9965bc5c476d58b7c5823d81202d51f8108`, `head_commit: 91d7d9965bc5c476d58b7c5823d81202d51f8108`, `drifted: false`).

## L1 — Cross-File Execution Spine

```text
bin/prorate                                              [bin/prorate:5]
  └─ CLI.run(argv, stdout:, stderr:, today:)             [lib/refund_proration/cli.rb:11]
       ├─ CLI.build_option_parser(options)               [lib/refund_proration/cli.rb:43]
       │    └─ parser.parse!(arguments_copy)             → populates { price, date, json } or raises OptionParser::ParseError
       ├─ Guard: positional args & missing --price       [lib/refund_proration/cli.rb:24-30] → raises ArgumentError on invalid invocation
       ├─ RefundCalculator.calculate(price, date, today:) [lib/refund_proration/calculator.rb:22]
       │    ├─ RefundCalculator.parse_price_cents        [lib/refund_proration/calculator.rb:43] → integer cents or ArgumentError
       │    ├─ RefundCalculator.parse_cancellation_date  [lib/refund_proration/calculator.rb:68] → Date or ArgumentError
       │    ├─ Cycle math (1st to last day of month)     [lib/refund_proration/calculator.rb:25-29] → total_days, days_used, refundable_days
       │    └─ RefundCalculator.calculate_half_up_refund_cents [lib/refund_proration/calculator.rb:90] → exact half-up integer cents
       │         └─ returns RefundBreakdown Struct
       ├─ Formatter.format(breakdown, json:)             [lib/refund_proration/formatter.rb:7]
       │    └─ Formatter.format_cents_as_dollars(cents)  [lib/refund_proration/formatter.rb:34] → "8.71" (always 2 decimals)
       │         └─ returns compact JSON string or 5-line terminal text
       └─ Rescue OptionParser::ParseError, ArgumentError [lib/refund_proration/cli.rb:36-40] → single-line "Error: ..." on stderr, empty stdout, exit 1
```

## Unexpected Changes & Micro-Decision Lens

- **Blast Radius**: Clean on business code. The 6 greenfield files specified in [design.md](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/.cw/slices/refund-proration-cli/design.md) were added (`bin/prorate`, `lib/refund_proration/{cli,calculator,formatter}.rb`, `test/{calculator,cli}_test.rb`). Outside those 6 files, `changed_files` also lists `.gitignore` and the 18 untracked `.agents/` paths from the repo cleanup commit `91d7d99`. No existing business files were edited.
- **Structural Delta / Autonomous Decisions**:
  1. `CLI.run` replaces `\r\n` with spaces in rescued error messages (`error.message.tr("\r\n", " ").strip`), guaranteeing single-line `stderr` output even if a malformed input contains newlines.
  2. Parsing, rounding, and dollar-formatting logic are organized as flat class methods (`parse_price_cents`, `parse_cancellation_date`, `calculate_half_up_refund_cents`, `format_cents_as_dollars`) in top-down reading order.

## L2 — Key Data-Transformation Drill-Downs

### 1. CLI Parsing & Single-Line Error Boundary ([cli.rb](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/lib/refund_proration/cli.rb#L11-L41))

```ruby
  def self.run(argv, stdout: $stdout, stderr: $stderr, today: Date.today)
    arguments_copy = argv.dup
    # ↳ ["--price", "29.99", "--date", "2026-12-22", "--json"] → independent copy so caller's ARGV is never mutated
    options = {
      price: nil,
      date: nil,
      json: false
    }

    parser = build_option_parser(options)

    begin
      parser.parse!(arguments_copy)
      # ↳ arguments_copy becomes []; options becomes { price: "29.99", date: "2026-12-22", json: true }

      if arguments_copy.length > 0
        raise ArgumentError, "unexpected positional arguments: #{arguments_copy.join(" ")}."
      end

      if options[:price] == nil
        raise ArgumentError, "missing required --price flag."
      end

      breakdown = RefundCalculator.calculate(options[:price], options[:date], today: today)
      # ↳ RefundBreakdown(billing_cycle_start: "2026-12-01", billing_cycle_end: "2026-12-31", total_days: 31, days_used: 22, refundable_days: 9, refund_cents: 871)
      output = Formatter.format(breakdown, json: options[:json])
      # ↳ '{"billing_cycle_start":"2026-12-01","billing_cycle_end":"2026-12-31","total_days":31,"days_used":22,"refundable_days":9,"refund_amount":"8.71"}'
      stdout.puts(output)
      return EXIT_SUCCESS
    rescue OptionParser::ParseError, ArgumentError => error
      single_line_message = error.message.tr("\r\n", " ").strip
      stderr.puts("#{ERROR_PREFIX}#{single_line_message}")
      return EXIT_FAILURE
    end
  end
```

- **Counterfactuals**:
  - Deleting `argv.dup` mutates the caller's array in place when `parser.parse!` strips recognized flags.
  - Deleting `if arguments_copy.length > 0` silently ignores stray positional arguments like `ruby bin/prorate --price 29.99 extra`.
  - Deleting `.tr("\r\n", " ")` allows embedded newlines in error messages to violate the single-line `stderr` contract.

### 2. Strict Price Parsing to Integer Cents ([calculator.rb](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/lib/refund_proration/calculator.rb#L43-L66))

```ruby
  PRICE_PATTERN = /\A(\d+)(?:\.(\d{1,2}))?\z/

  def self.parse_price_cents(price_str)
    if price_str.is_a?(String) == false
      raise ArgumentError, "price must be a non-negative decimal number with at most 2 decimal places (got #{price_str.inspect})."
    end

    match_data = PRICE_PATTERN.match(price_str)
    # ↳ "29.99" → MatchData["29.99", "29", "99"]
    # ↳ "10.5"  → MatchData["10.5", "10", "5"]
    # ↳ "0"     → MatchData["0", "0", nil]
    # ↳ "29.995" / "-10.00" / "$29.99" / "1e2" → nil
    if match_data == nil
      raise ArgumentError, "price must be a non-negative decimal number with at most 2 decimal places (got \"#{price_str}\")."
    end

    dollars = match_data[1].to_i
    fraction_text = match_data[2]
    if fraction_text == nil
      cents = 0
    elsif fraction_text.length == 1
      cents = fraction_text.to_i * 10
      # ↳ "5" → 50 cents (NOT 5 cents)
    else
      cents = fraction_text.to_i
      # ↳ "99" → 99 cents
    end

    price_cents = (dollars * CENTS_PER_DOLLAR) + cents
    # ↳ "29.99" → 2999; "10.5" → 1050; "0" → 0
    return price_cents
  end
```

- **Counterfactuals**:
  - Using `\A...\z` instead of `^...$` blocks trailing-newline bypasses like `"29.99\n"`.
  - Deleting the `fraction_text.length == 1` branch would turn `"10.5"` into `1005` cents (`10.05`) instead of `1050` cents (`10.50`).

### 3. Exact Half-Up Integer Rounding ([calculator.rb](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/lib/refund_proration/calculator.rb#L90-L95))

```ruby
  def self.calculate_half_up_refund_cents(price_cents, refundable_days, total_days)
    numerator = price_cents * refundable_days
    # ↳ 2999 * 9 = 26991 (tie case: 5 * 14 = 70)
    rounded_numerator = (HALF_UP_MULTIPLIER * numerator) + total_days
    # ↳ (2 * 26991) + 31 = 54013 (tie case: (2 * 70) + 28 = 168)
    denominator = HALF_UP_MULTIPLIER * total_days
    # ↳ 2 * 31 = 62 (tie case: 2 * 28 = 56)
    refund_cents = rounded_numerator / denominator
    # ↳ 54013 / 62 = 871 cents → "8.71" (tie case: 168 / 56 = 3 cents → "0.03")
    return refund_cents
  end
```

- **Why this works with zero floats**: Dividing `numerator / total_days` with remainder `r` rounds up when `2 * r >= total_days`. Adding `total_days` to `2 * numerator` before integer-dividing by `2 * total_days` carries `1` into the quotient at exact `.5` ties and above (valid for all non-negative `numerator` and positive `total_days`).
- **Counterfactual**: Replacing this with floating-point `(price_cents * refundable_days / total_days.to_f).round` risks binary representation drift on exact half-way decimals.

### 4. Output Formatting Boundary ([formatter.rb](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/lib/refund_proration/formatter.rb#L7-L39))

```ruby
  def self.format(breakdown, json: false)
    refund_amount = format_cents_as_dollars(breakdown.refund_cents)
    # ↳ 871 → "8.71"; 0 → "0.00"

    if json == true
      payload = {
        billing_cycle_start: breakdown.billing_cycle_start,
        billing_cycle_end: breakdown.billing_cycle_end,
        total_days: breakdown.total_days,
        days_used: breakdown.days_used,
        refundable_days: breakdown.refundable_days,
        refund_amount: refund_amount
      }
      json_output = JSON.generate(payload)
      return json_output
    else
      lines = [
        "Billing Cycle:   #{breakdown.billing_cycle_start} to #{breakdown.billing_cycle_end}",
        "Total Days:      #{breakdown.total_days}",
        "Days Used:       #{breakdown.days_used}",
        "Refundable Days: #{breakdown.refundable_days}",
        "Refund Amount:   #{refund_amount}"
      ]
      text_output = lines.join("\n")
      return text_output
    end
  end
```

- **Counterfactual**: Using `"%d.%d"` instead of `"%d.%02d"` in `format_cents_as_dollars` would format `5` cents as `"0.5"` instead of `"0.05"` and `0` cents as `"0.0"` instead of `"0.00"`.

## Step Into Follow-Ups

- `RefundCalculator.parse_cancellation_date` ([calculator.rb:68](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/lib/refund_proration/calculator.rb#L68)) — strict ISO format regex vs `Date.iso8601` calendar validation (e.g., `"2026-02-29"` vs `"2024-02-15"`).
- `CLI.build_option_parser` ([cli.rb:43](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/lib/refund_proration/cli.rb#L43)) — how Ruby's `OptionParser` handles `--price -10.00`, missing flag values, and unknown flags like `--foo`.
- `test/cli_test.rb` (`test_executable_entrypoint_happy_path_and_error`) — end-to-end subprocess verification using `Open3.capture3` against `bin/prorate`.
