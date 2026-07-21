import Chart from 'chart.js/auto';
import zoomPlugin from 'chartjs-plugin-zoom';
import { createIcons, icons } from 'lucide';
import {
  addTransaction,
  balanceAt,
  defaultSnapshot,
  deleteTransactions,
  ledgerSummary,
  normalizeSnapshot,
  projections,
  secondsInMonth,
  updateConfiguration
} from '../finance.mjs';

Chart.register(zoomPlugin);

const incomeCategories = ['工资', '奖金', '投资收益', '副业', '退款', '其他收入'];
const expenseCategories = ['餐饮', '居住', '交通', '购物', '娱乐', '医疗', '教育', '人情', '其他支出'];
const projectionMaximumMonths = 360;

let snapshot = defaultSnapshot();
let now = new Date();
let ledgerFilter = 'all';
let transactionKind = 'expense';
let selectedTransactions = new Set();
let projectionChart;
let compositionChart;
let toastTimer;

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
  return snapshot.monthlyIncome === 0
    && snapshot.monthlyExpense === 0
    && Math.abs(balanceAt(snapshot, now)) < 0.0001
    && snapshot.transactions.length === 0;
}

function currentMonthTransactions() {
  return snapshot.transactions.filter((item) => {
    const date = new Date(item.date);
    return date.getFullYear() === now.getFullYear() && date.getMonth() === now.getMonth();
  });
}

function renderLive() {
  now = new Date();
  const balance = balanceAt(snapshot, now);
  const seconds = secondsInMonth(now);
  const incomeRate = snapshot.monthlyIncome / seconds;
  const expenseRate = snapshot.monthlyExpense / seconds;
  const netRate = incomeRate - expenseRate;
  const summary = ledgerSummary(snapshot, now);
  const ledgerNet = summary.income - summary.expense;
  const monthEnd = new Date(now.getFullYear(), now.getMonth() + 1, 1);
  const todayDay = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate());
  const monthEndDay = Date.UTC(now.getFullYear(), now.getMonth() + 1, 1);
  const daysUntilMonthEnd = Math.max(Math.round((monthEndDay - todayDay) / 86_400_000), 0);
  const monthEndBalance = balanceAt(snapshot, monthEnd);
  const remainingPlannedNet = monthEndBalance - balance;
  const monthlyTotalNet = snapshot.monthlyIncome - snapshot.monthlyExpense + ledgerNet;

  byId('sidebar-time').textContent = now.toLocaleTimeString('zh-CN', { hour12: false });
  byId('current-date').textContent = now.toLocaleString('zh-CN', {
    year: 'numeric', month: 'long', day: 'numeric', weekday: 'short', hour: '2-digit', minute: '2-digit'
  });
  byId('live-balance').textContent = money(balance, 4);
  byId('live-balance').classList.toggle('negative', balance < 0);
  byId('asset-value').textContent = money(Math.max(balance, 0));
  byId('debt-value').textContent = money(Math.max(-balance, 0));
  byId('net-rate').textContent = money(netRate, 6, true);
  byId('net-rate').className = netRate >= 0 ? 'signal' : 'negative';
  byId('month-end-title').textContent = monthEndBalance >= 0 ? '月底预计净资产' : '月底预计净负债';
  byId('month-end-days').textContent = `${daysUntilMonthEnd} 天后`;
  byId('month-end-balance').textContent = money(monthEndBalance, 4);
  byId('month-end-balance').className = `month-end-balance ${monthEndBalance >= 0 ? '' : 'negative'}`;
  byId('remaining-plan-net').textContent = money(remainingPlannedNet, 2, true);
  byId('remaining-plan-net').className = remainingPlannedNet >= 0 ? 'positive' : 'negative';
  byId('month-ledger-net').textContent = money(ledgerNet, 2, true);
  byId('month-ledger-net').className = ledgerNet >= 0 ? 'signal' : 'negative';
  byId('month-total-net').textContent = money(monthlyTotalNet, 2, true);
  byId('month-total-net').className = monthlyTotalNet >= 0 ? 'gold' : 'negative';
  byId('income-rate').textContent = `每秒 ${money(incomeRate, 6)}`;
  byId('expense-rate').textContent = `每秒 ${money(expenseRate, 6)}`;
  byId('onboarding').classList.toggle('hidden', !isFirstRun());
}

