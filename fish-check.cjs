// node fish-check.cjs <game.html> <captures dir>
// Fresh browser contexts only. Walks to the home stream, offers a hand to the fish,
// runs past them, then swims with the school. Desktop keys and a WebKit phone stick.
const fs = require('node:fs')
const path = require('node:path')
const { pathToFileURL } = require('node:url')
const pw = require('playwright')
const assert = require('node:assert/strict')
const source = path.resolve(process.argv[2] || 'Mungil-Tea.html')
const out = path.resolve(process.argv[3] || 'v2-captures/fish')
fs.mkdirSync(out, { recursive: true })

async function check(phone, j) {
  const browser = await (phone ? pw.webkit : pw.chromium).launch(phone ? {} : { channel: 'chrome', args: ['--disable-audio-output'] })
  const page = await browser.newPage(phone
    ? { offline: true, hasTouch: true, isMobile: true, deviceScaleFactor: 2, viewport: { width: 390, height: 844 } }
    : { offline: true, viewport: { width: 1280, height: 760 } })
  const label = phone ? 'phone' : 'desktop'
  const errors = []
  page.on('pageerror', e => errors.push(e.message))
  let s, fled = 0
  const tick = async (ms = 96) => {
    await page.clock.fastForward(ms)
    s = await page.evaluate(() => {
      const { x, y, z, vx, vz, ground, swim, mode, bond, fish, view, journey } = gameState
      return { x, y, z, vx, vz, ground, swim, mode, bond, fish, yaw: view.yaw, pitch: view.pitch, trust: journey.animalTrust?.물고기 }
    })
    fled = Math.max(fled, s.fish.flee)
    return s
  }
  const snap = async name => {
    await page.screenshot({ path: path.join(out, label + '-' + name + '.png') })
  }
  const held = new Set()
  const stick = await (async () => phone ? page.locator('#stick').boundingBox() : null)
  async function steer(wx, wz, power) {
    const c = Math.cos(s.yaw), n = Math.sin(s.yaw), d = Math.hypot(wx, wz) || 1
    const x = (wx * c - wz * n) / d, z = (wx * n + wz * c) / d
    if (phone) {
      const box = await stick()
      const cx = box.x + box.width / 2, cy = box.y + box.height / 2
      if (!held.has('stick')) { await page.mouse.move(cx, cy); await page.mouse.down(); held.add('stick') }
      await page.mouse.move(cx + x * 35 * power, cy + z * 35 * power)
      return
    }
    const want = new Set([x > .38 && 'KeyD', x < -.38 && 'KeyA', z > .38 && 'KeyS', z < -.38 && 'KeyW'].filter(Boolean))
    for (const k of [...held]) if (!want.has(k)) { await page.keyboard.up(k); held.delete(k) }
    for (const k of want) if (!held.has(k)) { await page.keyboard.down(k); held.add(k) }
  }
  // Orbit the ordinary play camera with a pointer drag, as a player would.
  async function look(yaw, pitch) {
    const vp = page.viewportSize(), cx = vp.width / 2, cy = vp.height * .3
    const dx = Math.round(-Math.atan2(Math.sin(yaw - s.yaw), Math.cos(yaw - s.yaw)) / .006)
    const dy = Math.round((pitch - s.pitch) / .005)
    await page.mouse.move(cx, cy)
    await page.mouse.down()
    for (let k = 1; k <= 10; k++) await page.mouse.move(cx + dx * k / 10, cy + dy * k / 10)
    await page.mouse.up()
    await tick()
  }
  async function release() {
    for (const k of held) k === 'stick' ? await page.mouse.up() : await page.keyboard.up(k)
    held.clear()
  }
  async function walkTo(tx, tz, power = 1, near = .35) {
    for (let k = 0; k < 400; k++) {
      await tick(48)
      if (Math.hypot(tx - s.x, tz - s.z) < near) break
      await steer(tx - s.x, tz - s.z, power)
    }
    await release()
    for (let k = 0; k < 6; k++) await tick()
  }
  const press = async (id, key) => {
    if (!phone) return page.keyboard.press(key)
    const box = await page.locator('#' + id).boundingBox()
    assert.ok(box, id + ' visible')
    await page.touchscreen.tap(box.x + box.width / 2, box.y + box.height / 2)
  }
  try {
    await page.addInitScript(save => {
      if (localStorage.getItem('mungil.tea.v2') === null) localStorage.setItem('mungil.tea.v2', JSON.stringify(save))
    }, { version: 2, stage: 0, home: 0, hour: 10, elapsed: 0, split: false, outfit: 'ink', j })
    const anchor = new Date('2026-12-30T00:00:00Z')
    await page.clock.install({ time: anchor })
    await page.clock.pauseAt(new Date(+anchor + 60000))
    await page.goto(pathToFileURL(source).href, { timeout: 120000 })
    await tick()
    await page.click('#resume')
    for (let k = 0; k < 30 && s.mode !== 'play'; k++) await tick()
    assert.equal(s.mode, 'play')
    // Home stream of the first island: spring (2,-2.6), heading (.95,.31).
    const along = (u, side) => [2 + .95 * u - .31 * side, -2.6 + .31 * u + .95 * side]
    await walkTo(...along(7.2, 2.4), 1, .5)
    await walkTo(...along(7.2, 1.15), .35, .25)
    for (let k = 0; k < 40; k++) await tick()
    await snap('0-bank-default')
    await look(Math.atan2(.31, -.95) + .5, .62)
    console.log(label, 'view', s.yaw.toFixed(2), s.pitch.toFixed(2))
    console.log(label, 'bank', s.fish, s.bond.name, s.x.toFixed(2), s.z.toFixed(2))
    assert.ok(s.fish.gather >= 1, 'fish drift to a still figure')
    assert.equal(s.bond.name, '물고기')
    await snap('1-bank')
    const shown = await page.evaluate(() => [...document.querySelectorAll('button')]
      .filter(b => b.offsetParent && !b.hidden && b.getBoundingClientRect().width && b.closest('#act,#hud'))
      .map(b => b.id || b.dataset.pick).filter(Boolean))
    console.log(label, 'bank buttons', shown)
    if (phone) {
      // The stream keeps its own action in the main slot; the fish wait in the lily menu.
      assert.ok(shown.includes('earth') && !shown.includes('bond'), 'stream action keeps the main slot')
      await press('lilyMenu')
      await tick()
      await page.locator('[data-pick=nearby]').tap()
      await tick()
      await page.locator('[data-pick=bond]').tap()
    } else await press('bond', 'Digit1')
    for (let k = 0; k < 7; k++) await tick()
    assert.equal(s.bond.kind, 'greet')
    assert.ok(s.fish.hand >= 2, 'fish circle the hand')
    await snap('2-hand')
    await press('bondExit', 'Escape')
    await tick()
    await walkTo(...along(7.2, 3.5), 1, .5)
    fled = 0
    for (let k = 0; k < 400 && s.z > along(7.2, -.2)[1]; k++) {
      await steer(.31, -.95, 1)
      await tick(48)
    }
    await snap('3-scatter')
    await walkTo(...along(7.2, -3.2), 1, .6)
    console.log(label, 'run', s.fish, fled)
    assert.ok(fled >= 1, 'a running step scatters them')
    await look(s.yaw, .3)
    // Off the stream end into the sea.
    await walkTo(...along(12, 0), 1, .3)
    for (let k = 0; k < 120 && !s.swim; k++) await tick()
    assert.ok(s.swim, 'swimming')
    for (let k = 0; k < 30; k++) await tick()
    await walkTo(s.x + 3, s.z + 6, 1, .4)
    for (let k = 0; k < 10; k++) await tick()
    console.log(label, 'swim', s.fish)
    assert.ok(s.fish.school >= 5 && s.fish.beside < 3.5, 'school keeps the swimmer company')
    await snap('4-swim')
    assert.equal(s.bond.name, '물고기')
    await press('bond', 'Digit1')
    for (let k = 0; k < 9; k++) await tick()
    console.log(label, 'dive', s.fish, s.bond, s.y.toFixed(2))
    assert.equal(s.bond.kind, 'stroke')
    assert.ok(s.fish.hand >= 5, 'the school circles the offered hand under water')
    await snap('5-dive')
    await page.reload({ timeout: 120000 })
    await tick()
    const [saved, keys] = await page.evaluate(() => [JSON.parse(localStorage.getItem('mungil.tea.v2')), Object.keys(localStorage)])
    assert.equal(saved.version, 2)
    assert.equal(saved.j.animalTrust.물고기, 2)
    assert.ok(keys.includes('mungil.tea.v2') && !keys.some(k => /fish/i.test(k)), 'no new save key')
    await page.click('#resume')
    for (let k = 0; k < 30 && s.mode !== 'play'; k++) await tick()
    assert.equal(s.mode, 'play')
    assert.deepEqual(errors, [])
    console.log(label, 'PASS')
  } finally {
    await browser.close()
  }
}
;(async () => {
  const { fresh } = await import('./journey.js')
  for (const phone of [false, true]) await check(phone, fresh())
  console.log('PASS', out)
})().catch(e => { console.error(e); process.exitCode = 1 })
