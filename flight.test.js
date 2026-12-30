import test from 'node:test'
import assert from 'node:assert/strict'
import { reset, step, action, islands } from './flight.js'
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
