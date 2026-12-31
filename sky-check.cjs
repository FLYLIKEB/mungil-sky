const { chromium } = require('playwright'),
  { pathToFileURL } = require('node:url'),
  assert = require('node:assert/strict')
;(async () => {
  const b = await chromium.launch({ channel: 'chrome' })
  const page = await b.newPage({ offline: true, viewport: { width: 1280, height: 800 } })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  page.on('request', (r) => {
    if (!r.url().startsWith('file:')) errors.push(r.url())
  })
  const wait = (fn) => page.waitForFunction(fn, null, { timeout: 7500 }),
    snap = async (n) => {
      console.log(n)
      await page.screenshot({ path: 'v2-captures/' + n + '.png' })
    }
  try {
    await page.goto(pathToFileURL(process.cwd() + '/' + process.argv[2]).href)
    await page.click('#start')
    await wait(() => gameState.elapsed > 0.5)
    for (const n of ['noon', 'sunset', 'evening', 'morning']) {
      await page.waitForTimeout(200)
      await snap(n)
      await page.click('#hour')
    }
    await page.keyboard.down('s')
    await wait(() => gameState.ground === -1)
    await page.keyboard.up('s')
    await wait(() => gameState.y < 12)
    await snap('plunge')
    await wait(() => gameState.waterAge > 0.18)
    await snap('spray')
    await wait(() => gameState.waterAge > 1.38)
    await page.keyboard.press('Space')
    await wait(() => gameState.y < -17.45)
    await snap('undersea')
    await page.keyboard.press('r')
    await wait(() => gameState.ground === 0 && gameState.mode === 'play')
    assert.deepEqual(errors, [])
  } catch (e) {
    console.log(errors)
    throw e
  } finally {
    await b.close()
  }
})()
