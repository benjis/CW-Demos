# 提前取消订阅按天折算退款

## 目标与范围

本切片提供一个纯 TypeScript 库函数，用于计算用户在自然月内提前取消 $29.99 月度订阅时的按天折算退款。传入取消日期后，函数按该自然月剩余未使用天数计算退款，以整数美分返回，零运行时依赖。

<details>
<summary>Agent Guardrails: Out of Scope / Non-Goals (Not Required for Human Review)</summary>

- 不包含 CLI、HTTP 接口、数据库、文件 I/O 或支付网关集成。
- 不支持多档位定价、自定义账单锚定日（如每月 15 日计费）、优惠券折扣、税费计算或货币字符串格式化。
- 不负责取消计划调度、订阅状态管理或按小时/部分天折算。

</details>

## 用法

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

## 核心业务逻辑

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

<details>
<summary>Agent Guardrails: Technical-Defensive Edge Cases & Test Checklist (Not Required for Human Review)</summary>

- [ ] 严格格式校验：不匹配 `/^\d{4}-\d{2}-\d{2}$/` 的输入（如 `"2026-4-5"`、`"2026-04-15T00:00:00Z"`、`""`、带前后空白的字符串）一律抛出 `RangeError`。
- [ ] 严格日历有效性校验：月份 `< 1` 或 `> 12`、日期 `< 1` 或 `> daysInMonth(year, month)`（含 `"2025-02-29"`、`"2026-04-31"`、`"2026-00-10"`）以及年份 `< 1`（`"0000-01-01"`）一律抛出 `RangeError`。禁止依赖 JS `Date` 的自动进位（如 `new Date("2025-02-29")` 静默变为 3 月 1 日）。
- [ ] 精确整数舍入：使用 `Math.floor((2999 * unusedDays * 2 + daysInMonth) / (2 * daysInMonth))` 计算，避免 IEEE-754 浮点误差影响 `.5` 边界（如 `2999 * 15 / 30` 或 `2999 * 14 / 28`）。
- [ ] 公历闰年规则：`year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0)` — 覆盖验证 2000（闰年）、1900（平年）、2024（闰年）、2025（平年）。
- [ ] `package.json` 保持零运行时依赖；开启 TypeScript `strict` 模式。

</details>

## 前提与关键取舍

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

## 架构与数据

```ts
export function calculateProrationRefund(cancellationDate: string): number
  // Responsibility: 校验 "YYYY-MM-DD" 日历日期，并按当月剩余未使用天数返回四舍五入后的整数美分退款。
  // Input: "YYYY-MM-DD" 格式的日历日期字符串 — e.g., "2026-04-15"
  // Output: 整数美分退款金额（0..2902）— e.g., 1500；格式非法或日期不存在时抛出 RangeError
```

### 影响范围

无 — 全新独立模块，不修改现有仓库文件。

<details>
<summary>Agent Guardrails: Mechanical Details & File Layouts (Not Required for Human Review)</summary>

```text
proration-refund/
├── package.json              # 零运行时依赖；仅在 devDependencies 中包含 TypeScript 与测试运行器
├── tsconfig.json             # 严格模式 TypeScript 配置
├── src/
│   └── proration-refund.ts   # 导出 calculateProrationRefund(cancellationDate: string): number
└── tests/
    └── proration-refund.test.ts  # 覆盖核心规则、闰年、舍入边界与非法日期的单元测试
```

</details>
