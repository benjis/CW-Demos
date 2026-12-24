# 代码导读：`calculateProrationRefund`（`src/proration-refund.ts`）

> 下方数据流示例均取自 `tests/proration-refund.test.ts` 中的真实测试用例（如 `"2026-04-15"` → `1500`）。

## 主流程入口（`src/proration-refund.ts:19-36`）

```ts
// [TypeScript→Ruby] `export function` 相当于公开模块方法；`: string` 与 `: number` 是编译期类型标注（类似 RBS/Sorbet），运行时会被擦除。
export function calculateProrationRefund(cancellationDate: string): number {
  const parsedDate = parseCalendarDate(cancellationDate);
  // ↳ "2026-04-15" → { year: 2026, month: 4, day: 15 }
```

<details>
<summary>↳ 展开查看 `parseCalendarDate`（src/proration-refund.ts:38-58）</summary>

```ts
// [TypeScript→Ruby] `type ParsedCalendarDate = { ... }` 是编译期结构别名（类似 `Data.define(:year, :month, :day)`），不会生成运行时类。
function parseCalendarDate(dateString: string): ParsedCalendarDate {
  // [TypeScript→Ruby] `regex.exec(str)` 对应 Ruby 的 `regex.match(str)`：不匹配时返回 `null`（`nil`），匹配时 `[1]`、`[2]`、`[3]` 为捕获组。
  const matchResult = CALENDAR_DATE_PATTERN.exec(dateString);
  // ↳ "2026-04-15" → ["2026-04-15", "2026", "04", "15"]
  // ↳ "2026-04-15T00:00:00Z" → null

  // [TypeScript→Ruby] `===` 是无隐式类型转换的严格相等（类似 Ruby 的 `==`，而非 Ruby 用于 case 匹配的 `===`）。
  if (matchResult === null) {
    // [TypeScript→Ruby] 反引号配合 `${...}` 为字符串插值（等同于 Ruby 的 `"Invalid cancellation date: #{date_string}"`）。
    throw new RangeError(`Invalid cancellation date: ${dateString}`);
  }

  // [TypeScript→Ruby] `Number(...)` 将数字字符串转为 JS 唯一的数值类型（IEEE-754 浮点），此处因正则已约束为纯数字，效果类似 `.to_i`。
  const year = Number(matchResult[1]);
  const month = Number(matchResult[2]);
  const day = Number(matchResult[3]);

  // ! 显式拒绝 "0000-01-01"；若删除此校验，0 年会被 `0 % 400 === 0` 误判为闰年而不会快速失败。
  if (year < MINIMUM_CALENDAR_YEAR) {
    throw new RangeError(`Invalid cancellation date: ${dateString}`);
  }

  // ! 在索引 `DAYS_IN_NON_LEAP_MONTHS` 前校验月份范围；若省略，0 月或 13 月会取到 `undefined`。
  if (month < MINIMUM_MONTH || month > MAXIMUM_MONTH) {
    throw new RangeError(`Invalid cancellation date: ${dateString}`);
  }

  return { year, month, day };
}
```

</details>

```ts
  const daysInBillingMonth = getDaysInCalendarMonth(parsedDate.year, parsedDate.month);
  // ↳ (2026, 4) → 30  |  (2024, 2) → 29  |  (2025, 2) → 28
```

<details>
<summary>↳ 展开查看 `getDaysInCalendarMonth`（src/proration-refund.ts:60-73）</summary>

```ts
function getDaysInCalendarMonth(year: number, month: number): number {
  if (month === FEBRUARY_MONTH) {
    const isCalendarLeapYear = isLeapYear(year);
    // ↳ 2024 → true  |  2025 → false  |  2000 → true  |  1900 → false
    if (isCalendarLeapYear) {
      return LEAP_YEAR_FEBRUARY_DAYS;
    } else {
      return STANDARD_FEBRUARY_DAYS;
    }
  }

  const monthIndex = month - 1;
  const daysInMonth = DAYS_IN_NON_LEAP_MONTHS[monthIndex];
  return daysInMonth;
}
```

<details>
<summary>↳ 展开查看 `isLeapYear`（src/proration-refund.ts:75-89）</summary>

```ts
function isLeapYear(year: number): boolean {
  const isDivisibleBy4 = year % 4 === 0;
  const isDivisibleBy100 = year % 100 === 0;
  const isDivisibleBy400 = year % 400 === 0;

  // ! 判断顺序不可调换：先判 `% 400` 再判 `% 100`，才能保证 2000 年返回 `true`，而 1900 年落入 `% 100` 分支返回 `false`。
  if (isDivisibleBy400) {
    return true;
  }

  if (isDivisibleBy100) {
    return false;
  }

  return isDivisibleBy4;
}
```

</details>

</details>

```ts
  // ! 手动校验当月天数而非使用 `new Date(...)`：JS 的 `Date` 会把 "2025-02-29" 静默进位为 3 月 1 日，且易受时区偏移影响。
  if (parsedDate.day < MINIMUM_DAY || parsedDate.day > daysInBillingMonth) {
    throw new RangeError(`Invalid cancellation date: ${cancellationDate}`);
  }

  const unusedDays = daysInBillingMonth - parsedDate.day;
  // ↳ 30 - 15 → 15（取消当日计入已使用，不退费）
  const refundNumerator = MONTHLY_SUBSCRIPTION_PRICE_CENTS * unusedDays;
  // ↳ 2999 * 15 → 44985

  // ! 整数四舍五入（Half-Up）：对 `(2 * N + D) / (2 * D)` 向下取整等价于精确的 `round_half_up(N / D)`，避免 IEEE-754 浮点除法在 `.5` 边界产生精度漂移（如 `1499.5` → `1500`）。
  // [TypeScript→Ruby] JS 的 `/` 始终返回浮点数（不像 Ruby 的 `Integer / Integer` 自动整除），因此必须显式调用 `Math.floor(...)` 取整。
  const scaledNumerator = refundNumerator * HALF_UP_SCALE_FACTOR + daysInBillingMonth;
  // ↳ 44985 * 2 + 30 → 90000
  const scaledDenominator = daysInBillingMonth * HALF_UP_SCALE_FACTOR;
  // ↳ 30 * 2 → 60
  const refundCents = Math.floor(scaledNumerator / scaledDenominator);
  // ↳ Math.floor(90000 / 60) → 1500

  return refundCents;
}
```

## 深入追问入口（Step Into）

1. **全年计费不变量测试（`tests/proration-refund.test.ts:95-128`）**：深入查看覆盖 2024 年 366 天与 2025 年 365 天的属性测试（整数边界、逐日严格递减、月末归零）。
2. **舍入边界推导**：深入验证 `Math.floor((2 * N + D) / (2 * D))` 在非 `.5` 边界上的表现（如 `"2026-03-01"` → `2902.258...` → `2902`，`"2024-02-15"` → `1447.793...` → `1448`）。
3. **防御性输入拒绝矩阵（`tests/proration-refund.test.ts:55-93`）**：逐一查看 15 个被 `RangeError` 拦截的非法格式与不存在日期用例（如 `"2026-4-5"`、`"2026-04-15T00:00:00Z"`、`"1900-02-29"`、`"2026-04-31"`）。
