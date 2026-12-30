import test from 'node:test'
import assert from 'node:assert/strict'
import { createTour } from './autoplay.js'
import { islands, reset, step } from './flight.js'
import { fresh, near, gather, teas, choose, serve } from './journey.js'
import { questTalk } from './quests.js'

// Post-ending journey with a clear route. Instant dialogue and tea inputs
// keep the test focused on scheduling; movement uses the game's fixed substeps.
function trip(hz, start) {
  const p = { cinematic: true }
  reset(p, 3, start)
  const j = Object.assign(fresh(), {
    finished: true,
    build: 3,
    introduced: true,
    cups: 4,
    felled: [1],
    kills: 1,
    questDone: { 0: true, 1: true },
  })
  for (const f of j.foes) f.hp = 0
  const events = [],
    landings = []
  const tour = createTour((id) => {
    if (id === 'guide') {
      p.auto = !p.auto
      return
    }
    if (id === 'use') {
      const kind = near(p, j)
      events.push([p.home, kind])
      if (kind === 'pick') gather(p, j)
      else if (kind === 'witness') (j.memories ||= {})[p.home] = true
      else if (kind === 'villager') questTalk(p.home, j, p)
      else if (kind === 'fire') j.phase = 'choose'
      else assert.fail('unexpected action ' + kind)
      return
    }
    assert.ok(teas[id], 'unexpected button ' + id)
    assert.equal(choose(j, id), '')
    j.heat = teas[id][1]
    for (let n = 0; n < 10 && j.phase; n++) serve(j, p.home)
    assert.equal(j.phase, '')
  }, [])
  tour.toggle(p, true)
  const dt = 1 / hz
  function frame(override) {
    const move = override || tour.update(dt, p, j, 'play')
    j.regrow = j.regrow.map((time) => Math.max(0, time - dt))
    for (let time = dt; time > 1e-8; time -= 1 / 120) {
      const from = p.ground
      step(p, Math.min(1 / 120, time), move?.x || 0, move?.z || 0)
      if (from < 0 && p.ground >= 0) landings.push(p.ground)
    }
  }
  function until(condition, seconds, override) {
    for (let i = 0; i < hz * seconds && !condition(); i++) frame(override)
    assert.ok(condition(), JSON.stringify({ p, task: tour.label, landings, events }))
  }
  return { p, j, tour, events, landings, until }
}

for (const auto of [false, true]) {
  test('return from the updraft retains the scheduled island, guide ' + (auto ? 'on' : 'off'), () => {
    const { p, j, tour, events, landings, until } = trip(60, 4)
    until(() => p.boost && p.vy > 8, 20)
    assert.equal(j.cups, 5)
    assert.equal(tour.itinerary().pending.to, 0)
    // Reverse the glide over the herbal island, then let gravity settle us on it.
    p.auto = false
    until(() => p.x >= islands[4].x - 1, 5, { x: 1 })
    until(() => p.ground === 4, 10, {})
    p.auto = auto
    until(() => tour.itinerary().flights.length === 1, 20)
    assert.deepEqual(landings, [4, 0])
    assert.deepEqual(
      events.filter(([i]) => i === 4),
      [
        [4, 'villager'],
        [4, 'pick'],
        [4, 'fire'],
      ],
    )
    const [leg] = tour.itinerary().flights
    assert.deepEqual([leg.from, leg.to, leg.landed, leg.retries], [4, 0, 0, auto ? 0 : 1])
    assert.equal(j.cups, 5)
    until(() => !!j.questDone[4], 25)
    assert.deepEqual(landings, [4, 0, 4])
    assert.equal(j.cups, 6)
  })
}

for (const hz of [15, 30, 60, 120]) {
  test('both side trips, tea quests and two further circuits at ' + hz + ' Hz', () => {
    const { p, j, tour, events, landings, until } = trip(hz, 3)
    const loop = [2, 5, 2, 1, 0, 4, 0, 1, 2, 3]
    const expected = [...loop.slice(0, 7), 4, 0, 1, 2, 3, ...loop, ...loop]
    until(() => landings.length === expected.length && !tour.itinerary().pending, 400)
    assert.deepEqual(landings, expected)
    assert.equal(j.cups, 7)
    assert.deepEqual(
      events.filter(([, k]) => k === 'witness').map(([i]) => i),
      [5, 1, 4],
    )
    assert.ok(j.questDone[2] && j.questDone[4])
    assert.deepEqual(
      events.filter(([, k]) => k === 'fire').map(([i]) => i),
      [2, 4, 0],
    )
    assert.equal(tour.itinerary().flights.length, 24)
    assert.ok(tour.itinerary().flights.every((leg) => leg.landed === leg.to && leg.from !== leg.to))
    tour.toggle(p, false)
    assert.equal(tour.running, false)
    assert.equal(p.auto, false)
    assert.deepEqual(tour.itinerary(), { pending: null, flights: [] })
  })
}
