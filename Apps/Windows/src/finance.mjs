export function defaultSnapshot(now = new Date()) {
  return {
    version: 5,
    monthlyIncome: 0,
    monthlyExpense: 0,
    annualReturnRate: 0,
    savingsBase: 0,
    debtBase: 0,
    balanceAnchor: now.toISOString(),
    currencyCode: 'CNY',
    transactions: []
  };
}

export function tutorialSnapshot(now = new Date()) {
  const shifted = (days, hours = 0) => {
    const result = new Date(now);
    result.setDate(result.getDate() + days);
    result.setHours(result.getHours() + hours);
    return result;
  };
  const weeklyStart = shifted(2, 1);

  return normalizeSnapshot({
    version: 5,
    monthlyIncome: 25_000,
    monthlyExpense: 12_800,
    annualReturnRate: 0.045,
    savingsBase: 326_500,
    debtBase: 40_000,
    balanceAnchor: now.toISOString(),
    currencyCode: 'CNY',
    transactions: [
      { id: 'tutorial-coffee-3', kind: 'expense', amount: 18, category: '餐饮', note: '咖啡', date: shifted(-3), isScheduled: false },
      { id: 'tutorial-shopping', kind: 'expense', amount: 368, category: '购物', note: '生活用品', date: shifted(-1, -2), isScheduled: false },
      { id: 'tutorial-coffee-2', kind: 'expense', amount: 18, category: '餐饮', note: '咖啡', date: shifted(-10), isScheduled: false },
      { id: 'tutorial-side-job', kind: 'income', amount: 4_200, category: '副业', note: '设计项目结款', date: shifted(-12), isScheduled: false },
      { id: 'tutorial-coffee-1', kind: 'expense', amount: 18, category: '餐饮', note: '咖啡', date: shifted(-17), isScheduled: false },
      { id: 'tutorial-rent', kind: 'expense', amount: 5_500, category: '居住', note: '房租', date: shifted(5, 1), isScheduled: true, scheduleRecurrence: 'monthly' },
      {
        id: 'tutorial-commute', kind: 'expense', amount: 120, category: '交通', note: '通勤',
        date: weeklyStart, isScheduled: true, scheduleRecurrence: 'weekly', scheduleWeekdays: [weeklyStart.getDay() + 1]
      },
      { id: 'tutorial-trip', kind: 'expense', amount: 26_000, category: '大额计划', note: '旅行预算', date: shifted(75), isScheduled: true, scheduleRecurrence: 'once' },
      { id: 'tutorial-bonus', kind: 'income', amount: 30_000, category: '奖金', note: '年终奖', date: shifted(165), isScheduled: true, scheduleRecurrence: 'yearly' }
    ]
  }, now);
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
        .map((item) => {
          const isScheduled = item.isScheduled === true;
          const recurrence = ['once', 'daily', 'weekly', 'monthly', 'yearly'].includes(item.scheduleRecurrence)
            ? item.scheduleRecurrence
            : 'once';
          return {
            id: String(item.id || crypto.randomUUID()),
            kind: item.kind,
            amount: safeNumber(item.amount),
            category: String(item.category || '其他'),
            note: String(item.note || ''),
            date: Number.isNaN(new Date(item.date).getTime()) ? now.toISOString() : new Date(item.date).toISOString(),
            isScheduled,
            scheduleRecurrence: isScheduled ? recurrence : 'once',
            scheduleWeekdays: [...new Set(
              (Array.isArray(item.scheduleWeekdays) ? item.scheduleWeekdays : [])
                .map(Number)
                .filter((weekday) => Number.isInteger(weekday) && weekday >= 1 && weekday <= 7)
            )].sort((a, b) => a - b)
          };
        })
        .sort((a, b) => new Date(b.date) - new Date(a.date))
    : [];

  const hasPositionFields = Object.hasOwn(input, 'savingsBase') || Object.hasOwn(input, 'debtBase');
  const legacyBalance = safeNumber(input.balanceBase);

  return {
    version: 5,
    monthlyIncome: Math.max(safeNumber(input.monthlyIncome), 0),
    monthlyExpense: Math.max(safeNumber(input.monthlyExpense), 0),
    annualReturnRate: Math.min(Math.max(safeNumber(input.annualReturnRate), -0.99), 10),
    savingsBase: hasPositionFields
      ? safeNumber(input.savingsBase)
      : Math.max(legacyBalance, 0),
    debtBase: hasPositionFields
      ? Math.max(safeNumber(input.debtBase), 0)
      : Math.max(-legacyBalance, 0),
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

export function financialPositionAt(snapshot, now = new Date()) {
  const scheduledEffect = scheduledOccurrences(snapshot, new Date(snapshot.balanceAnchor), now)
    .reduce((total, occurrence) => (
      total + (occurrence.transaction.kind === 'income' ? occurrence.transaction.amount : -occurrence.transaction.amount)
    ), 0);

  const cashPosition = snapshot.savingsBase + recurringAccrual(
    snapshot.balanceAnchor,
    now,
    snapshot.monthlyIncome,
    snapshot.monthlyExpense
  ) + scheduledEffect;
  const savings = Math.max(cashPosition, 0);
  const debt = snapshot.debtBase + Math.max(-cashPosition, 0);
  return { savings, debt, netWorth: savings - debt };
}

export function balanceAt(snapshot, now = new Date()) {
  return financialPositionAt(snapshot, now).netWorth;
}

export function secondsInMonth(now = new Date()) {
  const start = new Date(now.getFullYear(), now.getMonth(), 1);
  const end = new Date(now.getFullYear(), now.getMonth() + 1, 1);
  return (end - start) / 1000;
}

export function ledgerSummary(snapshot, now = new Date()) {
  const summary = snapshot.transactions.reduce(
    (summary, transaction) => {
      const date = new Date(transaction.date);
      if (date.getFullYear() !== now.getFullYear()
        || date.getMonth() !== now.getMonth()
        || transaction.isScheduled) return summary;
      summary[transaction.kind] += transaction.amount;
      return summary;
    },
    { income: 0, expense: 0 }
  );
  const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);
  scheduledOccurrences(snapshot, new Date(monthStart.getTime() - 1), now).forEach((occurrence) => {
    summary[occurrence.transaction.kind] += occurrence.transaction.amount;
  });
  return summary;
}

const ledgerRecurrences = [
  { key: 'daily', title: '每天', expectedDays: 1, toleranceDays: 0.45 },
  { key: 'weekly', title: '每周', expectedDays: 7, toleranceDays: 2 },
  { key: 'biweekly', title: '每两周', expectedDays: 14, toleranceDays: 3 },
  { key: 'monthly', title: '每月', expectedDays: 30.4375, toleranceDays: 8 },
  { key: 'quarterly', title: '每季度', expectedDays: 91.3125, toleranceDays: 20 },
  { key: 'yearly', title: '每年', expectedDays: 365.2425, toleranceDays: 45 }
];

function median(values) {
  if (!values.length) return null;
  const sorted = [...values].sort((a, b) => a - b);
  const middle = Math.floor(sorted.length / 2);
  return sorted.length % 2 === 0 ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle];
}

