import Chart from 'chart.js/auto';
import zoomPlugin from 'chartjs-plugin-zoom';
import { createIcons, icons } from 'lucide';
import { projectionRangeFromLeft, projectionYBounds } from '../chart-scale.mjs';
import {
  addScheduledTransaction,
  addTransaction,
  balanceAt,
  defaultSnapshot,
  deleteTransactions,
  financialPositionAt,
  ledgerSummary,
  normalizeSnapshot,
  projectedBalance,
  projectedChangeOverDays,
  projectionSeries,
  recurringLedgerPatterns,
  nextScheduledOccurrence,
  scheduleTitle,
  scheduledOccurrences,
  scheduledOccurrencesForTransaction,
  secondsInMonth,
  tutorialSnapshot,
  updateConfiguration,
  updateTransaction
} from '../finance.mjs';

Chart.register(zoomPlugin);

const incomeCategories = ['工资', '奖金', '投资收益', '副业', '退款', '其他收入'];
const expenseCategories = ['餐饮', '居住', '购房', '交通', '购物', '娱乐', '医疗', '教育', '人情', '大额计划', '其他支出'];
const projectionMaximumMonths = 360;
const millisecondsPerDay = 86_400_000;

let snapshot = defaultSnapshot();
let userSnapshot = defaultSnapshot();
let now = new Date();
let ledgerFilter = 'all';
let transactionKind = 'expense';
let scheduleKind = 'expense';
let scheduleWeekdays = new Set();
let selectedTransactions = new Set();
let editingTransactionId = null;
let projectionChart;
let compositionChart;
let toastTimer;
let projectionAnchorDate = new Date();
let projectionMaximumDays = 1;
let projectionInitialDays = 1;
let tutorialActive = false;
let tutorialStepIndex = -1;

const tutorialStorageKey = 'asset-pulse-tutorial-completed-v1';
const tutorialSteps = [
  {
    target: '.balance-panel', view: 'dashboard', title: '从实时净资产开始',
    detail: '这里按真实月份长度每秒结算资产。下方同时展示总存款、总负债和每秒净变化。当前看到的全部是教程示例。'
  },
  {
    target: '.month-panel', view: 'dashboard', title: '看清未来 30 天',
    detail: '月底余额与滚动 30 天净变化会综合月度计划、预约流水、历史规律和投资收益，不会因月底临近而机械缩小。'
  },
  {
    target: '.top-actions [data-action="settings"]', view: 'dashboard', title: '填写收支与资产负债',
    detail: '在财务设置中分别填写月度收入、月度支出、总存款、总负债和投资年化收益；净资产始终等于总存款减总负债。'
  },
  {
    target: '.top-actions [data-action="add"]', view: 'dashboard', title: '发生后，立即记一笔',
    detail: '已经发生的收入或支出直接记入当前时间，余额、台账和预测会立即同步校正。'
  },
  {
    target: '.top-actions [data-action="schedule"]', view: 'dashboard', title: '发生前，先预约',
    detail: '未来的大额计划可预约一次；房租、工资或通勤可设置每天、每周多选星期、每月或每年重复。'
  },
  {
    target: '.chart-panel.wide', view: 'dashboard', title: '拖动时间，观察决定',
    detail: '预测图可拖动、放大和缩小，最长查看未来 30 年。示例中的旅行、房租和奖金会在发生日改变曲线。'
  },
  {
    target: '#ledger-view .table-panel', view: 'ledger', title: '每一笔都有清楚去向',
    detail: '台账区分已入账与待发生，支持搜索、筛选、编辑和删除；重复的咖啡等流水还会被识别为后续预测规律。'
  },
  {
    target: '.top-actions [data-action="tutorial"]', view: 'dashboard', title: '示例与你的数据完全独立',
    detail: '教程从不写入账本。结束后会恢复你原来的数据，首次使用则回到干净账本；以后可随时点击“教程”重看。'
  }
];

const byId = (id) => document.getElementById(id);
const refreshIcons = () => createIcons({ icons });
const escapeHtml = (value) => String(value)
  .replaceAll('&', '&amp;')
  .replaceAll('<', '&lt;')
  .replaceAll('>', '&gt;')
  .replaceAll('"', '&quot;')
  .replaceAll("'", '&#039;');

function money(value, digits = 2, signed = false) {
  const absolute = Math.abs(value);
  const formatted = new Intl.NumberFormat('zh-CN', {
    style: 'currency',
    currency: snapshot.currencyCode,
    minimumFractionDigits: digits,
    maximumFractionDigits: digits
  }).format(absolute);
  if (value < 0) return `-${formatted}`;
  if (signed && value > 0) return `+${formatted}`;
  return formatted;
}

function shortMoney(value) {
  const symbol = { CNY: '¥', USD: '$', EUR: '€', GBP: '£', JPY: '¥', HKD: 'HK$' }[snapshot.currencyCode] || '';
  const absolute = Math.abs(value);
  const sign = value < 0 ? '-' : '';
  if (absolute >= 10000) return `${sign}${symbol}${(absolute / 10000).toFixed(1)}万`;
  if (absolute >= 1000) return `${sign}${symbol}${(absolute / 1000).toFixed(1)}千`;
  return `${sign}${symbol}${absolute.toFixed(0)}`;
}

function isFirstRun() {
  const position = financialPositionAt(snapshot, now);
  return snapshot.monthlyIncome === 0
    && snapshot.monthlyExpense === 0
    && position.savings < 0.0001
    && position.debt < 0.0001
    && snapshot.transactions.length === 0;
}

