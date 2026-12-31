import test from 'node:test'
import assert from 'node:assert/strict'
import { reset } from './flight.js'
import { fresh, fight, tick, parryWindow } from './journey.js'

function duel() {
  const p = {},
    j = fresh()
  reset(p, 1)
  const f = j.foes[1]
  p.x = f.x + 1.9
  p.z = f.z
  f.active = true
  f.angle = Math.PI / 2
  return { p, j, f }
}

test('이슬터 경계가 연속 약공을 막고 강공에 깨진다', () => {
  const { p, j, f } = duel()
  fight(p, j, 'slash')
  assert.equal(f.hp, 6)
  assert.ok(f.block > 0)
  tick(p, j, 0.43)
  assert.match(fight(p, j, 'slash'), /경계/)
  assert.equal(f.hp, 6)
  tick(p, j, 0.43)
  assert.match(fight(p, j, 'heavy'), /균형 무너짐/)
  assert.equal(f.block, 0)
  assert.equal(f.hp, 4)
  assert.ok(f.broken > j.rest)
})

test('붉은 예고에 베면 피해만 주고 금빛 경계에서 받아치면 적 공격을 취소한다', () => {
  const { p, j, f } = duel()
  f.wind = parryWindow(j) + 0.01
  assert.match(fight(p, j, 'slash'), /베기/)
  assert.equal(f.hp, 6)
  assert.ok(f.wind > 0)
  tick(p, j, 0.01)
  assert.match(fight(p, j, 'slash'), /받아치기/)
  assert.equal(f.hp, 4)
  assert.equal(f.wind, 0)
  assert.ok(j.counter > 0)
  assert.equal(j.hp, 6)
})

test('청차는 붉은 예고의 일부를 금빛 반격 시간으로 바꾼다', () => {
  for (const roast of [0, 60]) {
    const { p, j, f } = duel()
    j.roast = roast
    f.wind = 0.6
    fight(p, j, 'heavy')
    assert.equal(f.hp, roast ? 5 : 7)
    assert.equal(f.wind, roast ? 0 : 0.6)
  }
})

test('마지막 순간 회피와 피격, 차 보호가 각각 다르게 적용된다', () => {
  for (const mode of ['dodge', 'hit', 'armor']) {
    const { p, j, f } = duel()
    f.wind = 0.001
    if (mode === 'dodge') {
      fight(p, j, 'dodge')
      assert.ok(Math.hypot(p.vx, p.vz) > 0)
    }
    if (mode === 'armor') j.armor = 1
    const result = tick(p, j, 1 / 60)
    assert.match(result, { dodge: /피했다/, hit: /피격/, armor: /막았다/ }[mode])
    assert.equal(j.hp, mode === 'hit' ? 4 : 6)
    assert.equal(j.armor, 0)
    assert.equal(f.broken > 0, mode === 'dodge')
  }
})

test('처치 보상은 한 번만 주고 다음 동물가 등장한다', () => {
  const { p, j, f } = duel()
  f.hp = 2
  f.broken = 1
  assert.match(fight(p, j, 'slash'), /물러남/)
  tick(p, j, 0.5)
  fight(p, j, 'slash')
  assert.deepEqual([j.kills, j.leaves, f.hp], [1, 2, 0])
  for (let i = 0; i < 280; i++) tick(p, j, 1 / 60)
  assert.equal(f.type, '멧돼지')
  assert.ok(f.hp > 0)
  assert.deepEqual([j.kills, j.leaves], [1, 2])
})

test('표범의 예고선 안이라도 검이 닿기 전이나 옆으로 피하면 반격 적중 불가', () => {
  const { p, j, f } = duel()
  Object.assign(f, { type: '표범', wind: 0.36, style: 'rush', charge: 1.9, reach: 3.65 })
  p.x = f.x + 3.23
  assert.match(fight(p, j, 'slash'), /멀어요/)
  assert.equal(f.hp, 7)
  assert.equal(j.impact, 0)
  p.x = f.x + 1.25
  p.z = f.z + 1.25
  assert.match(fight(p, j, 'slash'), /밖/)
  assert.equal(f.hp, 7)
  p.x = f.x + 3.23
  p.z = f.z
  for (let i = 0; i < 18; i++) tick(p, j, 1 / 60)
  assert.ok(Math.hypot(p.x - f.x, p.z - f.z) < 2.24)
  assert.match(fight(p, j, 'slash'), /받아치기/)
  assert.equal(f.hp, 5)
})
test('곰은 거리를 두면 공격하지 않고 표범은 멀리서도 먼저 접근한다', () => {
  for (const [type, active] of [
    ['반달가슴곰', false],
    ['표범', true],
  ]) {
    const { p, j, f } = duel()
    Object.assign(f, { type, active: false })
    p.x = f.x + 3.35
    p.z = f.z
    tick(p, j, 0.01)
    assert.equal(f.active, active)
  }
})
