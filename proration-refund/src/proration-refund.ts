const MONTHLY_SUBSCRIPTION_PRICE_CENTS = 2999;
const CALENDAR_DATE_PATTERN = /^(\d{4})-(\d{2})-(\d{2})$/;
const MINIMUM_CALENDAR_YEAR = 1;
const MINIMUM_MONTH = 1;
const MAXIMUM_MONTH = 12;
const MINIMUM_DAY = 1;
const FEBRUARY_MONTH = 2;
const LEAP_YEAR_FEBRUARY_DAYS = 29;
const STANDARD_FEBRUARY_DAYS = 28;
const DAYS_IN_NON_LEAP_MONTHS = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
const HALF_UP_SCALE_FACTOR = 2;

type ParsedCalendarDate = {
  year: number;
  month: number;
  day: number;
};

export function calculateProrationRefund(cancellationDate: string): number {
  const parsedDate = parseCalendarDate(cancellationDate);
  const daysInBillingMonth = getDaysInCalendarMonth(parsedDate.year, parsedDate.month);

  if (parsedDate.day < MINIMUM_DAY || parsedDate.day > daysInBillingMonth) {
    throw new RangeError(`Invalid cancellation date: ${cancellationDate}`);
  }

  const unusedDays = daysInBillingMonth - parsedDate.day;
  const refundNumerator = MONTHLY_SUBSCRIPTION_PRICE_CENTS * unusedDays;

  // WHY: Multiply by 2 in integer arithmetic so exact .5 cent boundaries never drift under IEEE-754 floating-point division.
  const scaledNumerator = refundNumerator * HALF_UP_SCALE_FACTOR + daysInBillingMonth;
  const scaledDenominator = daysInBillingMonth * HALF_UP_SCALE_FACTOR;
  const refundCents = Math.floor(scaledNumerator / scaledDenominator);

  return refundCents;
}

function parseCalendarDate(dateString: string): ParsedCalendarDate {
  const matchResult = CALENDAR_DATE_PATTERN.exec(dateString);

  if (matchResult === null) {
    throw new RangeError(`Invalid cancellation date: ${dateString}`);
  }

  const year = Number(matchResult[1]);
  const month = Number(matchResult[2]);
  const day = Number(matchResult[3]);

  if (year < MINIMUM_CALENDAR_YEAR) {
    throw new RangeError(`Invalid cancellation date: ${dateString}`);
  }

  if (month < MINIMUM_MONTH || month > MAXIMUM_MONTH) {
    throw new RangeError(`Invalid cancellation date: ${dateString}`);
  }

  return { year, month, day };
}

function getDaysInCalendarMonth(year: number, month: number): number {
  if (month === FEBRUARY_MONTH) {
    const isCalendarLeapYear = isLeapYear(year);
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

function isLeapYear(year: number): boolean {
  const isDivisibleBy4 = year % 4 === 0;
  const isDivisibleBy100 = year % 100 === 0;
  const isDivisibleBy400 = year % 400 === 0;

  if (isDivisibleBy400) {
    return true;
  }

  if (isDivisibleBy100) {
    return false;
  }

  return isDivisibleBy4;
}
