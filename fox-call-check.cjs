const { chromium } = require('playwright')
const assert = require('node:assert/strict')
const { pathToFileURL } = require('node:url')
const { resolve } = require('node:path')
;(async () => {
  const browser = await chromium.launch({ channel: 'chrome' })
  try {
    for (const touch of [false, true]) {
      const page = await browser.newPage({
        offline: true, hasTouch: touch,
        viewport: touch ? { width: 390, height: 844 } : { width: 1280, height: 800 },
      })
      const errors = []
      page.on('pageerror', e => errors.push(e.message))
      page.on('request', r => { if (!r.url().startsWith('file:')) errors.push(r.url()) })
      const wait = fn => page.waitForFunction(fn, null, { timeout: 9000 })
      const state = () => page.evaluate(() => {
        const { x, z, ground, elapsed, fox, vz, petting } = gameState
        return { x, z, ground, elapsed, vz, d: Math.hypot(fox.x-x, fox.z-z), trust: fox.trust, contact: petting.contact }
      })
      await page.goto(pathToFileURL(resolve(process.argv[2] || 'Mungil-Preview.html')).href)
      for (const id of ['start', 'resume', 'run']) {
        if (id !== 'start') await page.reload()
        const start = id === 'run' ? '#start' : '#' + id
        if (touch) await page.tap(start)
        else await page.click(start)
        await wait(() => gameState.mode === 'play')
        await page.evaluate(() => {
          window.unsafe = false
          const record = () => {
            const { x, z, fox, vz } = gameState
            window.input = { x, z, vz, d: Math.hypot(fox.x-x, fox.z-z), t: performance.now() }
          }
          document.querySelector('#pet').addEventListener('click', record, { once: true, capture: true })
          window.addEventListener('keydown', function key(e) {
            if (e.code === 'KeyG') {
              record()
              window.removeEventListener('keydown', key, true)
            }
          }, true)
          requestAnimationFrame(function sample() {
            if (gameState.ground !== 0 || gameState.tour || gameState.auto) window.unsafe = true
            requestAnimationFrame(sample)
          })
        })
        const name = 'v2-captures/soljae-' + (touch ? 'touch-' : 'key-') + id
        if (id === 'run') {
          await page.keyboard.down('w')
          await wait(() => gameState.z < -2.6)
        }
        const before = await state()
        assert.equal(before.trust, id === 'resume' ? 1 : 0)
        if (id === 'start') await page.screenshot({ path: name + '-hint.png' })
        assert.ok(await page.isVisible('#pet'))

        if (touch) await page.tap('#pet')
        else await page.keyboard.down('g')
        if (id === 'run') await page.keyboard.up('w')
        await wait(() => gameState.fox.state === 'call' || gameState.petting.kind)
        const input = await page.evaluate(() => window.input)
        const response = await page.evaluate(() => performance.now() - window.input.t)
        if (id === 'run') for (let i = 0; i < 4; i++) {
          if (touch) await page.tap('#pet')
          else await page.keyboard.press('g')
        }
        if (!touch) {
          if (id === 'run') await page.keyboard.down('g')
          await page.keyboard.up('g')
        }
        await wait(() => gameState.petting.contact)
        const after = await state()
        console.log(name, { input, after, response, contactMs: await page.evaluate(() => performance.now() - window.input.t) })
        assert.equal(after.trust, before.trust + 1)
        assert.ok(after.d < 0.7)
        assert.ok(Math.hypot(input.x-after.x, input.z-after.z) < 0.001)
        assert.equal(await page.evaluate(() => window.unsafe), false)
        await page.screenshot({ path: name + '.png' })
      }
      assert.deepEqual(errors, [])
      await page.close()
    }
  } finally { await browser.close() }
})()
