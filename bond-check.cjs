// Offline integration check. The fixture is bundled only into a temporary test page.
// It arranges encounters, but all greetings, strokes, games and exits use real inputs.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const { pathToFileURL } = require('node:url')
const { chromium } = require('playwright')

const residents = ['늑대', '호랑이', '반달가슴곰', '', '멧돼지', '표범']
const species = ['고양이', '강아지', '산토끼', '산새', '붉은여우', ...residents.filter(Boolean), '물고기']

function arrange({ name, island, combat }) {
  begin()
  const { wildAnimals, domestics } = scene.userData
  const small = wildAnimals.slice(1).find(a => (a.fox ? '붉은여우' : a.bird ? '산새' : '산토끼') === name)
  const pet = domestics.find(a => a.name === name)
  const i = pet?.island ?? small?.island ?? Math.max(island, 0)
  reset(p, 0, i)
  const home = islands[i], den = places[i].den
  const f = j.foes[i]
  if (combat) {
    Object.assign(p, { x: den.x + 1.45, z: den.z })
    return
  }
  if (name === '물고기') {
    Object.assign(p, { ground: -1, x: 15, z: -17, y: -15.9, swim: true, dive: 0 })
    return
  }
  if (island >= 0) {
    Object.assign(f, { wave: i === 0 ? 0 : 2, hp: 0, active: false })
    restoreAnimals(j)
  }
  for (const a of wildAnimals.slice(1)) {
    if (a.island !== i) continue
    a.root.position.set(home.x + 5, home.y + .015, home.z + 5)
  }
  if (small) {
    small.root.position.set(home.x, home.y + .015, home.z - 2)
    small.alarm = 0
    small.cooldown = 0
  }
  const target = (pet || small)?.root.position || den
  // Start outside each animal's normal flight distance, even on a slow touch device.
  const gaps = small?.fox ? [3.55, 3.4] : small?.bird ? [2.8, 3.1] : [1.9, 2.5, 1.45, 3.2]
  for (const gap of gaps) {
    for (let n = 0; n < 16; n++) {
      const a = n * Math.PI / 8 + (island >= 0 ? Math.PI / 2 : 0)
      p.x = target.x + Math.sin(a) * gap
      p.z = target.z + Math.cos(a) * gap
      if (island < 0 && distance(f, p) < 4.3) continue
      if (foxSpace.pose(p, target, 'back') && foxSpace.pose(p, target, 'play')) return
    }
  }
  throw Error('No safe interaction spot for ' + name + ' near ' + JSON.stringify(target))
}

function temporaryPage(dir) {
  const code = require('esbuild').buildSync({
    stdin: {
      contents: fs.readFileSync('main.js', 'utf8') + '\nwindow.arrange = ' + arrange.toString(),
      resolveDir: process.cwd(),
    },
    bundle: true, write: false, minify: true,
  }).outputFiles[0].text
  const page = path.join(dir, 'encounters.html')
  const voices = fs.readFileSync('voices.json', 'utf8')
  fs.writeFileSync(page, fs.readFileSync('shell.html', 'utf8').replace('<!--game-->', () =>
    '<script type="application/json" id="voices">' + voices + '</script><script>' +
    code.replaceAll('</script', '<\\/script') + '</script>'))
  return pathToFileURL(page).href
}