function renderDashboard() {
  const summary = ledgerSummary(snapshot, now);
  const ledgerNet = summary.income - summary.expense;
  const monthlyNet = snapshot.monthlyIncome - snapshot.monthlyExpense;
  const monthEntries = currentMonthTransactions();

  byId('monthly-income').textContent = money(snapshot.monthlyIncome);
  byId('monthly-expense').textContent = money(snapshot.monthlyExpense);
  byId('monthly-net').textContent = money(monthlyNet, 2, true);
  byId('monthly-net').className = monthlyNet >= 0 ? 'positive' : 'negative';
  byId('cashflow-status').textContent = monthlyNet >= 0 ? '现金流为正' : '现金流为负';
  byId('monthly-count').textContent = `${monthEntries.length} 笔`;
  byId('monthly-ledger-net').textContent = `净额 ${money(ledgerNet, 2, true)}`;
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
        const detail = item.note || new Date(item.date).toLocaleDateString('zh-CN');
        return `<div class="transaction-row">
          <span class="transaction-icon ${item.kind}"><i data-lucide="${income ? 'arrow-down-left' : 'arrow-up-right'}"></i></span>
          <div class="transaction-meta"><strong>${escapeHtml(item.category)}</strong><span>${escapeHtml(detail)}</span></div>
          <strong class="transaction-amount ${income ? 'positive' : 'negative'}">${money(income ? item.amount : -item.amount, 2, true)}</strong>
        </div>`;
      }).join('')
    : '<div class="recent-empty"><i data-lucide="inbox"></i><strong>暂无单笔流水</strong><span>记录会出现在这里</span></div>';
  refreshIcons();
}

function chartTextColor() {
  return getComputedStyle(document.documentElement).getPropertyValue('--muted').trim();
}

function projectionDate(offset) {
  const date = new Date(now);
  date.setMonth(date.getMonth() + Math.round(offset));
  return date;
}

function projectionSpanLabel(minimum, maximum) {
  const months = Math.max(Math.round(maximum - minimum), 1);
  const duration = months >= 12 && months % 12 === 0 ? `${months / 12} 年` : `${months} 个月`;
  const start = projectionDate(minimum).toLocaleDateString('zh-CN', { year: 'numeric', month: '2-digit' });
  const end = projectionDate(maximum).toLocaleDateString('zh-CN', { year: 'numeric', month: '2-digit' });
  return `${duration} · ${start}–${end}`;
}

function projectionYBounds(points, minimum, maximum) {
  const values = points
    .filter((point) => point.x >= minimum - 1 && point.x <= maximum + 1)
    .map((point) => point.y);
  const lower = values.length ? Math.min(...values) : 0;
  const upper = values.length ? Math.max(...values) : 1;
  const rawSpan = upper - lower;
  const reference = Math.max(Math.abs(lower), Math.abs(upper), 1);
  const span = Math.max(rawSpan, reference * 0.15);
  return { min: lower - span * 0.12, max: upper + span * 0.12 };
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
  const forecast = projections(snapshot, now, projectionMaximumMonths);
  const projectionData = forecast.map((point, index) => ({ x: index, y: point.balance }));
  const initialProjectionBounds = projectionYBounds(projectionData, 0, 6);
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
      datasets: [{ data: projectionData, borderColor: '#286ec5', backgroundColor: 'rgba(40,110,197,.12)', borderWidth: 2.5, pointRadius: 2.5, pointBackgroundColor: '#286ec5', cubicInterpolationMode: 'monotone', tension: .2, fill: true }]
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
            title: (items) => projectionDate(items[0].parsed.x).toLocaleDateString('zh-CN', { year: 'numeric', month: 'long' }),
            label: (context) => `预计资产 ${money(context.parsed.y)}`
          }
        },
        zoom: {
          limits: { x: { min: 0, max: projectionMaximumMonths, minRange: 1 } },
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
          max: 6,
          grid: { display: false },
          border: { display: false },
          ticks: {
            color: chartTextColor(),
            font: { size: 10 },
            maxTicksLimit: 7,
            callback(value) {
              const span = this.max - this.min;
              const options = span > 24 ? { year: 'numeric' } : { year: '2-digit', month: 'short' };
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
      labels: ['计划收入', '计划支出', '单笔收入', '单笔支出'],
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
    const searchMatch = !query || item.category.toLocaleLowerCase('zh-CN').includes(query) || item.note.toLocaleLowerCase('zh-CN').includes(query);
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
    return `<tr>
      <td class="check-cell"><input type="checkbox" data-transaction-id="${escapeHtml(item.id)}" ${selectedTransactions.has(item.id) ? 'checked' : ''} aria-label="选择流水"></td>
      <td>${new Date(item.date).toLocaleString('zh-CN', { year: 'numeric', month: '2-digit', day: '2-digit', hour: '2-digit', minute: '2-digit' })}</td>
      <td><span class="type-label ${income ? 'positive' : 'negative'}"><i data-lucide="${income ? 'arrow-down-left' : 'arrow-up-right'}"></i>${income ? '收入' : '支出'}</span></td>
      <td><strong>${escapeHtml(item.category)}</strong></td>
      <td>${escapeHtml(item.note || '-')}</td>
      <td class="amount-cell ${income ? 'positive' : 'negative'}"><strong>${money(income ? item.amount : -item.amount, 2, true)}</strong></td>
    </tr>`;
  }).join('');
  byId('delete-selected').disabled = selectedTransactions.size === 0;
  byId('select-all').checked = entries.length > 0 && entries.every((item) => selectedTransactions.has(item.id));
  refreshIcons();
}

function renderAll() {
  renderDashboard();
  renderLedger();
}

async function persist(message = '已保存到本机') {
  try {
    await window.assetPulse.save(snapshot);
    showToast(message);
  } catch (error) {
    showToast(`保存失败：${error.message}`);
  }
}