function dateAfterRecurrence(value, recurrence) {
  const date = new Date(value);
  switch (recurrence.key) {
    case 'daily': date.setDate(date.getDate() + 1); break;
    case 'weekly': date.setDate(date.getDate() + 7); break;
    case 'biweekly': date.setDate(date.getDate() + 14); break;
    case 'monthly': return addCalendarMonths(date, 1);
    case 'quarterly': return addCalendarMonths(date, 3);
    default: return addCalendarMonths(date, 12);
  }
  return date;
}

function addCalendarMonths(value, months) {
  const date = new Date(value);
  const originalDay = date.getDate();
  date.setDate(1);
  date.setMonth(date.getMonth() + months);
  const lastDay = new Date(date.getFullYear(), date.getMonth() + 1, 0).getDate();
  date.setDate(Math.min(originalDay, lastDay));
  return date;
}

function normalizedScheduleWeekdays(transaction) {
  const values = (transaction.scheduleWeekdays || [])
    .map(Number)
    .filter((weekday) => Number.isInteger(weekday) && weekday >= 1 && weekday <= 7);
  return values.length ? [...new Set(values)].sort((a, b) => a - b) : [new Date(transaction.date).getDay() + 1];
}

export function scheduleTitle(transaction) {
  if (!transaction.isScheduled) return '实时入账';
  const recurrence = transaction.scheduleRecurrence || 'once';
  if (recurrence === 'once') return '单次预约';
  if (recurrence === 'daily') return '每天';
  if (recurrence === 'weekly') {
    const names = { 1: '日', 2: '一', 3: '二', 4: '三', 5: '四', 6: '五', 7: '六' };
    return `每周${normalizedScheduleWeekdays(transaction).map((weekday) => names[weekday]).join('、')}`;
  }
  const start = new Date(transaction.date);
  if (recurrence === 'monthly') return `每月 ${start.getDate()} 日`;
  return `每年 ${start.getMonth() + 1} 月 ${start.getDate()} 日`;
}

