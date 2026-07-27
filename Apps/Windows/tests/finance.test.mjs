import test from 'node:test';
import assert from 'node:assert/strict';
import {
  addScheduledTransaction,
  addTransaction,
  balanceAt,
  defaultSnapshot,
  deleteTransactions,
  financialPositionAt,
  normalizeSnapshot,
  projectedBalance,
  projectedChangeOverDays,
  projections,
  recurringLedgerPatterns,
  recurringAccrual,
  scheduledOccurrences,
  tutorialSnapshot,
  updateConfiguration,
  updateTransaction
} from '../src/finance.mjs';

test('accrues exactly one monthly net flow across a full month', () => {
  const accrual = recurringAccrual(
    new Date(2026, 0, 1),
    new Date(2026, 1, 1),
    20_000,
    8_000
  );
  assert.ok(Math.abs(accrual - 12_000) < 0.0001);
});

test('migrates legacy snapshots without forecast settings', () => {
  const now = new Date(2026, 0, 1);
  const migrated = normalizeSnapshot({
    version: 1,
    monthlyIncome: 10_000,
    monthlyExpense: 5_000,
    balanceBase: 20_000,
    balanceAnchor: now.toISOString(),
    currencyCode: 'CNY',
    transactions: []
  }, now);
  assert.equal(migrated.version, 5);
  assert.equal(migrated.annualReturnRate, 0);
  assert.equal(migrated.savingsBase, 20_000);
  assert.equal(migrated.debtBase, 0);

  const migratedDebt = normalizeSnapshot({
    version: 4,
    monthlyIncome: 0,
    monthlyExpense: 0,
    balanceBase: -8_000,
    balanceAnchor: now.toISOString(),
    currencyCode: 'CNY',
    transactions: []
  }, now);
  assert.equal(migratedDebt.savingsBase, 0);
  assert.equal(migratedDebt.debtBase, 8_000);
});

test('builds tutorial data independently from the user snapshot', () => {
  const now = new Date(2026, 6, 21, 12);
  const user = updateConfiguration(defaultSnapshot(now), {
    monthlyIncome: 8_000,
    monthlyExpense: 3_000,
    currentSavings: 50_000,
    currencyCode: 'CNY'
  }, now);
  const originalUser = structuredClone(user);
  const tutorial = tutorialSnapshot(now);

  assert.equal(tutorial.monthlyIncome, 25_000);
  assert.ok(tutorial.transactions.some((item) => item.isScheduled));
  assert.ok(recurringLedgerPatterns(tutorial, now).some((item) => item.note === '咖啡'));
  tutorial.savingsBase = 0;
  tutorial.transactions[0].amount = 999_999;
  assert.deepEqual(user, originalUser);
});

test('stores savings and debt separately and derives net worth', () => {
  const now = new Date(2026, 6, 21, 12);
  const updated = updateConfiguration(defaultSnapshot(now), {
    monthlyIncome: 10_000,
    monthlyExpense: 12_000,
    currentSavings: 30_000,
    currentDebt: 35_000,
    currencyCode: 'CNY'
  }, now);
  assert.equal(balanceAt(updated, now), -5_000);
  assert.deepEqual(financialPositionAt(updated, now), {
    savings: 30_000,
    debt: 35_000,
    netWorth: -5_000
  });
  assert.equal(updated.monthlyExpense, 12_000);
});

test('adding and deleting a transaction adjusts the live balance', () => {
  const now = new Date(2026, 6, 21, 12);
  let snapshot = updateConfiguration(defaultSnapshot(now), {
    monthlyIncome: 0,
    monthlyExpense: 0,
    currentSavings: 1_000,
    currencyCode: 'CNY'
  }, now);
  snapshot = addTransaction(snapshot, {
    kind: 'expense', amount: 125.5, category: '购物', note: '键盘', date: new Date(2030, 0, 1)
  }, now);
  assert.equal(balanceAt(snapshot, now), 874.5);
  assert.equal(snapshot.transactions[0].isScheduled, false);
  assert.equal(snapshot.transactions[0].date, now.toISOString());
  const id = snapshot.transactions[0].id;
  snapshot = deleteTransactions(snapshot, [id], now);
  assert.equal(balanceAt(snapshot, now), 1_000);
  assert.equal(snapshot.transactions.length, 0);
});

