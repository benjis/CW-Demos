# 按月预付费订阅提前取消退款折算 CLI — 构建设计

- **Approved Design**: `revision 1`
- **Source Commit**: `91d7d9965bc5c476d58b7c5823d81202d51f8108`

## Structural Delta

| Status | Area | Detail |
| --- | --- | --- |
| Decision | `CLI.run` 错误输出 | 在写入 `stderr` 前将捕获错误消息中的 `\r\n` 替换为空格，确保即使输入包含换行符也能保证单行错误输出。 |
| Decision | `RefundCalculator` 与 `Formatter` 辅助方法 | 将解析（`parse_price_cents`、`parse_cancellation_date`）、舍入（`calculate_half_up_refund_cents`）和格式化（`format_cents_as_dollars`）保持为扁平的类方法，并按自顶向下的阅读顺序组织。 |

所有对外方法签名、文件路径、数据结构字段和 CLI 契约均与已批准设计（`revision 1`）完全一致。

## Verification & Coverage

| Requirement / Rule | Status | Notes / Gap |
| --- | --- | --- |
| 严格按自然月计费（28/29/30/31 天及闰年） | ✅ Verified | 固定使用取消日期所在自然月的 1 号到最后一天。 |
| 取消当天计为已使用（含当天） | ✅ Verified | 已覆盖当月 1 号、月中和当月最后一天。 |
| 纯整数分精确计算且仅舍入一次（half-up） | ✅ Verified | 零浮点、无 `BigDecimal`；已通过半数进位与浮点回归测试。 |
| 失败时输出单行清晰错误（`Error: ...`、`stdout` 为空、退出码 `1`） | ✅ Verified | 非法金额、日期、未知参数、缺失/多余参数均已验证。 |
| 月费 `0` / `0.00` 合法；超过 2 位小数拒绝 | ✅ Verified | 已验证 `0`/`0.00` 通过以及 `29.995` 被拒绝。 |
| 省略 `--date` 默认使用 `today`；跨月日期允许测试 | ✅ Verified | 使用注入的 `today` 默认值及传入日期所在的自然月。 |
| 可执行 CLI 入口与 `--json` 两位小数字符串金额 | ✅ Verified | 紧凑 JSON 输出 `"8.71"` 字符串，与终端展示一致。 |
| 仅依赖 Ruby 标准库 | ✅ Verified | 仅引用 `date`、`json`、`optparse`（测试使用 `minitest`）。 |

<details>
<summary>Machine-Verified Evidence (Not Required for Human Review)</summary>

- **Test Command**: `ruby -Ilib -e 'Dir["test/*_test.rb"].sort.each { |f| require File.expand_path(f) }'`
- **Result**: `24 runs, 128 assertions, 0 failures, 0 errors, 0 skips` (exit `0`)
- **Independent Verifier Subagent**: `PASS` on `git diff a2b2be3f8c69472abe1642c397360b69eef3234c..HEAD`（无 Test Cheating、无 Scope Creep、无 Silent Regression）
- **Test Files**:
  - `test/calculator_test.rb`: `test_december_first_day_cancellation`, `test_december_mid_month_floating_point_regression`, `test_december_last_day_cancellation`, `test_leap_year_february_uses_29_days`, `test_half_up_tie_breaking_rounds_up`, `test_zero_price_is_valid`, `test_different_month_from_today_uses_passed_date_month`, `test_omitted_date_uses_provided_today`, `test_single_decimal_price_parses_to_cents`, `test_invalid_prices_raise_argument_error`, `test_invalid_dates_raise_argument_error`, `test_formatter_formats_text_and_json`
  - `test/cli_test.rb`: `test_happy_path_human_readable_output`, `test_happy_path_json_output`, `test_omitted_date_defaults_to_today`, `test_last_day_of_month_returns_zero_refund`, `test_negative_price_fails_with_error_on_stderr`, `test_invalid_date_fails_with_error_on_stderr`, `test_missing_price_flag_fails`, `test_missing_value_for_price_flag_fails`, `test_missing_value_for_date_flag_fails`, `test_unknown_flag_fails`, `test_unexpected_positional_arguments_fail`, `test_executable_entrypoint_happy_path_and_error`

