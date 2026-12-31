const { chromium } = require('playwright'),
  { pathToFileURL } = require('node:url'),
  assert = require('node:assert/strict')
;(async () => {
  const b = await chromium.launch({ channel: 'chrome' })
  const page = await b.newPage({ offline: true, hasTouch: true, viewport: { width: 1280, height: 800 } })
  const errors = []
  page.on('pageerror', (e) => {
    console.error(e)
    errors.push(e.message)
  })
  page.on('request', (r) => {
    if (!r.url().startsWith('file:')) errors.push(r.url())
  })
  const wait = (fn) => page.waitForFunction(fn, null, { timeout: 14000 })
  const key = (k) => page.keyboard.press(k),
    snap = async (name) => {
      console.log(name)
      await page.screenshot({ path: 'v2-captures/' + name + '.png' })
    }
  const order = async (text) => {
    await key('/')
    await page.fill('#partyText', text)
    await key('Enter')
  }
  try {
    await page.goto(pathToFileURL(process.cwd() + '/' + process.argv[2]).href)
    await page.tap('#start')
    await wait(() => gameState.elapsed > 0.5 && !gameState.party.enabled)
    await order('플레이어 1 앞으로 0.3초, 플레이어 2 오른쪽 0.3초')
    await wait(() => gameState.z < -1 && gameState.party.x > 3)
    await page.tap('#partyOpen')
    await snap('party')
    await page.setViewportSize({ width: 1920, height: 1080 })
    await page.tap('#partyOpen')
    await page.tap('#splitView')
    await page.tap('#partyOpen')
    await wait(() => gameState.divided)
    await snap('split')
    await page.tap('#home')
    await page.reload()
    await page.tap('#resume')
    await wait(() => gameState.divided)
    await page.tap('#partyOpen')
    await page.tap('#splitView')
    await page.tap('#partyOpen')
    await page.setViewportSize({ width: 1280, height: 800 })
    await page.keyboard.down('ArrowLeft')
    await page.keyboard.down('6')
    await wait(() => gameState.inset)
    await page.keyboard.up('ArrowLeft')
    await page.keyboard.up('6')
    await snap('inset')
    await key('r')
    await order('지우 모이기, 지우 앞으로 0.3초, 지우 채집')
    await wait(() => gameState.journey.water === 1)
    await page.tap('#partyOpen')
    await page.tap('#home')
    await page.reload()
    await page.tap('#resume')
    await wait(() => gameState.party.enabled && gameState.journey.water === 1)
    await page.tap('#partyOpen')
    await page.tap('#partyToggle')
    await wait(() => !gameState.party.enabled)
    await page.tap('#partyOpen')
    await page.tap('#use')
    await page.tap('#matcha')
    await wait(() => gameState.journey.strokes >= 3)
    await snap('auto-tea')
    await wait(() => gameState.journey.cups === 1)
    assert.deepEqual(errors, [])
  } catch (e) {
    await snap('party-error')
    console.error(await page.evaluate(() => gameState))
    throw e
  } finally {
    await b.close()
  }
})()
