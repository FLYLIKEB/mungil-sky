import test from 'node:test'
import assert from 'node:assert/strict'
import { Vector3 } from 'three'
import { createHero } from './character.js'
import { createCompanion } from './companion.js'

function pitch(part) {
  const forward = part.getWorldDirection(new Vector3())
  return Math.atan2(-forward.y, Math.hypot(forward.x, forward.z))
}

for (const create of [createHero, createCompanion]) {
  test(create.name + ' follows the torso through falls, flower turns and swimming', () => {
    const actor = create()
    const { head, torso, pivot, sheath } = actor.teaRig
    assert.equal(head.parent, torso)
    assert.equal(torso.parent, pivot)
    let t = 0
    function move(state, data = {}) {
      for (let i = 0; i < 45; i++) {
        const previous = pitch(head)
        actor.update(t += 1/60, 1/60, state, data)
        assert.ok(Math.abs(pitch(head) - previous) < .29, state + ' sudden head turn')
      }
      const body = pitch(torso), gaze = pitch(head)
      assert.ok(gaze > body * .46 && gaze < body, [state, body, gaze].join(' '))
    }
    move('dive')
    const flower = actor.root.children.find(child => child.position.y === 2.14)
    actor.update(t += 1/60, 1/60, 'glide')
    assert.ok(flower.visible)
    const grip = () => pivot.worldToLocal(flower.localToWorld(new Vector3(.453, -.49, .023)))
    const opening = grip()
    move('glide')
    assert.ok(opening.distanceTo(grip()) < .05)
    move('dive')
    assert.equal(flower.visible, false)
    move('glide')
    actor.update(t, 1/60, 'idle')
    assert.equal(pivot.rotation.x, 0)
    assert.ok(Math.abs(pitch(head)) < .12)
    move('dive', { swim: true, speed: 4 })
    assert.equal(sheath.visible, false)
    move('dive', { swim: true, speed: 4, diveDepth: 2 })
    move('dive', { swim: true, speed: 0, diveDepth: 2 })
    move('dive', { swim: true, speed: 0 })
    actor.update(t, 1/60, 'run')
    assert.equal(pivot.rotation.x, .12)
    assert.equal(sheath.visible, true)
  })
}

test('pose blending uses elapsed time across repeated fold and reopen', () => {
  function sample(fps) {
    const actor = createHero()
    const { pivot, head } = actor.teaRig
    let t = 0
    return ['dive','glide','dive','glide'].flatMap(state => {
      for (let i = 0; i < fps/10; i++) actor.update(t += 1/fps, 1/fps, state)
      return [pivot.rotation.x, head.rotation.x]
    })
  }
  const reference = sample(30)
  for (const fps of [10, 60, 120]) {
    sample(fps).forEach((angle, i) => assert.ok(Math.abs(angle - reference[i]) < 1e-8))
  }
})
