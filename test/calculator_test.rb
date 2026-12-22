require "minitest/autorun"
require "date"
require_relative "../lib/refund_proration/calculator"
require_relative "../lib/refund_proration/formatter"

class CalculatorTest < Minitest::Test
  def test_december_first_day_cancellation
    breakdown = RefundCalculator.calculate("29.99", "2026-12-01", today: Date.new(2026, 12, 1))

    assert_equal "2026-12-01", breakdown.billing_cycle_start
    assert_equal "2026-12-31", breakdown.billing_cycle_end
    assert_equal 31, breakdown.total_days
    assert_equal 1, breakdown.days_used
    assert_equal 30, breakdown.refundable_days
    assert_equal 2902, breakdown.refund_cents
  end

  def test_december_mid_month_floating_point_regression
    breakdown = RefundCalculator.calculate("29.99", "2026-12-22", today: Date.new(2026, 12, 22))
    assert_equal 871, breakdown.refund_cents

    second_breakdown = RefundCalculator.calculate("10.00", "2026-12-10", today: Date.new(2026, 12, 10))
    assert_equal 677, second_breakdown.refund_cents
  end

  def test_december_last_day_cancellation
    breakdown = RefundCalculator.calculate("29.99", "2026-12-31", today: Date.new(2026, 12, 31))

    assert_equal 31, breakdown.total_days
    assert_equal 31, breakdown.days_used
    assert_equal 0, breakdown.refundable_days
    assert_equal 0, breakdown.refund_cents
  end

  def test_leap_year_february_uses_29_days
    breakdown = RefundCalculator.calculate("29.00", "2024-02-15", today: Date.new(2026, 12, 22))

    assert_equal "2024-02-01", breakdown.billing_cycle_start
    assert_equal "2024-02-29", breakdown.billing_cycle_end
    assert_equal 29, breakdown.total_days
    assert_equal 15, breakdown.days_used
    assert_equal 14, breakdown.refundable_days
    assert_equal 1400, breakdown.refund_cents
  end

  def test_half_up_tie_breaking_rounds_up
    breakdown = RefundCalculator.calculate("0.05", "2026-02-14", today: Date.new(2026, 2, 14))

    assert_equal 28, breakdown.total_days
    assert_equal 14, breakdown.days_used
    assert_equal 14, breakdown.refundable_days
    assert_equal 3, breakdown.refund_cents
  end

  def test_zero_price_is_valid
    zero_int = RefundCalculator.calculate("0", "2026-12-10", today: Date.new(2026, 12, 10))
    assert_equal 0, zero_int.refund_cents

    zero_decimal = RefundCalculator.calculate("0.00", "2026-12-10", today: Date.new(2026, 12, 10))
    assert_equal 0, zero_decimal.refund_cents
  end

  def test_different_month_from_today_uses_passed_date_month
    breakdown = RefundCalculator.calculate("30.00", "2025-04-10", today: Date.new(2026, 12, 22))

    assert_equal "2025-04-01", breakdown.billing_cycle_start
    assert_equal "2025-04-30", breakdown.billing_cycle_end
    assert_equal 30, breakdown.total_days
    assert_equal 10, breakdown.days_used
    assert_equal 20, breakdown.refundable_days
    assert_equal 2000, breakdown.refund_cents
  end

  def test_omitted_date_uses_provided_today
    breakdown = RefundCalculator.calculate("30.00", nil, today: Date.new(2026, 11, 10))

    assert_equal "2026-11-01", breakdown.billing_cycle_start
    assert_equal "2026-11-30", breakdown.billing_cycle_end
    assert_equal 30, breakdown.total_days
    assert_equal 10, breakdown.days_used
    assert_equal 20, breakdown.refundable_days
    assert_equal 2000, breakdown.refund_cents
  end

  def test_single_decimal_price_parses_to_cents
    breakdown = RefundCalculator.calculate("10.5", "2026-04-15", today: Date.new(2026, 4, 15))
    assert_equal 525, breakdown.refund_cents
  end

  def test_invalid_prices_raise_argument_error
    invalid_prices = ["", "abc", "NaN", "Infinity", "1e2", "29.99.0", "$29.99", "-0.01", "-10", "29.995"]
    invalid_prices.each do |invalid_price|
      error = assert_raises(ArgumentError) do
        RefundCalculator.calculate(invalid_price, "2026-12-22", today: Date.new(2026, 12, 22))
      end
      assert_equal 1, error.message.lines.length
    end
  end

  def test_invalid_dates_raise_argument_error
    invalid_dates = ["2026-02-29", "2026-02-30", "2026-13-01", "22-12-2026", "2026/12/22", "2026-12-22T10:00:00", ""]
    invalid_dates.each do |invalid_date|
      error = assert_raises(ArgumentError) do
        RefundCalculator.calculate("29.99", invalid_date, today: Date.new(2026, 12, 22))
      end
      assert_equal 1, error.message.lines.length
    end
  end

  def test_formatter_formats_text_and_json
    breakdown = RefundBreakdown.new(
      billing_cycle_start: "2026-12-01",
      billing_cycle_end: "2026-12-31",
      total_days: 31,
      days_used: 22,
      refundable_days: 9,
      refund_cents: 871
    )

    text_output = Formatter.format(breakdown, json: false)
    expected_text = <<~TEXT.chomp
      Billing Cycle:   2026-12-01 to 2026-12-31
      Total Days:      31
      Days Used:       22
      Refundable Days: 9
      Refund Amount:   8.71
    TEXT
    assert_equal expected_text, text_output

    json_output = Formatter.format(breakdown, json: true)
    expected_json = '{"billing_cycle_start":"2026-12-01","billing_cycle_end":"2026-12-31","total_days":31,"days_used":22,"refundable_days":9,"refund_amount":"8.71"}'
    assert_equal expected_json, json_output
  end
end
