// node tools/ref/tour-golden.mjs [out.json]   (also writes systems/tour_world.json)
// Golden values for systems/autoplay.gd and systems/coop.gd, computed by the
// original modules (reference src-<BASELINE>, read only, copied to /tmp).
// The copy exposes plan() and coop's steering with two text patches; nothing
// else in the original changes. Output (default tools/golden/tour.json):
//   world: places, homes, paths the tour reads (homes.js/journey.js data)
//   plans: same save → same itinerary (tasks, tea) on every island
//   traces: 60 Hz runs on a scripted world shared with tools/tour_check.gd
//   coop: parseOrders, nextIsland, steering, separate, restore
import fs from 'node:fs'
import path from 'node:path'
import { execFileSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'

const here = path.dirname(fileURLToPath(import.meta.url))
const BASELINE = process.env.MUNGIL_BASELINE || '4586c6b7'
const REFERENCE = process.env.MUNGIL_REFERENCE || '/Users/jwp/Developer-Previews/mungil-godot/reference'
const ORIGINAL = process.env.MUNGIL_ORIGINAL || '/Users/jwp/Developer/mungil-sky'
const out = process.argv[2] || path.join(here, '../golden/tour.json')
const src = `/tmp/mungil-tour-${BASELINE}`
execFileSync('rsync', ['-a', '--delete', '--exclude', 'node_modules', `${REFERENCE}/src-${BASELINE}/`, src + '/'])
if (!fs.existsSync(src + '/node_modules')) fs.symlinkSync(ORIGINAL + '/node_modules', src + '/node_modules')
const patch = (file, from, to) => {
  const f = `${src}/${file}`, s = fs.readFileSync(f, 'utf8')
  if (!s.includes(from)) throw new Error('anchor not found in ' + file + ': ' + from)
  fs.writeFileSync(f, s.replace(from, to))
}
patch('autoplay.js', '  return {\n    toggle,', '  return {\n    __plan(p, j) { plan(p, j); return { tasks: [...tasks], tea } },\n    toggle,')
patch('coop.js', '    for (let left = dt; left > 0; left -= 1 / 120) step(p2', '    globalThis.__steer = [dx, dz, p2.auto, p2.dest, follow]\n    for (let left = dt; left > 0; left -= 1 / 120) step(p2')
patch('coop.js', '    update,\n    run,', '    update,\n    run,\n    __next: nextIsland,')

const { createTour } = await import(src + '/autoplay.js')
const { parseOrders, describePlayer, createCoop } = await import(src + '/coop.js')
const { islands, homes, paths, names, reset } = await import(src + '/flight.js')
const { places, fresh, near, gather } = await import(src + '/journey.js')
const { questTalk, questBrew } = await import(src + '/quests.js')
const { height } = await import(src + '/terrain.js')
const { walkHeight } = await import(src + '/homes.js')

// Deterministic LCG, mirrored in tools/tour_check.gd only through the saved cases.
let seed = 20270101
const rnd = () => ((seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648)
const pick = (a) => a[Math.floor(rnd() * a.length)]
const clean = (v) => JSON.parse(JSON.stringify(v))

const world = {
  baseline: BASELINE,
  names, paths,
  places: places.map((a) => ({ fire: a.fire, spring: a.spring, witness: a.witness && { x: a.witness.x, y: a.witness.y, z: a.witness.z }, resident: a.resident, den: a.den })),
  homes: Object.fromEntries(Object.entries(homes).map(([i, h]) => [i, {
    i: h.i, kind: h.kind, role: h.role, x: h.x, y: h.y, z: h.z, angle: h.angle, room: h.room,
    spot: h.spot, table: h.table, gate: h.gate, road: h.road.map((r) => ({ x: r.x, z: r.z })),
  }])),
}

// ---- plans: random saves, every island --------------------------------------
function randomSave() {
  const j = fresh()
  const flags = (keys) => Object.fromEntries(keys.filter(() => rnd() < 0.4).map((k) => [k, true]))
  Object.assign(j, {
    cups: pick([0, 0, 1, 3]), water: pick([0, 0, 1, 2, 4]), leaves: pick([0, 0, 1, 2, 3]), kills: pick([0, 1]),
    felled: pick([[], [1]]), finished: rnd() < 0.4, build: pick([0, 1, 2, 3]), spring: rnd() < 0.4, herbs: rnd() < 0.4,
    introduced: rnd() < 0.5, sharedTea: rnd() < 0.3,
    questStarted: flags([0, 1, 2, 4]), questDone: flags([0, 1, 2, 4]), questTea: flags([1, 2, 4, 'firstGreen']),
    memories: flags([1, 4, 5]), regrow: islands.map(() => pick([0, 0, 0, 4])),
  })
  if (rnd() < 0.4) j.promise = pick([0, 1])
  for (const f of j.foes) f.hp = pick([0, 0, 3])
  const stage = pick([0, 1, 2, 3])
  return { stage, home: pick([0, 1, 2, 3, 4, 5]), won: rnd() < 0.5, j }
}
const plans = []
for (let n = 0; n < 400; n++) {
  const s = randomSave()
  const p = { cinematic: true }
  reset(p, s.stage, s.home)
  p.won = s.won
  const tour = createTour(() => {}, [])
  tour.toggle(p, true)
  const j = clean(s.j)
  plans.push({ save: { stage: s.stage, home: s.home, won: s.won, j: clean(s.j) }, ...tour.__plan(p, j) })
}

// ---- traces: the same scripted world on both sides ----------------------------
// Walking is direct (9 m/s along the tour's vector, terrain height under it);
// a guided flight takes 1 s and lands 2 m south of the destination's centre.
// Buttons do what the game's buttons do to the journey, without the tea UI.
function run(save, seconds, mode = 'play') {
  const p = { cinematic: true }
  reset(p, save.stage, save.home)
  p.won = save.won
  if (save.at) Object.assign(p, save.at)
  const j = clean(save.j)
  const trees = islands.flatMap((a, i) => [0, 1].map((k) => ({ id: i * 2 + k, x: a.x + 3 - k * 6, z: a.z + 3, felled: j.felled.includes(i * 2 + k) })))
  let flight = 0, clicks = []
  const settle = () => { p.y = walkHeight(homes[p.ground], p, height(islands[p.ground], p.x, p.z)) }
  settle()
  const tour = createTour((id) => {
    clicks.push(id)
    if (id === 'guide') { if (p.ground >= 0) { p.ground = -1; flight = 1 } return }
    if (id === 'use') {
      const kind = near(p, j)
      clicks.push(kind)
      if (kind === 'pick') gather(p, j)
      else if (kind === 'witness') (j.memories ||= {})[p.ground] = true
      else if (kind === 'villager') questTalk(p.ground, j, p)
      else if (kind === 'guest') j.introduced = true
      else if (kind === 'fire') j.phase = p.ground === 3 && p.won && j.build < 3 ? 'build' : 'choose'
      return
    }
    if (id === 'openHall') { j.build++; j.timber--; j.phase = ''; return }
    if (id === 'leave') { j.phase = ''; return }
    if (id === 'cut') {
      const t = trees.find((t) => !t.felled && Math.hypot(t.x - p.x, t.z - p.z) < 1.9)
      if (t) { t.felled = true; j.felled.push(t.id); j.timber++ }
      return
    }
    if (['green', 'white', 'oolong', 'red', 'matcha'].includes(id) && j.phase === 'choose' && j.leaves && j.water) {
      j.tea = id; j.strokes = 7; j.leaves--; j.water--; j.cups++
      questBrew(j, p.ground)
      j.finished ||= p.ground === 3 && j.build === 3
      j.phase = ''
    }
  }, trees)
  tour.toggle(p, true)
  const dt = 1 / 60, rows = []
  for (let k = 0; k < seconds * 60; k++) {
    clicks = []
    const move = tour.update(dt, p, j, mode)
    j.regrow = j.regrow.map((v) => Math.max(0, v - dt))
    if (flight > 0) {
      flight -= dt
      if (flight <= 1e-9) {
        flight = 0
        Object.assign(p, { ground: p.dest, home: p.dest, x: islands[p.dest].x, z: islands[p.dest].z + 2, auto: false })
        settle()
      }
    } else if (move && p.ground >= 0) {
      p.vx = move.x * 9; p.vz = move.z * 9
      p.x += p.vx * dt; p.z += p.vz * dt
      settle()
    } else { p.vx = p.vz = 0 }
    rows.push([tour.label, clicks.join(' '), move ? move.x : null, move ? move.z : null, p.x, p.z, p.ground])
  }
  return { rows, end: clean({ cups: j.cups, leaves: j.leaves, water: j.water, build: j.build, questDone: j.questDone || {}, questTea: j.questTea || {}, memories: j.memories || {}, felled: j.felled, finished: j.finished }) }
}
const base = (over, foes = 0) => {
  const j = Object.assign(fresh(), over)
  for (const f of j.foes) f.hp = foes
  return j
}
const scenarios = {
  start: { stage: 0, home: 0, won: false, j: base({}) },
  den: { stage: 0, home: 0, won: false, j: base({ cups: 1, water: 1, kills: 0 }, 3) },
  stages: { stage: 1, home: 1, won: false, j: base({ cups: 1, kills: 1, felled: [1], questStarted: { 0: true } }) },
  hall: { stage: 3, home: 3, won: true, j: base({ cups: 2, leaves: 3, water: 3, kills: 1, felled: [1], build: 1, timber: 2 }) },
  quests: { stage: 3, home: 4, won: true, j: base({ finished: true, build: 3, introduced: true, cups: 4, felled: [1], kills: 1, questDone: { 0: true, 1: true } }) },
  ending: { stage: 3, home: 0, won: true, j: base({ finished: true, build: 3, cups: 6, leaves: 2, water: 2, felled: [1], kills: 2, introduced: true,
    questStarted: { 0: true, 1: true, 2: true, 4: true }, questDone: { 0: true, 1: true, 2: true, 4: true }, memories: { 1: true, 4: true, 5: true } }) },
  talk: { stage: 0, home: 0, won: false, j: base({}), mode: 'talk' },
}
const traces = {}
for (const [name, s] of Object.entries(scenarios)) traces[name] = { save: clean(s), ...run(s, name === 'talk' ? 2 : 90, s.mode) }

// ---- coop ----------------------------------------------------------------------
const orders = ['P1 점프하고 지우가 활공', '플레이어2번 왼쪽, 1초 대기, 2초 앞으로', '문길과 지우 입맞춤', '지우 안내 비행, 백합 펼치기, 백합 접기, 공격, 피해, 상호작용, 채집, 상태',
  'P1 공격, 지우 알수없는동작', '문길 앞으로 50초', '문길 앞으로 0.3초, P2 오른쪽 0.5초 그리고 둘 다 공격, 지우 채집', '지우 모여', '지우 따라와', '둘 다 멈춤',
  '시점 왼쪽으로 45도 돌려', '오른쪽 돌아', '뒤로 봐', '지우 3미터 앞으로 걸어', '문길이 지우에게 포옹', '문길 문길에게 뽀뽀', '지우 잠수', '지우 벽차기 그다음 복귀',
  'p2 강공 하고 회피', '2번 기다려 3초', '모두 모이기', '두 사람 따라가기', '지우 점프 2초', '문길 왼쪽 0초', '앞으로 1초 이동해줘', '지우: 앞으로 1초.', 'Player 1 jump', '1p left',
  '함께 상태확인', '문길 화로', '지우 백합', '지우 앞으로 31초', '지우 오른쪽 400도 회전', '그만', '지우 채집해 주세요', '문길과 지우 포옹; 지우 뽀뽀해줘']
const parsed = orders.map((text) => [text, 1, parseOrders(text)]).concat(orders.slice(0, 8).map((text) => [text, 2, parseOrders(text, 2)]))
const next = []
{ const c = createCoop({}, { act() {} }); for (let a = 0; a < 6; a++) for (let b = 0; b < 6; b++) next.push([a, b, c.__next(a, b)]) }
// Steering and separation from saved pairs. update() steps p2 with the real
// flight.js, so only its steering vector (before the step) is compared.
const steer = [], separate = []
for (let n = 0; n < 160; n++) {
  const p = {}
  reset(p, 3, pick([0, 0, 1, 2, 3, 4, 5]))
  const c = createCoop(p, { act() {} })
  c.run('지우 따라와')
  const a = islands[p.ground]
  const ang = rnd() * 6.283, r = rnd() * 6
  Object.assign(p, { x: a.x + r * Math.cos(ang), z: a.z + r * Math.sin(ang) })
  p.y = walkHeight(homes[p.ground], p, height(a, p.x, p.z))
  const q = c.p2, b = rnd() * 6.283, d = pick([0.3, 0.8, 1.6, 3, 6])
  Object.assign(q, { x: p.x + d * Math.cos(b), z: p.z + d * Math.sin(b), ground: p.ground, home: p.home, vx: 0, vz: 0 })
  q.y = walkHeight(homes[q.ground], q, height(a, q.x, q.z))
  if (n % 4 === 1) Object.assign(p, { auto: true, dest: paths[p.home][0] })
  if (n % 8 === 3) Object.assign(q, { home: (p.home + 1) % 6, ground: (p.home + 1) % 6 })
  const before = { p: clean(p), p2: clean(q) }
  const yaw = rnd() * 6.283
  globalThis.__steer = null
  c.update(1 / 60, 0.0, true) // the queued order (follow)
  Object.assign(q, before.p2)
  Object.assign(p, before.p)
  c.update(1 / 60, yaw, true)
  steer.push({ p: before.p, p2: before.p2, yaw, out: globalThis.__steer })
  Object.assign(q, before.p2)
  Object.assign(p, before.p)
  c.separate()
  separate.push({ p: before.p, p2: before.p2, out: [q.x, q.y, q.z] })
}
const restore = [
  { enabled: true, follow: false, home: 2, x: 7.5, z: -88.6, ground: 2, dest: 3 },
  { enabled: true, follow: true, home: 2, x: 70, z: -88.6, ground: 2, dest: 3 },
  { enabled: true, home: 4, x: 33, z: 1, ground: 4, dest: 2 },
  { enabled: false },
  null,
].map((data) => {
  const p = {}
  reset(p, 3, 0)
  const c = createCoop(p, { act() {} })
  c.restore(data)
  return [data, c.save()]
})
const players = [{ ground: 0, home: 0, dest: 1, y: 30.2, vx: 0, vz: 0 }, { ground: -1, home: 0, dest: 4, y: 41, vy: 2, auto: true, glide: true },
  { swim: true, dive: 1, y: 2, home: 1, dest: 2 }, { climb: true, wall: 3, vy: 1, y: 30, home: 3 }, { ground: 2, home: 2, y: 28, vx: 1, vz: 0 }]
const described = players.map((q, n) => [q, n % 2 + 1, n === 0 ? { near: 'pick' } : {}, describePlayer(n % 2 + 1, q, n === 0 ? { near: 'pick' } : {})])

const golden = { world, plans, traces, coop: { parsed, next, steer, separate, restore, described } }
fs.mkdirSync(path.dirname(out), { recursive: true })
fs.writeFileSync(out, JSON.stringify(golden))
// The tour's map data, read at run time by systems/autoplay.gd (Tour.WORLD_PATH).
fs.writeFileSync(path.join(here, '../../systems/tour_world.json'), JSON.stringify(world) + '\n')
console.log(JSON.stringify({ out, plans: plans.length, traces: Object.fromEntries(Object.entries(traces).map(([k, v]) => [k, v.end])), steer: steer.length }))
