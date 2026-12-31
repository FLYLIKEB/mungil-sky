import test from 'node:test'
import assert from 'node:assert/strict'
import { Scene, PerspectiveCamera } from 'three'
import { createWorld } from './world.js'
import { createFoxSpace, frameFox } from './fox-space.js'
import { islands, distance } from './flight.js'
import { createTour } from './autoplay.js'
import { fresh } from './journey.js'

const world = createWorld(new Scene(), islands)
const zones = islands.map(a => ({rock: {x: a.x-1.93, z: a.z-0.44}}))
const space = createFoxSpace(world, () => zones)
const player = (ground, x, z) => ({ground, x, y:islands[ground].y, z, vx:0, vz:0})

test('generated cliff peaks, pine, rolling boulder, tea house and rim block poses', () => {
  assert.ok(world.outcrops[1].some(o => o.height > 1.8 && distance(o, {x:1.51,z:-46.82})<0.01))
  for (const [p,fox] of [
    [player(1,2.1,-46.8),player(1,0.7,-46.8)],
    [player(3,-9.29,-134.05),player(3,-7.91,-134.1)],
    [player(0,-7.8,-3.2),player(0,-6,-3.2)],
    [player(0,-2.98,-0.44),player(0,-0.9,-0.44)],
    [player(3,3.4,-146),player(3,1.5,-146)],
    [player(0,0,9.6),player(0,0,8.3)],
  ]) for (const action of ['back','belly','play']) assert.equal(space.pose(p,fox,action),null)
})

test('contact and approach routes stay clear for a full orbit and both camera blends', () => {
  for (const [p,fox] of [
    [player(0,0,0),player(0,-0.48,-1.23)],
    [player(0,-5.8,-3.2),player(0,-4.55,-3.2)],
    [player(1,-0.45,-46.8),player(1,-1.75,-46.8)],
    [player(3,3.98,-146),player(3,5.28,-146)],
    [player(0,0,-8.85),player(0,0,-7.52)],
  ]) for (const kind of ['back','belly','play']) {
    const pose = space.pose(p,fox,kind)
    assert.ok(pose, JSON.stringify({p,fox,kind}))
    const end = {...pose.base,y:p.y+0.015}
    assert.ok(space.clear(p.ground,p,end) && space.clear(p.ground,fox,end))
    for (const aspect of [0.46,1.6]) {
      const camera = new PerspectiveCamera(52,aspect)
      for (let i=0;i<16;i++) for(const blend of [0.03,0.3,0.6,1,0.6,0.3,0.03]){
        camera.position.set(p.x,p.y+2.4,p.z+5)
        frameFox(camera,space,p,end,kind,i*Math.PI/8,blend)
        assert.ok(space.view(p.ground,{...p,y:p.y+0.75},{...end,y:end.y+(kind==='belly'?0.31:0.43)},camera.position))
      }
    }
  }
})

test('a blocked route detours, and an impossible automatic encounter times out', () => {
  const p=player(0,-3.2,-0.44), fox=player(0,-0.65,-0.44)
  const via=space.waypoint(0,fox,p)
  assert.ok(via && space.clear(0,fox,via) && space.clear(0,via,p))
  const j=Object.assign(fresh(),{kills:1,cups:1,finished:true})
  j.foes[0].hp=0
  const tour=createTour(()=>{},world.trees,{space,spot:()=>({...fox,island:0,tamed:true}),hint:()=>false})
  tour.toggle(p,true)
  for(let n=0;n<300;n++) tour.update(0.1,p,j,'play')
  assert.doesNotMatch(tour.label,/여우|배 쓰다듬기/)
})
