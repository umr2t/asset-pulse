export function defaultSnapshot(now = new Date()) {
  return {
    version: 1,
    monthlyIncome: 0,
    monthlyExpense: 0,
    balanceBase: 0,
    balanceAnchor: now.toISOString(),
    currencyCode: 'CNY',
    transactions: []
  };
}

export function normalizeSnapshot(input, now = new Date()) {
  const fallback = defaultSnapshot(now);
  if (!input || typeof input !== 'object') return fallback;

  const safeNumber = (value, defaultValue = 0) => {
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : defaultValue;
  };

  const anchor = new Date(input.balanceAnchor);
  const transactions = Array.isArray(input.transactions)
    ? input.transactions
        .filter((item) => item && ['income', 'expense'].includes(item.kind) && safeNumber(item.amount) > 0)
        .map((item) => ({
          id: String(item.id || crypto.randomUUID()),
          kind: item.kind,
          amount: safeNumber(item.amount),
          category: String(item.category || '其他'),
          note: String(item.note || ''),
          date: Number.isNaN(new Date(item.date).getTime()) ? now.toISOString() : new Date(item.date).toISOString()
        }))
        .sort((a, b) => new Date(b.date) - new Date(a.date))
    : [];

  return {
    version: 1,
    monthlyIncome: Math.max(safeNumber(input.monthlyIncome), 0),
    monthlyExpense: Math.max(safeNumber(input.monthlyExpense), 0),
    balanceBase: safeNumber(input.balanceBase),
    balanceAnchor: Number.isNaN(anchor.getTime()) ? now.toISOString() : anchor.toISOString(),
    currencyCode: ['CNY', 'USD', 'HKD', 'EUR', 'JPY', 'GBP'].includes(input.currencyCode)
      ? input.currencyCode
      : 'CNY',
    transactions
  };
}

export function recurringAccrual(startValue, endValue, monthlyIncome, monthlyExpense) {
  const start = new Date(startValue);
  const end = new Date(endValue);
  if (Number.isNaN(start.getTime()) || Number.isNaN(end.getTime()) || end <= start) return 0;

  const netMonthly = Number(monthlyIncome) - Number(monthlyExpense);
  if (!Number.isFinite(netMonthly) || netMonthly === 0) return 0;

  let cursor = new Date(start);
  let total = 0;
  while (cursor < end) {
    const monthStart = new Date(cursor.getFullYear(), cursor.getMonth(), 1);
    const monthEnd = new Date(cursor.getFullYear(), cursor.getMonth() + 1, 1);
    const segmentEnd = end < monthEnd ? end : monthEnd;
    total += netMonthly * ((segmentEnd - cursor) / (monthEnd - monthStart));
    cursor = segmentEnd;
  }
  return total;
}

export function balanceAt(snapshot, now = new Date()) {
  return snapshot.balanceBase + recurringAccrual(
    snapshot.balanceAnchor,
    now,
    snapshot.monthlyIncome,
    snapshot.monthlyExpense
  );
}

export function secondsInMonth(now = new Date()) {
  const start = new Date(now.getFullYear(), now.getMonth(), 1);
  const end = new Date(now.getFullYear(), now.getMonth() + 1, 1);
  return (end - start) / 1000;
}

export function monthProgress(now = new Date()) {
  const start = new Date(now.getFullYear(), now.getMonth(), 1);
  const end = new Date(now.getFullYear(), now.getMonth() + 1, 1);
  return Math.min(Math.max((now - start) / (end - start), 0), 1);
}

export function ledgerSummary(snapshot, now = new Date()) {
  return snapshot.transactions.reduce(
    (summary, transaction) => {
      const date = new Date(transaction.date);
      if (date.getFullYear() !== now.getFullYear() || date.getMonth() !== now.getMonth()) return summary;
      summary[transaction.kind] += transaction.amount;
      return summary;
    },
    { income: 0, expense: 0 }
  );
}

export function projections(snapshot, now = new Date(), count = 6) {
  const currentBalance = balanceAt(snapshot, now);
  return Array.from({ length: count + 1 }, (_, offset) => {
    const future = new Date(now);
    future.setMonth(future.getMonth() + offset);
    return {
      date: future,
      balance: currentBalance + recurringAccrual(
        now,
        future,
        snapshot.monthlyIncome,
        snapshot.monthlyExpense
      )
    };
  });
}

export function updateConfiguration(snapshot, values, now = new Date()) {
  return normalizeSnapshot({
    ...snapshot,
    monthlyIncome: Math.max(Number(values.monthlyIncome) || 0, 0),
    monthlyExpense: Math.max(Number(values.monthlyExpense) || 0, 0),
    balanceBase: Number(values.currentBalance) || 0,
    balanceAnchor: now.toISOString(),
    currencyCode: values.currencyCode
  }, now);
}

export function addTransaction(snapshot, transaction, now = new Date()) {
  const settledBalance = balanceAt(snapshot, now);
  const amount = Math.abs(Number(transaction.amount));
  if (!Number.isFinite(amount) || amount <= 0) return snapshot;

  const entry = {
    id: crypto.randomUUID(),
    kind: transaction.kind === 'income' ? 'income' : 'expense',
    amount,
    category: String(transaction.category || '其他'),
    note: String(transaction.note || '').trim(),
    date: new Date(transaction.date || now).toISOString()
  };

  return normalizeSnapshot({
    ...snapshot,
    balanceBase: settledBalance + (entry.kind === 'income' ? amount : -amount),
    balanceAnchor: now.toISOString(),
    transactions: [entry, ...snapshot.transactions]
  }, now);
}

export function deleteTransactions(snapshot, ids, now = new Date()) {
  const selected = new Set(ids);
  const settledBalance = balanceAt(snapshot, now);
  const removedEffect = snapshot.transactions
    .filter((item) => selected.has(item.id))
    .reduce((total, item) => total + (item.kind === 'income' ? item.amount : -item.amount), 0);

  return normalizeSnapshot({
    ...snapshot,
    balanceBase: settledBalance - removedEffect,
    balanceAnchor: now.toISOString(),
    transactions: snapshot.transactions.filter((item) => !selected.has(item.id))
  }, now);
}
