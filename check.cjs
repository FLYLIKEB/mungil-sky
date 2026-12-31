const { chromium } = require('playwright')
;(async () => {
  const browser = await chromium.launch({ channel: 'chrome', args: ['--enable-unsafe-swiftshader'] })
  try {
    const page = await browser.newPage({ viewport: { width: 1280, height: 800 } })
    const errors = []
    page.on('pageerror', (e) => {
      errors.push(e)
      console.error(e)
    })
    page.on('console', (m) => {
      if (m.type() === 'error') {
        errors.push(Error(m.text()))
        console.log(m.text())
      }
    })
    await page.goto(process.argv[2] + '/Mungil-Tea.html')
    await page.waitForFunction(() => window.gameState, null, { timeout: 10000 })
    const snap = async (name) => {
      await page.screenshot({ path: 'v2-captures/' + name + '.png' })
      console.log(name, await page.evaluate(() => gameState))
    }
    await snap('face')
    await page.mouse.move(690, 400)
    await page.mouse.down()
    await page.mouse.move(740, 400)
    await page.mouse.up()
    await snap('portrait')
    await page.click('#start')
    await page.click('#ruins header button:last-child')
    await page.waitForFunction(() => gameState.mode === 'play')
    await page.waitForFunction(() => gameState.elapsed > 0.65)
    await snap('ground')
    await page.keyboard.down('w')
    await page.waitForFunction(() => gameState.ground < 0)
    await page.keyboard.press('Space')
    await page.waitForFunction(() => gameState.glide)
    await page.keyboard.up('w')
    await page.keyboard.press('r')
    await page.waitForFunction(() => gameState.z === 0)

    await page.keyboard.press('f')
    await page.waitForFunction(() => gameState.glide)
    await page.waitForFunction(() => gameState.z < -19)
    await snap('flight')
    console.log(
      'glide fps',
      await page.evaluate(async () => {
        const start = performance.now()
        for (let i = 0; i < 60; i++) await new Promise(requestAnimationFrame)
        return 60000 / (performance.now() - start)
      }),
    )
    const wait = async (fn) => page.waitForFunction(fn, null, { timeout: 90000 })
    await wait(() => gameState.stage === 1)
    await page.click('#guide')
    await wait(() => gameState.boost)
    await snap('updraft')
    await wait(() => gameState.stage === 2)
    await page.keyboard.press('f')
    await wait(() => gameState.won)
    await page.waitForTimeout(420)
    await snap('finish')
    await page.click('#retry')
    await page.click('#replaceSave')
    await wait(() => gameState.stage === 0)
    console.log(
      'fps',
      await page.evaluate(async () => {
        const start = performance.now()
        for (let i = 0; i < 20; i++) await new Promise(requestAnimationFrame)
        return 20000 / (performance.now() - start)
      }),
    )
    await page.context().setOffline(true)
    await page.goto(require('node:url').pathToFileURL(process.cwd() + '/Mungil-Tea.html').href)
    await wait(() => gameState.mode === 'intro')
    await page.setViewportSize({ width: 390, height: 844 })
    await snap('mobile')
    await page.click('#start')
    await page.click('#ruins header button:last-child')
    const cdp = await page.context().newCDPSession(page)
    await cdp.send('Emulation.setTouchEmulationEnabled', { enabled: true })
    const finger = async (type, y) =>
      cdp.send('Input.dispatchTouchEvent', { type, touchPoints: y ? [{ x: 81, y }] : [] })
    await finger('touchStart', 733)
    await finger('touchMove', 690)
    await wait(() => gameState.z < -0.2)
    await finger('touchEnd')
    await page.click('#jump')
    await wait(() => gameState.ground === -1)
    await page.click('#back')
    await wait(() => gameState.z === 0)
    if (errors.length) throw errors[0]
    console.log('PASS')
  } finally {
    await browser.close()
  }
})()
