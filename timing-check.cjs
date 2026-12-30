// Offline input regression on the published file. All controls pass through Chrome.
const { chromium } = require('playwright')
const { pathToFileURL } = require('node:url')
const { resolve } = require('node:path')
const assert = require('node:assert/strict')
;(async () => {
  const browser = await chromium.launch({ channel: 'chrome' })
  const page = await browser.newPage({
    offline: true,
    hasTouch: true,
    viewport: { width: 1280, height: 800 },
  })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  page.on('request', (r) => {
    if (!r.url().startsWith('file:')) errors.push(r.url())
  })
  const wait = (fn) => page.waitForFunction(fn, null, { timeout: 9000 })
  const state = () => page.evaluate(() => gameState)
  const snap = (name) => page.screenshot({ path: 'v2-captures/timing-' + name + '.png' })
  const { keyboard } = page
  const latency = Number(process.argv[3] || 0)
  assert.ok(Number.isFinite(latency) && latency >= 0, 'Invalid delay in milliseconds')
  try {
    await page.goto(pathToFileURL(resolve(process.argv[2] || 'Mungil-Preview.html')).href)
    await wait(() => window.gameState?.mode === 'intro')
    await page.tap('#start')
    await wait(() => gameState.mode === 'play')
    await page.setViewportSize({ width: 390, height: 844 })
    const cdp = await page.context().newCDPSession(page)
    const stick = await page.locator('#stick').boundingBox()
    const centre = { x: stick.x + stick.width / 2, y: stick.y + stick.height / 2, id: 1 }
    const touch = (type, touchPoints) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints })
    const moveForward = async () => {
      await touch('touchStart', [centre])
      await touch('touchMove', [{ ...centre, x: centre.x - 5, y: centre.y - 42 }])
    }
    await moveForward()
    await wait(() => gameState.ground < 0 && gameState.z < -12)
    await touch('touchEnd', [])
    await page.tap('#jump')
    await wait(() => gameState.glide)
    await moveForward()
    await wait(() => gameState.z < -24)
    await snap('touch-glide')
    await wait(() => gameState.z < -38)
    await touch('touchEnd', [])
    await page.tap('#jump')
    await wait(() => !gameState.glide && gameState.ground === 1)
    const landed = await state()
    assert.equal(landed.auto, false)
    console.log('mobile touch landing', landed.x, landed.z)
    await snap('touch-landing')
    await page.setViewportSize({ width: 1280, height: 800 })
    await page.tap('#home')
    await page.tap('#start')
    await page.tap('#replaceSave')
    await wait(() => gameState.ground === 0)
    for (const key of ['ArrowUp', 'w']) {
      await keyboard.down(key)
      await page.waitForTimeout(1200)
      const before = await state()
      await keyboard.press('Space')
      await page.waitForTimeout(300)
      const between = await state()
      await keyboard.press('Space')
      await page.waitForTimeout(150)
      const after = await state()
      console.log(
        key,
        'before z',
        before.z,
        'ground',
        before.ground,
        'first glide',
        between.glide,
        'second glide',
        after.glide,
      )
      assert.ok(after.glide && after.ground < 0 && after.z < between.z)
      await snap(key)
      await keyboard.up(key)
      await keyboard.press('r')
      await wait(() => gameState.ground === 0 && gameState.z === 0)
    }
    for (const input of ['early', 'gold-key', 'gold-touch']) {
      if (input !== 'early') {
        await page.tap('#home')
        await page.tap('#start')
        await page.tap('#replaceSave')
        await wait(() => gameState.mode === 'play' && gameState.journey.hp === 6)
      }
      await keyboard.down('a')
      await wait(() => gameState.x < -2)
      await keyboard.up('a')
      await wait(() => gameState.journey.foes[0].wind > 0.85)
      if (input === 'early') {
        await keyboard.press('j')
        await wait(() => gameState.journey.foes[0].hp === 2)
        await snap('red')
        await wait(() => gameState.journey.hp === 4)
        console.log('early strike dealt 1 then received 2')
      } else {
        await wait(() => document.querySelector('#cut').textContent.includes('받아치기'))
        const shown = performance.now()
        if (latency) {
          await snap('gold-window')
          await page.waitForTimeout(Math.max(0, latency - (performance.now() - shown)))
        }
        const remaining = (await state()).journey.foes[0].wind
        console.log(input, 'delay ms', Math.round(performance.now() - shown), 'wind', remaining)
        assert.ok(
          remaining > 0 &&
            (await page.locator('#cut').evaluate((e) => e.textContent.includes('받아치기'))),
          'Parry opportunity expired before input',
        )
        if (input === 'gold-touch') await page.tap('#cut')
        else await keyboard.press('j')
        await wait(() => gameState.journey.foes[0].hp === 1)
        await snap(input)
        await page.waitForTimeout(600)
        const s = await state()
        assert.equal(s.journey.hp, 6)
        assert.equal(s.journey.foes[0].wind, 0)
        console.log(input, 'remaining', remaining, 'dealt 2 and received 0')
      }
    }
    assert.deepEqual(errors, [])
    console.log('PASS offline timings')
  } catch (error) {
    await snap('failure')
    console.error(error, await state().catch(() => null), errors)
    process.exitCode = 1
  } finally {
    await browser.close()
  }
})()
