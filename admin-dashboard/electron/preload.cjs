const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('mahwar', {
  secureGet: () => ipcRenderer.invoke('mahwar:secure-get'),
  secureSet: (value) => ipcRenderer.invoke('mahwar:secure-set', value),
});