async function check(browser, url, touch) {
  const page = await browser.newPage({
    offline: true, hasTouch: touch,
    viewport: touch ? { width: 390, height: 844 } : { width: 1120, height: 700 },
  })
  const errors = []
  const mode = touch ? 'touch' : 'keyboard'
  page.on('pageerror', e => errors.push(e.message))
  page.on('request', r => { if (!r.url().startsWith('file:')) errors.push(r.url()) })
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()) })
  const wait = (fn, arg) => page.waitForFunction(fn, arg, { timeout: 18000 })
  const press = (key, button) => touch ? page.tap(button, { timeout: 12000 }) : page.keyboard.press(key)
  const snap = label => page.screenshot({ path: 'v2-captures/bond-' + mode + '-' + label + '.png' })
  const elapsed = async seconds => {
    const now = await page.evaluate(() => gameState.elapsed)
    await wait(end => gameState.elapsed >= end, now + seconds)
  }
  let current = 'startup'
  try {
    await page.goto(url)
    await wait(() => window.gameState?.mode === 'intro')
    await press('Enter', '#start')
    await wait(() => gameState.mode === 'play')
    await page.click('#sound')
    for (const name of species) {
      if (process.argv[2] && !process.argv[2].split(',').includes(name)) continue
      current = name
      const pet = name === '고양이' || name === '강아지'
      const meet = () => pet ? press('g', '#pet') : press('1', '#bond')
      await page.evaluate(args => window.arrange(args), { name, island: residents.indexOf(name) })
      await wait(n => gameState.bond?.name === n && !gameState.bond.kind, name)
      await meet()
      await wait(n => gameState.bond.name === n && gameState.bond.kind === 'greet' &&
        gameState.bond.trust === 1 && document.getElementById('bondPlay').hidden, name)
      await elapsed(1.12)
      if (name === '물고기') assert.ok(await page.evaluate(() => gameState.y < -17 && gameState.dive > 0))
      await meet()
      await wait(() => gameState.bond.kind === 'stroke' && gameState.bond.trust === 2)
      await elapsed(1.1)
      await snap(name + '-stroke')
      await press('2', '#bondPlay')
      await wait(n => gameState.bond.kind === 'play' && gameState.bond.name === n, name)
      await elapsed(1.1)
      await snap(name + '-play')
      await press('Escape', '#bondExit')
      await wait(() => !gameState.bond.kind && document.querySelector('#bondExit').hidden)
      const { hp, leaves, kills, pet: friend } = await page.evaluate(() => gameState.journey)
      assert.deepEqual([hp, leaves, kills, friend], [6, 0, 0, undefined])
      const saved = await page.evaluate(() => JSON.parse(localStorage.getItem('mungil.tea.v2')))
      assert.equal(saved.j.animalTrust[name], 2)
      console.log(mode, name, 'greet → stroke → play → exit, saved trust 2/2')
    }
    if (!process.argv[2] || process.argv[2].includes('combat')) {
      current = 'combat'
      await page.evaluate(() => window.arrange({ name: '늑대', island: 0, combat: true }))
      await wait(() => gameState.journey.foes[0].active)
      for (const key of ['1', '2', 'g']) await page.keyboard.press(key)
      await wait(() => gameState.journey.foes[0].wind > .4)
      await snap('combat')
      for (const key of ['1', '2', 'g']) await page.keyboard.press(key)
      assert.ok(await page.evaluate(() => !gameState.bond.kind && !gameState.petting.kind &&
        ['bond','bondPlay','pet'].every(id => document.getElementById(id).hidden)))
      await wait(() => gameState.journey.hp === 4)
      await wait(() => !gameState.journey.hurt)
      await press('j', '#cut')
      await wait(() => gameState.journey.foes[0].hp < 3)
      console.log(mode, 'combat blocked bonding, both sides dealt damage')
    }
    assert.deepEqual(errors, [])
  } catch (e) {
    console.error(mode, current, errors, await page.evaluate(() => {
      if (!window.gameState) return null
      const { mode, elapsed, ground, x, y, z, bond, petting, journey } = gameState
      return { mode, elapsed, ground, x, y, z, bond, petting, foe: journey.foes[ground],
        ui: [...document.querySelectorAll('#act button:not([hidden]),#toast')].map(b => b.textContent) }
    }))
    await snap('failure-' + current).catch(() => {})
    throw e
  } finally {
    await page.close()
  }
}

;(async () => {
  fs.mkdirSync('v2-captures', { recursive: true })
  const dir = fs.mkdtempSync(path.join(require('node:os').tmpdir(), 'mungil-bond-check-'))
  let browser
  try {
    const url = temporaryPage(dir)
    browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--disable-background-networking', '--disable-audio-output'] })
    for (const touch of [false, true]) {
      if (process.argv[3] && process.argv[3] !== (touch ? 'touch' : 'keyboard')) continue
      await check(browser, url, touch)
    }
  } finally {
    await browser?.close()
    fs.rmSync(dir, { recursive: true, force: true })
  }
})().catch(e => { console.error(e); process.exitCode = 1 })
