const { chromium } = require('playwright')
const assert = require('node:assert/strict')
const { pathToFileURL } = require('node:url')
const { resolve } = require('node:path')
const fs = require('node:fs')

;(async () => {
  const { fresh } = await import('./journey.js')
  // Resume the same post-ending checkpoint used in the itinerary unit tests.
  // Only the initial save is seeded. All quest actions below come from the UI.
  const j = Object.assign(fresh(), {
    finished: true, build: 3, introduced: true, cups: 4, felled: [1], kills: 1,
    questDone: { 0: true, 1: true }, pet: { trust: 3, owner: 1, tamed: true },
  })
  for (const f of j.foes) f.hp = 0
  const b = await chromium.launch({channel:'chrome'})
  const page = await b.newPage({ offline: true, viewport: {width:1280,height:800} })
  const errors = []
  page.on('pageerror', e => errors.push(e.message))
  page.on('request', r => { if (!r.url().startsWith('file:')) errors.push(r.url()) })
  fs.mkdirSync('season-captures', { recursive: true })
  try {
    await page.goto(pathToFileURL(resolve(process.env.MUNGIL_HTML || 'Mungil-Tea.html')).href)
    await page.evaluate(j => localStorage.setItem('mungil.tea.v2', JSON.stringify({
      version: 2, stage: 3, home: 3, j, elapsed: 180, hour: 12,
    })), j)
    await page.reload()
    await page.click('#resume')
    await page.click('#tour')
    const visited = [], captured = new Set()
    let last = ''
    for (let n = 0; n < 450; n++) {
      await page.waitForTimeout(250)
      const s = await page.evaluate(() => {
        const { home, ground, mode, task, journey:j, itinerary, x, z } = gameState
        return {home,ground,mode,task,x,z,started:j.questStarted?.[2],spring:j.spring,
          tea:j.questTea?.[2],reward:j.questDone?.[2],cups:j.cups,flights:itinerary.flights}
      })
      if (s.ground >= 0 && visited.at(-1) !== s.ground) visited.push(s.ground)
      const k = [s.home,s.mode,s.task,s.started,s.spring,s.tea,s.reward].join('/')
      if (k !== last) console.log(k, s.x.toFixed(1),s.z.toFixed(1))
      last = k
      const shot = s.reward ? 'reward' : s.tea ? 'tea' : s.spring ? 'spring' : s.started ? 'potter' : ''
      if (shot && !captured.has(shot)) {
        captured.add(shot)
        await page.screenshot({path: 'season-captures/quest-' + shot + '.png'})
      }
      if (s.reward) {
        assert.deepEqual(visited, [3,2,5,2])
        assert.ok(s.started && s.spring && s.tea && s.cups === 5)
        assert.ok(s.flights.every(f => f.to === f.landed))
        assert.deepEqual(errors, [])
        console.log('PASS', JSON.stringify(s))
        return
      }
    }
    throw Error('quest did not finish')
  } finally {
    console.log(errors)
    await b.close()
  }
})()
