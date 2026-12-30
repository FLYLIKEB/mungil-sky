const { chromium } = require('playwright'),
  { pathToFileURL } = require('node:url'),
  assert = require('node:assert/strict')
;(async () => {
  const b = await chromium.launch({ channel: 'chrome' })
  const page = await b.newPage({ offline: true, viewport: { width: 1400, height: 850 } })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  const wait = (fn) => page.waitForFunction(fn, null, { timeout: 11000 })
  const order = async (text) => {
    await page.keyboard.press('/')
    await page.keyboard.insertText(text)
    await page.keyboard.press('Enter')
  }
  try {
    await page.goto(pathToFileURL(process.cwd() + '/' + process.argv[2]).href)
    await page.click('#start')
    await wait(() => gameState.elapsed > 0.4)
    await order('문길 앞으로 0.3초, 지우 오른쪽 0.3초')
    await wait(() => gameState.z < -1.6 && gameState.party.x > 3.1)
    await page.click('#splitView')
    await order('지우 오른쪽으로 45도 회전')
    await wait(() => gameState.view.rightYaw < -0.7 && gameState.view.yaw === 0)
    await order('문길 채집')
    await wait(() => gameState.journey.water === 1)
    await order('지우 상태')
    await page.waitForTimeout(700)
    await page.screenshot({ path: 'v2-captures/commands.png' })
    console.log(await page.innerText('#party'))
    await order('문길 점프, 문길 활공')
    await wait(() => gameState.glide)
    await order('문길 안내 비행')
    await wait(() => gameState.stage === 1)
    await order('문길 공격')
    await wait(() => gameState.journey.slash > 0)
    await order('지우 회피')
    await page.waitForTimeout(260)
    await order('문길 앞으로 1초, 공격하지마')
    assert.match(await page.innerText('#party output'), /해석 실패/)
    await page.setViewportSize({ width: 390, height: 844 })
    await page.screenshot({ path: 'v2-captures/commands-mobile.png' })
    assert.deepEqual(errors, [])
    console.log('PASS command panel')
  } finally {
    await b.close()
  }
})()
