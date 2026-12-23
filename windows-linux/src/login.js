// "Open at Login": Windows has a setting for it, Linux uses a file in the autostart folder.
const fs = require('node:fs')
const os = require('node:os')
const path = require('node:path')
const { app } = require('electron')

const file = path.join(process.env.XDG_CONFIG_HOME || path.join(os.homedir(), '.config'), 'autostart', 'ocr-screenshot.desktop')

function isOn() {
  return process.platform === 'linux' ? fs.existsSync(file) : app.getLoginItemSettings().openAtLogin
}

function set(on) {
  if (process.platform !== 'linux') return app.setLoginItemSettings({ openAtLogin: on })
  if (!on) return fs.rmSync(file, { force: true })
  const program = (process.env.APPIMAGE || process.execPath).replace(/[\\"`$]/g, '\\$&').replaceAll('%', '%%')
  fs.mkdirSync(path.dirname(file), { recursive: true })
  fs.writeFileSync(file, `[Desktop Entry]\nType=Application\nName=OCR Screenshot\nExec="${program}"\n`)
}

module.exports = { isOn, set }
