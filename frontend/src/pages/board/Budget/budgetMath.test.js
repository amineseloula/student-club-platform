// Audit E-A16 regression tests. Run with: node --test src/pages/board/Budget/budgetMath.test.js
// They use Node's built-in test runner, so no package is added.
import assert from 'node:assert/strict';
import test from 'node:test';
import { algiersDay, currentPlan, formatDzd, percentOf, periods, toCents } from './budgetMath.js';

test('the period follows the Algiers calendar near local midnight', () => {
  // 23:30 UTC on 31 January is already 00:30 on 1 February in Algiers (UTC+1).
  const instant = new Date('2027-01-31T23:30:00Z');
  assert.equal(algiersDay(instant), '2027-02-01');
  assert.deepEqual(periods(algiersDay(instant)).month, ['2027-02-01', '2027-03-01']);
  // New Year: 23:30 UTC on 31 December is 1 January in Algiers, so the year period moves too.
  const newYear = periods(algiersDay(new Date('2026-12-31T23:30:00Z')));
  assert.deepEqual(newYear.year, ['2027-01-01', '2028-01-01']);
  assert.equal(newYear.monthName, 'January');
  assert.deepEqual(periods('2027-12-15').month, ['2027-12-01', '2028-01-01']);
});

test('the current plan is chosen with the Algiers day', () => {
  const plans = [
    { period_start: '2026-01-01', period_end: '2026-12-31' },
    { period_start: '2027-01-01', period_end: '2027-12-31' },
  ];
  assert.equal(currentPlan(plans, algiersDay(new Date('2026-12-31T23:30:00Z'))).period_start, '2027-01-01');
});

test('money stays exact', () => {
  const big = toCents('9999999999999999.99');
  assert.equal(formatDzd(big + toCents('0.01')), '10,000,000,000,000,000.00');
  assert.equal(formatDzd(toCents('0.1') + toCents('0.2')), '0.30');
  assert.equal(formatDzd(toCents('-12.5')), '−12.50');
  assert.equal(percentOf(toCents('50'), toCents('200')), 25);
  assert.equal(percentOf(toCents('1'), 0n), 0);
  assert.throws(() => toCents('1.234'));
});
