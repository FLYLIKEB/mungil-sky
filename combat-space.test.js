import test from 'node:test'
import assert from 'node:assert/strict'
import { islands } from './flight.js'
import { height, gap } from './terrain.js'
import { scenerySolids } from './scenery.js'
import { moveBody, shape, battleView } from './combat-space.js'
import { PerspectiveCamera } from 'three'
const home = islands[0]
const body = (x,z,kind = 'player',angle = 0) => shape({x,z,y:height(home,x,z)},kind,angle)
test('charge stops at a person, still inside melee, and glances slide',()=>{
  const p=body(0,0), boar=body(0,-4,'멧돼지')
  moveBody(home,boar,{x:0,z:4},[],[p])
  assert.ok(boar.p.z < -1.5 && boar.p.z > -2.24)
  moveBody(home,boar,{x:2,z:0},[],[p])
  assert.ok(boar.p.x>1.5)
})
test('two predators, two players and a fox retain clearance',()=>{
  const pack=[body(0,0),body(1.2,0),body(-2.6,0,'표범',Math.PI/2),body(-2.6,2,'늑대',Math.PI/2),body(-2,4,'fox')]
  for(let n=0;n<80;n++) for(const [i,b] of pack.entries()) if(i>1)
    moveBody(home,b,{x:b.p.x+.03,z:b.p.z-.04},[],pack.filter(a=>a!==b))
  for(const [i,b] of pack.entries()) for(const a of pack.slice(0,i))
    for(const u of b.nodes) for(const v of a.nodes)
      assert.ok(Math.hypot(b.p.x+u.x-a.p.x-v.x,b.p.z+u.z-a.p.z-v.z)>=a.r+b.r-.005)
})
test('thin wall, narrow alley escape and cliff',()=>{
  scenerySolids.push({x:0,z:0,c:1,s:0,w:.06,d:2,top:34,bottom:29})
  try {
    const b=body(-1,0)
    moveBody(home,b,{x:2,z:0},[],[])
    assert.ok(b.p.x<-.3)
    moveBody(home,b,{x:-.55,z:4},[{x:-1.3,z:0,r:.32,height:2}],[])
    assert.ok(b.p.z>3.9)
    moveBody(home,b,{x:0,z:12},[],[])
    assert.ok(gap(home,b.p.x,b.p.z)<-.25)
  } finally { scenerySolids.pop() }
})
test('slope follows terrain and ignores objects on other levels',()=>{
  const b=body(-16,8,'표범')
  moveBody(home,b,{x:-21,z:11},[],[body(-19,10)])
  assert.equal(b.p.y,height(home,b.p.x,b.p.z))
  assert.ok(b.p.y>home.y)
  const upper=body(0,0); upper.p.y+=5
  const p=body(-2,0)
  moveBody(home,p,{x:2,z:0},[],[upper])
  assert.ok(p.p.x>1.99)
})
test('blocked orbit adjusts only the obstructed viewport',()=>{
  const p={x:0,y:30,z:0,ground:0},f={x:2,z:0,hp:3,active:true}
  const c=new PerspectiveCamera(),other=c.clone()
  c.position.set(0,32,5); other.position.set(0,32,-5)
  const space={view:(i,a,b,eye)=>eye.z<4}
  battleView(c,p,f,space,.04)
  battleView(other,p,f,space,.04)
  assert.ok(c.position.z<4)
  assert.equal(other.position.z,-5)
})

import { combatStep, blocked } from './combat-space.js'
import { fresh, fight, canParry } from './journey.js'
test('rock blocks both a timed parry and a sword stroke until the lane clears',()=>{
  const j=fresh(),f=j.foes[0],p={ground:0,x:0,z:0,y:home.y}
  Object.assign(f,{x:-2,z:0,wind:.2,angle:Math.PI/2,active:true})
  const rock={x:-1,z:0,r:.55,height:1.25}
  combatStep({solids:()=>[rock]},p,null,j,.04)
  assert.ok(blocked(p,f))
  assert.equal(canParry(p,j,f),false)
  const hp=f.hp
  fight(p,j,'slash')
  assert.equal(f.hp,hp)
  rock.z=2
  assert.equal(canParry(p,j,f),true)
  fight(p,j,'slash')
  assert.equal(f.hp,hp-2)
})
test('resting contact has no rebound and is reversible',()=>{
  const p=body(.95,0),rock={x:0,z:0,r:.66,height:1.4}
  for(let i=0;i<60;i++) moveBody(home,p,{x:.89,z:0},[rock],[])
  assert.ok(Math.abs(p.p.x-.95)<.0001)
  moveBody(home,p,{x:1.25,z:0},[rock],[])
  assert.ok(p.p.x>1.24)
})