export function scheduledOccurrencesForTransaction(transaction, startValue, endValue) {
  const start = new Date(startValue);
  const end = new Date(endValue);
  const first = new Date(transaction.date);
  if (!transaction.isScheduled || Number.isNaN(first.getTime()) || end <= start) return [];
  const recurrence = transaction.scheduleRecurrence || 'once';
  if (recurrence === 'once') {
    return first > start && first <= end ? [{ transaction, date: first }] : [];
  }

  const occurrences = [];
  if (recurrence === 'daily' || recurrence === 'weekly') {
    const weekdays = normalizedScheduleWeekdays(transaction);
    const cursor = new Date(Math.max(first.getTime(), start.getTime()));
    let day = new Date(cursor.getFullYear(), cursor.getMonth(), cursor.getDate(), first.getHours(), first.getMinutes(), first.getSeconds(), first.getMilliseconds());
    while (day <= end) {
      if (day >= first && day > start && (recurrence === 'daily' || weekdays.includes(day.getDay() + 1))) {
        occurrences.push({ transaction, date: new Date(day) });
      }
      day.setDate(day.getDate() + 1);
    }
    return occurrences;
  }

  let offset = 0;
  let occurrence = new Date(first);
  const monthStep = recurrence === 'monthly' ? 1 : 12;
  while (occurrence <= start) {
    offset += monthStep;
    occurrence = addCalendarMonths(first, offset);
  }
  while (occurrence <= end) {
    occurrences.push({ transaction, date: occurrence });
    offset += monthStep;
    occurrence = addCalendarMonths(first, offset);
  }
  return occurrences;
}

export function scheduledOccurrences(snapshot, startValue, endValue) {
  return snapshot.transactions
    .filter((transaction) => transaction.isScheduled)
    .flatMap((transaction) => scheduledOccurrencesForTransaction(transaction, startValue, endValue))
    .sort((a, b) => a.date - b.date);
}

export function nextScheduledOccurrence(transaction, afterValue = new Date()) {
  const after = new Date(afterValue);
  if (!transaction.isScheduled) return null;
  if ((transaction.scheduleRecurrence || 'once') === 'once') {
    const date = new Date(transaction.date);
    return date > after ? { transaction, date } : null;
  }
  const horizon = addCalendarMonths(after, 24);
  return scheduledOccurrencesForTransaction(transaction, after, horizon)[0] || null;
}

