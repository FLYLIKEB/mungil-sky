const { chromium } = require('playwright'),
  { pathToFileURL } = require('node:url'),
  assert = require('node:assert/strict')
;(async () => {
  const b = await chromium.launch({ channel: 'chrome' }),
    page = await b.newPage({ offline: true, viewport: { width: 1280, height: 800 } })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('request', (r) => {
    if (!r.url().startsWith('file:')) errors.push(r.url())
  })
  const wait = (fn) => page.waitForFunction(fn, null, { timeout: 18000 }),
    snap = (n) => page.screenshot({ path: 'v2-captures/' + n + '.png' })
  try {
    await page.goto(pathToFileURL(process.cwd() + '/Mungil-Tea.html').href)
    await page.click('#start')
    await page.keyboard.down('w')
    await wait(() => gameState.z < -2.45)
    await page.keyboard.up('w')
    await wait(() => !document.querySelector('#pet').hidden && Math.abs(gameState.vz) < 0.5)
    for (let i = 1; i <= 3; i++) {
      if (i === 2) await page.click('#pet')
      else await page.keyboard.press('g')
      await page.waitForFunction((i) => gameState.fox.trust === i, i, { timeout: 6000 })
      await page.waitForTimeout(1030)
    }
    await snap('fox-friend')
    for(const angle of ['front','side','rear','return']){
      await page.click('#observe')
      await page.waitForTimeout(360)
      await snap('fox-'+angle)
    }
    assert.equal(await page.evaluate(()=>gameState.observing),0)
    await page.keyboard.press('f')
    await wait(() => gameState.stage === 1)
    await wait(
      () =>
        gameState.fox.island === 1 &&
        Math.hypot(gameState.fox.x - gameState.x, gameState.fox.z - gameState.z) < 2,
    )
    await snap('fox-landing')
    await page.reload()
    await page.click('#resume')
    await wait(() => gameState.fox.tamed && gameState.fox.island === 1)
    await page.click('#partyOpen')
    await page.click('#splitView')
    await page.click('#partyOpen')
    await wait(() => !document.getElementById('pet2').hidden)
    await page.keyboard.press('u')
    await wait(() => gameState.fox.owner === 2)
    await snap('fox-jiwoo')
    assert.deepEqual(errors, [])
    console.log('PASS fox trust, landing, save and owner')
  } catch (e) {
    console.log(await page.evaluate(() => [gameState.fox, gameState.party, gameState.x, gameState.z]))
    throw e
  } finally {
    console.log(errors)
    await b.close()
  }
})()