import { Group } from 'three'
import { createAnimal } from './enemy-skins.js'
import { tick } from './journey.js'
test('a defeated tiger turns, walks away at full scale, then a fresh boar arrives',()=>{
  const p={...islands[1],ground:1,home:1,stage:1},j=fresh(),f=j.foes[1]
  Object.assign(f,{hp:1,x:p.x-2,z:p.z,active:true})
  const parent=new Group(),draw=createAnimal(parent)
  const space={solids:()=>[]}
  combatStep(space,p,null,j,.04)
  draw(0,p,j,f,f.y)
  fight(p,j,'slash')
  const x=f.x,z=f.z
  assert.equal(f.hp,0)
  let fade=false
  for(let k=1;k<=135;k++){
    tick(p,j,.04)
    draw(k*.04,p,j,f,f.y)
    const root=parent.children[0]
    assert.equal(root.scale.x,1)
    if(k===45) assert.ok(Math.hypot(f.x-x,f.z-z)>2)
    if(k<=55)assert.ok(root.visible)
    if(k===56)fade=root.getObjectByName('trunk').children.find(a=>a.isMesh).material.opacity<1
    if(k===70)assert.equal(root.visible,false)
  }
  assert.ok(fade)
  assert.equal(f.type,'멧돼지')
  assert.equal(f.exit,0)
  assert.equal(j.kills,1)
  assert.equal(parent.children[0].visible,true)
  assert.equal(parent.children[0].getObjectByName('trunk').children.find(a=>a.isMesh).material.opacity,1)
})

import { peacefulSpecies } from './journey.js'
test('the peaceful resident cannot duplicate a departing animal',()=>{
  const j=fresh(),f=j.foes[0],p={...islands[0],ground:0,home:0}
  Object.assign(f,{hp:1,x:p.x-2,z:p.z})
  fight(p,j,'slash')
  for(let n=0;n<20;n++) tick(p,j,.05)
  assert.equal(peacefulSpecies(0,f),'')
  for(let n=0;n<35;n++) tick(p,j,.05)
  assert.equal(peacefulSpecies(0,f),'늑대')
})

import { waveSite } from './combat-space.js'
import { places } from './journey.js'
test('a new boar avoids the moved rock, both travellers, fox and a rotated wall',()=>{
  const den=places[1].den, rock={...den,r:.65,height:1.24}
  const people=[{...den,x:den.x+2},{...den,x:den.x-2}], fox={...den,z:den.z+2,island:1}
  scenerySolids.push({...den,z:den.z-2,w:.4,d:.2,c:.8,s:.6,top:den.y+3,bottom:den.y-3})
  try {
    const site=waveSite({solids:()=>[rock]},1,den,'멧돼지',people,fox)
    assert.ok(site)
    for (const o of [rock,...people,fox]) assert.ok(Math.hypot(site.x-o.x,site.z-o.z)>1.36+(o.r|| (o===fox ? .68 : .29)))
    assert.ok(Math.abs((site.x-den.x)*.8-(site.z-den.z+2)*.6)>1.76 || Math.abs((site.x-den.x)*.6+(site.z-den.z+2)*.8)>1.56)
  } finally { scenerySolids.pop() }
})
test('defer a blocked wave, pause away and resume only once without a second reward',()=>{
  const j=fresh(), f=j.foes[1], p={...places[1].den,ground:1,auto:true}
  Object.assign(f,{hp:0,wait:.01})
  const rock={...p,r:12,height:4}
  let tries=0
  const spawn=(i,den,type)=>{tries++;return waveSite({solids:()=>[rock]},i,den,type,[p],null)}
  const step=()=>tick(p,j,.05,null,spawn)
  step()
  assert.equal(f.hp,0)
  assert.equal(peacefulSpecies(1,f),'')
  p.ground=-1
  for(let i=0;i<80;i++) step()
  assert.equal(tries,1)
  p.ground=1
  rock.r=.65
  for(let i=0;i<50;i++) step()
  assert.deepEqual([f.hp,f.wave,f.type,tries,j.kills,j.leaves],[7,1,'멧돼지',2,0,0])
})
