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
  const wait = (fn) => page.waitForFunction(fn, null, { timeout: 13000 }),
    snap = (n) => page.screenshot({ path: 'v2-captures/' + n + '.png' })
  const read = () =>
    page.evaluate(() => {
      const f = gameState.journey.foes[5]
      return {
        d: Math.hypot(f.x - gameState.x, f.z - gameState.z),
        wind: f.wind,
        hp: f.hp,
        style: f.style,
        action: document.querySelector('#cut').innerText,
      }
    })
  try {
    await page.goto(pathToFileURL(process.cwd() + '/Mungil-Tea.html').href)
    await page.click('#start')
    await wait(() => gameState.elapsed > 0.4)
    await page.evaluate(() => {
      const key = 'mungil.tea.v2',
        d = JSON.parse(localStorage.getItem(key))
      d.home = 5
      d.stage = 2
      localStorage.setItem(key, JSON.stringify(d))
    })
    await page.reload()
    await page.click('#resume')
    await page.keyboard.down('a')
    await wait(() => gameState.x < -29.12)
    await page.keyboard.up('a')
    await wait(() => gameState.journey.foes[5].wind > 0.68)
    const far = await read()
    console.log(far)
    assert(far.d > 2.24)
    await page.keyboard.press('j')
    await wait(() => gameState.journey.slash > 0)
    assert.equal((await read()).hp, far.hp)
    await snap('leopard-approach')
    await wait(() => document.querySelector('#cut').textContent.includes('받아치기'))
    const close = await read()
    console.log(close)
    assert(close.d <= 2.24)
    await page.keyboard.press('j')
    await wait(() => gameState.journey.counter > 0)
    await snap('leopard-contact')
    assert.equal((await read()).hp, far.hp - 2)
    assert.deepEqual(errors, [])
    console.log('PASS leopard contact')
  } catch (e) {
    console.log(await read())
    throw e
  } finally {
    console.log(errors)
    await b.close()
  }
})()