function currentMonthTransactions() {
  const recorded = snapshot.transactions.filter((item) => {
    const date = new Date(item.date);
    return !item.isScheduled && date.getFullYear() === now.getFullYear() && date.getMonth() === now.getMonth();
  });
  const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);
  return [...recorded, ...scheduledOccurrences(snapshot, new Date(monthStart.getTime() - 1), now)];
}

function renderLive() {
  now = new Date();
  const position = financialPositionAt(snapshot, now);
  const balance = position.netWorth;
  const seconds = secondsInMonth(now);
  const incomeRate = snapshot.monthlyIncome / seconds;
  const expenseRate = snapshot.monthlyExpense / seconds;
  const netRate = incomeRate - expenseRate;
  const monthEnd = new Date(now.getFullYear(), now.getMonth() + 1, 1);
  const futureScheduled = scheduledOccurrences(snapshot, now, monthEnd);
  const futureScheduledNet = futureScheduled.reduce(
    (total, occurrence) => total + (occurrence.transaction.kind === 'income'
      ? occurrence.transaction.amount
      : -occurrence.transaction.amount),
    0
  );
  const todayDay = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate());
  const monthEndDay = Date.UTC(now.getFullYear(), now.getMonth() + 1, 1);
  const daysUntilMonthEnd = Math.max(Math.round((monthEndDay - todayDay) / 86_400_000), 0);
  const monthEndBalance = projectedBalance(snapshot, monthEnd, now);
  const next30DayProjectedChange = projectedChangeOverDays(snapshot, 30, now);

  byId('sidebar-time').textContent = now.toLocaleTimeString('zh-CN', { hour12: false });
  byId('current-date').textContent = now.toLocaleString('zh-CN', {
    year: 'numeric', month: 'long', day: 'numeric', weekday: 'short', hour: '2-digit', minute: '2-digit'
  });
  byId('live-balance').textContent = money(balance, 4);
  byId('live-balance').classList.toggle('negative', balance < 0);
  byId('live-balance-title').textContent = balance >= 0 ? '实时净资产' : '实时净负债';
  byId('asset-value').textContent = money(position.savings);
  byId('debt-value').textContent = money(position.debt);
  byId('net-rate').textContent = money(netRate, 6, true);
  byId('net-rate').className = netRate >= 0 ? 'signal' : 'negative';
  byId('month-end-title').textContent = monthEndBalance >= 0 ? '月底预计净资产' : '月底预计净负债';
  byId('month-end-days').textContent = `${daysUntilMonthEnd} 天后`;
  byId('month-end-balance').textContent = money(monthEndBalance, 4);
  byId('month-end-balance').className = `month-end-balance ${monthEndBalance >= 0 ? '' : 'negative'}`;
  byId('next-30-day-projected-change').textContent = money(next30DayProjectedChange, 2, true);
  byId('next-30-day-projected-change').className = next30DayProjectedChange >= 0 ? 'positive' : 'negative';
  byId('future-scheduled-label').textContent = `本月待执行预约（${futureScheduled.length} 笔）`;
  byId('future-scheduled-net').textContent = money(futureScheduledNet, 2, true);
  byId('future-scheduled-net').className = futureScheduledNet >= 0 ? 'signal' : 'negative';
  byId('annual-return-rate').textContent = `${(snapshot.annualReturnRate * 100).toFixed(2)}%`;
  byId('annual-return-rate').className = 'gold';
  byId('income-rate').textContent = `每秒 ${money(incomeRate, 6)}`;
  byId('expense-rate').textContent = `每秒 ${money(expenseRate, 6)}`;
  byId('onboarding').classList.toggle('hidden', !isFirstRun());
}

function renderDashboard() {
  const summary = ledgerSummary(snapshot, now);
  const ledgerNet = summary.income - summary.expense;
  const monthlyNet = snapshot.monthlyIncome - snapshot.monthlyExpense;
  const futureScheduledCount = snapshot.transactions.filter(
    (item) => item.isScheduled && nextScheduledOccurrence(item, now)
  ).length;
  const patternCount = recurringLedgerPatterns(snapshot, now).length;
  const monthEntries = currentMonthTransactions();

  byId('monthly-income').textContent = money(snapshot.monthlyIncome);
  byId('monthly-expense').textContent = money(snapshot.monthlyExpense);
  byId('monthly-net').textContent = money(monthlyNet, 2, true);
  byId('monthly-net').className = monthlyNet >= 0 ? 'positive' : 'negative';
  byId('cashflow-status').textContent = monthlyNet >= 0 ? '现金流为正' : '现金流为负';
  byId('monthly-count').textContent = `${monthEntries.length} 笔`;
  byId('monthly-ledger-net').textContent = `净额 ${money(ledgerNet, 2, true)}`;
  byId('projection-model').textContent = `计划 ${money(monthlyNet, 2, true)} · 规律 ${patternCount} 项 · 预约计划 ${futureScheduledCount} 项 · 年化 ${(snapshot.annualReturnRate * 100).toFixed(2)}%`;
  renderRecent();
  renderCharts();
  renderLive();
}

