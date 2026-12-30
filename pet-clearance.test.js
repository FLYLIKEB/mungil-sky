import test from 'node:test'
import assert from 'node:assert/strict'
import * as T from 'three'
import {createHero} from './character.js'
import {createWildlife} from './wildlife.js'
import {createPetting} from './petting.js'
import {fresh} from './journey.js'
import {createFoxSpace} from './fox-space.js'
import {islands} from './flight.js'

// Conservative inner volume of the fox's rib cage in its rolling body frame.
// Include both legs, knees and sleeves, excluding the hand that should touch.
test('kneeling keeps cloth and knees out of the fox through contact and release', () => {
  const scene = new T.Scene(), hero = createHero(), wild = createWildlife(scene)
  const fox = scene.userData.wildAnimals[0], j = fresh()
  const q = {...islands[0],ground:0,vx:0,vz:0}
  const space = createFoxSpace({trees:[],outcrops:islands.map(()=>[])},
    ()=>islands.map(a=>({rock:{x:a.x-1.93,z:a.z-.44}})))
  wild.space = space
  const pet = createPetting(scene,space)
  scene.add(hero.root)
  hero.root.position.copy(q)
  wild(.1,q,null,j)
  const point = new T.Vector3(), local = new T.Matrix4(), inv = new T.Matrix4()
  for (const kind of ['back','belly']) {
    fox.root.position.set(0,30.015,-1.5)
    assert.ok(pet.start(q,kind))
    let contacts = 0, anchor
    for (let n=0; n<53; n++) {
      const t = n/10
      hero.update(t,.1,'idle')
      pet.update(t,.1,q,null,hero,null,j,true)
      scene.updateMatrixWorld(true)
      if (pet.state().contact) {
        contacts++
        anchor ??= fox.root.position.clone()
        assert.ok(anchor.distanceTo(fox.root.position)<.001)
      }
      inv.copy(fox.body.matrixWorld).invert()
      for (const {leg,sleeve} of hero.teaRig.limbs) for (const part of [leg,sleeve]) {
        part.traverseVisible(mesh=>{
          if (!mesh.isMesh) return
          const attr = mesh.geometry.attributes.position
          local.multiplyMatrices(inv,mesh.matrixWorld)
          for (let i=0; i<attr.count; i++) {
            point.fromBufferAttribute(attr,i).applyMatrix4(local)
            const {x,y,z} = point
            if (z>-.215 && z<.28 && (x/.13)**2+((y-.425)/.149)**2<1)
              assert.fail(kind+' at '+t+'s overlaps '+(part===leg?'leg or pleats':'sleeve'))
          }
        })
      }
    }
    assert.ok(contacts>20)
    assert.equal(pet.state().kind,'')
  }
})
