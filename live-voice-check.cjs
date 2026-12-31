// WebKit phone-size check of dialogue voices, run twice:
//  live  - recordings replaced with {} so every line goes to a fake speechSynthesis
//  clips - the built recordings; counts decoded dialogue clips that start playing
// Covers the prologue (first subtitle read, skip stops it), resuming a saved slot and
// the tea-hall conversation. node live-voice-check.cjs [Mungil-Tea.html] [screenshot.png]
const { webkit, devices } = require('playwright'),
  fs = require('node:fs'), os = require('node:os'), path = require('node:path'),
  assert = require('node:assert/strict')
const source = process.argv[2] || 'Mungil-Tea.html'
const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'live-voice-'))
const html = fs.readFileSync(source, 'utf8')
const copies = {
  live: html.replace(/(<script type="application\/json" id="voices">)[\s\S]*?(<\/script>)/, '$1{}$2'),
  clips: html,
}
const clean = (s) => s.replaceAll('利休', '리큐').replace(/[…]+|\.{2,}/g, ', ').replace(/[·・「」『』“”"'()]/g, ' ').replace(/\s+/g, ' ').trim()

async function run(b, mode) {
  const file = path.join(dir, mode + '.html')
  fs.writeFileSync(file, copies[mode])
  const page = await b.newPage({ ...devices['iPhone 13'] })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => m.type() === 'error' && errors.push(m.text()))
  await page.addInitScript(() => {
    window.said = []
    window.cancels = 0
    window.clips = { decoded: 0, started: 0, stopped: 0 }
    class U { constructor(text) { this.text = text } }
    Object.defineProperty(window, 'speechSynthesis', { value: {
      getVoices: () => [{ name: 'Yuna', lang: 'ko-KR' }, { name: 'Reed', lang: 'ko-KR' }],
      addEventListener() {},
      speak(u) { if (u.text !== '.') said.push(u.text); u.onstart?.(); window.lastU = u },
      cancel() { cancels++ },
    } })
    window.SpeechSynthesisUtterance = U
    const voices = new WeakSet(), decode = AudioContext.prototype.decodeAudioData
    AudioContext.prototype.decodeAudioData = async function (...a) {
      const buffer = await decode.apply(this, a)
      voices.add(buffer)
      clips.decoded++
      return buffer
    }
    const { start, stop } = AudioBufferSourceNode.prototype
    AudioBufferSourceNode.prototype.start = function (...a) {
      if (voices.has(this.buffer) && !this.loop) clips.started++
      return start.apply(this, a)
    }
    AudioBufferSourceNode.prototype.stop = function (...a) {
      if (voices.has(this.buffer) && !this.loop) clips.stopped++
      return stop.apply(this, a)
    }
  })
  await page.goto('file://' + file)
  await page.tap('#start')
  await page.waitForFunction(() => gameState.mode === 'prologue' && localStorage.getItem('mungil.tea.v2'))
  const shown = (await page.textContent('#ruins p')).split('　')[1]
  if (mode === 'live') {
    await page.waitForFunction(() => said.length > 0)
    assert.equal(await page.evaluate(() => said[0]), clean(shown))
  } else await page.waitForFunction(() => clips.started > 0)
  // Skip the prologue: the line must stop at once.
  const before = await page.evaluate(() => ({ cancels, stopped: clips.stopped }))
  await page.tap('#ruins header button:last-child')
  await page.waitForFunction(() => gameState.mode === 'play')
  const after = await page.evaluate(() => ({ cancels, stopped: clips.stopped }))
  if (mode === 'live') assert.ok(after.cancels > before.cancels, 'skip cancels live reading')
  else assert.ok(after.stopped > before.stopped, 'skip stops the clip')
  await page.evaluate(() => {
    const k = 'mungil.tea.v2', d = JSON.parse(localStorage.getItem(k))
    delete d.prologue
    Object.assign(d, { stage: 3, home: 3, elapsed: 120 })
    Object.assign(d.j, { cups: 11, questDone: { 0: true, 1: true }, finished: true, style: 'open', build: 3, storySeen: { host: true } })
    localStorage.setItem(k, JSON.stringify(d))
  })
  await page.reload()
  await page.tap('#resume')
  await page.waitForFunction(() => gameState.home === 3)
  await page.keyboard.down('w')
  await page.waitForFunction(() => gameState.near === 'guest')
  await page.keyboard.up('w')
  const started = await page.evaluate(() => clips.started)
  await page.keyboard.press('e')
  const first = await page.textContent('#line')
  if (mode === 'live') {
    await page.waitForFunction((t) => said.at(-1) === t, clean(first))
    const c = await page.evaluate(() => cancels)
    await page.tap('#nextLine')
    await page.waitForFunction((n) => cancels > n, c)
    const second = await page.textContent('#line')
    assert.notEqual(second, first)
    await page.waitForFunction((t) => said.at(-1) === t, clean(second))
  } else {
    await page.waitForFunction((n) => clips.started > n, started)
    const s = await page.evaluate(() => ({ ...clips }))
    await page.tap('#nextLine')
    await page.waitForFunction((n) => clips.stopped > n.stopped && clips.started > n.started, s)
    assert.equal(await page.evaluate(() => said.length), 0, 'recorded lines must not fall back to the device voice')
  }
  const result = await page.evaluate(() => ({ said: said.length, cancels, ...clips }))
  if (mode === 'clips' && process.argv[3]) await page.screenshot({ path: process.argv[3] })
  await page.close()
  assert.deepEqual(errors, [])
  return result
}
;(async () => {
  const b = await webkit.launch()
  try {
    for (const mode of ['live', 'clips']) console.log('PASS', mode, await run(b, mode))
  } finally {
    await b.close()
  }
})().catch((e) => { console.error(e); process.exit(1) })
