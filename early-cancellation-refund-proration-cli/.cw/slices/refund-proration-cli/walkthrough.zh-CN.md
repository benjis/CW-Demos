# 代码导读：按月预付费订阅提前取消退款折算 CLI（`refund-proration-cli`）

> **上下文信息：** 已通过 `load_context.mjs` 验证（`status: "completed"`，`source_commit: 91d7d9965bc5c476d58b7c5823d81202d51f8108`，`head_commit: 91d7d9965bc5c476d58b7c5823d81202d51f8108`，`drifted: false`）。

## L1 — 跨文件执行主干（Execution Spine）

```text
bin/prorate                                              [bin/prorate:5]
  └─ CLI.run(argv, stdout:, stderr:, today:)             [lib/refund_proration/cli.rb:11]
       ├─ CLI.build_option_parser(options)               [lib/refund_proration/cli.rb:43]
       │    └─ parser.parse!(arguments_copy)             → 填充 { price, date, json } 或抛出 OptionParser::ParseError
       ├─ 参数校验：多余位置参数 & 缺失 --price            [lib/refund_proration/cli.rb:24-30] → 非法调用抛出 ArgumentError
       ├─ RefundCalculator.calculate(price, date, today:) [lib/refund_proration/calculator.rb:22]
       │    ├─ RefundCalculator.parse_price_cents        [lib/refund_proration/calculator.rb:43] → 返回整数分或抛出 ArgumentError
       │    ├─ RefundCalculator.parse_cancellation_date  [lib/refund_proration/calculator.rb:68] → 返回 Date 或抛出 ArgumentError
       │    ├─ 自然月周期计算（1 号至当月最后一天）         [lib/refund_proration/calculator.rb:25-29] → 计算 total_days、days_used、refundable_days
       │    └─ RefundCalculator.calculate_half_up_refund_cents [lib/refund_proration/calculator.rb:90] → 精确 half-up 整数分计算
       │         └─ 返回 RefundBreakdown 结构体
       ├─ Formatter.format(breakdown, json:)             [lib/refund_proration/formatter.rb:7]
       │    └─ Formatter.format_cents_as_dollars(cents)  [lib/refund_proration/formatter.rb:34] → "8.71"（始终保留两位小数）
       │         └─ 返回紧凑 JSON 字符串或 5 行终端可读文本
       └─ 捕获 OptionParser::ParseError / ArgumentError  [lib/refund_proration/cli.rb:36-40] → stderr 输出单行 "Error: ..."，stdout 为空，退出码 1
```

## 意外变更与微决策透视

- **影响范围（Blast Radius）：** 业务代码干净。新增了 [design.md](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/.cw/slices/refund-proration-cli/design.md) 中约定的 6 个全新文件（`bin/prorate`、`lib/refund_proration/{cli,calculator,formatter}.rb`、`test/{calculator,cli}_test.rb`）。此外，`changed_files` 中还包含清理提交 `91d7d99` 新增的 `.gitignore` 以及取消 Git 跟踪的 18 个 `.agents/` 路径；未修改任何已有业务文件。
- **结构差异与自主微决策（Structural Delta）：**
  1. `CLI.run` 在输出 `stderr` 前将错误消息中的 `\r\n` 替换为空格（`error.message.tr("\r\n", " ").strip`），确保即使异常输入含换行符也能保持单行错误输出。
  2. 解析、舍入和金额格式化被组织为扁平的类方法（`parse_price_cents`、`parse_cancellation_date`、`calculate_half_up_refund_cents`、`format_cents_as_dollars`），遵循自顶向下的阅读顺序。

## L2 — 关键数据转换精读

### 1. CLI 参数解析与单行错误边界（[cli.rb](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/lib/refund_proration/cli.rb#L11-L41)）

