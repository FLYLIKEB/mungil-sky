const { chromium } = require('playwright'),
  { pathToFileURL } = require('node:url'),
  assert = require('node:assert/strict')
;(async () => {
  const b = await chromium.launch({ channel: 'chrome' }),
    page = await b.newPage({ offline: true, viewport: { width: 1152, height: 720 }, hasTouch: true })
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.log(e.message)
  })
  page.on('request', (r) => {
    if (!r.url().startsWith('file:')) errors.push(r.url())
  })
  const wait = (fn) => page.waitForFunction(fn, null, { timeout: 9000 }),
    snap = async (n) => {
      console.log(n)
      await page.screenshot({ path: 'v2-captures/' + n + '.png' })
    },
    key = (k) => page.keyboard.press(k)
  try {
    await page.goto(pathToFileURL(process.argv[2] || process.cwd() + '/Mungil-Tea.html').href, { timeout: 90000 })
    await page.click('#start')
    await wait(() => gameState.mode === 'play')
    await key('z')
    await wait(() => window.fieldState?.open)
    for (const name of [
      '붉은여우',
      '산토끼',
      '산새',
      '늑대',
      '반달가슴곰',
      '표범',
      '멧돼지',
      '호랑이',
      '고양이',
      '강아지',
    ]) {
      await page.tap('[data-species="' + name + '"]')
      await page.waitForTimeout(240)
      await snap('guide-' + name)
    }
    await page.setViewportSize({ width: 390, height: 844 })
    await page.tap('[data-species="표범"]')
    await snap('guide-mobile')
    await key('Escape')
    await wait(() => window.fieldState === null)
    await page.setViewportSize({ width: 1152, height: 720 })
    await page.keyboard.down('w')
    await wait(() => gameState.z < -1.25)
    await page.keyboard.up('w')
    await wait(() => !document.getElementById('pet').hidden && Math.abs(gameState.vz) < 0.5)
    for (let n = 0; n < 3; n++) {
      await key('g')
      // A call can take several seconds. The cooldown starts on contact.
      await page.waitForFunction(level => gameState.fox.trust === level, n + 1)
      const contact = await page.evaluate(() => gameState.elapsed)
      console.log('G', n+1, 'trust at', contact)
      if (n < 2) await page.waitForFunction(t => gameState.elapsed >= t + .9, contact)
    }
    await wait(() => gameState.fox.tamed && gameState.petting.contact)
    await snap('pet-back')
    for (const [id, kind] of [
      ['belly', 'belly'],
      ['playFox', 'play'],
    ]) {
      await page.tap('#' + id)
      if (kind === 'belly') {
        await page.waitForTimeout(270)
        await snap('pet-enter')
      }
      await page.waitForFunction(
        (kind) => gameState.petting.kind === kind && gameState.petting.contact,
        kind,
        { timeout: 5500 },
      )
      if (kind === 'belly') await page.waitForTimeout(380)
      await snap('pet-' + kind)
      if (kind === 'belly') {
        await page.mouse.move(455, 268)
        await page.mouse.down()
        await page.mouse.move(519, 268, { steps: 4 })
        await page.mouse.up()
        await snap('pet-angle')
        await page.setViewportSize({ width: 390, height: 844 })
        await page.waitForTimeout(150)
        await snap('pet-phone')
        await page.setViewportSize({ width: 1152, height: 720 })
        await wait(() => !gameState.petting.kind)
        await snap('pet-release')
      }
    }
    await page.keyboard.down('s')
    await wait(() => !gameState.petting.kind)
    await page.keyboard.up('s')
    assert.deepEqual(errors, [])
    console.log('PASS')
  } finally {
    console.log(errors)
    await b.close()
  }
})()
