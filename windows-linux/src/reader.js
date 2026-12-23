// Reads the English text in a picture. Everything it needs comes with the app, so it works offline.
const path = require('node:path')
const { nativeImage } = require('electron')
const { createWorker, OEM, PSM } = require('tesseract.js')

const model = path.join(path.dirname(require.resolve('@tesseract.js-data/eng/package.json')), '4.0.0_best_int')
let worker

function start() {
  if (!worker) {
    worker = createWorker('eng', OEM.LSTM_ONLY, { langPath: model, cacheMethod: 'none' }).then(async (w) => {
      await w.setParameters({ tessedit_pageseg_mode: PSM.AUTO })
      return w
    })
    worker.catch(() => { worker = undefined }) // try again with the next screenshot
  }
  return worker
}

async function read(image) {
  const { data } = await (await start()).recognize(prepare(image).toPNG())
  // Photos without text give a few random characters.
  return data.confidence < 20 ? '' : data.text.trim()
}

/** The reader likes large, dark letters on a light background. */
function prepare(image) {
  const { width, height } = image.getSize()
  const pixels = Buffer.from(image.toBitmap())
  let light = 0
  for (let i = 0; i < pixels.length; i += 4) light += pixels[i] + pixels[i + 1] + pixels[i + 2]
  const dark = light / (pixels.length / 4) / 3 < 128
  for (let i = 0; i < pixels.length; i += 4) {
    if (dark) for (let c = i; c < i + 3; c++) pixels[c] = 255 - pixels[c]
    pixels[i + 3] = 255
  }
  const flat = nativeImage.createFromBitmap(pixels, { width, height })
  const scale = Math.min(3, Math.sqrt(16e6 / (width * height)))
  return scale > 1.2 ? flat.resize({ width: Math.round(width * scale), height: Math.round(height * scale), quality: 'best' }) : flat
}

/** Joins the lines of a paragraph; empty lines, list items and words split with a hyphen are respected. */
function joinLines(text) {
  let out = ''
  for (const line of text.split(/\r?\n/).map((l) => l.trim())) {
    if (!out || out.endsWith('\n')) out += line
    else if (!line) out += '\n\n'
    else if (/^([-•*]|\d+[.)])\s/.test(line)) out += '\n' + line
    else if (/\p{Ll}-$/u.test(out) && /^\p{Ll}/u.test(line)) out = out.slice(0, -1) + line
    else out += ' ' + line
  }
  return out
}

module.exports = { start, read, joinLines }
