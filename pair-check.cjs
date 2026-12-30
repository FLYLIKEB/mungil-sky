const { chromium } = require('playwright'),
  { pathToFileURL } = require('node:url'),
  assert = require('node:assert/strict')
;(async () => {
  const b = await chromium.launch({ channel: 'chrome' })
  const page = await b.newPage({ offline: true, viewport: { width: 1600, height: 900 }, hasTouch: true })
  const errors = []
  page.on('pageerror', (e) => {
    console.log(e.message)
    errors.push(e.message)
  })
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  const wait = (fn) => page.waitForFunction(fn, null, { timeout: 12000 })
  const snap = async (n) => {
    console.log(n)
    await page.screenshot({ path: 'v2-captures/' + n + '.png' })
  }
  try {
    await page.goto(pathToFileURL(process.cwd() + '/' + process.argv[2]).href)
    await page.tap('#start')
    await page.tap('#partyOpen')
    await page.tap('#splitView')
    await page.tap('#partyOpen')
    await wait(() => gameState.divided)
    const view = () => page.evaluate(() => gameState.view)
    const initial = await view()
    await snap('idle-start')
    await page.waitForTimeout(1450)
    await snap('idle-shift')
    await page.tap('#kiss')
    await wait(() => gameState.affection === 'kiss' && gameState.gestureTime > 0.42)
    await snap('kiss-entry')
    await wait(() => gameState.gestureTime > 1.06)
    await snap('kiss')
    await wait(() => !gameState.affection)
    await page.keyboard.press('h')
    await wait(() => gameState.affection === 'hug' && gameState.gestureTime > 1.2)
    await snap('hug')
    await wait(() => !gameState.affection)
    assert.deepEqual(await view(), initial)
    await page.keyboard.press('f')
    await wait(() => gameState.glide && gameState.z < -20)
    await snap('formation')
    await wait(() => gameState.stage === 1 && gameState.party.ground === 1)
    await page.waitForTimeout(400)
    await snap('together')
    const gap = await page.evaluate(() =>
      Math.hypot(gameState.x - gameState.party.x, gameState.z - gameState.party.z),
    )
    console.log('landing gap', gap)
    assert.ok(gap > 1)
    assert.deepEqual(errors, [])
  } finally {
    await b.close()
  }
})()
