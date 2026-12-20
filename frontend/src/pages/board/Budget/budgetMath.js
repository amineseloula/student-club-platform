// Audit E-A16: exact money and Algiers dates for the Budget page.
// Money from the API is an exact DZD string such as "1250.00". It is kept as whole centimes (BigInt), so
// sums and displays never pass through floating point. Only progress-bar percentages are approximate.

const ALGIERS = 'Africa/Algiers';
const groups = new Intl.NumberFormat('en-US');

export function toCents(value) {
  const match = /^(-?)(\d+)(?:\.(\d{1,2}))?$/.exec(String(value ?? '0').trim());
  if (!match) throw new Error(`Not an exact DZD amount: ${value}`);
  const cents = BigInt(match[2]) * 100n + BigInt((match[3] || '').padEnd(2, '0'));
  return match[1] ? -cents : cents;
}

export function formatDzd(cents) {
  const negative = cents < 0n;
  const absolute = negative ? -cents : cents;
  const whole = groups.format(absolute / 100n);
  const fraction = String(absolute % 100n).padStart(2, '0');
  return `${negative ? '−' : ''}${whole}.${fraction}`;
}

// Share of a limit for a progress bar only. Exact comparison uses the centimes themselves.
export function percentOf(used, limit) {
  if (limit <= 0n) return 0;
  return Number((used * 10000n) / limit) / 100;
}

// Today's civil date in Algiers ("YYYY-MM-DD"), whatever the device's time zone is.
export function algiersDay(instant = new Date()) {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: ALGIERS,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(instant);
  const get = (type) => parts.find((part) => part.type === type).value;
  return `${get('year')}-${get('month')}-${get('day')}`;
}

const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September',
  'October', 'November', 'December'];

// The Algiers civil year and month containing a day, as [first day, first day of the next period).
// The server turns these dates into Algiers midnights, the same half-open periods as statements.
export function periods(day) {
  const [year, month] = day.split('-').map(Number);
  const pad = (number) => String(number).padStart(2, '0');
  const next = month === 12 ? `${year + 1}-01-01` : `${year}-${pad(month + 1)}-01`;
  return {
    year: [`${year}-01-01`, `${year + 1}-01-01`],
    month: [`${year}-${pad(month)}-01`, next],
    monthName: MONTHS[month - 1],
  };
}

// The plan covering the Algiers day, otherwise the most recent one.
export function currentPlan(budgets, day) {
  const sorted = [...budgets].sort((a, b) => b.period_start.localeCompare(a.period_start));
  return sorted.find((plan) => plan.period_start <= day && day <= plan.period_end) || sorted[0] || null;
}
