import test from 'node:test'
import assert from 'node:assert/strict'
import { reset, paths, step } from './flight.js'
import { teas, fresh, choose, serve, near, gather, tick, fight, places } from './journey.js'

test('all ten directions work after the short course', () => {
  for (const [i, options] of paths.entries())
    for (const dest of options) {
      const p = {}
      reset(p, 3, i)
      p.dest = dest
      p.auto = true
      for (let k = 0; k < 1800 && p.auto; k++) assert.notEqual(step(p, 1 / 120, 0, 0), 'rescue')
      assert.equal(p.ground, dest)
    }
})
test('ingredients regrow and cancelling a boil cannot consume supplies', () => {
  const p = {},
    j = fresh()
  reset(p)
  j.phase = 'choose'
  assert.match(choose(j, 'green'), /부족/)
  j.phase = ''
  Object.assign(p, places[0].spring)
  assert.equal(near(p, j), 'pick')
  gather(p, j)
  assert.equal(near(p, j), 'growing')
  j.phase = 'choose'
  choose(j, 'green')
  tick(p, j, 10)
  assert.equal(j.water, 1)
  assert.equal(near(p, j), 'pick')
  j.phase = ''
  gather(p, j)
  assert.equal(j.leaves, 2)
})
test('all tea families and matcha consume a single portion only on drinking', () => {
  for (const [tea, [, temp, seconds]] of Object.entries(teas)) {
    const j = fresh()
    Object.assign(j, { leaves: 1, water: 1, hp: 2, phase: 'choose', build: 3 })
    choose(j, tea)
    j.heat = temp
    serve(j, 3)
    if (tea === 'matcha') {
      for (let i = 0; i < 7; i++) serve(j, 3)
    } else {
      j.clock = seconds
      serve(j, 3)
      serve(j, 3)
    }
    assert.equal(j.phase, 'sip')
    assert.equal(j.water, 1)
    serve(j, 3)
    assert.equal(j.leaves, 0)
    assert.ok(j.finished)
    assert.ok(j.clear || j.roast || j.strong || j.bright || j.armor || j.hp > 2)
  }
})
test('roasted tea extends parry and defeat recovers at last landing', () => {
  const j = fresh(),
    p = {}
  reset(p)
  Object.assign(p, places[0].den)
  const f = j.foes[0]
  f.wind = 0.6
  j.roast = 30
  assert.match(fight(p, j, 'slash'), /받아치기/)
  assert.equal(f.hp, 1)
  tick(p, j, 1)
  f.wind = 0.002
  j.hp = 2
  assert.match(tick(p, j, 0.03), /회복/)
  assert.equal(j.hp, 6)
  assert.equal(p.x, 0)
})

import { conversation } from './story.js'
import { constrainHall } from './camp.js'
test('a second pot unlocks the stranger’s name only after the first meeting', () => {
  const j = { ...fresh(), finished: true, style: 'open', build: 3 }
  assert.doesNotMatch(JSON.stringify(conversation(j)), /센리큐/)
  assert.doesNotMatch(JSON.stringify(conversation(j)), /센리큐/)
  j.sharedTea = true
  assert.match(JSON.stringify(conversation(j)), /센리큐/)
  assert.equal(j.introduced, true)
  const p = { ...places[3].fire, ground: 3, x: -1.08, vz: -9 }
  for (let n = 0; n < 120; n++) {
    p.z -= 0.07
    constrainHall(p, j)
  }
  assert.equal(near(p, j), 'guest')
  assert.ok(p.z > -145)
})
test('a dive reaches the sea before the splash', () => {
  const p = { cinematic: true }
  reset(p)
  for (let n = 0; n < 900; n++) if (step(p, 1 / 120, 0, 1) === 'splash') break
  assert.ok(p.y <= -15)
})
