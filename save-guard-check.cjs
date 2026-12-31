// Disposable Chrome contexts only. Never attach to the user's browser or profile.
const { chromium } = require('playwright')
const { pathToFileURL } = require('node:url')
const { resolve } = require('node:path')
const assert = require('node:assert/strict')

;(async () => {
  const { fresh } = await import('./journey.js')
  const file = process.argv[2] || 'Mungil-Preview.html'
  const live = file.startsWith('http://127.0.0.1:')
  const url = live ? file : pathToFileURL(resolve(file)).href
  const slot = 'mungil.tea.v2'
  const save = {
    version: 2, home: 3, stage: 3, split: true, hour: 18.28, outfit: 'snow', elapsed: 120,
    party: { enabled: true, follow: true, home: 3, ground: 3, x: 1, z: -139, dest: 2 },
    j: { ...fresh(), build: 3, finished: true, style: 'open', cups: 11, leaves: 7, water: 8,
      questDone: { 0: true, 1: true, 2: true, 4: true }, animalTrust: { 고양이: 2, 강아지: 1 },
      pet: { trust: 3, tamed: true, owner: 1 } },
  }
  const raw = JSON.stringify(save)
  const b = await chromium.launch({ channel: 'chrome', timeout: 150000 })
  const errors = []
  async function pageWith(value, pause = false) {
    const p = await b.newPage({ offline: !live, hasTouch: true, viewport: { width: 390, height: 844 } })
    p.setDefaultTimeout(120000)
    p.on('pageerror', e => { console.error('PAGE', e); errors.push(e.message) })
    p.on('request', r => {
      if (!/^(file:|data:|blob:)/.test(r.url()) && !(live && r.url().startsWith(url))) errors.push(r.url())
    })
    await p.addInitScript(({ slot, value, pause }) => {
      if (value !== null) localStorage.setItem(slot, value)
      if (!pause) return
      const raf = window.requestAnimationFrame
      const pending = []
      let paused = true
      window.requestAnimationFrame = fn => paused ? pending.push(fn) : raf.call(window, fn)
      window.release = () => {
        paused = false
        window.requestAnimationFrame = raf
        pending.forEach(fn => raf.call(window, fn))
      }
    }, { slot, value, pause })
    await p.goto(url)
    return p
  }
  const read = p => p.evaluate(k => localStorage.getItem(k), slot)
  const ready = p => p.waitForFunction(() => window.gameState?.mode === 'intro' && !document.querySelector('#launch').inert, null, { polling: 50 })
  try {
    const p = await pageWith(raw, true)
    assert(await p.isDisabled('#start'))
    await p.keyboard.down('Enter')
    await p.keyboard.down('Space')
    const pos = await p.locator('#start').boundingBox()
    await p.touchscreen.tap(pos.x + 8, pos.y + 8)
    await p.evaluate(() => window.release())
    await ready(p)
    console.log('PASS first frame')
    for (const k of ['Enter','Space']) {
      await p.keyboard.down(k)
      await p.keyboard.up(k)
      for (let i = 0; i < 3; i++) await p.keyboard.press(k)
    }
    assert.equal(await read(p), raw)
    assert(await p.isVisible('#resume'))
    assert.equal(await p.isDisabled('#start'), live)
    if (!live) {
      await p.tap('#start')
      await p.waitForSelector('#restart')
      assert(await p.isDisabled('#replaceSave'))
      await p.keyboard.press('Escape')
      await p.waitForSelector('#restart', {state:'hidden'})
      await p.tap('#start')
      await p.tap('#keepSave')
      assert.equal(await read(p), raw)
      assert.equal(await p.evaluate(() => gameState.mode), 'intro')
    }
    await p.focus('#resume')
    await p.keyboard.press('Enter')
    await p.waitForFunction(() => gameState.mode === 'play' && gameState.elapsed > 120)
    const s = await p.evaluate(() => gameState)
    assert.equal(s.stage, 3)
    assert(s.divided && s.party.enabled && s.party.follow)
    for (const k of ['build','cups','leaves','water','pet','questDone','animalTrust'])
      assert.deepEqual(s.journey[k], save.j[k], k)
    await p.keyboard.press('p')
    await p.waitForFunction(() => gameState.tour)
    await p.keyboard.press('p')
    await p.waitForFunction(() => !gameState.tour)
    console.log('PASS loading, keyboard, touch, cancel, three seals, quests, companion, animal trust and P')
    if (!live) {
      await p.tap('#lilyMenu')
      await p.tap('[data-pick=options]')
      await p.tap('[data-pick=home]')
      await p.tap('#start')
      await p.tap('#replaceSave')
      await p.tap('#ruins header button:last-child')
      await p.waitForFunction(() => gameState.mode === 'play' && gameState.stage === 0)
      assert.equal(JSON.parse(await read(p)).stage, 0)
      console.log('PASS confirmed replacement')
    }
    await p.close()
    if (!live && !process.argv.includes('--quick')) {
      const q = await pageWith(null)
      await ready(q)
      await q.keyboard.press('Space')
      await q.tap('#ruins header button:last-child')
      await q.waitForFunction(() => gameState.mode === 'play')
      assert.equal(JSON.parse(await read(q)).home, 0)
      await q.tap('#lilyMenu')
      await q.tap('[data-pick=options]')
      await q.tap('[data-pick=home]')
      await q.tap('#start')
      await q.evaluate(({slot,raw}) => localStorage.setItem(slot,raw),{slot,raw})
      await q.tap('#replaceSave')
      assert.equal(await read(q),raw)
      assert.equal(await q.evaluate(() => gameState.mode), 'intro')
      await q.tap('#resume')
      await q.waitForFunction(() => gameState.stage === 3)
      await q.tap('#lilyMenu')
      await q.tap('[data-pick=options]')
      await q.tap('[data-pick=home]')
      for (const bad of ['{', 'null', '', JSON.stringify({...save, j:{foes:Array(6).fill({})}})]) {
        await q.evaluate(({slot,bad}) => localStorage.setItem(slot,bad),{slot,bad})
        await q.evaluate(() => document.getElementById('resume').click())
        await q.keyboard.press('Enter')
        assert.equal(await read(q),bad)
        assert(await q.isDisabled('#start'))
        assert(await q.isVisible('#saveNotice'))
        await q.evaluate(({slot,raw}) => localStorage.setItem(slot,raw),{slot,raw})
        await q.reload()
        await ready(q)
      }
      await q.evaluate(() => { Storage.prototype.getItem = () => { throw Error('unavailable') } })
      await q.tap('#start')
      assert(await q.isDisabled('#start'))
      assert(await q.isVisible('#saveNotice'))
      assert.equal(await q.evaluate(k => localStorage[k],slot), raw)
      console.log('PASS empty, changed, broken and unreadable slots')
    }
    assert.deepEqual(errors, [])
  } finally { await b.close() }
})().catch(e => { console.error(e); process.exitCode = 1 })
