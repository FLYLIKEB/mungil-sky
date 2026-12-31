import test from 'node:test'
import assert from 'node:assert/strict'
import * as T from 'three'
import { skyMap, lightLilies } from './sky-light.js'
import { reflectView, seaMirror } from './sea-mirror.js'
import { createHero } from './character.js'
import { dressHero } from './contour.js'

test('linear sky keeps bounded HDR highlights and follows the solar direction',()=>{
  const day={sunDir:{value:new T.Vector3(.3,.7,.6).normalize()},horizon:{value:new T.Color(0xa9e4fa)},
    zenith:{value:new T.Color(0x268fcd)},glow:{value:new T.Color(0xfff4cd)},midsummer:{value:1},night:{value:0}}
  const {map,average}=skyMap(day,128)
  assert.equal(map.colorSpace,T.LinearSRGBColorSpace)
  assert.equal(map.type,T.FloatType)
  const a=map.image.data, peak=Math.max(...a)
  assert.ok(peak>1 && peak<5)
  assert.ok(average.b>average.r)
  day.sunDir.value.x*=-1
  const b=skyMap(day,128).map.image.data
  assert.notEqual(a.indexOf(peak),b.indexOf(Math.max(...b)))
  day.night.value=1
  assert.ok(Math.max(...skyMap(day,128).map.image.data)<peak)
})
test('only the six petal sheets scatter, preserving the contour shader',()=>{
  const {root}=createHero()
  dressHero(root)
  lightLilies(root)
  let count=0
  root.traverse(o=>{
    if(!o.material?.userData.lily)return
    count++
    const shader={...T.ShaderLib.lambert}
    o.material.onBeforeCompile(shader,{})
    assert.match(shader.fragmentShader,/sssBack/)
    assert.match(shader.fragmentShader,/edgeInk/)
  })
  assert.equal(count,6)
})
test('the oblique near plane clips submerged points even at the horizon',()=>{
  const eye=new T.PerspectiveCamera(48,1.7,.035,950), mirror=new T.PerspectiveCamera()
  eye.position.set(0,-12,20)
  for(const y of [-16,-12,-10]){
    eye.lookAt(0,y,0)
    assert.ok(reflectView(eye,mirror,-15))
    assert.equal(mirror.position.y,-18)
    assert.ok(new T.Vector3(0,-16,0).project(mirror).z < -1)
    assert.ok(new T.Vector3(0,-14,0).project(mirror).z > -1)
  }
})
test('the ocean skips secondary, compact, upward and underwater views and restores renderer state',()=>{
  const scene=new T.Scene(), eye=new T.PerspectiveCamera(48,1.7,.035,950), ocean=new T.Mesh()
  const u={mirrorMix:{value:0},mirrorVP:{value:new T.Matrix4()},mirrorMap:{value:null}}
  scene.userData.ocean=ocean
  ocean.position.y=-15
  ocean.material.uniforms=u
  scene.add(ocean)
  let calls=0, current='screen'
  const renderer={domElement:{width:1200},autoClear:true,shadowMap:{autoUpdate:true},
    getRenderTarget:()=>current,setRenderTarget:t=>current=t,render:(s,c)=>{
      assert.equal(c.layers.test(ocean.layers),false)
      assert.equal(renderer.shadowMap.autoUpdate,false)
      assert.equal(current.width,384)
      calls++
    }}
  const update=seaMirror(renderer,scene,false)
  eye.position.set(0,-12,20)
  seaMirror(renderer,scene,true)(eye,0,12,true)
  update(eye,0,12,false)
  eye.lookAt(0,60,19)
  update(eye,0,12,true)
  eye.position.y=-16
  eye.lookAt(0,-16,0)
  update(eye,0,12,true)
  assert.equal(calls,0)
  eye.position.y=-12
  update(eye,1,12,true)
  update(eye,1.04,12,true)
  assert.equal(calls,1)
  assert.equal(u.mirrorMix.value,1)
  ocean.onBeforeRender(renderer,scene,new T.PerspectiveCamera())
  assert.equal(u.mirrorMix.value,0)
  update(eye,1.05,12,false)
  assert.equal(u.mirrorMix.value,0)
  renderer.render=()=>{throw Error('interrupted')}
  assert.throws(()=>update(eye,2,12,true),/interrupted/)
  assert.equal(current,'screen')
  assert.equal(renderer.shadowMap.autoUpdate,true)
})
