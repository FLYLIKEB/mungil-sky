import test from 'node:test'
import assert from 'node:assert/strict'
import * as T from 'three'
import { createMeadow } from './meadow.js'
import { createSunlight } from './sunlight.js'
import { islands } from './flight.js'
import { height, gap, routes } from './terrain.js'
import { sceneryPlots, scenerySolids } from './scenery.js'

test('instanced meadow follows the slopes, preserves clearings and receives leaf shadows',()=>{
  const scene=new T.Scene()
  scene.userData.daylight={midsummer:{value:1},sunDir:{value:new T.Vector3(0,1,0)},night:{value:0}}
  sceneryPlots.push({x:-10,z:14,r:2.8})
  scenerySolids.push({x:-15,z:17,w:.7,d:1})
  const update=createMeadow(scene,islands)
  sceneryPlots.pop()
  scenerySolids.pop()
  assert.equal(scene.children.length,5)
  createSunlight(scene,[])
  for (const [i,mesh] of scene.children.entries()) {
    const a=islands[i], root=mesh.geometry.getAttribute('root')
    assert.ok(mesh.geometry.isInstancedBufferGeometry && root.count>500)
    assert.equal(mesh.geometry.instanceCount,root.count)
    const pads=routes(a).slice(0,2).map(path=>path.at(-1))
    let tall=0
    for(let k=0;k<root.count;k++) {
      const x=root.getX(k), z=root.getZ(k)
      assert.ok(Math.abs(root.getY(k)-height(a,x,z))<.001)
      assert.ok(gap(a,x,z)<-.54 && Math.hypot(x-a.x,z-a.z)>a.r+.49)
      assert.ok(Math.hypot(x+10,z-14)>2.8 && Math.hypot(x+15,z-17)>1.2)
      assert.ok(pads.every(p=>Math.hypot(x-p.x,z-p.z)>2.7))
      if(root.getW(k)>0)tall++
    }
    assert.ok(tall/root.count>(i===2?.48:.04) && tall<root.count)
  }
  const shader={...T.ShaderLib.lambert,uniforms:{}}
  scene.children[0].material.onBeforeCompile(shader,{})
  assert.match(shader.vertexShader,/pressGrass/)
  assert.match(shader.fragmentShader,/leafCanopy/)
  const p={...islands[0],ground:0}, q={...islands[3],ground:3}
  update(1,p)
  assert.equal(scene.children[3].visible,false)
  update(1.1,p,q)
  assert.equal(scene.children[3].visible,true)
  const feet=shader.uniforms.meadowSteps.value
  assert.equal(feet[2].z,q.z)
  p.x++
  update(1.2,p)
  assert.equal(feet[0].x,p.x)
  assert.ok(feet[1].x>0 && feet[1].x<p.x)
  assert.equal(feet[2].y,-100)
  update(2.2,p)
  assert.ok(p.x-feet[1].x<.01)
})