</details>

<details>
<summary>Unchanged from Approved Design</summary>

## 目标与范围

本切片交付一个极简的本地 Ruby 命令行工具，用于计算用户在自然月内提前取消按月预付费订阅时的按天折算退款。用户输入月费金额和可选的取消日期，工具会以可读文本或 `--json` 紧凑 JSON 输出退款明细。整个工具仅使用 Ruby 标准库，零外部 gem 和网络依赖。

<details>
<summary>Agent Guardrails: Out of Scope / Non-Goals (Not Required for Human Review)</summary>

- 不实现自定义出账日（BCD）或月末（EOM）周年日规则。
- 不实现套餐升级或降级。
- 不实现优惠券、折扣或账户余额抵扣。
- 不实现税费计算。
- 不实现多币种支持或货币符号/代码输出。
- 不实现跨月或年付计费周期。
- 不引入第三方 Ruby gem、外部 API 调用、配置文件或持久化状态。

</details>

## 用法

```text
# 正常路径（人类可读文本输出：月费 29.99，取消日期 2026-12-22）
$ ruby bin/prorate --price 29.99 --date 2026-12-22
Billing Cycle:   2026-12-01 to 2026-12-31
Total Days:      31
Days Used:       22
Refundable Days: 9
Refund Amount:   8.71

# 正常路径（--json 紧凑 JSON 输出）
$ ruby bin/prorate --price 29.99 --date 2026-12-22 --json
{"billing_cycle_start":"2026-12-01","billing_cycle_end":"2026-12-31","total_days":31,"days_used":22,"refundable_days":9,"refund_amount":"8.71"}

# 正常路径（省略取消日期，默认使用本机今天）
$ ruby bin/prorate --price 29.99

# 正常路径（当月最后一天取消）
$ ruby bin/prorate --price 29.99 --date 2026-12-31
Billing Cycle:   2026-12-01 to 2026-12-31
Total Days:      31
Days Used:       31
Refundable Days: 0
Refund Amount:   0.00

# 失败路径（负数金额 -> 仅写入 stderr，stdout 为空，退出码 1）
$ ruby bin/prorate --price -10.00 --date 2026-12-22
Error: price must be a non-negative decimal number with at most 2 decimal places (got "-10.00").
# exit code: 1, stdout: (empty)

# 失败路径（非法日期 -> 仅写入 stderr，stdout 为空，退出码 1）
$ ruby bin/prorate --price 29.99 --date 2026-02-30
Error: invalid cancellation date (expected YYYY-MM-DD, got "2026-02-30").
# exit code: 1, stdout: (empty)
```

## 架构与数据

```text
CLI.run(argv, stdout:, stderr:, today:)
  职责: 解析具名参数（--price、--date、--json），调用计算与格式化，输出单条结果或错误，并返回退出码。
  Input: CLI 参数与输出流 — e.g., ["--price", "29.99", "--date", "2026-12-22", "--json"], today: Date.new(2026, 12, 22)
  Output: 进程退出码（成功为 0，失败为 1） — e.g., 0（JSON 已写入 stdout）

RefundCalculator.calculate(price_str, date_str = nil, today: Date.today)
  职责: 将月费解析为整数分，校验日期，推导所属自然月周期，并用精确整数 half-up 算术计算退款分值。
  Input: 月费字符串、可选 YYYY-MM-DD 日期字符串及默认今天日期 — e.g., "29.99", "2026-12-22", today: Date.new(2026, 12, 22)
  Output: RefundBreakdown 结构体（或抛出单行信息的 ArgumentError） — e.g., RefundBreakdown(billing_cycle_start: "2026-12-01", billing_cycle_end: "2026-12-31", total_days: 31, days_used: 22, refundable_days: 9, refund_cents: 871)

Formatter.format(breakdown, json: false)
  职责: 将 RefundBreakdown（将 refund_cents 转换为两位小数金额）渲染为对齐的终端多行文本或紧凑单行 JSON。
  Input: RefundBreakdown 结构体和输出格式标志 — e.g., breakdown, json: true
  Output: 可直接写入 stdout 的字符串 — e.g., '{"billing_cycle_start":"2026-12-01","billing_cycle_end":"2026-12-31","total_days":31,"days_used":22,"refundable_days":9,"refund_amount":"8.71"}'
```