export function recurringLedgerPatterns(snapshot, now = new Date()) {
  const lookbackStart = new Date(now);
  lookbackStart.setFullYear(lookbackStart.getFullYear() - 3);
  const groups = new Map();

  snapshot.transactions
    .filter((item) => !item.isScheduled && new Date(item.date) >= lookbackStart && new Date(item.date) <= now)
    .forEach((item) => {
      const normalizedNote = item.note.trim().toLocaleLowerCase('zh-CN');
      const detail = normalizedNote || Number(item.amount).toFixed(2);
      const signature = `${item.kind}|${item.category.toLocaleLowerCase('zh-CN')}|${detail}`;
      groups.set(signature, [...(groups.get(signature) || []), item]);
    });

  return [...groups.entries()].flatMap(([signature, transactions]) => {
    const sorted = [...transactions].sort((a, b) => new Date(a.date) - new Date(b.date));
    if (sorted.length < 2) return [];
    const intervals = sorted.slice(1).map((item, index) => (
      new Date(item.date) - new Date(sorted[index].date)
    ) / 86_400_000);
    const medianInterval = median(intervals);
    const recurrence = ledgerRecurrences.reduce((best, candidate) => (
      Math.abs(candidate.expectedDays - medianInterval) < Math.abs(best.expectedDays - medianInterval)
        ? candidate
        : best
    ));
    if (Math.abs(recurrence.expectedDays - medianInterval) > recurrence.toleranceDays) return [];
    const matchingIntervals = intervals.filter(
      (interval) => Math.abs(interval - recurrence.expectedDays) <= recurrence.toleranceDays
    ).length;
    if (matchingIntervals < Math.max(1, Math.ceil(intervals.length * 0.60))) return [];

    const latest = sorted.at(-1);
    return [{
      id: signature,
      kind: latest.kind,
      category: latest.category,
      note: latest.note,
      amount: median(sorted.slice(-6).map((item) => item.amount)),
      recurrence,
      lastDate: new Date(latest.date),
      sampleCount: sorted.length
    }];
  }).sort((a, b) => b.lastDate - a.lastDate);
}

function forecastEvents(snapshot, patterns, start, target) {
  const events = scheduledOccurrences(snapshot, start, target)
    .map((occurrence) => ({
      date: occurrence.date,
      signedAmount: occurrence.transaction.kind === 'income'
        ? occurrence.transaction.amount
        : -occurrence.transaction.amount
    }));

  patterns.forEach((pattern) => {
    let occurrence = dateAfterRecurrence(pattern.lastDate, pattern.recurrence);
    while (occurrence <= start) occurrence = dateAfterRecurrence(occurrence, pattern.recurrence);
    while (occurrence <= target) {
      events.push({
        date: occurrence,
        signedAmount: pattern.kind === 'income' ? pattern.amount : -pattern.amount
      });
      occurrence = dateAfterRecurrence(occurrence, pattern.recurrence);
    }
  });
  return events.sort((a, b) => a.date - b.date);
}

export function projectedBalance(
  snapshot,
  targetValue,
  now = new Date(),
  knownPatterns = null,
  knownEvents = null
) {
  const target = new Date(targetValue);
  let projected = balanceAt(snapshot, now);
  if (Number.isNaN(target.getTime()) || target <= now) return projected;

  const monthlyNet = snapshot.monthlyIncome - snapshot.monthlyExpense;
  const annualRate = Math.min(Math.max(Number(snapshot.annualReturnRate) || 0, -0.99), 10);
  const millisecondsPerYear = 365.2425 * 24 * 60 * 60 * 1000;
  const patterns = knownPatterns || recurringLedgerPatterns(snapshot, now);
  const events = knownEvents || forecastEvents(snapshot, patterns, now, target);
  let eventIndex = 0;
  let cursor = new Date(now);

  while (cursor < target) {
    const monthStart = new Date(cursor.getFullYear(), cursor.getMonth(), 1);
    const monthEnd = new Date(cursor.getFullYear(), cursor.getMonth() + 1, 1);
    const nextEventDate = eventIndex < events.length
      ? events[eventIndex].date
      : target;
    const segmentEnd = new Date(Math.min(target, monthEnd, nextEventDate));
    const duration = segmentEnd - cursor;
    const cashFlow = monthlyNet * (duration / (monthEnd - monthStart));
    const returnFactor = (1 + annualRate) ** (duration / millisecondsPerYear) - 1;
    const investableBalance = Math.max(projected + snapshot.debtBase + cashFlow * 0.5, 0);
    projected += cashFlow + investableBalance * returnFactor;
    cursor = segmentEnd;

    while (eventIndex < events.length && events[eventIndex].date <= cursor) {
      projected += events[eventIndex].signedAmount;
      eventIndex += 1;
    }
  }
  return projected;
}

