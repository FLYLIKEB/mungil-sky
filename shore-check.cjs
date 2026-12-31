const { chromium } = require('playwright'),
  { pathToFileURL } = require('node:url'),
  assert = require('node:assert/strict')
;(async () => {
  const b = await chromium.launch({ channel: 'chrome' }),
    page = await b.newPage({ offline: true, viewport: { width: 1360, height: 790 } })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('console', (m) => {
    if (m.type() === 'error') errors.push(m.text())
  })
  page.on('request', (r) => {
    if (!r.url().startsWith('file:')) errors.push(r.url())
  })
  const wait = (fn) => page.waitForFunction(fn, null, { timeout: 22000 }),
    snap = (n) => page.screenshot({ path: 'v2-captures/' + n + '.png' })
  try {
    await page.goto(pathToFileURL(process.cwd() + '/Mungil-Tea.html').href)
    await page.click('#start')
    await page.keyboard.press('p')
    await wait(() => gameState.tour && gameState.journey.water > 0)
    await page.keyboard.press('s')
    await wait(() => !gameState.tour)
    await page.click('#tour')
    await wait(() => gameState.tour)
    await page.click('#tour')
    await wait(() => !gameState.tour)
    await page.keyboard.press('r')
    await page.click('#partyOpen')
    await page.click('#splitView')
    await page.click('#partyOpen')
    await wait(() => gameState.divided)
    await page.keyboard.down('5')
    await wait(() => gameState.party.ground === -1)
    await page.keyboard.up('5')
    await wait(() => gameState.party.swim)
    await page.keyboard.down('0')
    await wait(() => gameState.party.y < -18)
    await page.keyboard.down('8')
    await wait(() => gameState.party.z < 10.7)
    await page.keyboard.up('8')
    for (let i = 0; i < 4; i++) {
      await page.mouse.move(1180, 416)
      await page.mouse.down()
      await page.mouse.move(918, 445, { steps: 5 })
      await page.mouse.up()
      await snap('shore' + i)
      const v = await page.evaluate(() => gameState.party)
      assert(v.swim && v.y < -18)
    }
    await page.keyboard.up('0')
    await page.keyboard.press('3')
    await wait(() => gameState.party.ground === 0)
    assert.deepEqual(errors, [])
    console.log('PASS shore, P and button toggle, keyboard override')
  } finally {
    console.log(errors)
    await b.close()
  }
})()
