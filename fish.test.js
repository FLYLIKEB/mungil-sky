import test from 'node:test'
import assert from 'node:assert/strict'
import { mood } from './fish.js'

test('fish gather to a still figure, scatter from a running one, circle a hand', () => {
  assert.equal(mood(2, 0, 0, false), 'gather')
  assert.equal(mood(2, 9, 0, false), 'startle')
  assert.equal(mood(8, 9, 0, false), 'idle')
  assert.equal(mood(1, 0, 0, true), 'hand')
  assert.equal(mood(1, 0, 1, true), 'flee')
})
