import test from 'node:test'
import assert from 'node:assert/strict'
import { reset, step, action, islands, paths, waterTarget } from './flight.js'
test('three short assisted flights finish in order at different frame rates', () => {
  for (const hz of [30, 60, 120]) {
    const p = {}
    reset(p)
    for (let i = 1; i <= 3; i++) {
      p.auto = true
      for (let n = 0; n < 15 * hz && p.auto; n++) step(p, 1 / hz, 0, 0)
      assert.equal(p.stage, i)
      assert.equal(p.y, islands[i].y)
    }
    assert.ok(p.won)
    reset(p)
    assert.equal(p.stage, 0)
    assert.ok(!p.won)
  }
})
test('jump, open, fold, fall and rescue', () => {
  const p = {}
  reset(p, 1)
  action(p)
  assert.ok(p.vy > 0)
  action(p)
  assert.ok(p.glide)
  action(p)
  assert.ok(!p.glide)
  for (let n = 0; n < 500; n++) if (step(p, 1 / 60, 1, 0) === 'rescue') break
  assert.equal(p.ground, 1)
  assert.equal(p.x, islands[1].x)
})
test('a landing alone does not unlock a seal, walking into the blossom does', () => {
  const p = {}
  reset(p)
  Object.assign(p, { ...islands[1], ground: 1 })
  assert.equal(step(p, 1 / 60, 0, 0), undefined)
  assert.equal(p.stage, 0)
  for (let i = 0; i < 30 && p.stage === 0; i++) step(p, 1 / 60, 1, 0)
  assert.equal(p.stage, 1)
})
test('low return from the tea house climbs before approaching the cliff', () => {
  for (const y of [24, 19, 12, 6]) {
    const p = {}
    reset(p, 3)
    Object.assign(p, { z: -125, ground: -1, y, glide: true, vy: -3.4, auto: true })
    for (let n = 0; n < 1800 && p.auto; n++) {
      step(p, 1 / 120, 0, 0)
      assert.ok(p.y >= 27 || Math.hypot(p.x - 7, p.z + 89) > 11)
    }
    assert.equal(p.ground, 2)
  }
})
test('Space near the lip opens at apex without releasing movement', () => {
  const p = {}
  reset(p)
  p.z = -9
  action(p)
  for (let i = 0; i < 48; i++) step(p, 1 / 120, 0, -1)
  assert.ok(p.glide)
})
test('wrong-way low start at the back of island 2 clears home before crossing', () => {
  const p = {}
  reset(p, 2)
  Object.assign(p, { z: -76, ground: -1, y: 22, glide: true, vy: -3.4, auto: true })
  let lifted = false
  for (let n = 0; n < 1800 && p.auto; n++) {
    assert.notEqual(step(p, 1 / 120, 0, 0), 'rescue')
    lifted ||= p.rescueWind
  }
  assert.ok(lifted)
  assert.equal(p.ground, 3)
  assert.equal(p.stage, 3)
})

test('a guide called too low to reach a jet lifts from the side of any island', () => {
  for (const [home, destinations] of paths.entries()) {
    for (const dest of destinations) {
      const a = islands[home]
      const b = islands[dest]
      const bearing = Math.atan2(b.z - a.z, b.x - a.x)
      for (const angle of [bearing + Math.PI / 2, bearing - Math.PI / 2]) {
        const p = {}
        reset(p, 3, home)
        Object.assign(p, {
          x: a.x + (a.r + 3) * Math.cos(angle),
          z: a.z + (a.r + 3) * Math.sin(angle),
          y: 3,
          vy: -3.4,
          ground: -1,
          glide: true,
          dest,
          auto: true,
        })
        for (let n = 0; n < 1800 && p.auto; n++)
          assert.notEqual(step(p, 1 / 120, 0, 0), 'rescue', home + ' → ' + dest)
        assert.equal(p.ground, dest)
      }
    }
  }
})

function splash(home = 0) {
  const p = { cinematic: true }
  reset(p, 0, home)
  const a = islands[home]
  Object.assign(p, { x: a.x + a.r + 3, y: -14.95, vy: -10, ground: -1, glide: true })
  assert.equal(step(p, 1 / 60, 0, 0), 'splash')
  assert.ok(p.swim && !p.glide)
  return p
}

test('single splash, free swimming past the flight leash, dive and passive return to surface', () => {
  const p = splash(4)
  for (let i = 0; i < 720; i++) assert.equal(step(p, 1 / 60, 1, 0), undefined)
  assert.ok(p.x > islands[4].x + 72)
  assert.ok(Math.abs(p.y + 15.9) < 0.01)
  action(p)
  for (let i = 0; i < 40; i++) step(p, 1 / 60, 0, 0)
  assert.ok(p.y < -18 && p.swim && !p.glide)
  for (let i = 0; i < 120; i++) step(p, 1 / 60, 0, 0)
  assert.ok(Math.abs(p.y + 15.9) < 0.01 && p.dive === 0 && p.splashAge > 12)
})

