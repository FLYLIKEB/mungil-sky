import test from 'node:test'
import assert from 'node:assert/strict'
import { createTour } from './autoplay.js'
import { reset, step } from './flight.js'
import { fresh, tick, fight, canParry } from './journey.js'

function duel(home, hz, tea = false) {
  const p = {}
  reset(p, 3, home)
  const j = Object.assign(fresh(), { cups: 1, kills: 1, felled: [1] })
  if (tea) j.roast = j.bright = j.strong = 120
  const f = j.foes[home]
  // Optional encounters start when the traveller enters the hunting area.
  if ([2, 5].includes(home)) {
    p.x = f.x + 1.8
    p.z = f.z
    f.active = true
  }
  const trace = []
  let time = 0,
    start,
    attacks = 0,
    dodges = 0,
    parries = 0
  const tour = createTour((id) => {
    const kind = { cut: 'slash', heavy: 'heavy', roll: 'dodge' }[id]
    assert.ok(kind, id)
    if (id === 'cut' && canParry(p, j, f)) parries++
    const result = fight(p, j, kind)
    trace.push([time.toFixed(2), id, result])
    assert.ok(result, JSON.stringify(trace))
  }, [])
  tour.toggle(p, true)
  const dt = 1 / hz
  for (; time < 40 && f.hp; time += dt) {
    const move = tour.update(dt, p, j, 'play')
    const wind = f.wind
    const msg = tick(p, j, dt)
    if (!wind && f.wind) attacks++
    if (msg === '피했다') dodges++
    if (f.active) start ??= time
    assert.ok(!msg.includes('기력 회복') && !j.hurt)
    for (let d = dt; d > 1e-8; d -= 1 / 120) step(p, Math.min(d, 1 / 120), move?.x || 0, move?.z || 0)
    assert.equal(p.ground, home)
  }
  const duration = time - start
  const log = JSON.stringify({ duration, attacks, dodges, parries, trace, f })
  assert.equal(f.hp, 0, log)
  assert.equal(j.kills, 2)
  assert.equal(j.leaves, 2)
  assert.ok(attacks > 0 && parries + dodges > 0, log)
  if (home === 4) assert.ok(duration > 6 && attacks >= 2 && dodges && parries, log)
  for (let n = 0; n < hz * 2 && tour.label === '길 열기'; n++) tour.update(dt, p, j, 'play')
  assert.notEqual(tour.label, '길 열기')
  return [f.type, duration.toFixed(1), attacks, dodges, parries]
}
for (const hz of [15, 30, 60, 120])
  for (const tea of [false, true]) {
    test('automatic encounters at ' + hz + ' Hz, tea ' + tea, () => {
      const stats = [4, 1, 2, 5, 0].map((home) => duel(home, hz, tea))
      if (hz === 60) console.log(stats)
    })
  }
