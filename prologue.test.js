import test from 'node:test'
import assert from 'node:assert/strict'
import { canResume } from './prologue.js'

test('only explicitly marked unfinished journeys resume at the bridge', () => {
  const data = { stage: 0, home: 0 }
  assert.ok(!canResume(data))
  const prologue = { version: 1, step: 2, x: 3 }
  assert.ok(canResume({ ...data, prologue }))
  for (const invalid of [{version: 2}, {step: -1}, {step: 5}, {x: -1}, {x: 7}, {x: NaN}])
    assert.ok(!canResume({...data, prologue: {...prologue, ...invalid}}))
  assert.ok(!canResume({stage:3, home:3, prologue}))
})

import {createHero} from './character.js'
import {wakePose} from './prologue.js'

function bottom(group) {
  let low=Infinity
  group.traverseVisible(m=>{
    if(!m.isMesh)return
    const p=m.geometry.attributes.position, e=m.matrixWorld.elements
    for(let i=0;i<p.count;i++)
      low=Math.min(low,e[1]*p.getX(i)+e[5]*p.getY(i)+e[9]*p.getZ(i)+e[13])
  })
  return low
}

test('wake pose keeps the head, shoulder and robe on the slabs and rises without sinking',()=>{
  const hero=createHero(), {head,limbs}=hero.teaRig
  for(const outfit of ['ink','rust','river','ember']){
    hero.setOutfit(outfit)
    for(let frame=0;frame<=20;frame++){
      hero.update(frame/10,.1,'idle')
      wakePose(hero,frame/20,frame/10)
      hero.root.updateMatrixWorld(true)
      const floor=bottom(hero.root)
      assert.ok(floor>-.04&&floor<.02,[outfit,frame,floor].join(' '))
      if(!frame){
        assert.ok(Math.abs(bottom(head))<.03)
        assert.ok(Math.abs(bottom(limbs[1].arm))<.04)
        assert.ok(Math.abs(bottom(limbs[1].leg))<.08)
      }
    }
  }
})
