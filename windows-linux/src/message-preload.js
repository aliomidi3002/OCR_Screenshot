const { contextBridge, ipcRenderer } = require('electron')

contextBridge.exposeInMainWorld('app', {
  onShow: (run) => ipcRenderer.on('show', (_event, message) => run(message)),
  press: () => ipcRenderer.send('press'),
  hover: (on) => ipcRenderer.send('hover', on),
  size: (width, height) => ipcRenderer.send('size', width, height),
})
