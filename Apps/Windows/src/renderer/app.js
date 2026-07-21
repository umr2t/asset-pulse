import Chart from 'chart.js/auto';
import { createIcons, icons } from 'lucide';
import {
  addTransaction,
  balanceAt,
  defaultSnapshot,
  deleteTransactions,
  ledgerSummary,
  monthProgress,
  normalizeSnapshot,
  projections,
  secondsInMonth,
  updateConfiguration
} from '../finance.mjs';

const incomeCategories = ['工资', '奖金', '投资收益', '副业', '退款', '其他收入'];
const expenseCategories = ['餐饮', '居住', '交通', '购物', '娱乐', '医疗', '教育', '人情', '其他支出'];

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
  const progress = monthProgress(now);
  const summary = ledgerSummary(snapshot, now);
  const ledgerNet = summary.income - summary.expense;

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
  byId('month-percent').textContent = `${(progress * 100).toFixed(1)}%`;
  byId('month-progress').style.width = `${progress * 100}%`;
  byId('accrued-income').textContent = money(snapshot.monthlyIncome * progress);
  byId('accrued-expense').textContent = money(snapshot.monthlyExpense * progress);
  byId('ledger-net').textContent = money(ledgerNet, 2, true);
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

function renderCharts() {
  const forecast = projections(snapshot, now);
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
      labels: forecast.map((point) => point.date.toLocaleDateString('zh-CN', { month: 'short' })),
      datasets: [{ data: forecast.map((point) => point.balance), borderColor: '#286ec5', backgroundColor: 'rgba(40,110,197,.12)', borderWidth: 2.5, pointRadius: 3, pointBackgroundColor: '#286ec5', tension: .22, fill: true }]
    },
    options: common
  });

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
