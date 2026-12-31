const { chromium } = require('playwright'),
  { pathToFileURL } = require('node:url'),
  assert = require('node:assert/strict')
;(async () => {
  const b = await chromium.launch({ channel: 'chrome' }),
    page = await b.newPage({ offline: true, viewport: { width: 1120, height: 700 } })
  const errors = []
  page.on('pageerror', (e) => errors.push(e.message))
  page.on('request', (r) => {
    if (!r.url().startsWith('file:')) errors.push(r.url())
  })
  try {
    await page.goto(pathToFileURL(process.cwd() + '/Mungil-Tea.html').href)
    await page.click('#start')
    await page.click('#ruins header button:last-child')
    await page.click('#tour')
    let last = '',
      visited = new Set()
    for (let i = 0; i < 420; i++) {
      await page.waitForTimeout(500)
      const s = await page.evaluate(() => {
        const { task, home, mode, stage, x, z, tour, journey: j } = gameState
        return {
          task,
          home,
          mode,
          stage,
          x: x.toFixed(1),
          z: z.toFixed(1),
          tour,
          phase: j.phase,
          wood: j.felled.length,
          cups: j.cups,
          kills: j.kills,
          built: j.build,
          done: j.finished,
          used: j.pineUsed,
        }
      })
      const key = [s.task, s.home, s.mode, s.phase, s.wood].join('/')
      if (last !== key) {
        console.log(JSON.stringify(s))
        last = key
      }
      if (!visited.has(key) && ['이야기', '벌목', '재건', '손님'].includes(s.task)) {
        visited.add(key)
        await page.screenshot({ path: 'v2-captures/tour-' + s.task + s.home + s.wood + '.png' })
      }
      if (s.done && s.home === 2) {
        assert.ok(s.used && s.kills && s.cups >= 3)
        await page.keyboard.press('w')
        await page.waitForFunction(() => !gameState.tour)
        assert.deepEqual(errors, [])
        console.log('TOUR PASS')
        return
      }
    }
    throw Error('incomplete')
  } finally {
    console.log(errors)
    await b.close()
  }
})()
