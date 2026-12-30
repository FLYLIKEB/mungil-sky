const { chromium } = require('playwright'),
  assert = require('node:assert/strict'),
  { pathToFileURL } = require('node:url')
;(async () => {
  const b = await chromium.launch({ channel: 'chrome' })
  const page = await b.newPage({ offline: true, viewport: { width: 1360, height: 790 } })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('request', (r) => {
    if (!r.url().startsWith('file:')) errors.push(r.url())
  })
  const wait = (fn) => page.waitForFunction(fn, null, { timeout: 16000 }),
    snap = (n) => page.screenshot({ path: 'v2-captures/' + n + '.png' })
  try {
    await page.goto(pathToFileURL(process.cwd() + '/Mungil-Tea.html').href)
    await page.click('#start')
    await page.click('#partyOpen')
    await page.click('#splitView')
    await page.click('#partyOpen')
    await wait(() => gameState.divided)
    await page.keyboard.down('5')
    await wait(() => gameState.party.swim)
    await page.waitForTimeout(3100)
    await page.keyboard.up('5')
    await wait(() => gameState.party.swim && gameState.party.y < -15.8)
    await snap('jiwoo-swim')
    console.log(await page.evaluate(() => gameState.party))
    await page.keyboard.down('0')
    await wait(() => gameState.party.y < -17.3)
    await page.waitForTimeout(1650)
    await snap('jiwoo-dive')
    await wait(() => gameState.party.y < -18)
    await page.keyboard.up('0')
    await page.keyboard.down('8')
    await wait(() => gameState.party.climb)
    await wait(() => gameState.party.y > 0)
    await snap('jiwoo-wall')
    await wait(() => gameState.party.ground === 0)
    await page.keyboard.up('8')
    assert.deepEqual(errors, [])
    console.log('지우 수영 잠수 등반 정상 통과')
  } catch (e) {
    console.log(errors, await page.evaluate(() => window.gameState?.party))
    throw e
  } finally {
    await b.close()
  }
})()
