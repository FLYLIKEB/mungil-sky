import test from 'node:test'
import assert from 'node:assert/strict'
import { fresh, peacefulSpecies, tick } from './journey.js'
import { canBond, createBond } from './bond.js'
import * as T from 'three'
import {createHero} from './character.js'
import {createWildlife} from './wildlife.js'
import {createFoxSpace} from './fox-space.js'
import {islands} from './flight.js'

test('Only the final retreat unlocks a calm animal at its own den', () => {
  const j = fresh()
  for (const [i, name] of ['늑대','호랑이','반달가슴곰','','멧돼지','표범'].entries()) {
    const f = j.foes[i]
    assert.equal(peacefulSpecies(i, f), '')
    f.hp = 0
    if (i && name) {
      assert.equal(peacefulSpecies(i, f), '')
      f.wave = 2
    }
    assert.equal(peacefulSpecies(i, f), name)
  }
})
test('Commit and continuation checks refuse windups, hits, travel and evasion', () => {
  const j = fresh(), p = {ground:0, vx:0, vz:0}, f = j.foes[0]
  assert.ok(canBond(p,j))
  for (const [obj,keys] of [[f,['active','wind','hit','swing','broken','block']], [p,['auto','vx']], [j,['slash','hurt','phase','dodge']]]) {
    for (const key of keys) {
      obj[key] = 1
      assert.equal(canBond(p,j), false,key)
      obj[key] = 0
    }
  }
  Object.assign(p,{x:f.x+1,z:f.z})
  tick(p,j,.05)
  const before = JSON.stringify(j)
  assert.equal(canBond(p,j),false)
  assert.equal(JSON.stringify(j),before)
})


test('the palm tracks the folding ear and releases the sleeve for play', t => {
  t.after(()=>{delete globalThis.document})
  globalThis.document = {body:{classList:{toggle(){},remove(){}}},getElementById:()=>({})}
  const scene = new T.Scene(), hero = createHero(), wild = createWildlife(scene)
  const hare = scene.userData.wildAnimals.find(a=>a.island===3 && !a.fox && !a.bird)
  const j = fresh(), p = {...islands[3],ground:3,vx:0,vz:0}
  const space = createFoxSpace({trees:[],outcrops:islands.map(()=>[])},
    ()=>islands.map(a=>({rock:{x:a.x-1.93,z:a.z-.44}})))
  wild.space = space
  scene.userData.visitor = new T.Group()
  const bond = createBond(scene,space,()=>{},()=>{})
  scene.add(hero.root)
  hero.root.position.copy(p)
  hare.root.position.set(p.x-1.3,p.y,p.z+1.7)
  let time = 0
  const {arm,sleeve} = hero.teaRig.limbs[1]
  bond.update(time,.04,p,j,hero,null,true,false)
  for (const kind of ['greet','stroke','play']) {
    bond.act(p,j,kind==='play')
    assert.equal(bond.state().kind,kind)
    for (let n=0;n<40;n++) {
      time+=.04
      hero.update(time,.04,'idle')
      wild(time,p,null,j)
      bond.update(time,.04,p,j,hero,null,true,false)
      scene.updateMatrixWorld(true)
      const hand = arm.localToWorld(new T.Vector3(0,-.476,0))
      const local = hare.ears[1].worldToLocal(hand.clone())
      // Ear half-width 44 mm and palm radius 58 mm. Leave air for the greeting.
      if (n>=21 && kind!=='play') {
        assert.ok(local.y>.055 && local.y<.115)
        assert.ok(Math.abs(local.z)<.025)
        const clearance = local.x-.044-.058
        if (kind==='greet') assert.ok(clearance>.025)
        else assert.ok(Math.abs(clearance)<.006)
      }
      const head = hare.head.worldToLocal(hand.clone())
      assert.ok(head.length()>.155,kind+' palm crosses the face at '+n)
      const body = hare.body.worldToLocal(hand.clone())
      assert.ok((body.x/.19)**2+((body.y-.21)/.2)**2+(body.z/.27)**2>1,kind+' palm crosses body at '+n)
      if (kind==='play') assert.equal(sleeve.scale.x,1)
    }
  }
  bond.stop()
  assert.equal(arm.scale.y,1)
})
