// Tests the installed app from the outside, like a person would: node test/installed.js <program>
// Puts a screenshot on the real clipboard, clicks "Use Text" and expects its text, then clicks "Use Picture" and expects the picture.
const { execFileSync, spawn } = require('node:child_process')
const path = require('node:path')

const picture = path.join(__dirname, 'sample.png')
const expected = 'Take a screenshot and copy the text.\nPrice: $1,249.00 (incl. 15% tax)'
const windows = process.platform === 'win32'
const wait = (ms) => new Promise((done) => setTimeout(done, ms))

const run = (program, args) => execFileSync(program, args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'], timeout: 30000 })
const powershell = (code) => run('powershell', ['-NoProfile', '-STA', '-Command', 'Add-Type -AssemblyName System.Windows.Forms, System.Drawing; ' + code])
const attempt = (f) => { try { return f() } catch { return '' } }

const system = windows ? {
  copyPicture: () => powershell(`[Windows.Forms.Clipboard]::SetImage([Drawing.Image]::FromFile('${picture}'))`),
  text: () => attempt(() => powershell('[Console]::Out.Write([Windows.Forms.Clipboard]::GetText())')),
  hasPicture: () => attempt(() => powershell('[Console]::Out.Write([Windows.Forms.Clipboard]::ContainsImage())')) === 'True',
  clickButton: () => powershell(`
    Add-Type 'using System; using System.Runtime.InteropServices; public struct R { public int L, T, Rt, B; } public static class U {
      [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t);
      [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
      [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
      [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
      [DllImport("user32.dll")] public static extern void mouse_event(int f, int x, int y, int d, int e); }'
    $r = New-Object R; $h = [IntPtr]::Zero
    for ($i = 0; $i -lt 80 -and -not [U]::IsWindowVisible($h); $i++) { Start-Sleep -Milliseconds 200; $h = [U]::FindWindow([NullString]::Value, 'OCR Screenshot') }
    if (-not [U]::IsWindowVisible($h)) { throw 'no message' }
    [void][U]::GetWindowRect($h, [ref]$r); [void][U]::SetCursorPos($r.L + 60, $r.B - 30); Start-Sleep -Milliseconds 300
    [U]::mouse_event(2, 0, 0, 0, 0); [U]::mouse_event(4, 0, 0, 0, 0)`),
} : {
  // xclip stays in the background to serve the picture, so its output must not be waited for
  copyPicture: () => execFileSync('xclip', ['-selection', 'clipboard', '-t', 'image/png', '-i', picture], { stdio: 'ignore' }),
  text: () => attempt(() => run('xclip', ['-selection', 'clipboard', '-o', '-t', 'UTF8_STRING'])),
  hasPicture: () => attempt(() => run('xclip', ['-selection', 'clipboard', '-o', '-t', 'TARGETS'])).includes('image/png'),
  clickButton: () => {
    const id = run('xdotool', ['search', '--sync', '--onlyvisible', '--name', '^OCR Screenshot$']).trim().split('\n').at(-1)
    const at = Object.fromEntries(run('xdotool', ['getwindowgeometry', '--shell', id]).trim().split('\n').map((l) => l.split('=')))
    run('xdotool', ['mousemove', String(+at.X + 60), String(+at.Y + +at.HEIGHT - 30), 'sleep', '0.3', 'click', '1'])
  },
}

async function until(what, check, seconds = 20) {
  for (const end = Date.now() + seconds * 1000; Date.now() < end; await wait(300)) if (check()) return console.log('ok   ' + what)
  throw new Error(`${what}: did not happen. Text on the clipboard: ${JSON.stringify(system.text())}`)
}

let output = ''
const app = spawn(process.argv[2], process.argv.slice(3), { detached: !windows })
for (const stream of [app.stdout, app.stderr]) stream.on('data', (data) => { output += data })
app.on('error', (error) => { output += error })
app.on('exit', (code) => { output += ` [app ended: ${code}]` })

;(async () => {
  let failed
  try {
    await wait(13000) // the welcome message has gone
    system.copyPicture()
    system.clickButton()
    await until('"Use Text" gave the text', () => system.text().replaceAll('\r', '').trim() === expected, 8)
    system.clickButton()
    await until('"Use Picture" brought the picture back', system.hasPicture, 8)
  } catch (error) {
    failed = true
    console.log((process.env.CI ? '::error::' : '') + `${String(error.message).slice(-900)}\nThe app said: ${output.slice(0, 1500)}`.replaceAll('\n', '%0A'))
  }
  attempt(() => (windows ? run('taskkill', ['/pid', String(app.pid), '/t', '/f']) : process.kill(-app.pid)))
  process.exit(failed ? 1 : 0)
})()