export function projectedChangeOverDays(snapshot, days, now = new Date()) {
  const horizonDays = Math.max(Math.trunc(Number(days) || 0), 0);
  if (horizonDays === 0) return 0;

  const target = new Date(now);
  target.setDate(target.getDate() + horizonDays);
  return projectedBalance(snapshot, target, now) - balanceAt(snapshot, now);
}

export function projectionSeries(snapshot, now = new Date(), endValue, stepDays = 3) {
  const end = new Date(endValue);
  const duration = Math.max(end - now, 1);
  const step = Math.max(Number(stepDays) || 3, 1) * 86_400_000;
  const count = Math.max(Math.ceil(duration / step), 1);
  const patterns = recurringLedgerPatterns(snapshot, now);
  const events = forecastEvents(snapshot, patterns, now, end);
  const timestamps = Array.from(
    { length: count + 1 },
    (_, index) => now.getTime() + duration * (index / count)
  );

  snapshot.transactions.filter((transaction) => transaction.isScheduled).forEach((transaction) => {
    const occurrences = scheduledOccurrencesForTransaction(transaction, now, end);
    const stride = Math.max(Math.ceil(occurrences.length / 500), 1);
    occurrences.filter((_, index) => index % stride === 0 || index === occurrences.length - 1).forEach((occurrence) => {
      const timestamp = occurrence.date.getTime();
      timestamps.push(Math.max(now.getTime(), timestamp - 1_000), timestamp);
    });
  });

  const dates = [...new Set(timestamps)].sort((a, b) => a - b).map((timestamp) => new Date(timestamp));
  const balances = projectedBalancesAtDates(snapshot, dates, now, events);
  return dates.map((date, index) => ({ date, balance: balances[index] }));
}

export function projections(snapshot, now = new Date(), count = 6) {
  const patterns = recurringLedgerPatterns(snapshot, now);
  const finalDate = new Date(now);
  finalDate.setMonth(finalDate.getMonth() + count);
  const events = forecastEvents(snapshot, patterns, now, finalDate);
  const dates = Array.from({ length: count + 1 }, (_, offset) => {
    const future = new Date(now);
    future.setMonth(future.getMonth() + offset);
    return future;
  });
  const balances = projectedBalancesAtDates(snapshot, dates, now, events);
  return dates.map((date, index) => ({ date, balance: balances[index] }));
}

function projectedBalancesAtDates(snapshot, dates, now, events) {
  const monthlyNet = snapshot.monthlyIncome - snapshot.monthlyExpense;
  const annualRate = Math.min(Math.max(Number(snapshot.annualReturnRate) || 0, -0.99), 10);
  const millisecondsPerYear = 365.2425 * 24 * 60 * 60 * 1000;
  let projected = balanceAt(snapshot, now);
  let cursor = new Date(now);
  let eventIndex = 0;

  return dates.map((target) => {
    if (target <= now) return projected;
    while (cursor < target) {
      const monthStart = new Date(cursor.getFullYear(), cursor.getMonth(), 1);
      const monthEnd = new Date(cursor.getFullYear(), cursor.getMonth() + 1, 1);
      const nextEventDate = eventIndex < events.length ? events[eventIndex].date : target;
      const segmentEnd = new Date(Math.min(target, monthEnd, nextEventDate));
      const duration = segmentEnd - cursor;
      const cashFlow = monthlyNet * (duration / (monthEnd - monthStart));
      const returnFactor = (1 + annualRate) ** (duration / millisecondsPerYear) - 1;
      const investableBalance = Math.max(projected + snapshot.debtBase + cashFlow * 0.5, 0);
      projected += cashFlow + investableBalance * returnFactor;
      cursor = segmentEnd;

      while (eventIndex < events.length && events[eventIndex].date <= cursor) {
        projected += events[eventIndex].signedAmount;
        eventIndex += 1;
      }
    }
    return projected;
  });
}