```mermaid
flowchart LR
  User["用户 / 终端"] --> CLI["CLI.run"]
  CLI --> Calc["RefundCalculator.calculate"]
  Calc --> Fmt["Formatter.format"]
  Fmt --> CLI
```

### 影响范围

无 — 全新独立模块，不修改现有仓库文件。

<details>
<summary>Agent Guardrails: Detailed Schemas, Templates & File Layouts (Not Required for Human Review)</summary>

```text
# 建议目录结构
bin/prorate                         # 可执行 Ruby 入口（#!/usr/bin/env ruby）
lib/refund_proration/calculator.rb  # RefundBreakdown 数据结构 + RefundCalculator
lib/refund_proration/formatter.rb   # Formatter（文本与紧凑 JSON）
lib/refund_proration/cli.rb         # CLI.run（OptionParser + 退出码）
test/calculator_test.rb             # Minitest 单元测试（标准库）
test/cli_test.rb                    # Minitest CLI 集成测试（stdout/stderr/退出码）

# RefundBreakdown 字段（顺序与类型）
billing_cycle_start : String  # "YYYY-MM-DD"，取消所在自然月 1 号
billing_cycle_end   : String  # "YYYY-MM-DD"，取消所在自然月最后一天
total_days          : Integer # 28、29、30 或 31
days_used           : Integer # 1..total_days（cancellation_date.day）
refundable_days     : Integer # 0..(total_days - 1)（total_days - days_used）
refund_cents        : Integer # 经 half-up 舍入后的非负整数分

# 精确计算实现（纯整数分算术 — 零浮点，无需 BigDecimal）
# price_cents  = dollars * 100 + cents  # 由 /\A(\d+)(?:\.(\d{1,2}))?\z/ 解析
# numerator    = price_cents * refundable_days
# refund_cents = (2 * numerator + total_days) / (2 * total_days)  # numerator >= 0 时的精确 half-up 舍入
# 金额格式化: format("%d.%02d", refund_cents / 100, refund_cents % 100)
```

</details>

## 规则与边界情况

### 核心规则

- **严格按自然月计费：** 每个计费周期固定为取消日期所在自然月的 1 号到最后一天，自动处理 28、29、30、31 天及闰年。
- **取消当天计为已使用：** 取消当天包含在内，因此 `days_used` 等于取消日的日号，`refundable_days` 等于 `total_days - days_used`。
- **精确十进制计算且仅舍入一次：** 使用十进制算术计算 `月费 * 可退天数 / 当月总天数`（绝不使用二进制浮点数），仅在最终结果按四舍五入（half-up）保留 2 位小数。
- **失败时输出单行清晰错误：** 输入非法时，向 `stderr` 写入以 `Error: ` 开头的单行错误信息，保持 `stdout` 为空，并以退出码 `1` 结束。

### 业务边界情况

| 场景 / 条件 | 预期行为 |
| --- | --- |
| 月费为 `0` 或 `0.00` | 视为合法输入，正常输出完整周期明细，退款金额为 `0.00`。 |
| 月费超过 2 位小数（例如 `29.995`） | 拒绝执行，向 `stderr` 输出错误并以退出码 `1` 结束。 |
| 取消日期落在闰年 2 月（例如 `2024-02-15`） | 当月总天数为 29，已使用 15 天，可退 14 天。 |
| 传入的取消日期与系统当前日期不在同一个月 | 允许用于测试，直接以传入日期所在的自然月作为计费周期。 |
| 取消日期为当月 1 号（例如 `2026-12-01`） | 已使用 1 天，可退 `total_days - 1` 天（12 月为 30 天）。 |