test('editing a recorded transaction preserves its identity and corrects the live balance', () => {
  const now = new Date(2026, 6, 21, 12);
  let snapshot = updateConfiguration(defaultSnapshot(now), {
    monthlyIncome: 0,
    monthlyExpense: 0,
    currentSavings: 1_000,
    currencyCode: 'CNY'
  }, now);
  snapshot = addTransaction(snapshot, {
    kind: 'expense', amount: 100, category: '购物', note: '误记'
  }, now);
  const original = snapshot.transactions[0];

  snapshot = updateTransaction(snapshot, original.id, {
    kind: 'income', amount: 40, category: '退款', note: '退款到账'
  }, new Date(2026, 6, 22, 12));

  assert.equal(balanceAt(snapshot, new Date(2026, 6, 22, 12)), 1_040);
  assert.equal(snapshot.transactions[0].id, original.id);
  assert.equal(snapshot.transactions[0].date, original.date);
  assert.equal(snapshot.transactions[0].kind, 'income');
  assert.equal(snapshot.transactions[0].note, '退款到账');

  snapshot = deleteTransactions(snapshot, [original.id], new Date(2026, 6, 22, 12));
  assert.equal(balanceAt(snapshot, new Date(2026, 6, 22, 12)), 1_000);
});

test('editing an active schedule keeps past occurrences and replaces only its future plan', () => {
  const now = new Date(2026, 0, 1, 9);
  let snapshot = updateConfiguration(defaultSnapshot(now), {
    monthlyIncome: 0,
    monthlyExpense: 0,
    currentSavings: 1_000,
    currencyCode: 'CNY'
  }, now);
  snapshot = addScheduledTransaction(snapshot, {
    kind: 'expense', amount: 10, category: '餐饮', note: '咖啡',
    date: new Date(2026, 0, 2, 9), scheduleRecurrence: 'daily', scheduleWeekdays: []
  }, now);
  const id = snapshot.transactions[0].id;
  const editTime = new Date(2026, 0, 4, 12);

  snapshot = updateTransaction(snapshot, id, {
    kind: 'expense', amount: 20, category: '餐饮', note: '咖啡升级',
    date: new Date(2026, 0, 5, 9), scheduleRecurrence: 'daily', scheduleWeekdays: []
  }, editTime);

  assert.equal(balanceAt(snapshot, editTime), 970);
  assert.equal(balanceAt(snapshot, new Date(2026, 0, 5, 9)), 950);
  assert.equal(snapshot.transactions[0].id, id);
  assert.equal(snapshot.transactions[0].date, new Date(2026, 0, 5, 9).toISOString());

  snapshot = deleteTransactions(snapshot, [id], new Date(2026, 0, 5, 9));
  assert.equal(balanceAt(snapshot, new Date(2026, 0, 5, 9)), 970);
});

test('editing a completed one-time schedule adjusts and can still reverse its posted amount', () => {
  const now = new Date(2026, 0, 1, 9);
  let snapshot = updateConfiguration(defaultSnapshot(now), {
    monthlyIncome: 0,
    monthlyExpense: 0,
    currentSavings: 1_000,
    currencyCode: 'CNY'
  }, now);
  snapshot = addScheduledTransaction(snapshot, {
    kind: 'expense', amount: 100, category: '购物', note: '预购',
    date: new Date(2026, 0, 2, 9), scheduleRecurrence: 'once', scheduleWeekdays: []
  }, now);
  const id = snapshot.transactions[0].id;
  const editTime = new Date(2026, 0, 3, 9);

  const staleScheduleEdit = updateTransaction(snapshot, id, {
    kind: 'expense', amount: 150, category: '购物', note: '最终金额',
    date: new Date(2026, 0, 4, 9), scheduleRecurrence: 'once', scheduleWeekdays: []
  }, editTime);
  assert.equal(staleScheduleEdit, snapshot);

  snapshot = updateTransaction(snapshot, id, {
    kind: 'expense', amount: 150, category: '购物', note: '最终金额'
  }, editTime);
  assert.equal(balanceAt(snapshot, editTime), 850);
  assert.equal(snapshot.transactions[0].date, new Date(2026, 0, 2, 9).toISOString());

  snapshot = deleteTransactions(snapshot, [id], editTime);
  assert.equal(balanceAt(snapshot, editTime), 1_000);
});

