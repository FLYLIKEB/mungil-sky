import test from 'node:test'
import assert from 'node:assert/strict'
import { Scene, Group } from 'three'
import { createWorld } from './world.js'
import { createFoxSpace } from './fox-space.js'
import { islands, distance } from './flight.js'
import { fresh, near } from './journey.js'
import { springFlight } from './spring-flight.js'

const world=createWorld(new Scene(),islands)
const zones=islands.map(a=>({rock:{x:a.x-1.93,z:a.z-.44}}))
const space=createFoxSpace(world,()=>zones)
function setup(){
  const a={root:new Group(),body:new Group(),head:new Group(),wings:[new Group(),new Group()],cooldown:1.8}
  a.root.position.set(-1.136,30,.568)
  return [a,{x:0,z:0,ground:0},fresh(),space]
}

test('one flight ends at a walkable spring facing the player without a reward or save mutation',()=>{
  const args=setup(),[a,p,j]=args, saved=structuredClone(j)
  const fly=springFlight(...args)
  let active=true
  for(let k=0;k<110 && active;k++){
    active=fly(k/60,1/60)
    const pos=a.root.position
    assert.ok(space.safe(0,pos) && distance(pos,j.foes[0])>3.35)
    if(k===38) assert.ok(a.lift>1.5)
    if(k===41) assert.ok(a.head.rotation.z>.28 && a.lift>1.5)
    if(k===60) assert.ok(pos.z>-.7 && a.lift>1.65)
    if(k===87) assert.ok(a.lift>1)
  }
  assert.equal(active,false)
  const pos=a.root.position
  assert.equal(near({ground:0,x:pos.x,z:pos.z},j),'pick')
  assert.ok(space.clear(0,p,pos))
  assert.ok(Math.cos(a.root.rotation.y-Math.atan2(-pos.x,-pos.z))>.99)
  assert.deepEqual(j,saved)
  assert.deepEqual(p,{x:0,z:0,ground:0})
})
test('no flight into rock, cliff, depleted spring, occupied bank or hostile wolf',()=>{
  for(const block of [
    ([a])=>a.cooldown=0, ([a])=>a.alarm=1, ([,p])=>p.ground=3,
    ([,p])=>p.auto=true, ([,,j])=>j.regrow[0]=2, ([,,j])=>j.foes[0].wind=.1,
    ([,,j])=>j.foes[0].active=true, ([,,j])=>Object.assign(j.foes[0],{x:1,z:-3}),
    args=>args[3]={...space,safe:()=>false},args=>args[3]={...space,clear:()=>false},
    ([,p])=>Object.assign(p,{x:1,z:-2}),
  ]){
    const args=setup()
    block(args)
    assert.equal(springFlight(...args),null)
  }
})
test('departure, travel, collection or combat immediately releases the bird',()=>{
  for(const stop of [([,p])=>p.z=1,([,p])=>p.auto=true,([,,j])=>j.harvest=1,([,,j])=>j.foes[0].active=true]){
    const args=setup(), fly=springFlight(...args)
    assert.ok(fly(0,.05))
    stop(args)
    assert.equal(fly(.05,.05),false)
  }
})
