// Only the isolated test bundle includes the materials fixture and frame comparison.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const { pathToFileURL } = require('node:url')
const { chromium } = require('playwright')

function compareTeaFrame() {
  if (j.tea !== 'matcha' || window.samples[j.phase]) return
  if (!(j.phase === 'whisk' && j.clock >= 1.5 || j.phase === 'sip' && j.clock >= 1.5)) return
  const pets = scene.userData.domestics.map(a => a.root)
  const shown = pets.map(a => a.visible)
  const gl = renderer.getContext()
  const { drawingBufferWidth: width, drawingBufferHeight: height } = gl
  const read = () => {
    const pixels = new Uint8Array(width * height * 4)
    gl.readPixels(0, 0, width, height, gl.RGBA, gl.UNSIGNED_BYTE, pixels)
    if (gl.getError() !== gl.NO_ERROR) throw Error('Could not read tea frame')
    return pixels
  }
  const original = read()
  let hidden
  try {
    for (const root of pets) root.visible = false
    renderer.render(scene, camera)
    hidden = read()
  } finally {
    pets.forEach((root, i) => { root.visible = shown[i] })
    renderer.render(scene, camera)
  }
  let changed = 0, central = 0, color = 0
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const k = (y * width + x) * 4
      if (original[k] || original[k + 1] || original[k + 2]) color++
      if (original[k] === hidden[k] && original[k + 1] === hidden[k + 1] &&
        original[k + 2] === hidden[k + 2]) continue
      changed++
      if (x >= width * .2 && x < width * .8 && y >= height * .2 && y < height * .8) central++
    }
  }
  window.samples[j.phase] = { phase: j.phase, clock: j.clock, shown, width, height, color, changed, central }
  // Keep this exact rendered frame until the test captures the UI.
  window.freezeTea = true
}

function testPage(dir) {
  const source = fs.readFileSync('main.js', 'utf8')
    .replace('function draw(now) {', 'function draw(now) { if (window.freezeTea) return requestAnimationFrame(draw)')
    .replace('} else renderer.render(scene, camera)', '} else { renderer.render(scene, camera); compareTeaFrame() }')
  assert.ok(source.includes('compareTeaFrame()') && source.includes('window.freezeTea'))
  const code = require('esbuild').buildSync({
    stdin: {
      contents: source + '\nwindow.samples = {}; window.stockTea = () => { j.leaves = 2; j.water = 2 }\n' +
        compareTeaFrame.toString(),
      resolveDir: process.cwd(),
    },
    bundle: true, write: false, minify: true,
  }).outputFiles[0].text
  const file = path.join(dir, 'tea.html')
  const voices = fs.readFileSync('voices.json', 'utf8')
  fs.writeFileSync(file, fs.readFileSync('shell.html', 'utf8').replace('<!--game-->', () =>
    '<script type="application/json" id="voices">' + voices + '</script><script>' +
    code.replaceAll('</script', '<\\/script') + '</script>'))
  return pathToFileURL(file).href
}

;(async () => {
  fs.mkdirSync('v2-captures', { recursive: true })
  const dir = fs.mkdtempSync(path.join(require('node:os').tmpdir(), 'mungil-tea-check-'))
  let browser
  const errors = []
  try {
    const url = testPage(dir)
    browser = await chromium.launch({ channel: 'chrome', headless: true,
      args: ['--disable-background-networking', '--disable-audio-output'] })
    const page = await browser.newPage({ offline: true, hasTouch: true })
    page.on('pageerror', e => { errors.push(e.message); console.error(e.message) })
    page.on('request', r => { if (!r.url().startsWith('file:')) errors.push(r.url()) })
    for (const [label, width, height] of [['desktop', 1120, 700], ['phone', 390, 844]]) {
      await page.setViewportSize({ width, height })
      await page.goto(url)
      await page.tap('#start')
      if (await page.isVisible('#restart')) await page.tap('#replaceSave')
      await page.tap('#sound')
      await page.evaluate(() => window.stockTea())
      await page.tap('#use')
      assert.equal(await page.getAttribute('#autoTea', 'aria-pressed'), 'true')
      await page.tap('#matcha')
      for (const phase of ['whisk', 'sip']) {
        await page.waitForFunction(key => window.samples[key], phase, { timeout: 45000 })
        const sample = await page.evaluate(key => window.samples[key], phase)
        console.log(label, JSON.stringify(sample))
        await page.screenshot({ path: 'v2-captures/bond-tea-' + label + '-' + phase + '.png' })
        await page.evaluate(() => { window.freezeTea = false })
        assert.ok(sample.color > width * height * .5)
        if (sample.central) errors.push(label + ' ' + phase + ': ' + sample.central + ' central pixels changed')
      }
      await page.waitForFunction(() => gameState.journey.cups === 1, null, { timeout: 30000 })
      console.log(label, 'automatic matcha completed')
    }
    assert.deepEqual(errors, [])
  } finally {
    await browser?.close()
    fs.rmSync(dir, { recursive: true, force: true })
  }
})().catch(e => { console.error(e); process.exitCode = 1 })
