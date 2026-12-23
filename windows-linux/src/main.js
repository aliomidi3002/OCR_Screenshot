const fs = require('node:fs')
const path = require('node:path')
const { spawn } = require('node:child_process')
const { app, clipboard, Menu, nativeImage, shell, Tray } = require('electron')
const { Message } = require('./message')
const { Watcher } = require('./watcher')
const login = require('./login')
const reader = require('./reader')

const SHORTCUT = process.platform === 'win32' ? 'Windows + Shift + S' : 'your screenshot key'
const HOW = process.platform === 'win32'
  ? 'Press Windows + Shift + S and select some text. Click Use Text to get the text.'
  : 'Copy a screenshot of some text to the clipboard. Click Use Text to get the text.'

let tray, message, watcher
/** Newest first. Only in memory: screenshots can contain private things. */
let recent = []
let lastPicture
let settings = {}

const settingsFile = () => path.join(app.getPath('userData'), 'settings.json')
function loadSettings() {
  try { settings = JSON.parse(fs.readFileSync(settingsFile(), 'utf8')) ?? {} } catch { settings = {} }
}
function change(name, value) {
  settings[name] = value
  fs.writeFileSync(settingsFile(), JSON.stringify(settings))
  showMenu()
}

async function found(picture, id) {
  if (settings.paused) return
  try {
    let text = await reader.read(nativeImage.createFromBuffer(picture))
    if (settings.joinLines) text = reader.joinLines(text)
    if (!text) return // an ordinary picture; it is on the clipboard as usual
    lastPicture = picture
    recent = [text, ...recent.filter((t) => t !== text)].slice(0, 10)
    showMenu()
    if (await watcher.isStill(id)) offerText(text, picture)
  } catch (error) {
    message.show('Couldn’t read the screenshot', String(error?.message ?? error))
  }
}

/** Copies something, and says so if that fails: another app can be using the clipboard. */
async function copy(run) {
  try {
    await run()
    return true
  } catch (error) {
    message.show('Couldn’t copy', error.message)
    return false
  }
}

/** The picture is on the clipboard; one click swaps it for its text, and back. */
function offerText(text, picture) {
  message.show('Picture copied', text, { seconds: 5, button: 'Use Text', pressed: () => useText(text, picture) })
}
async function useText(text, picture) {
  if (!await copy(() => watcher.putText(text))) return
  message.show('Text copied', text, {
    seconds: 4, button: 'Use Picture', pressed: async () => { if (await copy(() => watcher.putPicture(picture))) offerText(text, picture) },
  })
}

function translate() {
  const link = new URL('https://translate.google.com/?sl=en&op=translate')
  link.searchParams.set('text', recent[0].slice(0, 1500)) // Windows refuses very long links
  shell.openExternal(link.href)
}

function showMenu() {
  const short = (text) => {
    const line = text.replace(/\s+/g, ' ')
    return (line.length > 48 ? line.slice(0, 48) + '…' : line).replaceAll('&', '&&')
  }
  tray?.setContextMenu(Menu.buildFromTemplate([
    { label: settings.paused ? 'Paused' : `Press ${SHORTCUT} and select text`, enabled: false },
    { type: 'separator' },
    ...(recent.length ? [
      { label: 'Copy again', enabled: false },
      ...recent.map((text) => ({ label: short(text), click: async () => { if (await copy(() => watcher.putText(text))) message.show('Text copied', text) } })),
      { type: 'separator' },
      { label: 'Copy Last Picture', click: () => copy(() => watcher.putPicture(lastPicture)) },
      { label: 'Translate Last Text in Google', click: translate },
      { label: 'Clear List', click: () => { recent = []; lastPicture = undefined; showMenu() } },
      { type: 'separator' },
    ] : []),
    { label: 'Join Lines into Paragraphs', type: 'checkbox', checked: !!settings.joinLines, click: () => change('joinLines', !settings.joinLines) },
    { label: 'Open at Login', type: 'checkbox', checked: login.isOn(), click: () => {
      try { login.set(!login.isOn()) } catch (error) { message.show('Couldn’t change this', error.message) }
      showMenu()
    } },
    { label: 'Pause', type: 'checkbox', checked: !!settings.paused, click: () => change('paused', !settings.paused) },
    { type: 'separator' },
    { label: 'Quit', click: () => app.quit() },
  ]))
}

/** Wayland hides the clipboard from apps in the background. Through X11, which Wayland desktops include, it works. */
function needsX11() {
  return process.platform === 'linux' && process.env.WAYLAND_DISPLAY && process.env.DISPLAY && !app.commandLine.hasSwitch('ozone-platform')
}

function start() {
  app.disableHardwareAcceleration() // a small message needs no graphics card, and this saves memory
  if (!app.requestSingleInstanceLock()) return app.quit()
  app.on('second-instance', () => message?.show('Already running', HOW, { seconds: 5 }))
  app.on('window-all-closed', () => {}) // lives in the tray
  app.whenReady().then(() => {
    app.setAppUserModelId('local.ocr-screenshot')
    loadSettings()
    message = new Message()
    try {
      tray = new Tray(path.join(__dirname, '..', 'assets', 'tray.png'))
      tray.setToolTip('OCR Screenshot')
      tray.on('click', () => tray.popUpContextMenu())
    } catch (error) {
      console.error('This desktop has no tray:', error.message)
    }
    showMenu()
    watcher = new Watcher(clipboard, found)
    reader.start().catch(() => {}) // so that the first screenshot is quick; a failure shows up there
    if (!settings.welcomed) {
      change('welcomed', true)
      message.show('Ready', HOW, { seconds: 8 })
    }
  })
}

if (needsX11()) {
  spawn(process.env.APPIMAGE || process.execPath, [...process.argv.slice(1), '--ozone-platform=x11'], { detached: true, stdio: 'ignore' }).unref()
  app.exit()
} else start()
