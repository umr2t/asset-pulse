const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('assetPulse', {
  load: () => ipcRenderer.invoke('finance:load'),
  save: (snapshot) => ipcRenderer.invoke('finance:save', snapshot),
  platform: process.platform,
  skipTutorial: process.env.ASSET_PULSE_SKIP_TUTORIAL === '1',
  forceTutorial: process.env.ASSET_PULSE_FORCE_TUTORIAL === '1'
});
