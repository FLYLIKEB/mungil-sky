import test from 'node:test'
import assert from 'node:assert/strict'
import { Scene } from 'three'
import { homes, islands, reset, action, step, distance } from './flight.js'
import { inside, visitAim } from './homes.js'
import { fresh, near, places } from './journey.js'
import { addScenery, sceneryPlots, resolveScenery } from './scenery.js'
import { createCoop } from './coop.js'

const scene = new Scene()
addScenery(scene,islands)
const j=fresh()
for (const site of Object.values(homes)) {
  const {i,kind}=site
  test(kind+' uses its existing plot and has a continuous round trip',()=>{
    assert.equal(sceneryPlots.filter(b=>distance(b,site)<.01).length,1)
    if(site.room) assert.ok(scene.getObjectByName(site.title))
    const p={}
    reset(p,3,i)
    for(const enter of [true,false]) {
      for(let k=0;k<1200;k++){
        const aim=visitAim(site,p,enter), d=Math.max(1.8,distance(p,aim))
        step(p,1/120,(aim.x-p.x)/d,(aim.z-p.z)/d)
        assert.equal(p.ground,i)
        if(enter?near(p,j)===site.role:distance(p,islands[i])<islands[i].r) break
      }
      if(enter){
        assert.equal(near(p,j),site.role)
        assert.equal(inside(site,p),site.room)
        assert.ok(distance(p,places[i][site.role==='villager'?'resident':'witness'])<1.88)
      } else assert.ok(distance(p,islands[i])<islands[i].r)
    }
  })
  if(!site.room)continue
  test(kind+' rejects through-wall dialogue, wrong floors and blocked entry',()=>{
    const p={vx:0,vz:0,ground:i,y:site.y,...site.at(0,-2.5)}
    assert.equal(near(p,j),'')
    Object.assign(p,site.at(0,.32),{y:site.y+3})
    assert.equal(near(p,j),'')
    Object.assign(p,site.at(1.5,2.3),{y:site.y})
    resolveScenery(p)
    assert.ok(site.local(p).v>2.48)
    Object.assign(p,site.at(0,.32))
    action(p)
    assert.equal(p.ground,i)
    assert.equal(near(p,j),site.role)
    for(let k=0;k<180;k++) step(p,1/120,0,0)
    assert.ok(site.local(p).v>=4)
    assert.equal(near(p,j),'')
  })
  test(kind+' companion restore, guided exit and next landing',()=>{
    const p={}
    reset(p,3,i)
    const coop=createCoop(p,{})
    coop.restore({enabled:true,follow:false,home:i,ground:i,...site.at(0,.38)})
    assert.equal(near(coop.p2,j),site.role)
    assert.notEqual(near(p,j),site.role)
    for(const u of [-1.5,0,1.5]){
      reset(p,3,i)
      const dest=p.dest
      Object.assign(p,site.at(u,.75),{auto:true,y:site.y})
      for(let n=0;n<25*60&&p.ground!==dest;n++) assert.notEqual(step(p,1/60,0,0),'rescue')
      assert.equal(p.ground,dest,JSON.stringify(site.local(p)))
    }
  })
}
