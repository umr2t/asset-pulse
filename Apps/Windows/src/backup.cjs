const crypto = require('node:crypto');
const fs = require('node:fs/promises');
const path = require('node:path');

const MAX_SNAPSHOT_BYTES = 5 * 1024 * 1024;
const RETAINED_BACKUP_COUNT = 10;
const SUPPORTED_CURRENCIES = new Set(['CNY', 'USD', 'HKD', 'EUR', 'JPY', 'GBP']);

function serializeSnapshot(snapshot) {
  validateSnapshot(snapshot);
  const contents = `${JSON.stringify(snapshot, null, 2)}\n`;
  if (Buffer.byteLength(contents, 'utf8') > MAX_SNAPSHOT_BYTES) {
    throw new Error('备份文件超过 5 MB，无法处理');
  }
  return contents;
}

function validateSnapshot(snapshot) {
  const finite = (value) => Number.isFinite(Number(value));
  const hasPosition = finite(snapshot?.savingsBase) || finite(snapshot?.balanceBase);
  const transactions = snapshot?.transactions;

  if (!snapshot || typeof snapshot !== 'object' || Array.isArray(snapshot)
    || !finite(snapshot.monthlyIncome) || Number(snapshot.monthlyIncome) < 0
    || !finite(snapshot.monthlyExpense) || Number(snapshot.monthlyExpense) < 0
    || (snapshot.annualReturnRate !== undefined
      && (!finite(snapshot.annualReturnRate)
        || Number(snapshot.annualReturnRate) < -0.99
        || Number(snapshot.annualReturnRate) > 10))
    || !hasPosition
    || (snapshot.debtBase !== undefined && (!finite(snapshot.debtBase) || Number(snapshot.debtBase) < 0))
    || Number.isNaN(new Date(snapshot.balanceAnchor).getTime())
    || !SUPPORTED_CURRENCIES.has(snapshot.currencyCode)
    || !Array.isArray(transactions)
    || transactions.length > 100_000) {
    throw new Error('文件不是有效的资产脉搏备份');
  }

  const validTransactions = transactions.every((transaction) => transaction
    && ['income', 'expense'].includes(transaction.kind)
    && (transaction.id === undefined
      || /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(transaction.id))
    && finite(transaction.amount)
    && Number(transaction.amount) > 0
    && typeof transaction.category === 'string'
    && transaction.category.length <= 1_000
    && (transaction.note === undefined
      || (typeof transaction.note === 'string' && transaction.note.length <= 10_000))
    && !Number.isNaN(new Date(transaction.date).getTime())
    && (transaction.isScheduled === undefined || typeof transaction.isScheduled === 'boolean')
    && (transaction.scheduleRecurrence === undefined
      || ['once', 'daily', 'weekly', 'monthly', 'yearly'].includes(transaction.scheduleRecurrence))
    && (transaction.scheduleWeekdays === undefined
      || (Array.isArray(transaction.scheduleWeekdays)
        && transaction.scheduleWeekdays.every((weekday) => (
          Number.isInteger(Number(weekday)) && Number(weekday) >= 1 && Number(weekday) <= 7
        )))));

  if (!validTransactions) throw new Error('文件不是有效的资产脉搏备份');
  return snapshot;
}

async function readSnapshot(filePath) {
  const stat = await fs.stat(filePath);
  if (stat.size > MAX_SNAPSHOT_BYTES) throw new Error('备份文件超过 5 MB，无法处理');

  try {
    return validateSnapshot(JSON.parse(await fs.readFile(filePath, 'utf8')));
  } catch (error) {
    const message = String(error?.message || '');
    if (message.includes('5 MB') || message.includes('有效的资产脉搏备份')) throw error;
    throw new Error('文件不是有效的资产脉搏备份');
  }
}

async function latestAutomaticBackup(filePath) {
  const backups = await automaticBackups(filePath);
  return backups[0] || null;
}

async function latestValidSnapshot(filePath) {
  for (const backupPath of await automaticBackups(filePath)) {
    try {
      return await readSnapshot(backupPath);
    } catch {
      // Continue to the next older automatic backup.
    }
  }
  return null;
}

async function automaticBackups(filePath) {
  const backupDirectory = path.join(path.dirname(filePath), 'Backups');
  let backups;
  try {
    backups = (await fs.readdir(backupDirectory, { withFileTypes: true }))
      .filter((entry) => entry.isFile() && entry.name.endsWith('.json'))
      .map((entry) => entry.name)
      .sort();
  } catch (error) {
    if (error.code === 'ENOENT') return [];
    throw error;
  }
  return backups.reverse().map((name) => path.join(backupDirectory, name));
}

async function writeSnapshot(filePath, snapshot, options = {}) {
  const contents = serializeSnapshot(snapshot);
  const directory = path.dirname(filePath);
  const temporary = `${filePath}.${process.pid}.${crypto.randomUUID()}.tmp`;
  await fs.mkdir(directory, { recursive: true });

  if (options.preserveCurrent !== false) {
    await archiveCurrent(filePath, options.now || new Date(), options.retainedCount);
  }

  await fs.writeFile(temporary, contents, 'utf8');
  try {
    await fs.rename(temporary, filePath);
  } catch {
    try {
      await fs.copyFile(temporary, filePath);
    } finally {
      await fs.rm(temporary, { force: true });
    }
  }
  return true;
}

async function archiveCurrent(filePath, now, retainedCount = RETAINED_BACKUP_COUNT) {
  try {
    await fs.access(filePath);
  } catch (error) {
    if (error.code === 'ENOENT') return;
    throw error;
  }

  const backupDirectory = path.join(path.dirname(filePath), 'Backups');
  await fs.mkdir(backupDirectory, { recursive: true });
  const backupPath = path.join(
    backupDirectory,
    `finance-${archiveTimestamp(now)}-${crypto.randomUUID().slice(0, 8)}.json`
  );
  await fs.copyFile(filePath, backupPath);

  const backups = (await fs.readdir(backupDirectory, { withFileTypes: true }))
    .filter((entry) => entry.isFile() && entry.name.endsWith('.json'))
    .map((entry) => entry.name)
    .sort();
  const removeCount = Math.max(backups.length - Math.max(retainedCount, 0), 0);
  await Promise.all(backups.slice(0, removeCount).map((name) => fs.unlink(path.join(backupDirectory, name))));
}

function defaultBackupFilename(now = new Date()) {
  const parts = new Intl.DateTimeFormat('en-CA', {
    year: 'numeric', month: '2-digit', day: '2-digit',
    hour: '2-digit', minute: '2-digit', hourCycle: 'h23'
  }).formatToParts(now);
  const value = (type) => parts.find((part) => part.type === type)?.value || '00';
  return `AssetPulse-Backup-${value('year')}-${value('month')}-${value('day')}_${value('hour')}${value('minute')}.json`;
}

function archiveTimestamp(now) {
  return now.toISOString().replace(/[-:]/g, '').replace('T', '-').replace('Z', '').replace('.', '-');
}

module.exports = {
  MAX_SNAPSHOT_BYTES,
  RETAINED_BACKUP_COUNT,
  defaultBackupFilename,
  latestAutomaticBackup,
  latestValidSnapshot,
  readSnapshot,
  serializeSnapshot,
  validateSnapshot,
  writeSnapshot
};
