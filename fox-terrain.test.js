import { Scene } from 'three'
import test from 'node:test'
import assert from 'node:assert/strict'
import { createWorld } from './world.js'
import { createFoxSpace } from './fox-space.js'
import { createWildlife } from './wildlife.js'
import { addScenery } from './scenery.js'
import { distance,islands } from './flight.js'
import { height, routes } from './terrain.js'
import { fresh, places } from './journey.js'

const scene = new Scene()
const world = createWorld(scene,islands)
addScenery(scene,islands)
const animals = createWildlife(scene)
const zones = islands.map((a,i)=>({rock:{x:a.x-1.93,z:a.z+(i===4?2.4:-.44)}}))
const space = animals.space = createFoxSpace(world,()=>zones)
let t=0
for (const i of [2,5]) test('a tame fox follows the mountain path at island '+i,()=>{
  const j = Object.assign(fresh(),{pet:{trust:3,tamed:true,owner:1}})
  const a=islands[i], p={...a,ground:i,vx:0,vz:0}
  const tick=()=>animals(t+=1/30,p,null,j)
  for(let n=0;n<75;n++)tick()
  for (const point of routes(a)[0]) {
    const steps=Math.ceil(distance(p,point)/.21)
    for(let n=steps;n>0;n--){
      p.x+=(point.x-p.x)/n
      p.z+=(point.z-p.z)/n
      p.y=height(a,p.x,p.z)
      tick()
    }
    const fox=animals.spot(j)
    assert.ok(Math.abs(fox.y-height(a,fox.x,fox.z)-.015)<.01)
    assert.ok(distance(p,fox)<8,JSON.stringify({p,fox}))
  }
  for(let n=0;n<90;n++)tick()
  const fox=animals.spot(j)
  assert.ok(distance(fox,p)<2,JSON.stringify({p,fox}))
  assert.ok(space.pose(p,fox,'back'))
})

test('a companion waits clear of the tea camera and resumes following after the cut',()=>{
  for (const [i,{fire}] of places.entries()) {
    const j = Object.assign(fresh(),{pet:{trust:3,tamed:true,owner:1}})
    const p={...fire,x:fire.x+.8,z:fire.z+.4,ground:i,vx:0,vz:0}
    const tick=()=>animals(t+=1/30,p,null,j)
    for(let n=0;n<60;n++)tick()
    const root=scene.userData.wildAnimals[0].root
    root.position.set(fire.x+.5,fire.y,fire.z+1.01)
    let seat
    for(const phase of ['choose','heat','whisk','sip','steep','pour']){
      j.phase=phase
      tick()
      const fox=animals.spot(j)
      assert.ok(root.visible && space.safe(i,fox))
      assert.ok(fox.x<fire.x-1.5 || (fox.x>fire.x+2 && fox.z<fire.z-.9))
      if(seat)assert.equal(distance(seat,fox),0)
      seat=fox
    }
    j.phase=''
    p.x=fire.x-.4
    p.z=fire.z+3.8
    for(let n=0;n<120;n++)tick()
    assert.ok(distance(animals.spot(j),p)<2,'island '+i)
  }
})