export function updateConfiguration(snapshot, values, now = new Date()) {
  return normalizeSnapshot({
    ...snapshot,
    monthlyIncome: Math.max(Number(values.monthlyIncome) || 0, 0),
    monthlyExpense: Math.max(Number(values.monthlyExpense) || 0, 0),
    annualReturnRate: Math.min(Math.max(Number(values.annualReturnRate) || 0, -0.99), 10),
    savingsBase: Math.max(Number(values.currentSavings) || 0, 0),
    debtBase: Math.max(Number(values.currentDebt) || 0, 0),
    balanceAnchor: now.toISOString(),
    currencyCode: values.currencyCode
  }, now);
}

export function addTransaction(snapshot, transaction, now = new Date()) {
  const settledPosition = financialPositionAt(snapshot, now);
  const settledSavingsBase = settledPosition.netWorth + snapshot.debtBase;
  const amount = Math.abs(Number(transaction.amount));
  if (!Number.isFinite(amount) || amount <= 0) return snapshot;

  const entry = {
    id: crypto.randomUUID(),
    kind: transaction.kind === 'income' ? 'income' : 'expense',
    amount,
    category: String(transaction.category || '其他'),
    note: String(transaction.note || '').trim(),
    date: now.toISOString(),
    isScheduled: false,
    scheduleRecurrence: 'once',
    scheduleWeekdays: []
  };
  return normalizeSnapshot({
    ...snapshot,
    savingsBase: settledSavingsBase + (entry.kind === 'income' ? amount : -amount),
    debtBase: snapshot.debtBase,
    balanceAnchor: now.toISOString(),
    transactions: [entry, ...snapshot.transactions]
  }, now);
}

export function addScheduledTransaction(snapshot, transaction, now = new Date()) {
  const amount = Math.abs(Number(transaction.amount));
  const startDate = new Date(transaction.date);
  if (!Number.isFinite(amount) || amount <= 0 || Number.isNaN(startDate.getTime()) || startDate <= now) {
    return snapshot;
  }
  const recurrence = ['daily', 'weekly', 'monthly', 'yearly'].includes(transaction.scheduleRecurrence)
    ? transaction.scheduleRecurrence
    : 'once';
  const weekdays = recurrence === 'weekly'
    ? [...new Set((transaction.scheduleWeekdays || []).map(Number).filter((weekday) => weekday >= 1 && weekday <= 7))]
    : [];
  if (recurrence === 'weekly' && weekdays.length === 0) return snapshot;

  const entry = {
    id: crypto.randomUUID(),
    kind: transaction.kind === 'income' ? 'income' : 'expense',
    amount,
    category: String(transaction.category || '其他'),
    note: String(transaction.note || '').trim(),
    date: startDate.toISOString(),
    isScheduled: true,
    scheduleRecurrence: recurrence,
    scheduleWeekdays: weekdays.sort((a, b) => a - b)
  };
  const settledPosition = financialPositionAt(snapshot, now);
  return normalizeSnapshot({
    ...snapshot,
    savingsBase: settledPosition.netWorth + snapshot.debtBase,
    debtBase: snapshot.debtBase,
    balanceAnchor: now.toISOString(),
    transactions: [entry, ...snapshot.transactions]
  }, now);
}

