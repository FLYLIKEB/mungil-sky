const { chromium } = require('playwright')
const { pathToFileURL } = require('node:url')
const { resolve } = require('node:path')
const assert = require('node:assert/strict')

;(async () => {
  const browser = await chromium.launch({ channel: 'chrome' })
  const page = await browser.newPage({ offline: true, viewport: { width: 1280, height: 800 } })
  const errors = []
  page.on('pageerror', (err) => errors.push(err.message))
  page.on('console', (msg) => {
    if (msg.type() === 'error') errors.push(msg.text())
  })
  page.on('request', (req) => {
    if (!req.url().startsWith('file:')) errors.push(req.url())
  })
  // Capturing a frame on a busy GPU can outlast the .42 s parry window.
  // Step the browser clock only between inputs. Never mutate the encounter.
  const wait = async (fn) => {
    for (let frame = 0; frame < 360; frame++) {
      await page.clock.fastForward(50)
      if (await page.evaluate(fn)) return
    }
    throw Error('Encounter did not reach ' + fn)
  }
  const key = (k) => page.keyboard.press(k)
  const snap = async (name) => {
    const info = await page.evaluate(() => {
      const { x, z, ground, journey: j } = gameState
      const { hp, block, broken, wind, type } = j.foes[1]
      return { x, z, ground, player: j.hp, type, hp, block, broken, wind, counter: j.counter }
    })
    console.log(name, JSON.stringify(info))
    await page.screenshot({ path: 'v2-captures/duel-' + name + '.png' })
  }
  try {
    const epoch = new Date('2026-01-01T00:00:00Z')
    await page.clock.install({ time: epoch })
    await page.clock.pauseAt(new Date(epoch.getTime()+1000))
    await page.goto(pathToFileURL(resolve(process.argv[2] || 'Mungil-Tea.html')).href)
    await wait(() => window.gameState?.mode === 'intro')
    await key('Enter')
    await wait(() => gameState.mode === 'play')
    await key('f')
    await wait(() => gameState.ground === 1 && !gameState.auto)
    await key('r')
    await wait(() => gameState.x === -5 && gameState.z === -42)
    await page.keyboard.down('a')
    await wait(() => gameState.x < -6.98)
    await page.keyboard.up('a')
    await key('j')
    await wait(() => gameState.journey.foes[1].block > 0 && gameState.journey.foes[1].hp === 6)
    await snap('shield')
    await wait(() => !gameState.journey.rest && gameState.journey.foes[1].block > 0)
    await key('l')
    await wait(() => {
      const f = gameState.journey.foes[1]
      return f.broken > 0 && !f.block && f.hp === 4
    })
    await snap('break')
    await wait(() => gameState.journey.foes[1].wind > 0.65)
    await snap('warning')
    await wait(() => {
      const f = gameState.journey.foes[1]
      return (
        f.wind > 0 && f.wind <= 0.42 && document.querySelector('#cut').textContent.includes('받아치기')
      )
    })
    await snap('gold')
    await key('j')
    await wait(() => {
      const j = gameState.journey
      return j.counter > 0 && !j.foes[1].wind && j.foes[1].hp === 2
    })
    await snap('parry')
    await wait(() => !gameState.journey.rest && gameState.journey.foes[1].broken > 0)
    await key('j')
    await wait(() => !gameState.journey.foes[1].hp)
    await snap('win')
    const j = await page.evaluate(() => gameState.journey)
    assert.deepEqual([j.hp, j.kills, j.leaves], [6, 1, 2])
    assert.deepEqual(errors, [])
    console.log('Offline Chrome duel passed', browser.version())
  } catch (err) {
    console.error(errors)
    await snap('failure').catch(() => {})
    throw err
  } finally {
    await browser.close()
  }
})().catch((err) => {
  console.error(err)
  process.exitCode = 1
})