test('an overdraft becomes debt and deleting the expense restores the position', () => {
  const now = new Date(2026, 6, 21, 12);
  let snapshot = updateConfiguration(defaultSnapshot(now), {
    monthlyIncome: 0,
    monthlyExpense: 0,
    currentSavings: 100,
    currentDebt: 50,
    currencyCode: 'CNY'
  }, now);
  snapshot = addTransaction(snapshot, {
    kind: 'expense', amount: 200, category: '购物', note: '误记'
  }, now);
  assert.deepEqual(financialPositionAt(snapshot, now), {
    savings: 0,
    debt: 150,
    netWorth: -150
  });

  snapshot = deleteTransactions(snapshot, [snapshot.transactions[0].id], now);
  assert.deepEqual(financialPositionAt(snapshot, now), {
    savings: 100,
    debt: 50,
    netWorth: 50
  });
});

test('builds a long-range monthly projection for interactive navigation', () => {
  const now = new Date(2026, 6, 21, 12);
  const snapshot = updateConfiguration(defaultSnapshot(now), {
    monthlyIncome: 20_000,
    monthlyExpense: 8_000,
    currentSavings: 100_000,
    currencyCode: 'CNY'
  }, now);
  const forecast = projections(snapshot, now, 360);
  assert.equal(forecast.length, 361);
  assert.equal(forecast[0].balance, 100_000);
  assert.ok(forecast.at(-1).balance > forecast[0].balance);
});

test('keeps the projected-change window at a rolling 30 days', () => {
  const now = new Date(2026, 0, 30, 12);
  const snapshot = updateConfiguration(defaultSnapshot(now), {
    monthlyIncome: 31_000,
    monthlyExpense: 0,
    annualReturnRate: 0,
    currentSavings: 100_000,
    currencyCode: 'CNY'
  }, now);
  const oneSecondLater = new Date(now.getTime() + 1_000);

  assert.ok(Math.abs(projectedChangeOverDays(snapshot, 30, now) - 33_000) < 0.0001);
  assert.ok(
    Math.abs(
      projectedChangeOverDays(snapshot, 30, oneSecondLater)
        - projectedChangeOverDays(snapshot, 30, now)
    ) < 0.0001
  );
});

test('uses annual return in forecasts', () => {
  const now = new Date(2026, 0, 1);
  const future = new Date(2027, 0, 1);
  const snapshot = normalizeSnapshot({
    version: 3,
    monthlyIncome: 20_000,
    monthlyExpense: 8_000,
    annualReturnRate: 0.12,
    balanceBase: 100_000,
    balanceAnchor: now.toISOString(),
    currencyCode: 'CNY',
    transactions: []
  }, now);
  assert.ok(projectedBalance(snapshot, future, now) > 100_000 + 12_000 * 12);

  const savingsReturn = normalizeSnapshot({
    version: 5,
    monthlyIncome: 0,
    monthlyExpense: 0,
    annualReturnRate: 0.10,
    savingsBase: 100_000,
    debtBase: 40_000,
    balanceAnchor: now.toISOString(),
    currencyCode: 'CNY',
    transactions: []
  }, now);
  assert.ok(projectedBalance(savingsReturn, future, now) > 69_900);
});

