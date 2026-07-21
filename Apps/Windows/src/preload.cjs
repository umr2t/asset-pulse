const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('assetPulse', {
  load: () => ipcRenderer.invoke('finance:load'),
  save: (snapshot) => ipcRenderer.invoke('finance:save', snapshot),
  platform: process.platform
});