function renderRecent() {
  const recent = snapshot.transactions.slice(0, 5);
  byId('recent-count').textContent = `最近 ${recent.length} 笔`;
  byId('recent-list').innerHTML = recent.length
      ? recent.map((item) => {
        const income = item.kind === 'income';
        const nextOccurrence = nextScheduledOccurrence(item, now);
        const pending = item.isScheduled && ((item.scheduleRecurrence || 'once') !== 'once' || nextOccurrence);
        const itemDate = new Date(nextOccurrence?.date || item.date).toLocaleDateString('zh-CN');
        const recurrence = item.isScheduled ? scheduleTitle(item) : '';
        const detail = item.isScheduled
          ? `${recurrence} · ${nextOccurrence ? `下次 ${itemDate}` : `已于 ${itemDate} 执行`}${item.note ? ` · ${item.note}` : ''}`
          : (item.note || itemDate);
        const badge = item.isScheduled
          ? `<span class="scheduled-badge">${(item.scheduleRecurrence || 'once') === 'once' ? (pending ? '待发生' : '已执行') : '周期预约'}</span>`
          : '';
        return `<div class="transaction-row">
          <span class="transaction-icon ${item.kind}"><i data-lucide="${income ? 'arrow-down-left' : 'arrow-up-right'}"></i></span>
          <div class="transaction-meta"><strong>${escapeHtml(item.category)}${badge}</strong><span>${escapeHtml(detail)}</span></div>
          <strong class="transaction-amount ${income ? 'positive' : 'negative'}">${money(income ? item.amount : -item.amount, 2, true)}</strong>
        </div>`;
      }).join('')
    : '<div class="recent-empty"><i data-lucide="inbox"></i><strong>暂无单笔流水</strong><span>记录会出现在这里</span></div>';
  refreshIcons();
}

function chartTextColor() {
  return getComputedStyle(document.documentElement).getPropertyValue('--muted').trim();
}

function projectionDate(dayOffset) {
  return new Date(projectionAnchorDate.getTime() + dayOffset * millisecondsPerDay);
}

function projectionSpanLabel(minimum, maximum) {
  const days = Math.max(maximum - minimum, 1);
  const months = days / 30.4375;
  let duration;
  if (days < 60) duration = `${Math.round(days)} 天`;
  else if (months < 18) duration = `${months.toFixed(months < 6 ? 1 : 0)} 个月`;
  else duration = `${(days / 365.2425).toFixed(days < 1_826 ? 1 : 0)} 年`;
  const start = projectionDate(minimum).toLocaleDateString('zh-CN', { year: 'numeric', month: '2-digit' });
  const end = projectionDate(maximum).toLocaleDateString('zh-CN', { year: 'numeric', month: '2-digit' });
  return `${duration} · ${start}–${end}`;
}

function syncProjectionViewport(chart, update = true) {
  const { min, max } = chart.scales.x;
  const bounds = projectionYBounds(chart.data.datasets[0].data, min, max);
  chart.options.scales.y.min = bounds.min;
  chart.options.scales.y.max = bounds.max;
  byId('projection-range').textContent = projectionSpanLabel(min, max);
  if (update) chart.update('none');
}