test('fits repeated ledger entries into a weekly forecast pattern', () => {
  const first = new Date(2026, 0, 1, 12);
  const second = new Date(2026, 0, 8, 12);
  const forecastStart = new Date(2026, 0, 9, 12);
  const forecastEnd = new Date(2026, 0, 29, 12);
  const entries = [first, second].map((date, index) => ({
    id: `coffee-${index}`,
    kind: 'expense',
    amount: 10,
    category: '餐饮',
    note: '咖啡',
    date: date.toISOString(),
    isScheduled: false
  }));
  const snapshot = normalizeSnapshot({
    version: 3,
    monthlyIncome: 0,
    monthlyExpense: 0,
    annualReturnRate: 0,
    balanceBase: 100,
    balanceAnchor: forecastStart.toISOString(),
    currencyCode: 'CNY',
    transactions: entries
  }, forecastStart);
  const patterns = recurringLedgerPatterns(snapshot, forecastStart);
  assert.equal(patterns.length, 1);
  assert.equal(patterns[0].recurrence.key, 'weekly');
  assert.equal(patterns[0].amount, 10);
  assert.equal(projectedBalance(snapshot, forecastEnd, forecastStart), 70);

  const actualDate = new Date(2026, 0, 15, 12);
  const fitted = normalizeSnapshot({
    ...snapshot,
    savingsBase: 90,
    balanceAnchor: actualDate.toISOString(),
    transactions: [...entries, {
      id: 'coffee-actual',
      kind: 'expense',
      amount: 10,
      category: '餐饮',
      note: '咖啡',
      date: actualDate.toISOString(),
      isScheduled: false
    }]
  }, actualDate);
  assert.equal(projectedBalance(fitted, new Date(2026, 0, 22, 12), actualDate), 80);
});

test('keeps future transactions pending and applies them once when due', () => {
  const now = new Date(2026, 0, 1);
  const future = new Date(2027, 0, 1);
  let snapshot = updateConfiguration(defaultSnapshot(now), {
    monthlyIncome: 0,
    monthlyExpense: 0,
    annualReturnRate: 0,
    currentSavings: 1_200_000,
    currencyCode: 'CNY'
  }, now);
  snapshot = addScheduledTransaction(snapshot, {
    kind: 'expense', amount: 1_000_000, category: '购房', note: '', date: future,
    scheduleRecurrence: 'once', scheduleWeekdays: []
  }, now);

  assert.equal(snapshot.transactions[0].isScheduled, true);
  assert.equal(balanceAt(snapshot, now), 1_200_000);
  assert.equal(balanceAt(snapshot, future), 200_000);
  assert.equal(projectedBalance(snapshot, future, now), 200_000);
  snapshot = deleteTransactions(snapshot, [snapshot.transactions[0].id], now);
  assert.equal(balanceAt(snapshot, now), 1_200_000);
});

test('applies daily and selected-weekday scheduled entries at each occurrence', () => {
  const now = new Date(2026, 0, 1, 9);
  let snapshot = updateConfiguration(defaultSnapshot(now), {
    monthlyIncome: 0,
    monthlyExpense: 0,
    annualReturnRate: 0,
    currentSavings: 1_000,
    currencyCode: 'CNY'
  }, now);
  snapshot = addScheduledTransaction(snapshot, {
    kind: 'income', amount: 5, category: '其他收入', note: '每日签到',
    date: new Date(2026, 0, 2, 9), scheduleRecurrence: 'daily', scheduleWeekdays: []
  }, now);
  snapshot = addScheduledTransaction(snapshot, {
    kind: 'expense', amount: 10, category: '餐饮', note: '工作日咖啡',
    date: new Date(2026, 0, 2, 10), scheduleRecurrence: 'weekly', scheduleWeekdays: [2, 4]
  }, now);

  const end = new Date(2026, 0, 14, 10);
  const occurrences = scheduledOccurrences(snapshot, now, end);
  const dailyCount = occurrences.filter((item) => item.transaction.note === '每日签到').length;
  const coffeeCount = occurrences.filter((item) => item.transaction.note === '工作日咖啡').length;
  assert.equal(dailyCount, 13);
  assert.equal(coffeeCount, 4);
  assert.equal(balanceAt(snapshot, end), 1_025);
  assert.equal(projectedBalance(snapshot, end, now), 1_025);
});

test('keeps month-end schedules anchored after shorter months', () => {
  const now = new Date(2026, 0, 1, 9);
  let snapshot = defaultSnapshot(now);
  snapshot = addScheduledTransaction(snapshot, {
    kind: 'income', amount: 1, category: '其他收入', note: '月末',
    date: new Date(2026, 0, 31, 9), scheduleRecurrence: 'monthly', scheduleWeekdays: []
  }, now);
  const occurrences = scheduledOccurrences(snapshot, now, new Date(2026, 2, 31, 9));
  assert.deepEqual(occurrences.map((item) => [item.date.getMonth() + 1, item.date.getDate()]), [
    [1, 31], [2, 28], [3, 31]
  ]);
});
