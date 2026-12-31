const assert = require('node:assert/strict')
const { chromium } = require('playwright')
const { pathToFileURL } = require('node:url')
const { resolve } = require('node:path')

async function attempt(browser, duo) {
  const page = await browser.newPage({ offline: true, viewport: { width: 1280, height: 800 } })
  const label = duo ? 'duo' : 'solo'
  const errors = [], external = []
  page.on('pageerror', e => errors.push(e.message))
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()) })
  page.on('request', r => { if (!r.url().startsWith('file:')) external.push(r.url()) })
  const press = key => page.keyboard.press(key)
  const wait = fn => page.waitForFunction(fn, null, { timeout: 9000 })
  const snap = name => page.screenshot({ path: 'v2-captures/team-' + label + '-' + name + '.png' })
  const read = () => page.evaluate(() => {
    const g = window.gameState
    if (!g) return null
    const { timber, leaves, water, teamStone, teamSeal } = g.journey
    return { x: g.x, z: g.z, team: g.team, party: g.party, yaw: g.view.yaw,
      reward: { timber, leaves, water, teamStone, teamSeal }, toast: document.getElementById('toast').textContent }
  })
  async function walk(key, test) {
    await page.keyboard.down(key)
    try { await wait(test) } finally { await page.keyboard.up(key) }
    await wait(() => Math.hypot(gameState.vx, gameState.vz) < 0.7)
  }
  try {
    await page.goto(pathToFileURL(resolve('Mungil-Tea.html')).href)
    await wait(() => window.gameState?.mode === 'intro')
    await press('Enter')
    await wait(() => gameState.mode === 'play')
    await walk('s', () => gameState.z > 3.05)
    await walk('a', () => gameState.x < -1.72)
    if (duo) {
      await press('/')
      await page.click('#partyToggle')
      await press('Escape')
      await wait(() => gameState.party.enabled)
    }
    // Look back across the landing at the mechanism using the regular mouse orbit.
    await page.mouse.move(920, 348)
    await page.mouse.down()
    await page.mouse.move(445, 387, { steps: 8 })
    await page.mouse.up()
    await wait(() => Math.abs(gameState.view.yaw) > 2.5)
    assert.match(await page.innerText('#team'), duo ? /동료 잡기/ : /무게추 잡기/)
    await press('n')
    await wait(() => !!gameState.team.held)
    await page.waitForTimeout(360)
    assert.equal((await read()).team.held, duo ? 'partner' : 'stone')
    await snap('hold')
    await press('n')
    await wait(() => gameState.team.throwing)
    await page.waitForTimeout(250)
    await snap('throw')
    await wait(() => gameState.team.solved && !gameState.team.throwing)
    await page.waitForTimeout(740)
    const win = await read()
    assert.deepEqual(win.reward, { timber: 1, leaves: 2, water: 2, teamStone: !duo, teamSeal: true })
    assert.match(win.toast, /봉인이 풀렸다/)
    await snap('reward')
    await page.reload()
    await wait(() => window.gameState?.mode === 'intro')
    await page.click('#resume')
    await wait(() => gameState.mode === 'play' && gameState.team.solved)
    const saved = await read()
    assert.equal(saved.party.enabled, duo)
    assert.deepEqual(saved.reward, win.reward)
    assert.equal(saved.team.held, '')
    assert.equal(saved.team.throwing, false)
    if (duo) {
      await wait(() => Math.hypot(gameState.x - gameState.party.x, gameState.z - gameState.party.z) < 2.6)
      await press('n')
      await wait(() => gameState.team.held === 'partner')
      await press('n')
      await wait(() => gameState.team.throwing)
      await wait(() => !gameState.team.throwing)
      assert.deepEqual((await read()).reward, win.reward)
    }
    assert.deepEqual(errors, [])
    assert.deepEqual(external, [])
    console.log(label, 'PASS', win.reward, 'offline, resumed, no errors')
  } catch (err) {
    console.error(label, await read(), errors, external)
    throw err
  } finally { await page.close() }
}

;(async () => {
  const browser = await chromium.launch({ channel: 'chrome' })
  try {
    console.log('Chrome', browser.version())
    await attempt(browser, false)
    await attempt(browser, true)
  } finally { await browser.close() }
})().catch(e => { console.error(e); process.exitCode = 1 })
