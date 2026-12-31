import test from 'node:test'
import assert from 'node:assert/strict'
import * as T from 'three'
import { islands, paths, reset, step, distance } from './flight.js'
import { addScenery } from './scenery.js'
import { addTerrain, routes, radius, height, gap } from './terrain.js'

addScenery(new T.Scene(), islands)

test('harbours remain level, ridges and coves never overlap neighbouring coasts', () => {
  for (const a of islands) {
    let area=0
    for (let i=0;i<720;i++) {
      const t = i*Math.PI/360, r = radius(a,t)
      assert.ok(r >= a.r)
      area += Math.PI*r*r/720
      assert.equal(height(a,a.x+a.r*Math.cos(t),a.z+a.r*Math.sin(t)),a.y)
      for (const b of islands) if (b!==a) {
        assert.ok(gap(b,a.x+r*Math.cos(t),a.z+r*Math.sin(t))>1.5)
      }
    }
    assert.ok(area > 2.5*Math.PI*a.r*a.r)
  }
})

test('each trail has clearance, a walkable grade and a level landing', () => {
  for (const a of islands) {
    for (const path of routes(a)) {
      let length=0
      for (let i=1; i<path.length; i++) {
        const p=path[i], q=path[i-1], d=distance(p,q)
        length+=d
        assert.ok(gap(a,p.x,p.z)<-1.5)
        assert.ok(Math.abs(height(a,p.x,p.z)-height(a,q.x,q.z)) < .64*d)
      }
      assert.ok(length>18)
      const {x,z}=path.at(-1)
      for(const k of [-1,1])assert.equal(height(a,x+k,z),height(a,x,z))
    }
  }
})

test('rendered surface follows the ground under all three trails', () => {
  const scene = new T.Scene()
  addTerrain(scene,islands)
  const ray = new T.Raycaster(new T.Vector3(),new T.Vector3(0,-1,0))
  for (const [i,a] of islands.entries()) {
    for (const path of routes(a)) for (let k=0;k<path.length;k+=5) {
      const {x,z} = path[k]
      ray.ray.origin.set(x,70,z)
      const hit = ray.intersectObject(scene.children[i])[0]
      assert.ok(hit && Math.abs(hit.point.y-height(a,x,z))<.08)
    }
  }
})

test('guided departures from both pads and the connecting pass clear real scenery', () => {
  for (const [home,a] of islands.entries()) for (const dest of paths[home]) {
    const [ridge,shelf,pass] = routes(a)
    for (const start of [ridge.at(-1),shelf.at(-1),pass[Math.floor(pass.length/2)]]) {
      const p={}
      reset(p,3,home)
      Object.assign(p,start,{dest,auto:true})
      p.y=height(a,p.x,p.z)
      for(let k=0;k<25*60&&p.auto;k++) {
        assert.notEqual(step(p,1/60,0,0),'rescue')
      }
      assert.equal(p.ground,dest,home+' → '+dest+' at '+p.x+', '+p.z)
    }
  }
})

test('a companion saved on the old turf or a new summit restores above solid ground', async () => {
  const {createCoop} = await import('./coop.js')
  const p = {}
  reset(p)
  const coop = createCoop(p,{})
  for (const [i,a] of islands.entries()) {
    reset(p,3,i)
    for (const q of [{x:a.x+a.r-.5,z:a.z}, routes(a)[0].at(-1)]) {
      coop.restore({enabled:true,follow:false,home:i,ground:i,x:q.x,z:q.z})
      assert.equal(coop.p2.ground,i)
      assert.ok(distance(coop.p2,q)<.01)
      assert.equal(coop.p2.y,height(a,q.x,q.z))
    }
    coop.restore({enabled:true,follow:false,home:i,ground:i,x:a.x+100,z:a.z})
    assert.ok(gap(a,coop.p2.x,coop.p2.z)<-.1)
    assert.equal(coop.p2.y,height(a,coop.p2.x,coop.p2.z))
  }
})

test('tidal flats support wading and inward movement leads to a physical climb', async () => {
  const {beachFloor} = await import('./beaches.js')
  let count=0
  for (const [i,a] of islands.entries()) {
    for(let k=0;k<360;k++){
      const t=k*Math.PI/180, r=radius(a,t)+1.25
      const dx=Math.cos(t), dz=Math.sin(t), x=a.x+dx*r, z=a.z+dz*r
      const floor = beachFloor(a,x,z)
      if(floor < -15.1) continue
      const p = {cinematic:true}
      reset(p,3,i)
      Object.assign(p,{x,z,y:-15.9,ground:-1,swim:true})
      step(p,1/60,0,0)
      assert.ok(p.y >= floor-.01)
      for(let n=0;n<700 && p.ground<0;n++) step(p,1/60,-dx,-dz)
      assert.equal(p.ground,i)
      assert.equal(p.y,height(a,p.x,p.z))
      count++
      break
    }
  }
  assert.equal(count,islands.length)
})