function renderCharts() {
  projectionAnchorDate = new Date(now);
  const projectionEnd = new Date(projectionAnchorDate);
  projectionEnd.setMonth(projectionEnd.getMonth() + projectionMaximumMonths);
  const initialProjectionEnd = new Date(projectionAnchorDate);
  initialProjectionEnd.setMonth(initialProjectionEnd.getMonth() + 6);
  projectionMaximumDays = (projectionEnd - projectionAnchorDate) / millisecondsPerDay;
  projectionInitialDays = (initialProjectionEnd - projectionAnchorDate) / millisecondsPerDay;
  const forecast = projectionSeries(snapshot, projectionAnchorDate, projectionEnd, 3);
  const projectionData = forecast.map((point) => ({
    x: (point.date - projectionAnchorDate) / millisecondsPerDay,
    y: point.balance
  }));
  const projectionBalanceByTimestamp = new Map(
    forecast.map((point) => [point.date.getTime(), point.balance])
  );
  const scheduledProjectionData = snapshot.transactions
    .filter((item) => item.isScheduled)
    .flatMap((item) => {
      const occurrences = scheduledOccurrencesForTransaction(item, projectionAnchorDate, projectionEnd);
      const stride = Math.max(Math.ceil(occurrences.length / 500), 1);
      return occurrences.filter((_, index) => index % stride === 0 || index === occurrences.length - 1);
    })
    .map((occurrence) => ({
      x: (occurrence.date - projectionAnchorDate) / millisecondsPerDay,
      y: projectionBalanceByTimestamp.get(occurrence.date.getTime())
        ?? projectedBalance(snapshot, occurrence.date, projectionAnchorDate),
      kind: occurrence.transaction.kind,
      amount: occurrence.transaction.amount,
      category: occurrence.transaction.category,
      recurrence: scheduleTitle(occurrence.transaction)
    }));
  const initialProjectionBounds = projectionYBounds(projectionData, 0, projectionInitialDays);
  const summary = ledgerSummary(snapshot, now);
  const common = {
    responsive: true,
    maintainAspectRatio: false,
    animation: { duration: 250 },
    plugins: { legend: { display: false }, tooltip: { displayColors: false } },
    scales: {
      x: { grid: { display: false }, ticks: { color: chartTextColor(), font: { size: 10 } }, border: { display: false } },
      y: { grid: { color: 'rgba(120,130,140,.12)' }, ticks: { color: chartTextColor(), font: { size: 10 }, callback: shortMoney }, border: { display: false } }
    }
  };

  projectionChart?.destroy();
  projectionChart = new Chart(byId('projection-chart'), {
    type: 'line',
    data: {
      datasets: [{
        data: projectionData,
        borderColor: '#286ec5',
        backgroundColor(context) {
          const { chart } = context;
          const { ctx, chartArea } = chart;
          if (!chartArea) return 'rgba(40,110,197,.10)';
          const gradient = ctx.createLinearGradient(0, chartArea.top, 0, chartArea.bottom);
          gradient.addColorStop(0, 'rgba(40,110,197,.14)');
          gradient.addColorStop(1, 'rgba(40,110,197,.01)');
          return gradient;
        },
        borderWidth: 2.5,
        pointRadius(context) {
          const scale = context.chart.scales.x;
          if (!scale) return 0;
          const visibleSamples = Math.max((scale.max - scale.min) / 3, 1);
          const stride = Math.max(Math.ceil(visibleSamples / 12), 1);
          return context.dataIndex % stride === 0 ? 2.5 : 0;
        },
        pointHoverRadius: 4,
        pointBackgroundColor: '#286ec5',
        cubicInterpolationMode: 'monotone',
        tension: .2,
        fill: 'start'
      }, {
        data: scheduledProjectionData,
        showLine: false,
        pointRadius: 4.5,
        pointHoverRadius: 6,
        pointStyle: 'rectRot',
        pointBackgroundColor: (context) => context.raw?.kind === 'income' ? '#159b69' : '#df4e4c',
        pointBorderColor: '#ffffff',
        pointBorderWidth: 1.5
      }]
    },
    options: {
      ...common,
      parsing: false,
      interaction: { mode: 'nearest', axis: 'x', intersect: false },
      plugins: {
        ...common.plugins,
        tooltip: {
          displayColors: false,
          callbacks: {
            title: (items) => projectionDate(items[0].parsed.x).toLocaleDateString('zh-CN', { year: 'numeric', month: 'long', day: 'numeric' }),
            label: (context) => context.datasetIndex === 1
              ? `${context.raw.recurrence} · ${context.raw.category} ${money(context.raw.kind === 'income' ? context.raw.amount : -context.raw.amount, 2, true)}`
              : `预计资产 ${money(context.parsed.y)}`
          }
        },
        zoom: {
          limits: { x: { min: 0, max: projectionMaximumDays, minRange: 7 } },
          pan: {
            enabled: true,
            mode: 'x',
            threshold: 4,
            onPan: ({ chart }) => syncProjectionViewport(chart)
          },
          zoom: {
            wheel: { enabled: true, speed: 0.08 },
            pinch: { enabled: true },
            mode: 'x',
            onZoom: ({ chart }) => syncProjectionViewport(chart)
          }
        }
      },
      scales: {
        x: {
          type: 'linear',
          min: 0,
          max: projectionInitialDays,
          grid: { display: false },
          border: { display: false },
          ticks: {
            color: chartTextColor(),
            font: { size: 10 },
            maxTicksLimit: 7,
            callback(value) {
              const span = this.max - this.min;
              const options = span > 730
                ? { year: 'numeric' }
                : span < 120
                  ? { month: 'numeric', day: 'numeric' }
                  : { year: '2-digit', month: 'short' };
              return projectionDate(value).toLocaleDateString('zh-CN', options);
            }
          }
        },
        y: {
          ...common.scales.y,
          min: initialProjectionBounds.min,
          max: initialProjectionBounds.max
        }
      }
    }
  });
  syncProjectionViewport(projectionChart, false);

  compositionChart?.destroy();
  compositionChart = new Chart(byId('composition-chart'), {
    type: 'bar',
    data: {
      labels: ['计划收入', '计划支出', '本月单笔收入合计', '本月单笔支出合计'],
      datasets: [{ data: [snapshot.monthlyIncome, snapshot.monthlyExpense, summary.income, summary.expense], backgroundColor: ['#159b69', '#df4e4c', '#286ec5', '#ce8d17'], borderRadius: 3, barThickness: 18 }]
    },
    options: {
      ...common,
      indexAxis: 'y',
      scales: {
        x: common.scales.y,
        y: { grid: { display: false }, ticks: { color: chartTextColor(), font: { size: 10 } }, border: { display: false } }
      }
    }
  });
}

function filteredTransactions() {
  const query = byId('ledger-search').value.trim().toLocaleLowerCase('zh-CN');
  return snapshot.transactions.filter((item) => {
    const typeMatch = ledgerFilter === 'all' || item.kind === ledgerFilter;
    const searchMatch = !query
      || item.category.toLocaleLowerCase('zh-CN').includes(query)
      || item.note.toLocaleLowerCase('zh-CN').includes(query)
      || scheduleTitle(item).toLocaleLowerCase('zh-CN').includes(query);
    return typeMatch && searchMatch;
  });
}

function renderLedger() {
  const summary = ledgerSummary(snapshot, now);
  const ledgerNet = summary.income - summary.expense;
  byId('ledger-income-total').textContent = money(summary.income);
  byId('ledger-expense-total').textContent = money(summary.expense);
  byId('ledger-net-total').textContent = money(ledgerNet, 2, true);
  byId('ledger-net-total').className = ledgerNet >= 0 ? 'positive' : 'negative';

  const entries = filteredTransactions();
  byId('ledger-empty').classList.toggle('hidden', entries.length > 0);
  byId('ledger-body').innerHTML = entries.map((item) => {
    const income = item.kind === 'income';
    const nextOccurrence = nextScheduledOccurrence(item, now);
    const recurring = item.isScheduled && (item.scheduleRecurrence || 'once') !== 'once';
    const pending = item.isScheduled && (recurring || nextOccurrence);
    const status = !item.isScheduled
      ? '已入账'
      : recurring
        ? scheduleTitle(item)
        : pending ? '待发生' : '已执行';
    const displayDate = new Date(nextOccurrence?.date || item.date);
    return `<tr data-ledger-row-id="${escapeHtml(item.id)}" class="${selectedTransactions.has(item.id) ? 'selected' : ''}">
      <td class="check-cell"><input type="checkbox" data-transaction-id="${escapeHtml(item.id)}" ${selectedTransactions.has(item.id) ? 'checked' : ''} aria-label="选择流水"></td>
      <td>${displayDate.toLocaleString('zh-CN', { year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit' })}</td>
      <td class="${pending ? 'signal' : ''}">${escapeHtml(status)}</td>
      <td><span class="type-label ${income ? 'positive' : 'negative'}"><i data-lucide="${income ? 'arrow-down-left' : 'arrow-up-right'}"></i>${income ? '收入' : '支出'}</span></td>
      <td><strong>${escapeHtml(item.category)}</strong></td>
      <td>${escapeHtml(item.note || '-')}</td>
      <td class="amount-cell ${income ? 'positive' : 'negative'}"><strong>${money(income ? item.amount : -item.amount, 2, true)}</strong></td>
    </tr>`;
  }).join('');
  byId('edit-selected').disabled = selectedTransactions.size !== 1;
  byId('delete-selected').disabled = selectedTransactions.size === 0;
  byId('select-all').checked = entries.length > 0 && entries.every((item) => selectedTransactions.has(item.id));
  refreshIcons();
}

