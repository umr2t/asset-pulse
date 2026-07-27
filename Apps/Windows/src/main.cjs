const { app, BrowserWindow, dialog, ipcMain, shell } = require('electron');
const path = require('node:path');
const {
  defaultBackupFilename,
  latestValidSnapshot,
  readSnapshot,
  writeSnapshot
} = require('./backup.cjs');

function dataFile() {
  if (process.env.ASSET_PULSE_DATA_FILE) return path.resolve(process.env.ASSET_PULSE_DATA_FILE);
  return path.join(app.getPath('userData'), 'finance.json');
}

async function loadSnapshot() {
  try {
    return await readSnapshot(dataFile());
  } catch (error) {
    if (error.code === 'ENOENT') return null;
    const recovered = await latestValidSnapshot(dataFile());
    if (recovered) {
      await writeSnapshot(dataFile(), recovered, { preserveCurrent: false });
      return { ...recovered, __assetPulseRecovered: true };
    }
    throw error;
  }
}

async function saveSnapshot(snapshot) {
  return writeSnapshot(dataFile(), snapshot);
}

async function exportBackup(_event, snapshot) {
  const result = await dialog.showSaveDialog({
    title: '导出资产脉搏备份',
    defaultPath: path.join(app.getPath('documents'), defaultBackupFilename()),
    filters: [{ name: 'JSON 备份', extensions: ['json'] }]
  });
  if (result.canceled || !result.filePath) return { canceled: true };

  await writeSnapshot(result.filePath, snapshot, { preserveCurrent: false });
  return { canceled: false, filePath: result.filePath };
}

async function importBackup() {
  const result = await dialog.showOpenDialog({
    title: '选择资产脉搏备份',
    properties: ['openFile'],
    filters: [{ name: 'JSON 备份', extensions: ['json'] }]
  });
  if (result.canceled || !result.filePaths[0]) return { canceled: true };

  return {
    canceled: false,
    filePath: result.filePaths[0],
    snapshot: await readSnapshot(result.filePaths[0])
  };
}

function createWindow() {
  const window = new BrowserWindow({
    width: 1240,
    height: 820,
    minWidth: 1020,
    minHeight: 680,
    show: false,
    backgroundColor: '#f5f6f8',
    icon: path.join(__dirname, 'renderer', 'icon.png'),
    webPreferences: {
      preload: path.join(__dirname, 'preload.cjs'),
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: true
    }
  });

  window.removeMenu();
  window.loadFile(path.join(__dirname, 'renderer', 'index.html'));
  window.once('ready-to-show', () => window.show());

  window.webContents.setWindowOpenHandler(({ url }) => {
    if (url.startsWith('https://')) shell.openExternal(url);
    return { action: 'deny' };
  });

  window.webContents.on('will-navigate', (event, url) => {
    if (!url.startsWith('file://')) event.preventDefault();
  });
}

app.setAppUserModelId('com.assetpulse.desktop');

app.whenReady().then(() => {
  ipcMain.handle('finance:load', loadSnapshot);
  ipcMain.handle('finance:save', (_event, snapshot) => saveSnapshot(snapshot));
  ipcMain.handle('finance:export-backup', exportBackup);
  ipcMain.handle('finance:import-backup', importBackup);
  createWindow();

  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') app.quit();
});