```ruby
  def self.run(argv, stdout: $stdout, stderr: $stderr, today: Date.today)
    arguments_copy = argv.dup
    # ↳ ["--price", "29.99", "--date", "2026-12-22", "--json"] → 复制独立数组，避免原地修改调用方的 ARGV
    options = {
      price: nil,
      date: nil,
      json: false
    }

    parser = build_option_parser(options)

    begin
      parser.parse!(arguments_copy)
      # ↳ arguments_copy 变为 []；options 变为 { price: "29.99", date: "2026-12-22", json: true }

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

- **反事实检查（删掉会坏什么）：**
  - 删掉 `argv.dup` 后，`parser.parse!` 会原地修改调用方传入的参数数组。
  - 删掉 `if arguments_copy.length > 0` 后，多余位置参数（如 `ruby bin/prorate --price 29.99 extra`）会被静默忽略。
  - 删掉 `.tr("\r\n", " ")` 后，输入中携带换行符时可能破坏 `stderr` 单行错误契约。

### 2. 严格月费解析为整数分（[calculator.rb](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/lib/refund_proration/calculator.rb#L43-L66)）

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
      # ↳ "5" → 50 分（而非 5 分）
    else
      cents = fraction_text.to_i
      # ↳ "99" → 99 分
    end

    price_cents = (dollars * CENTS_PER_DOLLAR) + cents
    # ↳ "29.99" → 2999；"10.5" → 1050；"0" → 0
    return price_cents
  end
```

- **反事实检查（删掉会坏什么）：**
  - 若将 `\A...\z` 写成 `^...$`，带尾部换行的非法输入 `"29.99\n"` 会绕过校验。
  - 若删掉 `fraction_text.length == 1` 分支，`"10.5"` 会被错误解析为 `1005` 分（`10.05`）而不是 `1050` 分（`10.50`）。

### 3. 纯整数分精确 Half-Up 舍入（[calculator.rb](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/lib/refund_proration/calculator.rb#L90-L95)）

```ruby
  def self.calculate_half_up_refund_cents(price_cents, refundable_days, total_days)
    numerator = price_cents * refundable_days
    # ↳ 2999 * 9 = 26991（半数进位用例：5 * 14 = 70）
    rounded_numerator = (HALF_UP_MULTIPLIER * numerator) + total_days
    # ↳ (2 * 26991) + 31 = 54013（半数进位用例：(2 * 70) + 28 = 168）
    denominator = HALF_UP_MULTIPLIER * total_days
    # ↳ 2 * 31 = 62（半数进位用例：2 * 28 = 56）
    refund_cents = rounded_numerator / denominator
    # ↳ 54013 / 62 = 871 分 → "8.71"（半数进位用例：168 / 56 = 3 分 → "0.03"）
    return refund_cents
  end
```

- **原理说明：** 设 `numerator / total_days` 的余数为 `r`，当 `2 * r >= total_days` 时恰好需要向上进 1。因此在 `2 * numerator` 上先加 `total_days` 再整除 `2 * total_days`，即可在非负整数范围内实现零浮点、精确的 half-up 四舍五入。
- **反事实检查：** 若改用浮点数 `(price_cents * refundable_days / total_days.to_f).round`，在恰好为 `.5` 的边界值上存在二进制浮点表示误差风险。

### 4. 输出格式化边界（[formatter.rb](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/lib/refund_proration/formatter.rb#L7-L39)）

```ruby
  def self.format(breakdown, json: false)
    refund_amount = format_cents_as_dollars(breakdown.refund_cents)
    # ↳ 871 → "8.71"；0 → "0.00"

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

- **反事实检查：** 若 `format_cents_as_dollars` 将 `"%d.%02d"` 误写为 `"%d.%d"`，`5` 分会被格式化为 `"0.5"`，`0` 分会被格式化为 `"0.0"`，丢失前导零/末尾零。

## 可继续深入的入口（Step Into）

- `RefundCalculator.parse_cancellation_date`（[calculator.rb:68](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/lib/refund_proration/calculator.rb#L68)）—— 严格 ISO 格式正则与 `Date.iso8601` 闰年/合法日历日校验（如 `"2026-02-29"` 与 `"2024-02-15"`）。
- `CLI.build_option_parser`（[cli.rb:43](file:///Users/benjis/Sources/CW-Demos/early-cancellation-refund-proration-cli/lib/refund_proration/cli.rb#L43)）—— Ruby `OptionParser` 如何处理 `--price -10.00`、缺失参数值以及未知选项 `--foo`。
- `test/cli_test.rb`（`test_executable_entrypoint_happy_path_and_error`）—— 通过 `Open3.capture3` 端到端验证可执行脚本 `bin/prorate` 的退出码、`stdout` 与 `stderr`。