test('all shores at three frame rates accept held inward input, hang and crest without unlocking a seal', () => {
  for (const hz of [30, 60, 120])
    for (const [home, a] of islands.entries()) {
      const p = splash(home)
      const target = waterTarget(p)
      assert.equal(target.index, home)
      assert.equal(target.dx, -1)
      assert.ok(Math.abs(target.distance - 2.45) < 0.01)
      for (let i = 0; i < hz; i++) step(p, 1 / hz, -1, 0)
      assert.ok(p.climb && !p.swim && p.wall === home)
      const held = p.y
      for (let i = 0; i < hz; i++) step(p, 1 / hz, 0, 0)
      assert.equal(p.y, held)
      let summit = false
      for (let i = 0; i < hz * 10 && !summit; i++) summit = step(p, 1 / hz, -1, 0) === 'summit'
      assert.ok(summit)
      assert.equal(p.stage, 0)
      assert.equal(p.ground, home)
      assert.ok(!p.climb && p.wall === -1 && p.y === a.y && p.x < a.x + a.r)
    }
})

test('wall jump permits glide, and guidance or reset exits swim and climb safely', () => {
  const p = splash(2)
  for (let i = 0; i < 120; i++) step(p, 1 / 60, -1, 0)
  assert.ok(p.climb)
  action(p)
  const start = p.x
  step(p, 1 / 60, 0, 0)
  assert.ok(!p.climb && p.vy > 0 && p.x > start)
  action(p)
  assert.ok(p.glide)
  for (const climbing of [true, false]) {
    const q = splash(1)
    if (climbing) for (let i = 0; i < 60; i++) step(q, 1 / 60, -1, 0)
    q.auto = true
    assert.equal(step(q, 1 / 60, 0, 0), 'rescue')
    assert.ok(!q.auto && !q.climb && !q.swim && q.ground === 1 && q.splashAge === -1)
  }
})

test('cross-island swimming changes the checkpoint only on reaching the summit', () => {
  const p = splash()
  for (let i = 0; i < 240; i++) step(p, 1 / 60, 1, 0)
  assert.equal(p.wall, 4)
  assert.equal(p.home, 0)
  while (p.climb && p.splashAge < 15) step(p, 1 / 60, 1, 0)
  assert.equal(p.home, 4)
  assert.equal(p.dest, 0)
})

function approach() {
  const p = {}
  reset(p)
  Object.assign(p, { x:-1.4, z:-11.8, y:29, glide:true, ground:-1, vy:-3.4, vz:-12 })
  return p
}

test('manual fold, dive, catch an updraft and release steering to land at Dew island', () => {
  for (const hz of [30, 60, 120]) {
    const p = approach()
    action(p)
    for (let n=0; n<hz/2; n++) step(p,1/hz,-.118,-.993)
    assert.ok(p.plunge > .98 && p.vy < -18)
    action(p)
    assert.equal(p.trick, '백합 가속')
    assert.equal(p.trickChain, 1)
    assert.ok(p.vy < 0 && p.vy > -3)
    let peak = 0
    for (let n=0; n<hz*2 && p.z > -38; n++) {
      step(p,1/hz,-.118,-.993)
      peak = Math.max(peak,p.vy)
    }
    assert.equal(p.trick, '바람 타기')
    assert.equal(p.trickChain, 2)
    assert.ok(peak > 16 && p.vz < -15)
    for (let n=0; n<5*hz && p.ground<0; n++) step(p,1/hz,0,0)
    assert.equal(p.ground, 1)
    assert.equal(p.trickChain, 0)
    assert.equal(p.surge, 0)
  }
})

test('a charged side turn retains speed once per fold and is independent for both pilots', () => {
  for (const side of [-1, 1]) {
    const p = approach(), other = approach()
    action(p)
    for (let n=0; n<30; n++) {
      step(p,1/60,0,-1)
      step(other,1/60,0,-1)
    }
    action(p)
    step(p,1/60,side,0)
    step(other,1/60,side,0)
    assert.ok(side*p.vx > 11 && Math.abs(other.vx) < 2)
    assert.equal(Math.sign(p.bank),side)
    assert.equal(other.trickChain,0)
    assert.equal(p.trickChain,3)
    const count = p.trickChain
    for (let n=0;n<30;n++) step(p,1/60,0,-1)
    assert.equal(p.trickChain,count)
    assert.ok(Math.abs(p.bank)<.1)
    p.auto = true
    step(p,1/60,0,0)
    assert.equal(p.trickTime,0)
    assert.equal(p.surge,0)
    assert.equal(p.bank,0)
  }
})

test('ordinary drops, quick folds and passive descent never trigger a manoeuvre', () => {
  for (const [fold, input, frames] of [[false,1,30],[true,1,12],[true,0,30]]) {
    const p = approach()
    if (fold) action(p)
    else p.glide = false
    for (let n=0; n<frames; n++) step(p,1/60,0,-input)
    action(p)
    assert.ok(p.glide && !p.surge && !p.trickChain && !p.plunge)
  }
})