function showToast(message) {
  const toast = byId('toast');
  toast.textContent = message;
  toast.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => toast.classList.remove('show'), 2200);
}

function switchView(view) {
  document.querySelectorAll('.nav-item').forEach((button) => button.classList.toggle('active', button.dataset.view === view));
  document.querySelectorAll('.view').forEach((section) => section.classList.toggle('active', section.id === `${view}-view`));
  byId('page-title').textContent = view === 'dashboard' ? '资产总览' : '收支台账';
  if (view === 'ledger') renderLedger();
}

function openSettings() {
  byId('settings-income').value = snapshot.monthlyIncome;
  byId('settings-expense').value = snapshot.monthlyExpense;
  byId('settings-balance').value = balanceAt(snapshot, new Date()).toFixed(2);
  byId('settings-currency').value = snapshot.currencyCode;
  updateRatePreview();
  byId('settings-dialog').showModal();
}

function localDateTimeValue(date = new Date()) {
  const offset = date.getTimezoneOffset() * 60000;
  return new Date(date - offset).toISOString().slice(0, 16);
}

function updateCategories() {
  const categories = transactionKind === 'income' ? incomeCategories : expenseCategories;
  byId('transaction-category').innerHTML = categories.map((item) => `<option>${item}</option>`).join('');
}

function openTransaction() {
  transactionKind = 'expense';
  document.querySelectorAll('[data-kind]').forEach((button) => button.classList.toggle('active', button.dataset.kind === transactionKind));
  byId('transaction-form').reset();
  byId('transaction-date').value = localDateTimeValue();
  updateCategories();
  byId('transaction-dialog').showModal();
  setTimeout(() => byId('transaction-amount').focus(), 50);
}

function updateRatePreview() {
  const income = Number(byId('settings-income').value) || 0;
  const expense = Number(byId('settings-expense').value) || 0;
  const previousCurrency = snapshot.currencyCode;
  snapshot.currencyCode = byId('settings-currency').value;
  const seconds = secondsInMonth(new Date());
  byId('preview-income-rate').textContent = money(income / seconds, 6);
  byId('preview-expense-rate').textContent = money(expense / seconds, 6);
  byId('preview-net-rate').textContent = money((income - expense) / seconds, 6, true);
  snapshot.currencyCode = previousCurrency;
}

function bindEvents() {
  document.querySelectorAll('[data-view]').forEach((button) => button.addEventListener('click', () => switchView(button.dataset.view)));
  document.querySelectorAll('[data-action="settings"]').forEach((button) => button.addEventListener('click', openSettings));
  document.querySelectorAll('[data-action="add"]').forEach((button) => button.addEventListener('click', openTransaction));
  document.querySelectorAll('dialog [data-close]').forEach((button) => button.addEventListener('click', () => button.closest('dialog').close()));
  document.querySelectorAll('[data-chart-action]').forEach((button) => button.addEventListener('click', () => {
    if (!projectionChart) return;
    switch (button.dataset.chartAction) {
      case 'zoom-in':
        projectionChart.zoom({ x: 1.5 });
        break;
      case 'zoom-out':
        projectionChart.zoom({ x: 0.67 });
        break;
      default:
        projectionChart.resetZoom();
    }
    syncProjectionViewport(projectionChart);
  }));

  ['settings-income', 'settings-expense', 'settings-currency'].forEach((id) => byId(id).addEventListener('input', updateRatePreview));
  byId('settings-form').addEventListener('submit', async (event) => {
    event.preventDefault();
    snapshot = updateConfiguration(snapshot, {
      monthlyIncome: byId('settings-income').value,
      monthlyExpense: byId('settings-expense').value,
      currentBalance: byId('settings-balance').value,
      currencyCode: byId('settings-currency').value
    }, new Date());
    byId('settings-dialog').close();
    renderAll();
    await persist('月度数据已更新');
  });

  document.querySelectorAll('[data-kind]').forEach((button) => button.addEventListener('click', () => {
    transactionKind = button.dataset.kind;
    document.querySelectorAll('[data-kind]').forEach((item) => item.classList.toggle('active', item === button));
    updateCategories();
  }));
  byId('transaction-form').addEventListener('submit', async (event) => {
    event.preventDefault();
    snapshot = addTransaction(snapshot, {
      kind: transactionKind,
      amount: byId('transaction-amount').value,
      category: byId('transaction-category').value,
      note: byId('transaction-note').value,
      date: byId('transaction-date').value
    }, new Date());
    byId('transaction-dialog').close();
    renderAll();
    await persist('流水已记入台账');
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
  byId('select-all').addEventListener('change', (event) => {
    filteredTransactions().forEach((item) => event.target.checked ? selectedTransactions.add(item.id) : selectedTransactions.delete(item.id));
    renderLedger();
  });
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
    snapshot = normalizeSnapshot(await window.assetPulse.load(), new Date());
  } catch (error) {
    snapshot = defaultSnapshot();
    showToast(`读取失败：${error.message}`);
  }
  bindEvents();
  renderAll();
  refreshIcons();
  setInterval(renderLive, 1000);
}

initialize();
