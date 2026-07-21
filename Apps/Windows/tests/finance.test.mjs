import test from 'node:test';
import assert from 'node:assert/strict';
import {
  addTransaction,
  balanceAt,
  defaultSnapshot,
  deleteTransactions,
  recurringAccrual,
  updateConfiguration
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

test('updates configuration and handles debt balances', () => {
  const now = new Date(2026, 6, 21, 12);
  const updated = updateConfiguration(defaultSnapshot(now), {
    monthlyIncome: 10_000,
    monthlyExpense: 12_000,
    currentBalance: -5_000,
    currencyCode: 'CNY'
  }, now);
  assert.equal(balanceAt(updated, now), -5_000);
  assert.equal(updated.monthlyExpense, 12_000);
});

test('adding and deleting a transaction adjusts the live balance', () => {
  const now = new Date(2026, 6, 21, 12);
  let snapshot = updateConfiguration(defaultSnapshot(now), {
    monthlyIncome: 0,
    monthlyExpense: 0,
    currentBalance: 1_000,
    currencyCode: 'CNY'
  }, now);
  snapshot = addTransaction(snapshot, {
    kind: 'expense', amount: 125.5, category: '购物', note: '键盘', date: now
  }, now);
  assert.equal(balanceAt(snapshot, now), 874.5);
  const id = snapshot.transactions[0].id;
  snapshot = deleteTransactions(snapshot, [id], now);
  assert.equal(balanceAt(snapshot, now), 1_000);
  assert.equal(snapshot.transactions.length, 0);
});
