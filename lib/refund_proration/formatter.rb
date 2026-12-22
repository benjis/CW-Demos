require "json"

class Formatter
  CENTS_PER_DOLLAR = 100
  DOLLAR_FORMAT = "%d.%02d"

  def self.format(breakdown, json: false)
    refund_amount = format_cents_as_dollars(breakdown.refund_cents)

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

  def self.format_cents_as_dollars(cents)
    dollars = cents / CENTS_PER_DOLLAR
    remaining_cents = cents % CENTS_PER_DOLLAR
    formatted_amount = Kernel.format(DOLLAR_FORMAT, dollars, remaining_cents)
    return formatted_amount
  end
end
