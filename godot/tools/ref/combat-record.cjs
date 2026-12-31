// node tools/ref/combat-record.cjs <drive> <outdir> [seconds]
// The original from the play start with a key timeline (combat-drives.json,
// or tools/ref/drives.json), on the fixed clock. Writes start.json (journey,
// player, view, scenery and combat solids of every island) and trace.json:
// one row per 1/60 s tick {t, elapsed, now (the page clock, ms), clock (main.js t),
// cam, p, j (the frame's gameState snapshot), foe, toast, cut class} for systems/combat.gd.
// env SIZE=390x844 TOUCH=1 DSF=2 for the phone view (buttons tapped), FRAMES=1 for pictures,
// AT=<island> to start beside another island's den.
const fs = require('fs')
const path = require('path')
const { open, reach, hooked, tmp } = require('./lib.cjs')
const [drive = 'den', out = '/tmp/mungil-combat', seconds = '6'] = process.argv.slice(2)
const KEY = { tour: 'KeyP', move_forward: 'KeyW', move_back: 'KeyS', move_left: 'KeyA', move_right: 'KeyD', jump: 'Space', cut: 'KeyJ', heavy: 'KeyL', roll: 'KeyK' }
// A second /tmp copy that also exposes the combat space (fox-space.js) as window.__mgSpace.
function spaced() {
  const src = hooked(), dst = `${tmp}/combat-${path.basename(src)}`
  let h = fs.readFileSync(src, 'utf8')
  const m = h.match(/([\w$]+)=([\w$]+)\(([\w$]+),\(\)=>([\w$]+)\.state\(\)\)/)
  if (!m) throw new Error('anchor not found: createFoxSpace')
  h = h.replace(m[0], `${m[1]}=(window.__mgSpace=${m[2]}(${m[3]},()=>${m[4]}.state()))`)
  // main.js t (the clock of the impact shake) as window.__mgT.
  const c = h.match(/([\w$]+)\+=([\w$]+),([\w$]+)==="prologue"\)\{/)
  if (!c) throw new Error('anchor not found: t += dt')
  fs.writeFileSync(dst, h.replace(c[0], `${c[1]}+=${c[2]},window.__mgT=${c[1]},${c[3]}==="prologue"){`))
  return dst
}
;(async () => {
  const drives = { ...JSON.parse(fs.readFileSync(path.join(__dirname, 'drives.json'), 'utf8')), ...JSON.parse(fs.readFileSync(path.join(__dirname, 'combat-drives.json'), 'utf8')) }
  const timeline = drives[drive].slice()
  fs.rmSync(out, { recursive: true, force: true }); fs.mkdirSync(out + '/frames', { recursive: true })
  const [width, height] = (process.env.SIZE || '1280x800').split('x').map(Number)
  const file = spaced()
  const s = await open({ width, height, touch: !!process.env.TOUCH, dsf: Number(process.env.DSF || 1) })
  await s.page.goto('file://' + file)
  await s.step(1500)
  await reach(s, 'play')
  // env AT=<island>: stand 2.6 m east of that island's den (the walker is moved, nothing else).
  if (process.env.AT) await s.page.evaluate((i) => {
    const p = __mg.p, f = window.gameState.journey.foes[i]
    Object.assign(p, { x: f.x + 2.6, z: f.z, y: f.y, ground: i, home: i, vx: 0, vz: 0, vy: 0 })
  }, Number(process.env.AT))
  if (process.env.AT) await s.step(1000 / 60)
  const grab = () => s.page.evaluate(() => {
    const g = window.gameState, p = __mg.p, j = g.journey
    const f = j.foes[Math.max(0, p.ground)]
    const fields = ['hp', 'slash', 'rest', 'combo', 'chain', 'impact', 'dodge', 'hurt', 'guard', 'counter', 'armor', 'kills', 'leaves']
    return {
      elapsed: g.elapsed, now: performance.now(), clock: window.__mgT, cam: (({ x, y, z }) => ({ x, y, z }))(__mg.camera.position),
      p: { x: p.x, y: p.y, z: p.z, vx: p.vx, vz: p.vz, ground: p.ground, auto: !!p.auto },
      j: Object.fromEntries(fields.map((k) => [k, j[k]])),
      foe: JSON.parse(JSON.stringify(f)),
      toast: document.getElementById('toast')?.textContent || '',
      cut: document.getElementById('cut')?.className || '',
    }
  })
  const start = await s.page.evaluate(() => {
    const g = window.gameState, sp = window.__mgSpace
    return {
      j: g.journey, view: __mg.view, t: window.__mgT,
      p: { x: g.x, y: g.y, z: g.z, ground: g.ground, home: g.home, stage: g.stage, won: g.won },
      scenery: window.__mgSolids || [],
      pines: __mg.scene.userData.pines.map((t) => ({ id: t.id, x: t.x, z: t.z, felled: t.felled })),
      solids: [0, 1, 2, 3, 4, 5].map((i) => sp.solids(i).map((o) => ({ x: o.x, z: o.z, r: o.r, height: o.height }))),
    }
  })
  fs.writeFileSync(out + '/start.json', JSON.stringify(start))
  const trace = [], frames = process.env.FRAMES === '1'
  for (let k = 0; k <= Math.round(Number(seconds) * 60); k++) {
    const t = k / 60
    while (timeline.length && timeline[0][0] <= t + 1e-9) {
      const [, action, down] = timeline.shift()
      // Phone: the HUD buttons are tapped (#cut, #roll); keys stay for walking.
      if (s.touch && ['cut', 'roll', 'heavy'].includes(action)) { if (down) await s.page.tap('#' + action, { force: true, timeout: 2000 }).catch(() => s.page.$eval('#' + action, (b) => b.click())) }
      else await (down ? s.page.keyboard.down(KEY[action]) : s.page.keyboard.up(KEY[action]))
    }
    if (frames && k % 2 === 0) await s.page.screenshot({ path: `${out}/frames/${String(k / 2).padStart(4, '0')}.png` })
    trace.push({ t, ...(await grab()) })
    await s.step(1000 / 60)
  }
  fs.writeFileSync(out + '/trace.json', JSON.stringify(trace))
  console.log(JSON.stringify({ out, ticks: trace.length }))
  await s.browser.close()
})()