function renderAll() {
  renderDashboard();
  renderLedger();
}

async function persist(message = '已保存到本机') {
  if (tutorialActive) return false;
  try {
    await window.assetPulse.save(snapshot);
    userSnapshot = structuredClone(snapshot);
    showToast(message);
    return true;
  } catch (error) {
    showToast(`保存失败：${error.message}`);
    return false;
  }
}

function showToast(message) {
  const toast = byId('toast');
  toast.textContent = message;
  toast.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => toast.classList.remove('show'), 2200);
}

function positionTutorial() {
  if (!tutorialActive) return;
  const step = tutorialSteps[tutorialStepIndex];
  const target = document.querySelector(step.target);
  if (!target) return;

  const rect = target.getBoundingClientRect();
  const padding = 7;
  const highlight = byId('tutorial-highlight');
  highlight.style.left = `${Math.max(rect.left - padding, 4)}px`;
  highlight.style.top = `${Math.max(rect.top - padding, 4)}px`;
  highlight.style.width = `${Math.min(rect.width + padding * 2, window.innerWidth - 8)}px`;
  highlight.style.height = `${Math.min(rect.height + padding * 2, window.innerHeight - 8)}px`;

  const card = byId('tutorial-card');
  const cardWidth = card.offsetWidth;
  const cardHeight = card.offsetHeight;
  const gap = 18;
  let top = rect.bottom + gap;
  if (top + cardHeight > window.innerHeight - 18) top = rect.top - cardHeight - gap;
  if (top < 18) top = window.innerHeight - cardHeight - 22;
  let left = Math.min(Math.max(rect.left, 18), window.innerWidth - cardWidth - 18);
  if (rect.width > window.innerWidth * 0.62) left = window.innerWidth - cardWidth - 24;
  card.style.top = `${Math.max(top, 18)}px`;
  card.style.left = `${Math.max(left, 18)}px`;
}

function showTutorialStep() {
  const step = tutorialSteps[tutorialStepIndex];
  if (!step) return;
  switchView(step.view);
  byId('tutorial-title').textContent = step.title;
  byId('tutorial-detail').textContent = step.detail;
  byId('tutorial-counter').textContent = `${tutorialStepIndex + 1} / ${tutorialSteps.length}`;
  byId('tutorial-progress').innerHTML = tutorialSteps
    .map((_, index) => `<span class="${index <= tutorialStepIndex ? 'active' : ''}"></span>`)
    .join('');
  byId('tutorial-previous').disabled = tutorialStepIndex === 0;
  byId('tutorial-next').innerHTML = tutorialStepIndex === tutorialSteps.length - 1
    ? '<span>开始使用</span><i data-lucide="check"></i>'
    : '<span>下一步</span><i data-lucide="chevron-right"></i>';
  refreshIcons();

  requestAnimationFrame(() => {
    const target = document.querySelector(step.target);
    target?.scrollIntoView({ behavior: 'smooth', block: 'center', inline: 'nearest' });
    setTimeout(positionTutorial, 240);
  });
}

function startTutorial() {
  document.querySelectorAll('dialog[open]').forEach((dialog) => dialog.close());
  if (!tutorialActive) userSnapshot = structuredClone(snapshot);
  snapshot = tutorialSnapshot(new Date());
  tutorialActive = true;
  tutorialStepIndex = 0;
  selectedTransactions.clear();
  projectionAnchorDate = new Date();
  byId('tutorial-layer').classList.remove('hidden');
  renderAll();
  showTutorialStep();
}

function finishTutorial() {
  if (!tutorialActive) return;
  snapshot = structuredClone(userSnapshot);
  tutorialActive = false;
  tutorialStepIndex = -1;
  localStorage.setItem(tutorialStorageKey, 'true');
  byId('tutorial-layer').classList.add('hidden');
  switchView('dashboard');
  renderAll();
  showToast('教程已结束，已切换回你的账本');
}

function moveTutorial(offset) {
  const nextIndex = tutorialStepIndex + offset;
  if (nextIndex >= tutorialSteps.length) {
    finishTutorial();
    return;
  }
  if (nextIndex < 0) return;
  tutorialStepIndex = nextIndex;
  showTutorialStep();
}

function switchView(view) {
  document.querySelectorAll('.nav-item').forEach((button) => button.classList.toggle('active', button.dataset.view === view));
  document.querySelectorAll('.view').forEach((section) => section.classList.toggle('active', section.id === `${view}-view`));
  byId('page-title').textContent = view === 'dashboard' ? '资产总览' : '收支台账';
  if (view === 'ledger') renderLedger();
}

