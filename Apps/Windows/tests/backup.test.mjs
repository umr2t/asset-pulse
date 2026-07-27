import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs/promises';
import os from 'node:os';
import path from 'node:path';
import backup from '../src/backup.cjs';

const {
  defaultBackupFilename,
  latestAutomaticBackup,
  latestValidSnapshot,
  readSnapshot,
  validateSnapshot,
  writeSnapshot
} = backup;

function snapshot(savingsBase = 1_000) {
  return {
    version: 5,
    monthlyIncome: 10_000,
    monthlyExpense: 4_000,
    annualReturnRate: 0.04,
    savingsBase,
    debtBase: 200,
    balanceAnchor: '2026-07-27T06:00:00.000Z',
    currencyCode: 'CNY',
    transactions: []
  };
}

test('validates complete backups and rejects partial ledger data', () => {
  assert.equal(validateSnapshot(snapshot()).savingsBase, 1_000);
  assert.throws(
    () => validateSnapshot({ ...snapshot(), transactions: [{ kind: 'expense', amount: -1 }] }),
    /有效的资产脉搏备份/
  );
  assert.match(
    defaultBackupFilename(new Date('2026-07-27T06:44:00Z')),
    /^AssetPulse-Backup-2026-07-27_\d{4}\.json$/
  );
});

test('writes atomically and retains only the latest ten automatic backups', async () => {
  const directory = await fs.mkdtemp(path.join(os.tmpdir(), 'asset-pulse-backup-'));
  const target = path.join(directory, 'finance.json');

  try {
    await writeSnapshot(target, snapshot(0));
    for (let index = 1; index <= 12; index += 1) {
      await writeSnapshot(target, snapshot(index), {
        now: new Date(Date.UTC(2026, 6, 27, 6, 0, index))
      });
    }

    const restored = await readSnapshot(target);
    const backupFiles = (await fs.readdir(path.join(directory, 'Backups'))).sort();
    const latestBackup = await latestAutomaticBackup(target);
    assert.equal(restored.savingsBase, 12);
    assert.equal(backupFiles.length, 10);
    assert.equal(path.basename(latestBackup), backupFiles.at(-1));

    const archivedValues = await Promise.all(backupFiles.map(async (name) => (
      JSON.parse(await fs.readFile(path.join(directory, 'Backups', name), 'utf8')).savingsBase
    )));
    assert.deepEqual(archivedValues, [2, 3, 4, 5, 6, 7, 8, 9, 10, 11]);

    await fs.writeFile(latestBackup, '{broken', 'utf8');
    assert.equal((await latestValidSnapshot(target)).savingsBase, 10);
  } finally {
    await fs.rm(directory, { recursive: true, force: true });
  }
});