export function updateTransaction(snapshot, id, values, now = new Date()) {
  const index = snapshot.transactions.findIndex((item) => item.id === id);
  const amount = Math.abs(Number(values.amount));
  if (index < 0 || !Number.isFinite(amount) || amount <= 0) return snapshot;

  const original = snapshot.transactions[index];
  const kind = values.kind === 'income' ? 'income' : 'expense';
  const originalDate = new Date(original.date);
  const originalRecurrence = original.scheduleRecurrence || 'once';
  const editsActiveSchedule = original.isScheduled
    && (originalRecurrence !== 'once' || originalDate > now);
  if (Object.hasOwn(values, 'date') && !editsActiveSchedule) return snapshot;
  const settledPosition = financialPositionAt(snapshot, now);
  const settledSavingsBase = settledPosition.netWorth + snapshot.debtBase;
  let replacement;
  let savingsBase = settledSavingsBase;

  if (editsActiveSchedule) {
    const startDate = new Date(values.date);
    if (Number.isNaN(startDate.getTime()) || startDate <= now) return snapshot;
    const recurrence = ['daily', 'weekly', 'monthly', 'yearly'].includes(values.scheduleRecurrence)
      ? values.scheduleRecurrence
      : 'once';
    const weekdays = recurrence === 'weekly'
      ? [...new Set((values.scheduleWeekdays || [])
          .map(Number)
          .filter((weekday) => Number.isInteger(weekday) && weekday >= 1 && weekday <= 7))]
          .sort((a, b) => a - b)
      : [];
    if (recurrence === 'weekly' && weekdays.length === 0) return snapshot;

    replacement = {
      ...original,
      kind,
      amount,
      category: String(values.category || '其他'),
      note: String(values.note || '').trim(),
      date: startDate.toISOString(),
      isScheduled: true,
      scheduleRecurrence: recurrence,
      scheduleWeekdays: weekdays
    };
  } else {
    const replacementSignedAmount = kind === 'income' ? amount : -amount;
    const originalSignedAmount = original.kind === 'income' ? original.amount : -original.amount;
    savingsBase += replacementSignedAmount - originalSignedAmount;
    replacement = {
      ...original,
      kind,
      amount,
      category: String(values.category || '其他'),
      note: String(values.note || '').trim()
    };
  }

  const transactions = [...snapshot.transactions];
  transactions[index] = replacement;
  return normalizeSnapshot({
    ...snapshot,
    savingsBase,
    debtBase: snapshot.debtBase,
    balanceAnchor: now.toISOString(),
    transactions
  }, now);
}

export function deleteTransactions(snapshot, ids, now = new Date()) {
  const selected = new Set(ids);
  const settledPosition = financialPositionAt(snapshot, now);
  const settledSavingsBase = settledPosition.netWorth + snapshot.debtBase;
  const removedEffect = snapshot.transactions
    .filter((item) => selected.has(item.id))
    .reduce((total, item) => {
      if (item.isScheduled) {
        if ((item.scheduleRecurrence || 'once') === 'once') {
          return total + (new Date(item.date) <= now
            ? (item.kind === 'income' ? item.amount : -item.amount)
            : 0);
        }
        return total + scheduledOccurrencesForTransaction(item, new Date(snapshot.balanceAnchor), now)
          .reduce((sum, occurrence) => (
            sum + (occurrence.transaction.kind === 'income'
              ? occurrence.transaction.amount
              : -occurrence.transaction.amount)
          ), 0);
      }
      return total + (item.kind === 'income' ? item.amount : -item.amount);
    }, 0);

  return normalizeSnapshot({
    ...snapshot,
    savingsBase: settledSavingsBase - removedEffect,
    debtBase: snapshot.debtBase,
    balanceAnchor: now.toISOString(),
    transactions: snapshot.transactions.filter((item) => !selected.has(item.id))
  }, now);
}
