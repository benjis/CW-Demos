# 提前取消订阅按天折算退款

- **已批准设计**: `revision 1`
- **源码提交**: `b247e38083bedb44fe5534683ad5b81283ac679e`

## 结构偏差

无 — 实现与已批准设计（revision 1）完全一致，无结构偏差。

## 验证与覆盖

覆盖率：N/A（未配置覆盖率工具）

### 核心规则

- ✅ **固定月费（每账单周期固定 $29.99 / 2,999 美分）**
  - `tests/proration-refund.test.ts`
    - `rounds half-up to the nearest cent on an exact .5 boundary in a 30-day month`
    - `charges day 1 and refunds the remaining 30 of 31 days when canceling on the 1st`
    - `satisfies integer bounds, strict monotonicity, and end-of-month zero across all days of 2024`
    - `satisfies integer bounds, strict monotonicity, and end-of-month zero across all days of 2025`
- ✅ **按自然月计费（28/29/30/31 天并遵循公历闰年规则）**
  - `tests/proration-refund.test.ts`
    - `uses 29 days for February in a leap year (2024)`
    - `uses 28 days for February in a non-leap year and rounds half-up on day 14`
    - `handles century leap year rules (2000 is leap, 1900 is non-leap)`
    - `satisfies integer bounds, strict monotonicity, and end-of-month zero across all days of 2024`
    - `satisfies integer bounds, strict monotonicity, and end-of-month zero across all days of 2025`
- ✅ **取消当日计入已使用（未使用天数 = 当月总天数 - 取消日号，月末取消返回 `0`）**
  - `tests/proration-refund.test.ts`
    - `returns 0 when canceling on the last day of a 31-day month`
    - `charges day 1 and refunds the remaining 30 of 31 days when canceling on the 1st`
    - `returns 0 when canceling on Feb 29 of a leap year`
- ✅ **美分四舍五入（Half-Up，整数算术计算 `2999 * unusedDays / daysInMonth`）**
  - `tests/proration-refund.test.ts`
    - `rounds half-up to the nearest cent on an exact .5 boundary in a 30-day month`
    - `uses 28 days for February in a non-leap year and rounds half-up on day 14`
- ✅ **无时区 `"YYYY-MM-DD"` 日历日期输入（严格校验格式与有效日历日期，非法输入抛出 `RangeError`）**
  - `tests/proration-refund.test.ts`
    - `throws RangeError for a nonexistent leap day in a non-leap year`
    - `throws RangeError for malformed format "2026-04-15T00:00:00Z"`
    - `throws RangeError for nonexistent calendar date "2026-04-31"`

### 业务边界情况

- ✅ **当月 1 日取消（`"2026-03-01"`）退还剩余 30/31 天费用（`2902` 美分）**
  - `tests/proration-refund.test.ts`
    - `charges day 1 and refunds the remaining 30 of 31 days when canceling on the 1st`
- ✅ **闰年 2 月取消（`"2024-02-15"`）退还剩余 14/29 天费用（`1448` 美分）**
  - `tests/proration-refund.test.ts`
    - `uses 29 days for February in a leap year (2024)`
- ✅ **闰年 2 月 29 日取消（`"2024-02-29"`）返回 `0`**
  - `tests/proration-refund.test.ts`
    - `returns 0 when canceling on Feb 29 of a leap year`
- ✅ **平年 2 月取消（`"2025-02-14"`）退还剩余 14/28 天费用（`1500` 美分）**
  - `tests/proration-refund.test.ts`
    - `uses 28 days for February in a non-leap year and rounds half-up on day 14`

<details>
<summary>机器验证证据（无需人工审阅）</summary>

- **类型检查**：`npm run typecheck`（`tsc --noEmit`）— 退出码 `0`，0 错误（已开启 `strict: true`）。
- **测试套件**：`npm test`（`node --test tests/proration-refund.test.ts`）— 退出码 `0`，4 个测试套件共 25/25 通过（0 失败，0 跳过）：
  - 验收契约：3 个用例
  - 业务边界与日历规则：5 个用例
  - 防御性输入校验：15 个用例（7 个格式错误输入，8 个不存在的日历日期）
  - 计费与数学不变量（PBT）：2 个用例，覆盖 2024 年和 2025 年全年每一天
- **影响范围门禁**：`exit 0`（`is_greenfield: true`，`out_of_bounds: []`，`modified: []`，`deleted: []`）。
- **依赖检查**：`package.json` 零运行时依赖。

</details>

## 交付文件

- 🟢 **新增**
  - `proration-refund/.gitignore`
  - `proration-refund/package-lock.json`
  - `proration-refund/package.json`
  - `proration-refund/src/proration-refund.ts`
  - `proration-refund/tests/proration-refund.test.ts`
  - `proration-refund/tsconfig.json`

