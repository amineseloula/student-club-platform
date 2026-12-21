export const CLUB_TIME_ZONE = 'Africa/Algiers';

const inputFormat = new Intl.DateTimeFormat('en', {
  timeZone: CLUB_TIME_ZONE,
  calendar: 'gregory',
  numberingSystem: 'latn',
  year: 'numeric', month: '2-digit', day: '2-digit',
  hour: '2-digit', minute: '2-digit', second: '2-digit',
  fractionalSecondDigits: 3, hourCycle: 'h23',
});

export function clubDateTime(value) {
  if (!value) return '';
  const fields = Object.fromEntries(inputFormat.formatToParts(new Date(value)).map(({ type, value: part }) => [type, part]));
  return `${fields.year.padStart(4, '0')}-${fields.month}-${fields.day}T${fields.hour}:${fields.minute}:${fields.second}.${fields.fractionalSecond}`;
}

export function timestamp(value, original) {
  if (!value) return null;
  // Interpret the input as civil time. The temporary UTC date is used only for arithmetic.
  const wall = new Date(`${value}Z`);
  if (original && wall.toISOString() === `${clubDateTime(original)}Z`) return original;
  const offsetAt = (instant) => Date.parse(`${clubDateTime(instant)}Z`) - instant.getTime();
  const candidate = new Date(wall.getTime() - offsetAt(wall));
  return new Date(wall.getTime() - offsetAt(candidate)).toISOString();
}

export function dateLabel(value, language, dateOnly = false) {
  if (!value) return '—';
  return dateOnly ? new Date(`${value}T00:00:00Z`).toLocaleDateString(language, { timeZone: 'UTC' })
    : new Date(value).toLocaleString(language, { timeZone: CLUB_TIME_ZONE, dateStyle: 'medium', timeStyle: 'short' });
}
