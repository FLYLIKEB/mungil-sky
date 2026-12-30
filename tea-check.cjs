const { chromium } = require('playwright'),
  { pathToFileURL } = require('node:url'),
  assert = require('node:assert/strict')
;(async () => {
  const b = await chromium.launch({ channel: 'chrome' }),
    page = await b.newPage({ offline: true, viewport: { width: 1280, height: 800 }, hasTouch: true })
  const errs = []
  page.on('pageerror', (e) => errs.push(e.message))
  page.on('request', (r) => {
    if (!r.url().startsWith('file:')) errs.push(r.url())
  })
  const wait = (fn) => page.waitForFunction(fn, null, { timeout: 16000 }),
    snap = (n) => page.screenshot({ path: 'v2-captures/' + n + '.png' })
  try {
    await page.goto(pathToFileURL(process.cwd() + '/Mungil-Tea.html').href)
    await page.tap('#start')
    await page.tap('#use')
    await page.tap('#green')
    await wait(() => document.getElementById('recipe').innerText.includes('부족'))
    await snap('tea-ink')
    await page.tap('#leave')
    await page.keyboard.down('w')
    await wait(() => gameState.near === 'pick')
    await page.keyboard.up('w')
    await page.keyboard.press('e')
    await page.keyboard.press('r')
    await page.tap('#use')
    await page.tap('#autoTea')
    await page.tap('#oolong')
    await wait(() => gameState.journey.phase === 'heat')
    await snap('tea-heat')
    await page.tap('#leave')
    await page.setViewportSize({ width: 390, height: 844 })
    await page.tap('#use')
    await snap('tea-phone')
    await page.tap('#autoTea')
    await page.tap('#matcha')
    await wait(() => gameState.journey.phase === 'whisk')
    await snap('tea-phone-whisk')
    await wait(() => gameState.journey.cups === 1)
    assert.deepEqual(errs, [])
    console.log('PASS TEA')
  } finally {
    console.log(errs)
    await b.close()
  }
})()