function openSettings() {
  const position = financialPositionAt(snapshot, new Date());
  byId('settings-income').value = snapshot.monthlyIncome;
  byId('settings-expense').value = snapshot.monthlyExpense;
  byId('settings-return').value = (snapshot.annualReturnRate * 100).toFixed(2);
  byId('settings-savings').value = position.savings.toFixed(2);
  byId('settings-debt').value = position.debt.toFixed(2);
  byId('settings-currency').value = snapshot.currencyCode;
  renderPatternPreview();
  updateRatePreview();
  byId('settings-dialog').showModal();
}

function renderPatternPreview() {
  const patterns = recurringLedgerPatterns(snapshot, new Date());
  byId('settings-pattern-list').innerHTML = patterns.length
    ? patterns.slice(0, 5).map((pattern) => {
        const label = pattern.note || pattern.category;
        const amount = pattern.kind === 'income' ? pattern.amount : -pattern.amount;
        return `<div><strong>${escapeHtml(label)}</strong><span class="${pattern.kind === 'income' ? 'positive' : 'negative'}">${pattern.recurrence.title} ${money(amount, 2, true)}</span></div>`;
      }).join('')
    : '尚未识别';
}

function localDateTimeValue(date = new Date()) {
  const offset = date.getTimezoneOffset() * 60000;
  return new Date(date - offset).toISOString().slice(0, 16);
}

function updateTransactionCategories(selectedCategory = null) {
  const categories = [...(transactionKind === 'income' ? incomeCategories : expenseCategories)];
  if (selectedCategory && !categories.includes(selectedCategory)) categories.push(selectedCategory);
  byId('transaction-category').innerHTML = categories.map((item) => `<option>${escapeHtml(item)}</option>`).join('');
  if (selectedCategory) byId('transaction-category').value = selectedCategory;
}

function updateScheduleCategories(selectedCategory = null) {
  const categories = [...(scheduleKind === 'income' ? incomeCategories : expenseCategories)];
  if (selectedCategory && !categories.includes(selectedCategory)) categories.push(selectedCategory);
  byId('schedule-category').innerHTML = categories.map((item) => `<option>${escapeHtml(item)}</option>`).join('');
  if (selectedCategory) byId('schedule-category').value = selectedCategory;
}

function openTransaction(transaction = null) {
  editingTransactionId = transaction?.id || null;
  transactionKind = transaction?.kind || 'expense';
  byId('transaction-form').reset();
  document.querySelectorAll('[data-transaction-kind]').forEach((button) => button.classList.toggle('active', button.dataset.transactionKind === transactionKind));
  updateTransactionCategories(transaction?.category);
  byId('transaction-amount').value = transaction?.amount || '';
  byId('transaction-note').value = transaction?.note || '';
  byId('transaction-dialog-title').textContent = transaction ? '编辑流水' : '追加一笔收支';
  byId('transaction-dialog-detail').textContent = transaction ? '保留原发生时间并同步修正余额' : '按当前时间立即入账';
  byId('transaction-submit-label').textContent = transaction ? '保存修改' : '立即入账';
  byId('transaction-dialog').showModal();
  setTimeout(() => byId('transaction-amount').focus(), 50);
}

function updateScheduleRecurrenceUI() {
  const recurring = byId('schedule-recurring').checked;
  byId('schedule-recurring-fields').classList.toggle('hidden', !recurring);
  byId('schedule-weekdays').classList.toggle('hidden', !recurring || byId('schedule-recurrence').value !== 'weekly');
  byId('schedule-date-label').textContent = recurring
    ? (editingTransactionId ? '下次发生时间' : '首次发生时间')
    : '发生时间';
}

function renderScheduleWeekdays() {
  document.querySelectorAll('[data-weekday]').forEach((button) => {
    button.classList.toggle('active', scheduleWeekdays.has(Number(button.dataset.weekday)));
  });
}

function openSchedule(transaction = null) {
  editingTransactionId = transaction?.id || null;
  scheduleKind = transaction?.kind || 'expense';
  byId('schedule-form').reset();
  const referenceDate = new Date();
  const nextDate = transaction ? nextScheduledOccurrence(transaction, referenceDate)?.date : null;
  const preferredStart = new Date(nextDate || transaction?.date || referenceDate.getTime() + 3_600_000);
  const start = new Date(Math.max(preferredStart.getTime(), referenceDate.getTime() + 60_000));
  byId('schedule-date').value = localDateTimeValue(start);
  byId('schedule-date').min = localDateTimeValue(new Date(referenceDate.getTime() + 60_000));
  const existingRecurrence = transaction?.scheduleRecurrence || 'once';
  const recurring = Boolean(transaction && existingRecurrence !== 'once');
  byId('schedule-recurring').checked = recurring;
  byId('schedule-recurrence').value = recurring ? existingRecurrence : 'weekly';
  const existingWeekdays = transaction?.scheduleWeekdays?.length
    ? transaction.scheduleWeekdays
    : [start.getDay() + 1];
  scheduleWeekdays = new Set(existingWeekdays);
  document.querySelectorAll('[data-schedule-kind]').forEach((button) => button.classList.toggle('active', button.dataset.scheduleKind === scheduleKind));
  updateScheduleCategories(transaction?.category);
  byId('schedule-amount').value = transaction?.amount || '';
  byId('schedule-note').value = transaction?.note || '';
  byId('schedule-dialog-title').textContent = transaction ? '编辑预约计划' : '预约入账';
  byId('schedule-dialog-detail').textContent = transaction ? '从下一次发生起更新' : '未来发生时自动计入资产';
  byId('schedule-submit-label').textContent = transaction ? '保存修改' : '创建预约';
  updateScheduleRecurrenceUI();
  renderScheduleWeekdays();
  byId('schedule-dialog').showModal();
  setTimeout(() => byId('schedule-amount').focus(), 50);
}