<details>
<summary>Agent Guardrails: Technical-Defensive Edge Cases & Test Checklist (Not Required for Human Review)</summary>

- [ ] 缺少 `--price` 参数（或 `--price` / `--date` 缺少值）时立即失败，退出码 `1`，`stdout` 为空，`stderr` 输出清晰提示。
- [ ] 多余位置参数立即失败，退出码 `1`。
- [ ] 未知参数标志（例如 `--foo`）立即失败，退出码 `1`，不静默忽略。
- [ ] 非数字月费字符串（`abc`、`""`、`NaN`、`Infinity`、`1e2`、`29.99.0`、`$29.99`）立即失败，退出码 `1`。
- [ ] 负数月费（`-0.01`、`-10`）立即失败，退出码 `1`。
- [ ] 非法日历日期（`2026-02-29`、`2026-02-30`、`2026-13-01`、`22-12-2026`、`2026/12/22`、`2026-12-22T10:00:00`）通过严格正则 `/\A\d{4}-\d{2}-\d{2}\z/` 与 `Date.iso8601` 校验并立即失败。
- [ ] Half-up 舍入测试：验证中间结果恰好为 `.xx5` 时向上进位（例如 `price=0.05`、`refundable_days=1`、`total_days=2` → `0.03`）。
- [ ] 浮点回归测试：验证 `29.99` 于 `2026-12-22`（`29.99 * 9 / 31 = 8.706774...` → `"8.71"`）与 `10.00` 于 `2026-12-10`（`10.00 * 21 / 31 = 6.774193...` → `"6.77"`）结果精确。
- [ ] 纯标准库校验：仅依赖 `date`、`json`、`optparse`（测试使用 `minitest/autorun`）。

</details>

## 假设与权衡

### 假设

| 假设（默认采用） | 备选方案 | 假设错误时的影响 |
| --- | --- | --- |
| 省略 `--date` 时默认使用本机时区的 `Date.today` | 使用 UTC 日期（`Time.now.utc.to_date`） | 非 UTC 时区在午夜附近取消时，计费日可能偏差 1 天。 |
| 月费最多允许 2 位小数（内部转为整数分） | 允许任意小数位精度（使用 `BigDecimal`） | 若调用方传入厘级/分以下单价（如 `29.995`），会被工具拒绝。 |
| JSON 使用扁平的 snake_case 字段名（`billing_cycle_start`、`billing_cycle_end`、`total_days`、`days_used`、`refundable_days`、`refund_amount`） | 嵌套对象 `billing_cycle: { start, end }` | 下游 JSON 解析方会找不到预期字段。 |

### 不可逆权衡

| 决策 | 所选方案 | 备选方案 | 理由 / 代价 |
| --- | --- | --- | --- |
| 对外 CLI 与 JSON 契约 | 具名参数（`--price`、`--date`、`--json`）+ 扁平 JSON 对象，`refund_amount` 为两位小数字符串（`"8.71"`） | 位置参数和/或 JSON 整数分（`refund_amount_cents: 871`） | 具名参数让测试和调用更清晰；字符串金额与终端输出一致且避免浮点误差。后续修改对外契约会破坏已有调用脚本。 |

<details>
<summary>Agent Guardrails: Reversible / Local Implementation Choices (Not Required for Human Review)</summary>

- 内部目录与模块划分（`bin/prorate` + `lib/refund_proration/{calculator,formatter,cli}.rb`）可随时调整，不影响对外 CLI 行为。
- 人类可读终端输出的对齐空格数可按需微调，只要完整展示全部五个字段且清晰易读即可。
- 使用纯整数分算术以及 Ruby 标准库的 `Date`、`OptionParser`、`JSON`；自动化测试使用 `minitest`。

</details>

</details>