## 目标与范围

<details>
<summary>与已批准设计一致</summary>

本切片提供一个纯 TypeScript 库函数，用于计算用户在自然月内提前取消 $29.99 月度订阅时的按天折算退款。传入取消日期后，函数按该自然月剩余未使用天数计算退款，以整数美分返回，零运行时依赖。

</details>

## 用法

<details>
<summary>与已批准设计一致</summary>

```ts
import { calculateProrationRefund } from "./proration-refund";

// 正常路径：4 月 15 日取消（30 天月份 -> 剩余 15 天 -> $14.995 -> 四舍五入为 $15.00）
const aprilRefund = calculateProrationRefund("2026-04-15");
// => 1500

// 正常路径：当月最后一天取消（剩余 0 天 -> 无退款）
const lastDayRefund = calculateProrationRefund("2026-03-31");
// => 0

// 关键失败路径：无效日历日期（2025 年不是闰年）
calculateProrationRefund("2025-02-29");
// => throws RangeError("Invalid cancellation date: 2025-02-29")
```

</details>

## 核心业务逻辑

<details>
<summary>与已批准设计一致</summary>

> 注意：以下为核心业务规则与边界情况，如有异议请在此处提出再继续。

### 核心规则

- **固定月费**：每个账单周期定价固定为 $29.99（2,999 美分）。
- **按自然月计费**：每个账单周期严格对应自然月，从当月 1 日到当月最后一天（28、29、30 或 31 天，正确处理闰年）。
- **取消当日计入已使用**：服务持续有效至取消当日结束，因此未使用天数等于 `当月总天数 - 取消日期的日号`。
- **美分四舍五入（Half-Up）**：退款金额按 `2999 * unusedDays / daysInMonth` 计算，并对小数美分执行向上四舍五入至最近整数美分（如 `1499.5` 美分进位为 `1500` 美分）。
- **无时区日历日期输入**：调用方传入 `"YYYY-MM-DD"` 日历日期字符串，退款结果仅取决于日历日期，不受时区偏移影响。

### 业务边界情况

| 场景 / 条件 | 预期行为 |
| --- | --- |
| 用户在当月 1 日取消（例如 `"2026-03-01"`） | 1 日计入已使用；退还剩余 30/31 天的费用（`2902` 美分）。 |
| 用户在闰年 2 月取消（例如 `"2024-02-15"`） | 当月按 29 天计算；退还剩余 14/29 天的费用（`1448` 美分）。 |
| 用户在闰年 2 月 29 日取消（`"2024-02-29"`） | 属于当月最后一天；未使用天数为 0，返回 `0`。 |
| 用户在平年 2 月取消（例如 `"2025-02-14"`） | 当月按 28 天计算；退还剩余 14/28 天的费用（`1499.5` -> `1500` 美分）。 |

</details>

## 前提与关键取舍

<details>
<summary>与已批准设计一致</summary>

> 注意：请先审阅以下默认假设与不可逆取舍；如有分歧，请在阅读架构前提出。

### 假设

| 默认假设 | 备选方案 | 假设不成立时的影响 |
| --- | --- | --- |
| 折算分母采用当月实际自然日天数（28/29/30/31） | 所有月份统一按固定 30 天折算 | 28、29、31 天月份的退款金额会产生最高约 $1.00 的差异。 |
| 月费固定为 $29.99，不提供价格入参 | 增加可选的 `monthlyPriceCents` 参数 | 未来新增其他订阅档位时需要扩展函数签名。 |
| 无效日期输入抛出 `RangeError` | 返回 `null` 或 `{ ok, value, error }` 结果对象 | 期望无异常返回风格的调用方需要包装调用或变更签名。 |

### 不可逆取舍

| 决策项 | 所选方案 | 备选方案 | 理由与代价 |
| --- | --- | --- | --- |
| 公开 API 入参与返回值契约 | `calculateProrationRefund(cancellationDate: string): number`（入参 `"YYYY-MM-DD"`，返回整数美分） | `Date` 入参或美元浮点数返回值 | 从模块边界消除时区偏差与金额浮点精度问题；后续若更改入参类型或返回单位，将构成对调用方的破坏性变更。 |

</details>

## 架构与数据

<details>
<summary>与已批准设计一致</summary>

```ts
export function calculateProrationRefund(cancellationDate: string): number
  // Responsibility: 校验 "YYYY-MM-DD" 日历日期，并按当月剩余未使用天数返回四舍五入后的整数美分退款。
  // Input: "YYYY-MM-DD" 格式的日历日期字符串 — e.g., "2026-04-15"
  // Output: 整数美分退款金额（0..2902）— e.g., 1500；格式非法或日期不存在时抛出 RangeError
```

### 影响范围

无 — 全新独立模块，不修改现有仓库文件。

</details>
