import test from 'node:test'
import assert from 'node:assert/strict'
import { parseOrders, createCoop } from './coop.js'
import { reset, step, distance, islands, seals } from './flight.js'
import { constrainHall } from './camp.js'
import { places } from './journey.js'

function setup() {
  const p = {}
  reset(p)
  const actions = []
  const c = createCoop(p, { act: (player, action) => actions.push([player, action]) })
  const tick = (count = 1) => {
    for (let i = 0; i < count; i++) {
      c.update(1 / 60, 0, true)
      const { x, z } = c.movement()
      step(p, 1 / 60, x, z)
      c.separate()
    }
  }
  return { c, p, tick, actions }
}
test('single player is default; invalid orders never partially dispatch', () => {
  const { c, actions, tick } = setup()
  assert.equal(c.enabled, false)
  assert.equal(c.run('P1 공격, 지우 알수없는동작'), false)
  tick(90)
  assert.deepEqual(actions, [])
  assert.equal(c.enabled, false)
  assert.equal(c.run('문길 앞으로 50초'), false)
})
test('Korean and numbered actors, durations, pauses, and both players', () => {
  const { c, tick, actions, p } = setup()
  assert.ok(c.run('문길 앞으로 0.3초, P2 오른쪽 0.5초 그리고 둘 다 공격, 지우 채집'))
  assert.equal(c.enabled, true)
  tick(17)
  assert.ok(p.z < -0.8)
  assert.ok(c.p2.x < 1.4)
  tick(33)
  assert.ok(c.p2.x > 3)
  assert.deepEqual(actions, [
    [1, 'attack'],
    [2, 'attack'],
  ])
  c.update(1, 0, false)
  assert.equal(actions.length, 2)
  tick(36)
  assert.equal(actions.at(-1)[1], 'gather')
  assert.deepEqual(
    parseOrders('P1 점프하고 지우가 활공').map((v) => v.who),
    [1, 2],
  )
})
test('companion can independently jump, deploy, move, regroup and save', () => {
  const { c, p, tick } = setup()
  c.run('지우 점프, 지우 활공')
  tick(30)
  assert.ok(c.p2.glide)
  assert.equal(p.ground, 0)
  c.run('지우 모여')
  tick(3)
  assert.equal(c.p2.ground, 0)
  assert.ok(distance(c.p2, p) < 2)
  const snapshot = JSON.parse(JSON.stringify(c.save()))
  c.reset()
  assert.equal(c.enabled, false)
  c.restore(snapshot)
  assert.equal(c.enabled, true)
  assert.equal(c.p2.x, snapshot.x)
  c.restore(null)
  assert.equal(c.enabled, false)
})
test('following uses physical guided flight and stays on the destination island', () => {
  const { c, p, tick } = setup()
  c.run('지우 따라와')
  tick()
  for (const dest of [1, 2, 3, 2, 5, 2, 1, 0, 4, 0]) {
    p.dest = dest
    p.auto = true
    let gliding = false
    for (let i = 0; i < 900; i++) {
      const previous = { ...c.p2 }
      tick()
      assert.ok(
        distance(previous, c.p2) < 0.6,
        'companion must not jump sideways when opening the glider',
      )
      gliding ||= c.p2.glide
      if (p.glide && c.p2.glide) assert.ok(distance(p, c.p2) > 4.36)
      if (p.ground >= 0 && p.ground === c.p2.ground) assert.ok(distance(p, c.p2) >= 1.15)
      if (!p.auto && !c.p2.auto && p.ground === dest && c.p2.ground === dest) break
    }
    assert.equal(p.ground, dest)
    assert.equal(c.p2.ground, dest)
    assert.ok(gliding)
    tick(45)
    assert.ok(distance(c.p2, islands[dest]) < islands[dest].r)
  }
})
test('following resumes from another island without bypassing the flight route', () => {
  const { c, p, tick } = setup()
  reset(p, 3, 3)
  c.restore({ enabled: true, follow: false, ground: 0, home: 0, x: 0, z: 0 })
  c.run('지우 따라와')
  const visited = new Set()
  for (let i = 0; i < 2400; i++) {
    tick()
    visited.add(c.p2.home)
    if (c.p2.ground === 3) break
  }
  assert.deepEqual([...visited], [0, 1, 2, 3])
})