function openSelectedTransaction() {
  if (selectedTransactions.size !== 1) return;
  const id = [...selectedTransactions][0];
  const transaction = snapshot.transactions.find((item) => item.id === id);
  if (!transaction) return;
  const activeSchedule = transaction.isScheduled
    && ((transaction.scheduleRecurrence || 'once') !== 'once' || new Date(transaction.date) > new Date());
  activeSchedule ? openSchedule(transaction) : openTransaction(transaction);
}

function updateRatePreview() {
  const income = Number(byId('settings-income').value) || 0;
  const expense = Number(byId('settings-expense').value) || 0;
  const savings = Math.max(Number(byId('settings-savings').value) || 0, 0);
  const debt = Math.max(Number(byId('settings-debt').value) || 0, 0);
  const previousCurrency = snapshot.currencyCode;
  snapshot.currencyCode = byId('settings-currency').value;
  const seconds = secondsInMonth(new Date());
  byId('preview-income-rate').textContent = money(income / seconds, 6);
  byId('preview-expense-rate').textContent = money(expense / seconds, 6);
  byId('preview-net-rate').textContent = money((income - expense) / seconds, 6, true);
  byId('preview-net-worth').textContent = money(savings - debt, 2, true);
  byId('preview-net-worth').className = savings >= debt ? 'positive' : 'negative';
  snapshot.currencyCode = previousCurrency;
}

async function exportBackup() {
  try {
    const result = await window.assetPulse.exportBackup(snapshot);
    if (result.canceled) return;
    byId('settings-dialog').close();
    showToast('完整账本备份已导出');
  } catch (error) {
    window.alert(`导出失败：${error.message}`);
  }
}

async function restoreBackup() {
  try {
    const result = await window.assetPulse.importBackup();
    if (result.canceled) return;
    if (!window.confirm('恢复此备份？当前账本会先自动备份，再替换为所选文件。')) return;

    const previousSnapshot = snapshot;
    snapshot = normalizeSnapshot(result.snapshot, new Date());
    renderAll();
    if (await persist('备份已恢复，原账本已自动保留')) {
      byId('settings-dialog').close();
    } else {
      snapshot = previousSnapshot;
      renderAll();
      window.alert('恢复失败：无法写入本地账本，原数据未更改。');
    }
  } catch (error) {
    window.alert(`恢复失败：${error.message}`);
  }
}

