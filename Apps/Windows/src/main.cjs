const { app, BrowserWindow, ipcMain, shell } = require('electron');
const fs = require('node:fs/promises');
const path = require('node:path');

const MAX_SNAPSHOT_BYTES = 5 * 1024 * 1024;

function dataFile() {
  if (process.env.ASSET_PULSE_DATA_FILE) return path.resolve(process.env.ASSET_PULSE_DATA_FILE);
  return path.join(app.getPath('userData'), 'finance.json');
}

async function loadSnapshot() {
  try {
    const contents = await fs.readFile(dataFile(), 'utf8');
    return JSON.parse(contents);
  } catch (error) {
    if (error.code === 'ENOENT') return null;
    throw error;
  }
}

async function saveSnapshot(snapshot) {
  const contents = `${JSON.stringify(snapshot, null, 2)}\n`;
  if (Buffer.byteLength(contents, 'utf8') > MAX_SNAPSHOT_BYTES) {
    throw new Error('台账数据超过 5 MB，无法保存');
  }

  const target = dataFile();
  const directory = path.dirname(target);
  const temporary = `${target}.tmp`;
  const backup = `${target}.backup`;
  await fs.mkdir(directory, { recursive: true });

  try {
    await fs.copyFile(target, backup);
  } catch (error) {
    if (error.code !== 'ENOENT') throw error;
  }

  await fs.writeFile(temporary, contents, 'utf8');
  try {
    await fs.rename(temporary, target);
  } catch {
    await fs.copyFile(temporary, target);
    await fs.unlink(temporary);
  }
  return true;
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
  createWindow();

  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow();
  });
});

app.on('window-all-closed', () => {
  if (process.platform !== 'darwin') app.quit();
});