test('player labels without 번, abbreviated forms and time prefixes remain unambiguous', () => {
  const orders = parseOrders(
    '플레이어 1 앞으로, 플레이어 2 오른쪽, 2번 점프, 1번 채집, 2P 공격, P1 회피',
  )
  assert.deepEqual(
    orders.map((o) => o.who),
    [1, 2, 2, 1, 2, 1],
  )
  assert.deepEqual(
    orders.map((o) => o.verb),
    ['move', 'move', 'jump', 'gather', 'attack', 'dodge'],
  )
  assert.equal(orders[0].z, -1)
  assert.equal(orders[1].x, 1)
  assert.deepEqual(
    parseOrders('플레이어2번 왼쪽, 1초 대기, 2초 앞으로').map((o) => o.who),
    [2, 2, 2],
  )
})

test('exact overlaps and edge contacts leave player one and seal state untouched', () => {
  const { c, p } = setup()
  c.run('지우 따라와')
  for (const point of [
    { x: 0, z: 0 },
    { x: 9.96, z: 0 },
    { x: 0, z: -9.99 },
  ]) {
    Object.assign(p, point)
    Object.assign(c.p2, point)
    const before = { ...p }
    c.separate()
    assert.deepEqual(p, before)
    assert.ok(distance(p, c.p2) >= 1.15)
    assert.ok(distance(c.p2, islands[0]) < islands[0].r)
  }
  reset(p, 0, 1)
  Object.assign(p, seals[0])
  reset(c.p2, 3, 1)
  Object.assign(c.p2, seals[0])
  c.separate()
  assert.equal(step(p, 1 / 120, 0, 0), 'seal')
  assert.equal(p.stage, 1)
})
test('separation in a tea hall never moves Jiwoo into benches, guests or a wall', () => {
  for (const style of ['open', 'quiet']) {
    const j = { build: 3, style, finished: true }
    const p = {}
    reset(p, 3)
    const c = createCoop(p, { constrain: (q) => constrainHall(q, j) })
    c.run('지우 따라와')
    for (const [x, z] of [
      [-2, -2],
      [1.97, -2],
      [0, -4.45],
      [2.17, -4.4],
      [-2.15, -4.4],
      [-1, -0.92],
      [0, -0.3],
    ]) {
      Object.assign(p, { x, z: places[3].fire.z + z })
      constrainHall(p, j)
      Object.assign(c.p2, { x: p.x, z: p.z })
      c.separate()
      const before = { ...c.p2 }
      constrainHall(c.p2, j)
      assert.ok(distance(c.p2, before) < 1e-6)
      assert.ok(distance(c.p2, p) >= 1.15)
    }
  }
})
test('P2 movement uses its own orbit and cannot move P1', () => {
  const { p, c } = setup()
  c.run('지우 앞으로 0.5초')
  const before = { ...p }
  for (let n = 0; n < 30; n++) {
    c.update(1 / 60, Math.PI / 2, true)
    c.separate()
  }
  assert.deepEqual(p, before)
  assert.ok(distance(c.p2, p) >= 1.15)
  assert.ok(Math.abs(c.p2.z) < 0.01)
})

test('whole commands reject negatives, mixed actions and malformed timings before enabling P2', () => {
  const { c, tick, actions } = setup()
  for (const text of [
    '지우 앞으로 가지 마',
    '문길 공격하지 마',
    'P2 점프 말고 회피',
    'P2 오른쪽으로 공격',
    '지우 왼쪽 -1초',
    '문길 1.2.3초 전진',
    'P1 1초 공격',
    'P1 다음번에 포옹',
    '문길 앞으로 1초, 지우 춤추고 공격',
    '지우 지우에게 뽀뽀',
    '플레이어 11 점프',
    '문길 0초 이동',
    '문길 왼쪽으로 361도 회전',
    '지우와 문길 싸우지 마',
  ])
    assert.equal(c.run(text), false, text)
  tick()
  assert.equal(c.enabled, false)
  assert.deepEqual(actions, [])
  assert.match(c.result, /해석 실패/)
})