function bindEvents() {
  document.querySelectorAll('[data-view]').forEach((button) => button.addEventListener('click', () => switchView(button.dataset.view)));
  document.querySelectorAll('[data-action="settings"]').forEach((button) => button.addEventListener('click', openSettings));
  document.querySelectorAll('[data-action="add"]').forEach((button) => button.addEventListener('click', () => openTransaction()));
  document.querySelectorAll('[data-action="schedule"]').forEach((button) => button.addEventListener('click', () => openSchedule()));
  document.querySelectorAll('[data-action="tutorial"]').forEach((button) => button.addEventListener('click', startTutorial));
  byId('tutorial-exit').addEventListener('click', finishTutorial);
  byId('tutorial-previous').addEventListener('click', () => moveTutorial(-1));
  byId('tutorial-next').addEventListener('click', () => moveTutorial(1));
  window.addEventListener('resize', positionTutorial);
  document.querySelector('.workspace').addEventListener('scroll', positionTutorial, { passive: true });
  document.querySelectorAll('dialog [data-close]').forEach((button) => button.addEventListener('click', () => button.closest('dialog').close()));
  document.querySelectorAll('[data-chart-action]').forEach((button) => button.addEventListener('click', () => {
    if (!projectionChart) return;
    let range;
    switch (button.dataset.chartAction) {
      case 'zoom-in':
        range = projectionRangeFromLeft(
          projectionChart.scales.x.min,
          projectionChart.scales.x.max,
          2 / 3,
          0,
          projectionMaximumDays
        );
        break;
      case 'zoom-out':
        range = projectionRangeFromLeft(
          projectionChart.scales.x.min,
          projectionChart.scales.x.max,
          3 / 2,
          0,
          projectionMaximumDays
        );
        break;
      default:
        range = { min: 0, max: projectionInitialDays };
    }
    projectionChart.zoomScale('x', range, 'none');
    syncProjectionViewport(projectionChart);
  }));

  ['settings-income', 'settings-expense', 'settings-savings', 'settings-debt', 'settings-currency']
    .forEach((id) => byId(id).addEventListener('input', updateRatePreview));
  byId('export-backup').addEventListener('click', exportBackup);
  byId('restore-backup').addEventListener('click', restoreBackup);
  byId('settings-form').addEventListener('submit', async (event) => {
    event.preventDefault();
    snapshot = updateConfiguration(snapshot, {
      monthlyIncome: byId('settings-income').value,
      monthlyExpense: byId('settings-expense').value,
      annualReturnRate: Number(byId('settings-return').value) / 100,
      currentSavings: byId('settings-savings').value,
      currentDebt: byId('settings-debt').value,
      currencyCode: byId('settings-currency').value
    }, new Date());
    byId('settings-dialog').close();
    renderAll();
    await persist('财务设置已更新');
  });

  document.querySelectorAll('[data-transaction-kind]').forEach((button) => button.addEventListener('click', () => {
    transactionKind = button.dataset.transactionKind;
    document.querySelectorAll('[data-transaction-kind]').forEach((item) => item.classList.toggle('active', item === button));
    updateTransactionCategories();
  }));
  byId('transaction-form').addEventListener('submit', async (event) => {
    event.preventDefault();
    const editing = editingTransactionId;
    const values = {
      kind: transactionKind,
      amount: byId('transaction-amount').value,
      category: byId('transaction-category').value,
      note: byId('transaction-note').value
    };
    const updated = editing
      ? updateTransaction(snapshot, editing, values, new Date())
      : addTransaction(snapshot, values, new Date());
    if (updated === snapshot) {
      showToast('无法保存这笔流水');
      return;
    }
    snapshot = updated;
    editingTransactionId = null;
    byId('transaction-dialog').close();
    renderAll();
    await persist(editing ? '流水已更新' : '流水已记入台账');
  });

  document.querySelectorAll('[data-schedule-kind]').forEach((button) => button.addEventListener('click', () => {
    scheduleKind = button.dataset.scheduleKind;
    document.querySelectorAll('[data-schedule-kind]').forEach((item) => item.classList.toggle('active', item === button));
    updateScheduleCategories();
  }));
  byId('schedule-recurring').addEventListener('change', updateScheduleRecurrenceUI);
  byId('schedule-recurrence').addEventListener('change', updateScheduleRecurrenceUI);
  document.querySelectorAll('[data-weekday]').forEach((button) => button.addEventListener('click', () => {
    const weekday = Number(button.dataset.weekday);
    scheduleWeekdays.has(weekday) ? scheduleWeekdays.delete(weekday) : scheduleWeekdays.add(weekday);
    renderScheduleWeekdays();
  }));
  byId('schedule-form').addEventListener('submit', async (event) => {
    event.preventDefault();
    const recurring = byId('schedule-recurring').checked;
    const recurrence = recurring ? byId('schedule-recurrence').value : 'once';
    if (recurrence === 'weekly' && scheduleWeekdays.size === 0) {
      showToast('请至少选择一个重复星期');
      return;
    }
    const editing = editingTransactionId;
    const values = {
      kind: scheduleKind,
      amount: byId('schedule-amount').value,
      category: byId('schedule-category').value,
      note: byId('schedule-note').value,
      date: byId('schedule-date').value,
      scheduleRecurrence: recurrence,
      scheduleWeekdays: [...scheduleWeekdays]
    };
    const updated = editing
      ? updateTransaction(snapshot, editing, values, new Date())
      : addScheduledTransaction(snapshot, values, new Date());
    if (updated === snapshot) {
      showToast('预约时间需晚于当前时间');
      return;
    }
    snapshot = updated;
    editingTransactionId = null;
    byId('schedule-dialog').close();
    renderAll();
    await persist(editing ? '预约计划已更新' : (recurring ? '周期预约已创建' : '预约已创建'));
  });

  byId('ledger-search').addEventListener('input', renderLedger);
  document.querySelectorAll('[data-filter]').forEach((button) => button.addEventListener('click', () => {
    ledgerFilter = button.dataset.filter;
    document.querySelectorAll('[data-filter]').forEach((item) => item.classList.toggle('active', item === button));
    selectedTransactions.clear();
    renderLedger();
  }));
  byId('ledger-body').addEventListener('change', (event) => {
    const id = event.target.dataset.transactionId;
    if (!id) return;
    event.target.checked ? selectedTransactions.add(id) : selectedTransactions.delete(id);
    renderLedger();
  });
  byId('ledger-body').addEventListener('dblclick', (event) => {
    if (event.target.closest('input')) return;
    const id = event.target.closest('[data-ledger-row-id]')?.dataset.ledgerRowId;
    if (!id) return;
    selectedTransactions = new Set([id]);
    renderLedger();
    openSelectedTransaction();
  });
  byId('select-all').addEventListener('change', (event) => {
    filteredTransactions().forEach((item) => event.target.checked ? selectedTransactions.add(item.id) : selectedTransactions.delete(item.id));
    renderLedger();
  });
  byId('edit-selected').addEventListener('click', openSelectedTransaction);
  byId('delete-selected').addEventListener('click', async () => {
    if (!selectedTransactions.size || !window.confirm(`确定删除选中的 ${selectedTransactions.size} 笔流水吗？余额会同步调整。`)) return;
    snapshot = deleteTransactions(snapshot, selectedTransactions, new Date());
    selectedTransactions.clear();
    renderAll();
    await persist('选中流水已删除');
  });
}

async function initialize() {
  try {
    const loadedSnapshot = await window.assetPulse.load();
    snapshot = normalizeSnapshot(loadedSnapshot, new Date());
    if (loadedSnapshot?.__assetPulseRecovered) {
      setTimeout(() => showToast('主账本异常，已从最近自动备份恢复'), 250);
    }
  } catch (error) {
    snapshot = defaultSnapshot();
    showToast(`读取失败：${error.message}`);
  }
  userSnapshot = structuredClone(snapshot);
  bindEvents();
  renderAll();
  refreshIcons();
  if (window.assetPulse.forceTutorial
    || (!window.assetPulse.skipTutorial && localStorage.getItem(tutorialStorageKey) !== 'true')) {
    startTutorial();
  }
  setInterval(() => {
    const previousNow = now;
    renderLive();
    if (scheduledOccurrences(snapshot, previousNow, now).length > 0) {
      renderAll();
    }
  }, 1000);
}

initialize();
