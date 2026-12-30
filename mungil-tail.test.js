import test from 'node:test'
import assert from 'node:assert/strict'
import { Vector3 } from 'three'
import { createHero } from './character.js'
import { createCompanion } from './companion.js'
import { createMungilTail } from './mungil-tail.js'

test('only Mungil has a brush and it clears the floor through pose changes', () => {
  const hero = createHero()
  const move = createMungilTail(hero)
  const tail = hero.root.getObjectByName('문길 꼬리')
  assert.equal(tail.parent, hero.teaRig.torso)
  assert.equal(createCompanion().root.getObjectByName(tail.name), undefined)
  const pos = tail.geometry.attributes.position
  const point = new Vector3()
  let t = 0
  for (const state of ['run','dive','glide','idle','dodge','hurt','slash','tea','pet','idle']) {
    for (let i = 0; i < 36; i++) {
      const tea = state === 'tea', pet = state === 'pet'
      const air = state === 'dive' || state === 'glide'
      hero.root.rotation.y = Math.sin(t * 3) * Math.PI
      hero.update(t += 1/60, 1/60, tea || pet ? 'idle' : state, { dodge: .42*(1-i/36), slash: .38*(1-i/36) })
      if (pet || tea) {
        hero.teaRig.pivot.position.y = pet ? .47 : .83
        hero.teaRig.torso.rotation.set(pet ? .6 : .105, 0, 0)
      }
      move(t, 1/60, {vx: state === 'run' ? 7 : 0, vz: 0, ground: air ? -1 : 0, glide: state === 'glide'}, tea, pet)
      tail.updateWorldMatrix(true, false)
      for (let k = 0; k < pos.count; k++) {
        point.fromBufferAttribute(pos, k).applyMatrix4(tail.matrixWorld)
        assert.ok(point.y > (tea ? .55 : 0), state)
      }
      if ((pet || tea) && i === 35) assert.ok(pos.getX(pos.count - 1) > .44)
    }
  }
})
