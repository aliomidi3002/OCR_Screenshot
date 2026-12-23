// Notices when a screenshot lands on the clipboard. The system takes the screenshot; this app never looks at the screen.
const { ClipboardItem } = require('electron')
const { crc32 } = require('node:zlib')

class Watcher {
  /** @param clipboard Electron's clipboard @param found called with each new screenshot, as a PNG file, and its id */
  constructor(clipboard, found) {
    this.clipboard = clipboard
    this.found = found
    this.started = false
    this.last = Promise.resolve()
    this.check()
  }

  /** One thing at a time, so that the app never takes what it copied itself for a new screenshot. */
  turn(run) {
    const result = this.last.then(run)
    this.last = result.catch(() => {})
    return result
  }

  /** A screenshot is only a picture. Pictures copied from a web page or a document come with text, a link or a file. */
  async current() {
    const items = await this.clipboard.read()
    const item = items.find((i) => i.types.includes('image/png'))
    if (!item || items.some((i) => i.types.some((type) => type.startsWith('text/')))) return undefined
    const png = Buffer.from(await (await item.getType('image/png')).arrayBuffer())
    return png.length ? { png, id: `${png.length} ${crc32(png)}` } : undefined
  }

  async check() {
    const start = performance.now()
    try {
      await this.turn(async () => {
        const now = await this.current()
        const isNew = this.started && now && now.id !== this.seen // what is there already is not new
        this.started = true
        this.seen = now?.id
        if (isNew) this.found(now.png, now.id)
      })
    } catch (error) {
      console.error('Could not look at the clipboard:', error.message) // another app is using it; try again
    }
    // Looking at a very large picture takes a moment, so look less often then.
    const wait = Math.min(2000, Math.max(500, (performance.now() - start) * 10))
    if (!this.stopped) this.timer = setTimeout(() => this.check(), wait)
  }

  /** Nothing else was copied since. */
  isStill(id) { return this.turn(async () => (await this.current())?.id === id) }

  putText(text) {
    return this.turn(async () => {
      await this.clipboard.writeText(text)
      this.seen = undefined
    })
  }

  putPicture(png) {
    return this.turn(async () => {
      await this.clipboard.write([new ClipboardItem({ 'image/png': new Blob([png], { type: 'image/png' }) })])
      this.seen = (await this.current())?.id
    })
  }

  stop() {
    this.stopped = true
    clearTimeout(this.timer)
  }
}

module.exports = { Watcher }