test('affection is a single shared action with a visible result, including named recipients', () => {
  const { c, tick, actions } = setup()
  assert.ok(c.run('문길이 지우를 안아줘, 지우가 문길에게 뽀뽀해줘, 둘 다 포옹'))
  tick(90)
  assert.deepEqual(actions, [
    [1, 'hug'],
    [2, 'kiss'],
    [1, 'hug'],
  ])
  assert.equal(c.enabled, true)
  assert.match(c.result, /포옹/)
  assert.equal(parseOrders('문길과 지우 입맞춤')[0].verb, 'kiss')
})

test('actor selection, turn angles, commands and restrictions are observable', () => {
  assert.equal(parseOrders('앞으로 1초 이동해줘', 2)[0].who, 2)
  assert.deepEqual(
    parseOrders('지우 안내 비행, 백합 펼치기, 백합 접기, 공격, 피해, 상호작용, 채집, 상태').map(
      (v) => v.verb,
    ),
    ['guide', 'glide', 'fold', 'attack', 'dodge', 'interact', 'gather', 'status'],
  )
  const p = {}
  reset(p)
  const turns = []
  let split = false
  const c = createCoop(p, {
    status: () => ({ hp: 6, near: 'fire', split }),
    turn: (n, r) => turns.push([n, r]),
    act: () => '채집 성공',
  })
  const issue = (text) => {
    assert.ok(c.run(text), text)
    c.update(0.016, 0, true)
  }
  issue('P2 왼쪽으로 45도 회전')
  issue('둘 다 오른쪽 회전')
  split = true
  issue('둘 다 뒤로 돌아')
  assert.deepEqual(turns, [
    [2, Math.PI / 4],
    [1, -Math.PI / 2],
    [1, Math.PI],
    [2, Math.PI],
  ])
  issue('문길 상태')
  assert.match(c.result, /문길.*솔재.*30m.*정지.*화로/)
  issue('지우 상호작용')
  assert.match(c.result, /문길 상호작용/)
  issue('지우 활공')
  assert.match(c.result, /공중에서만/)
  issue('문길 채집')
  assert.match(c.result, /채집 성공/)
  issue('지우 점프')
  issue('지우 활공')
  issue('지우 위치')
  assert.match(c.result, /지우.*솔재→이슬터.*활공/)
})

test('Jiwoo swims, dives, climbs, jumps off the wall and returns independently', () => {
  const { p, c, tick } = setup()
  c.run('지우 멈춤')
  tick()
  const q = c.p2
  Object.assign(q, { x: 13, y: -14.95, ground: -1, vy: -9 })
  tick(5)
  assert.ok(q.swim && !q.glide)
  c.run('지우 잠수')
  tick(40)
  assert.ok(q.y < -18)
  c.run('지우 왼쪽으로 수영 3초')
  tick(115)
  assert.ok(q.climb && !q.swim && q.wall === 0)
  c.run('지우 벽 점프')
  tick(2)
  assert.ok(!q.climb && q.vy > 0)
  c.run('지우 복귀')
  tick()
  assert.equal(q.ground, 0)
  assert.equal(p.x, 0)
  assert.equal(p.ground, 0)
})

test('both swimmers climb side-by-side and finish on the same island', () => {
  const { p, c, tick } = setup()
  Object.assign(p, { cinematic: true, x: 13, y: -14.95, ground: -1, vy: -9 })
  tick(5)
  c.run('지우 따라와')
  tick()
  assert.ok(p.swim && c.p2.swim)
  c.run('문길 왼쪽 7.8초')
  for (let i = 0; i < 650; i++) {
    tick()
    if (c.p2.climb && p.climb) assert.ok(distance(p, c.p2) > 1.14)
  }
  assert.equal(p.ground, 0)
  assert.equal(c.p2.ground, 0)
})
