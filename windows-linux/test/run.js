// Tests the reader, the clipboard watcher and the message with real pictures: npm test
const assert = require('node:assert/strict')
const { app, BrowserWindow, clipboard: realClipboard, ClipboardItem, nativeImage } = require('electron')
const { Message } = require('../src/message')
const { Watcher } = require('../src/watcher')
const reader = require('../src/reader')

const wait = (ms) => new Promise((done) => setTimeout(done, ms))

/** A picture of text, the way a screenshot shows it. */
async function draw(text, css) {
  const window = new BrowserWindow({ show: false, width: 440, height: 110, frame: false, useContentSize: true, webPreferences: { offscreen: true } })
  await window.loadURL('data:text/html;charset=utf-8,' + encodeURIComponent(`<body style="margin:0;padding:10px;white-space:pre;height:100vh;${css}">${text.replaceAll('&', '&amp;')}`))
  await wait(300)
  const image = await window.webContents.capturePage()
  window.destroy()
  return nativeImage.createFromBuffer(image.toPNG())
}

/** Behaves like Electron's clipboard, so running the tests leaves yours alone. GitHub's machines use the real one. */
class FakeClipboard {
  items = []
  async read() { return this.items }
  async write(items) { this.items = items }
  async writeText(text) { this.items = [new ClipboardItem({ 'text/plain': text })] }
  async readText() { return (await this.items[0].getType('text/plain')).text() }
}
const clipboard = process.env.CI ? realClipboard : new FakeClipboard()
const png = (image) => new Blob([image.toPNG()], { type: 'image/png' })
const copy = (image, more = {}) => clipboard.write([new ClipboardItem({ 'image/png': png(image), ...more })])

const tests = {
  async 'reads light, dark, small and coloured text'() {
    for (const [css, text] of [
      ['font:16px sans-serif', 'Take a screenshot and copy the text.\nPrice: $1,249.00 (incl. 15% tax)'],
      ['font:15px sans-serif;background:#1e1e1e;color:#ddd', 'Dark mode works too, even here.\nThe second line is just as easy.'],
      ['font:13px sans-serif', 'Small print is the hardest part to read.\nIt still has to be right.'],
      ['font:16px sans-serif;background:#0969da;color:white', 'Create repository'],
    ]) assert.equal(await reader.read(await draw(text, css)), text)
  },
  async 'finds no text in a picture without text'() {
    assert.equal(await reader.read(await draw('', 'background:linear-gradient(45deg,#fa0,#06f,#0a6)')), '')
  },
  'joins lines'() {
    assert.equal(reader.joinLines('A long sen-\ntence over\nthree lines.\n\nNext one\n- item a\n- item b\nmore'), 'A long sentence over three lines.\n\nNext one\n- item a\n- item b more')
  },
  async 'notices screenshots only, and keeps newer copies'() {
    const one = await draw('one', 'font:30px sans-serif'), two = await draw('two', 'font:30px sans-serif')
    const found = []
    await copy(two)
    const watcher = new Watcher(clipboard, (picture, id) => found.push({ picture, id }))
    try {
      await wait(800)
      assert.equal(found.length, 0, 'was there before')
      await copy(one); await wait(1200)
      assert.equal(found.length, 1)
      assert.deepEqual(nativeImage.createFromBuffer(found[0].picture).getSize(), one.getSize())
      assert.ok(await watcher.isStill(found[0].id))
      await watcher.putText('hello')
      assert.equal(await clipboard.readText(), 'hello')
      await wait(800)
      await copy(one); await wait(1200)
      assert.equal(found.length, 2, 'the same screenshot again')
      await clipboard.writeText('mine')
      assert.equal(await watcher.isStill(found[1].id), false)
      await watcher.putPicture(found[0].picture); await wait(1200)
      assert.ok((await clipboard.read())[0].types.includes('image/png'))
      assert.equal(found.length, 2, 'own picture')
      await copy(two, { 'text/html': '<img src="https://example.com/a.png">' }); await wait(1200)
      assert.equal(found.length, 2, 'picture from a web page')
      await copy(two.resize({ width: 3840, height: 2160 }))
      const start = performance.now()
      await watcher.current()
      console.log(`     a very large picture takes ${Math.round(performance.now() - start)} ms`)
    } finally { watcher.stop() }
  },
  async 'shows a message whose button works'() {
    const message = new Message()
    let pressed = 0
    message.show('Picture copied', 'Some <b>text</b>\nSecond line', { seconds: 1, button: 'Use Text', pressed: () => pressed++ })
    await wait(800)
    assert.ok(message.window.isVisible())
    if (process.env.SNAPSHOT) require('node:fs').writeFileSync(process.env.SNAPSHOT, (await message.window.webContents.capturePage()).toPNG())
    const at = await message.window.webContents.executeJavaScript('(({x, y, width, height}) => ({x: Math.round(x + width / 2), y: Math.round(y + height / 2)}))(document.querySelector("button").getBoundingClientRect())')
    for (const type of ['mouseDown', 'mouseUp']) message.window.webContents.sendInputEvent({ type, ...at, button: 'left', clickCount: 1 })
    await wait(300)
    assert.equal(pressed, 1)
    message.hovered = false; message.close(0.2); await wait(500)
    assert.equal(message.window.isVisible(), false)
  },
}

app.on('window-all-closed', () => {})
app.disableHardwareAcceleration()
app.commandLine.appendSwitch('force-device-scale-factor', '1')
app.dock?.hide()
app.whenReady().then(async () => {
  let failed = 0
  for (const [name, run] of Object.entries(tests)) {
    try { await run(); console.log('ok   ' + name) } catch (error) {
      failed++
      console.log('FAIL ' + name + '\n' + error.stack)
      if (process.env.CI) console.log('::error::' + name + ': ' + error.message.replaceAll('\n', '%0A'))
    }
  }
  app.exit(failed ? 1 : 0)
})
