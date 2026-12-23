// A short message near the bottom of the screen, with at most one button. It never takes the keyboard.
const path = require('node:path')
const { BrowserWindow, ipcMain, screen } = require('electron')

class Message {
  constructor() {
    this.window = new BrowserWindow({
      width: 420, height: 120, show: false, frame: false, transparent: true, resizable: false, focusable: false,
      skipTaskbar: true, alwaysOnTop: true, hasShadow: false, maximizable: false, minimizable: false, fullscreenable: false,
      webPreferences: { preload: path.join(__dirname, 'message-preload.js') },
    })
    this.window.setAlwaysOnTop(true, 'screen-saver')
    this.window.webContents.setWindowOpenHandler(() => ({ action: 'deny' }))
    this.ready = this.window.loadFile(path.join(__dirname, 'message.html'))
    const own = (event) => event.sender === this.window.webContents
    ipcMain.on('press', (event) => { if (own(event)) this.pressed?.() })
    ipcMain.on('hover', (event, on) => { if (own(event)) { this.hovered = on === true; this.close(1) } })
    ipcMain.on('size', (event, width, height) => { if (own(event) && width > 0 && height > 0) this.place(Math.ceil(width), Math.ceil(height)) })
  }

  async show(title, text, { seconds = 3, button, pressed } = {}) {
    this.pressed = pressed
    this.seconds = seconds
    clearTimeout(this.timer)
    await this.ready
    if (!this.window.isDestroyed()) this.window.webContents.send('show', { title, text: text.slice(0, 400), button })
  }

  /** The page has measured itself: put it on the screen with the pointer, where the screenshot was just taken. */
  place(width, height) {
    const area = screen.getDisplayNearestPoint(screen.getCursorScreenPoint()).workArea
    this.window.setBounds({ x: Math.round(area.x + (area.width - width) / 2), y: area.y + area.height - height - 40, width, height })
    this.window.showInactive()
    this.close(this.seconds)
  }

  close(seconds) {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => {
      if (!this.hovered && !this.window.isDestroyed()) this.window.hide() // don't disappear under the pointer
    }, seconds * 1000)
  }
}

module.exports = { Message }
