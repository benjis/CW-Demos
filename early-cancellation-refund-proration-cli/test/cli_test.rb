require "minitest/autorun"
require "date"
require "json"
require "open3"
require "stringio"
require_relative "../lib/refund_proration/cli"

class CliTest < Minitest::Test
  BIN_PATH = File.expand_path("../bin/prorate", __dir__)

  def test_happy_path_human_readable_output
    stdout = StringIO.new
    stderr = StringIO.new
    exit_code = CLI.run(
      ["--price", "29.99", "--date", "2026-12-22"],
      stdout: stdout,
      stderr: stderr,
      today: Date.new(2026, 12, 22)
    )

    assert_equal 0, exit_code
    assert_equal "", stderr.string
    expected = <<~TEXT
      Billing Cycle:   2026-12-01 to 2026-12-31
      Total Days:      31
      Days Used:       22
      Refundable Days: 9
      Refund Amount:   8.71
    TEXT
    assert_equal expected, stdout.string
  end

  def test_happy_path_json_output
    stdout = StringIO.new
    stderr = StringIO.new
    exit_code = CLI.run(
      ["--price", "29.99", "--date", "2026-12-22", "--json"],
      stdout: stdout,
      stderr: stderr,
      today: Date.new(2026, 12, 22)
    )

    assert_equal 0, exit_code
    assert_equal "", stderr.string
    expected_json = '{"billing_cycle_start":"2026-12-01","billing_cycle_end":"2026-12-31","total_days":31,"days_used":22,"refundable_days":9,"refund_amount":"8.71"}'
    assert_equal "#{expected_json}\n", stdout.string
  end

  def test_omitted_date_defaults_to_today
    stdout = StringIO.new
    stderr = StringIO.new
    exit_code = CLI.run(
      ["--price", "29.99", "--json"],
      stdout: stdout,
      stderr: stderr,
      today: Date.new(2026, 12, 22)
    )

    assert_equal 0, exit_code
    assert_equal "", stderr.string
    parsed = JSON.parse(stdout.string)
    assert_equal "2026-12-01", parsed["billing_cycle_start"]
    assert_equal "2026-12-31", parsed["billing_cycle_end"]
    assert_equal 22, parsed["days_used"]
    assert_equal 9, parsed["refundable_days"]
    assert_equal "8.71", parsed["refund_amount"]
  end

  def test_last_day_of_month_returns_zero_refund
    stdout = StringIO.new
    stderr = StringIO.new
    exit_code = CLI.run(
      ["--price", "29.99", "--date", "2026-12-31"],
      stdout: stdout,
      stderr: stderr,
      today: Date.new(2026, 12, 31)
    )

    assert_equal 0, exit_code
    assert_equal "", stderr.string
    expected = <<~TEXT
      Billing Cycle:   2026-12-01 to 2026-12-31
      Total Days:      31
      Days Used:       31
      Refundable Days: 0
      Refund Amount:   0.00
    TEXT
    assert_equal expected, stdout.string
  end

  def test_negative_price_fails_with_error_on_stderr
    stdout = StringIO.new
    stderr = StringIO.new
    exit_code = CLI.run(
      ["--price", "-10.00", "--date", "2026-12-22"],
      stdout: stdout,
      stderr: stderr,
      today: Date.new(2026, 12, 22)
    )

    assert_equal 1, exit_code
    assert_equal "", stdout.string
    assert_equal 1, stderr.string.lines.length
    assert stderr.string.start_with?("Error: ")
    assert_includes stderr.string, "-10.00"
  end

  def test_invalid_date_fails_with_error_on_stderr
    stdout = StringIO.new
    stderr = StringIO.new
    exit_code = CLI.run(
      ["--price", "29.99", "--date", "2026-02-30"],
      stdout: stdout,
      stderr: stderr,
      today: Date.new(2026, 12, 22)
    )

    assert_equal 1, exit_code
    assert_equal "", stdout.string
    assert_equal 1, stderr.string.lines.length
    assert stderr.string.start_with?("Error: ")
    assert_includes stderr.string, "2026-02-30"
  end

  def test_missing_price_flag_fails
    stdout = StringIO.new
    stderr = StringIO.new
    exit_code = CLI.run(
      ["--date", "2026-12-22"],
      stdout: stdout,
      stderr: stderr,
      today: Date.new(2026, 12, 22)
    )

    assert_equal 1, exit_code
    assert_equal "", stdout.string
    assert_equal 1, stderr.string.lines.length
    assert stderr.string.start_with?("Error: ")
  end

  def test_missing_value_for_price_flag_fails
    stdout = StringIO.new
    stderr = StringIO.new
    exit_code = CLI.run(
      ["--price"],
      stdout: stdout,
      stderr: stderr,
      today: Date.new(2026, 12, 22)
    )

    assert_equal 1, exit_code
    assert_equal "", stdout.string
    assert_equal 1, stderr.string.lines.length
    assert stderr.string.start_with?("Error: ")
  end

  def test_missing_value_for_date_flag_fails
    stdout = StringIO.new
    stderr = StringIO.new
    exit_code = CLI.run(
      ["--price", "29.99", "--date"],
      stdout: stdout,
      stderr: stderr,
      today: Date.new(2026, 12, 22)
    )

    assert_equal 1, exit_code
    assert_equal "", stdout.string
    assert_equal 1, stderr.string.lines.length
    assert stderr.string.start_with?("Error: ")
  end

  def test_unknown_flag_fails
    stdout = StringIO.new
    stderr = StringIO.new
    exit_code = CLI.run(
      ["--price", "29.99", "--foo"],
      stdout: stdout,
      stderr: stderr,
      today: Date.new(2026, 12, 22)
    )

    assert_equal 1, exit_code
    assert_equal "", stdout.string
    assert_equal 1, stderr.string.lines.length
    assert stderr.string.start_with?("Error: ")
  end

  def test_unexpected_positional_arguments_fail
    stdout = StringIO.new
    stderr = StringIO.new
    exit_code = CLI.run(
      ["--price", "29.99", "extra"],
      stdout: stdout,
      stderr: stderr,
      today: Date.new(2026, 12, 22)
    )

    assert_equal 1, exit_code
    assert_equal "", stdout.string
    assert_equal 1, stderr.string.lines.length
    assert stderr.string.start_with?("Error: ")
  end

  def test_executable_entrypoint_happy_path_and_error
    stdout_text, stderr_text, status = Open3.capture3("ruby", BIN_PATH, "--price", "29.99", "--date", "2026-12-22", "--json")
    assert_equal 0, status.exitstatus
    assert_equal "", stderr_text
    assert_equal '{"billing_cycle_start":"2026-12-01","billing_cycle_end":"2026-12-31","total_days":31,"days_used":22,"refundable_days":9,"refund_amount":"8.71"}' + "\n", stdout_text

    error_stdout, error_stderr, error_status = Open3.capture3("ruby", BIN_PATH, "--price", "abc")
    assert_equal 1, error_status.exitstatus
    assert_equal "", error_stdout
    assert_equal 1, error_stderr.lines.length
    assert error_stderr.start_with?("Error: ")
  end
end
