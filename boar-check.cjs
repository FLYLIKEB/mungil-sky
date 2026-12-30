const { chromium } = require('playwright'),
  { pathToFileURL } = require('node:url'),
  assert = require('node:assert/strict')
;(async () => {
  const b = await chromium.launch({ channel: 'chrome' }),
    page = await b.newPage({ offline: true, viewport: { width: 1152, height: 720 } })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('request', (r) => {
    if (!r.url().startsWith('file:')) errors.push(r.url())
  })
  try {
    await page.goto(pathToFileURL(process.cwd() + '/Mungil-Tea.html').href)
    await page.click('#start')
    await page.waitForFunction(() => gameState.elapsed > 0.38)
    await page.evaluate(() => {
      const slot = 'mungil.tea.v2',
        d = JSON.parse(localStorage.getItem(slot))
      d.stage = 3
      d.home = 4
      Object.assign(d.j, { finished: true, build: 3, style: 'quiet', cups: 4, kills: 1 })
      localStorage.setItem(slot, JSON.stringify(d))
    })
    await page.reload()
    await page.click('#resume')
    await page.waitForFunction(() => gameState.mode === 'play')
    await page.keyboard.press('p')
    await page.waitForFunction(() => gameState.journey.foes[4].wind > 0)
    await page.screenshot({ path: 'v2-captures/boar-wind.png' })
    let prev = '',
      wind = 0,
      dodge = 0
    for (let i = 0; i < 400; i++) {
      const [hp, w, d, elapsed, task, kills] = await page.evaluate(() => {
        const s = gameState,
          f = s.journey.foes[4]
        return [f.hp, !!f.wind, !!s.journey.dodge, s.elapsed, s.task, s.journey.kills]
      })
      const state = JSON.stringify([hp, w, d])
      if (prev !== state) {
        console.log(state, elapsed, task)
        if (w) wind++
        if (d) dodge++
        prev = state
      }
      if (!hp && task !== '길 열기') {
        assert.equal(kills, 2)
        break
      }
      await page.waitForTimeout(85)
    }
    assert.ok(wind >= 2 && dodge)
    assert.ok(await page.evaluate(() => gameState.journey.foes[4].hp === 0 && gameState.tour))
    assert.deepEqual(errors, [])
    console.log('PASS')
  } finally {
    console.log(errors)
    await b.close()
  }
})()
