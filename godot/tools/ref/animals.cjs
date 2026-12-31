// node tools/ref/animals.cjs data <out.json>
// node tools/ref/animals.cjs record <drive> <outdir> [seconds] [setup]
// B5 animals: a second hook on top of patch-ref.cjs's copy (window.__mgB5:
// fox space, wildlife, petting, fish, bond, j, p) in its own /tmp file, so
// the shared hooked copy stays untouched.
//  data   — fox-space.js solids per island, scenery.js solids + overhead,
//           places, streams and rolling rocks for systems/fox_space.gd.
//  record — plays a drives.json timeline from the play start (fixed clock) and
//           logs every animal each 1/60 s for game/soljae.gd --animals=<json>.
//           setup (optional): JS run once at play start, e.g. to place 문길.
// env SIZE=390x844 TOUCH=1 for the phone view.
const fs = require('fs')
const path = require('path')
const { pw, hooked, tmp } = require('./lib.cjs')
const [mode = 'data', ...rest] = process.argv.slice(2)

function hookedB5() {
  const dst = `${tmp}/hooked-b5.html`
  let h = fs.readFileSync(hooked(), 'utf8')
  const need = (re, what) => { const m = h.match(re); if (!m) throw new Error('anchor not found: ' + what); return m }
  const s = need(/var ([\w$]+)=[\w$]+\([\w$]+,\(\)=>[\w$]+\.state\(\)\);([\w$]+)\.space=\1;var ([\w$]+)=[\w$]+\([\w$]+,\1\),([\w$]+)=[\w$]+\([\w$]+,[\w$]+\),([\w$]+)=[\w$]+\([\w$]+,\1,[\w$]+,[\w$]+\);/, 'foxSpace')
  const o = need(/[\w$]+\("observe"\)\.onclick=\(\)=>\{if\(![\w$]+\.hint\(([\w$]+),([\w$]+)\)\)/, 'p, j')
  const c = need(/\{fieldState:null\}\),[\w$]+\.state\(\)\.open\)\{[\w$]+\.update\(([\w$]+),/, 'clock t')
  const hook = `window.__mgB5={space:${s[1]},wild:${s[2]},pet:${s[3]},fish:${s[4]},bond:${s[5]},get p(){return ${o[1]}},get j(){return ${o[2]}},get t(){return ${c[1]}}};`
  h = h.replace(s[0], s[0] + hook)
  const ov = need(/for\(let ([\w$]+)=0;\1<([\w$]+)\.length\+\(([\w$]+)&&([\w$]+)\?([\w$]+)\.length:0\);\1\+\+\)/, 'overhead')
  h = h.replace(ov[0], ov[0].replace(`?${ov[5]}.length`, `?(window.__mgOver=${ov[5]}).length`))
  fs.writeFileSync(dst, h)
  return dst
}

const clockInit = `(() => {
  let now = 0; const queue = [];
  performance.now = () => now; Date.now = () => 1798732800000 + now;
  window.requestAnimationFrame = (f) => { queue.push(f); return queue.length };
  window.cancelAnimationFrame = () => {};
  window.__advance = (ms, step = 1000 / 60) => {
    for (let t = 0; t < ms; t += step) { now += step; const run = queue.splice(0); for (const f of run) f(now) }
  };
})()`

async function open() {
  const [width, height] = (process.env.SIZE || '1280x800').split('x').map(Number), touch = !!process.env.TOUCH
  const browser = await pw.chromium.launch({ channel: 'chrome', args: ['--enable-gpu', '--ignore-gpu-blocklist'] })
  const ctx = await browser.newContext({ viewport: { width, height }, hasTouch: touch, isMobile: touch, deviceScaleFactor: touch ? 3 : 1, offline: true })
  await ctx.addInitScript(clockInit)
  const page = await ctx.newPage()
  page.on('pageerror', (e) => console.error('pageerror', e.message))
  await page.goto('file://' + hookedB5())
  const step = (ms) => page.evaluate((m) => window.__advance(m), ms)
  await step(1500)
  const tap = (sel) => (touch ? page.tap(sel) : page.click(sel))
  await tap('#start')
  for (let i = 0; i < 600 && !(await page.evaluate(() => window.gameState && gameState.mode === 'prologue')); i++) await step(50)
  await step(1200)
  await page.locator('#ruins header button').nth(1).click()
  for (let i = 0; i < 600 && (await page.evaluate(() => __mg.mode)) !== 'play'; i++) await step(50)
  await step(2500)
  return { browser, page, step, touch }
}

// Everything a frame of the animals depends on or shows.
const sample = () => {
  const B = window.__mgB5, ud = __mg.scene.userData, p = B.p, j = B.j
  const r = (v) => Math.round(v * 1e5) / 1e5
  const node = (o) => [r(o.position.x), r(o.position.y), r(o.position.z), r(o.rotation.x), r(o.rotation.y), r(o.rotation.z)]
  return {
    clock: B.t, now: performance.now(), hy: window.__mgHeroes?.[0]?.root.rotation.y ?? 0,
    p: [r(p.x), r(p.y), r(p.z), r(p.vx), r(p.vz), p.ground], pv: [p.x, p.y, p.z, p.vx, p.vy, p.vz, p.ground, !!p.swim, p.dive || 0, p.heading ?? null],
    wild: ud.wildAnimals.map((a) => [...node(a.root), a.root.visible ? 1 : 0, r(a.alarm), r(a.cooldown), ...node(a.body), ...node(a.head), ...node(a.tail)]),
    pets: ud.domestics.map((a) => [...node(a.root), a.root.visible ? 1 : 0, ...node(a.head)]),
    zones: (window.gameState?.environment || []).map((z) => [z.rock.x, z.rock.z, z.rock.vx, z.rock.vz, z.fire || 0, z.charge || 0]),
    foes: (j.foes || []).map((f) => f && { x: f.x, z: f.z, hp: f.hp, active: f.active, exit: f.exit, wind: f.wind, style: f.style, angle: f.angle, type: f.type, wave: f.wave, hit: f.hit, swing: f.swing, block: f.block, broken: f.broken }),
    pet: j.pet || null, trust: j.animalTrust || null,
    fox: B.wild.spot(j), hint: B.wild.hint(p, j), bond: B.bond.state(), petting: B.pet.state(), fish: B.fish.state(),
  }
}

;(async () => {
  const s = await open()
  if (mode === 'data') {
    const out = rest[0] || '/tmp/b5/space.json'
    const data = await s.page.evaluate(() => {
      const B = window.__mgB5, ud = __mg.scene.userData
      B.space.view(0, { x: 0, y: 31, z: 0 }, { x: 1, y: 31, z: 1 }, { x: 2, y: 33, z: 2 }) // fills __mgOver
      const box = (b) => ({ x: b.x, z: b.z, c: b.c, s: b.s, w: b.w, d: b.d, top: b.top, bottom: b.bottom, raised: !!b.raised })
      // Trees are getters (felled → 0.48 m). Mark them so Godot keeps the rule.
      const islands = [0, 1, 2, 3, 4, 5].map((i) => B.space.solids(i).map((o, k) => {
        const g = Object.getOwnPropertyDescriptor(o, 'height').get
        return { x: o.x, z: o.z, r: o.r, height: o.height, tree: !!g, rolling: k === 0 }
      }))
      return { islands, scenery: (window.__mgSolids || []).map(box), overhead: (window.__mgOver || []).map(box),
        wild: ud.wildAnimals.map((a) => ({ kind: a.fox ? 'fox' : a.bird ? 'bird' : 'hare', island: a.island, phase: a.phase, yaw: a.target })),
        pets: ud.domestics.map((a) => ({ name: a.name, home: a.home.toArray(), yaw: a.root.rotation.y })) }
    })
    fs.mkdirSync(path.dirname(out), { recursive: true })
    fs.writeFileSync(out, JSON.stringify(data))
    console.log(JSON.stringify({ out, solids: data.islands.map((x) => x.length), scenery: data.scenery.length, overhead: data.overhead.length }))
  } else {
    const [drive = 'walk', out = '/tmp/b5/rec', seconds = '8', setup = ''] = rest
    const KEY = { move_forward: 'KeyW', move_back: 'KeyS', move_left: 'KeyA', move_right: 'KeyD', jump: 'Space', greet: 'KeyG',
      choice_1: 'Digit1', choice_2: 'Digit2', cancel: 'Escape', belly: 'Comma', play_fox: 'Period', observe: 'KeyX', interact: 'KeyE' }
    const timeline = JSON.parse(fs.readFileSync(path.join(__dirname, 'drives.json'), 'utf8'))[drive].slice()
    fs.rmSync(out, { recursive: true, force: true }); fs.mkdirSync(out + '/frames', { recursive: true })
    if (setup) await s.page.evaluate(setup)
    const frames = !!process.env.FRAMES
    const trace = []
    for (let k = 0; k <= Math.round(Number(seconds) * 60); k++) {
      const t = k / 60
      while (timeline.length && timeline[0][0] <= t + 1e-9) {
        const [, action, down] = timeline.shift()
        await (down ? s.page.keyboard.down(KEY[action]) : s.page.keyboard.up(KEY[action]))
      }
      if (frames && k % 2 === 0) await s.page.screenshot({ path: `${out}/frames/${String(k / 2).padStart(4, '0')}.png` })
      trace.push({ t, ...(await s.page.evaluate(sample)) })
      await s.step(1000 / 60)
    }
    fs.writeFileSync(out + '/trace.json', JSON.stringify(trace))
    console.log(JSON.stringify({ ticks: trace.length, out }))
  }
  await s.browser.close()
})()
