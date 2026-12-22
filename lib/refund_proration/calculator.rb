require "date"

RefundBreakdown = Struct.new(
  :billing_cycle_start,
  :billing_cycle_end,
  :total_days,
  :days_used,
  :refundable_days,
  :refund_cents,
  keyword_init: true
)

class RefundCalculator
  PRICE_PATTERN = /\A(\d+)(?:\.(\d{1,2}))?\z/
  DATE_PATTERN = /\A\d{4}-\d{2}-\d{2}\z/
  CENTS_PER_DOLLAR = 100
  FIRST_DAY_OF_MONTH = 1
  LAST_DAY_OF_MONTH = -1
  HALF_UP_MULTIPLIER = 2
  ISO_DATE_FORMAT = "%Y-%m-%d"

  def self.calculate(price_str, date_str = nil, today: Date.today)
    price_cents = parse_price_cents(price_str)
    cancellation_date = parse_cancellation_date(date_str, today)
    cycle_start = Date.new(cancellation_date.year, cancellation_date.month, FIRST_DAY_OF_MONTH)
    cycle_end = Date.new(cancellation_date.year, cancellation_date.month, LAST_DAY_OF_MONTH)
    total_days = cycle_end.day
    days_used = cancellation_date.day
    refundable_days = total_days - days_used
    refund_cents = calculate_half_up_refund_cents(price_cents, refundable_days, total_days)

    breakdown = RefundBreakdown.new(
      billing_cycle_start: cycle_start.strftime(ISO_DATE_FORMAT),
      billing_cycle_end: cycle_end.strftime(ISO_DATE_FORMAT),
      total_days: total_days,
      days_used: days_used,
      refundable_days: refundable_days,
      refund_cents: refund_cents
    )
    return breakdown
  end

  def self.parse_price_cents(price_str)
    if price_str.is_a?(String) == false
      raise ArgumentError, "price must be a non-negative decimal number with at most 2 decimal places (got #{price_str.inspect})."
    end

    match_data = PRICE_PATTERN.match(price_str)
    if match_data == nil
      raise ArgumentError, "price must be a non-negative decimal number with at most 2 decimal places (got \"#{price_str}\")."
    end

    dollars = match_data[1].to_i
    fraction_text = match_data[2]
    if fraction_text == nil
      cents = 0
    elsif fraction_text.length == 1
      cents = fraction_text.to_i * 10
    else
      cents = fraction_text.to_i
    end

    price_cents = (dollars * CENTS_PER_DOLLAR) + cents
    return price_cents
  end

  def self.parse_cancellation_date(date_str, today)
    if date_str == nil
      return today
    end

    if date_str.is_a?(String) == false
      raise ArgumentError, "invalid cancellation date (expected YYYY-MM-DD, got #{date_str.inspect})."
    end

    is_matching_format = DATE_PATTERN.match?(date_str)
    if is_matching_format == false
      raise ArgumentError, "invalid cancellation date (expected YYYY-MM-DD, got \"#{date_str}\")."
    end

    begin
      parsed_date = Date.iso8601(date_str)
      return parsed_date
    rescue Date::Error
      raise ArgumentError, "invalid cancellation date (expected YYYY-MM-DD, got \"#{date_str}\")."
    end
  end

  def self.calculate_half_up_refund_cents(price_cents, refundable_days, total_days)
    numerator = price_cents * refundable_days
    rounded_numerator = (HALF_UP_MULTIPLIER * numerator) + total_days
    denominator = HALF_UP_MULTIPLIER * total_days
    refund_cents = rounded_numerator / denominator
    return refund_cents
  end
end
