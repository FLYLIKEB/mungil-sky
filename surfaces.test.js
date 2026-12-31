import test from 'node:test'
import assert from 'node:assert/strict'
import * as T from 'three'
import { grainTile, contact, finish, markSurfaces } from './surfaces.js'
import { addTerrain } from './terrain.js'
import { addScenery } from './scenery.js'
import { islands } from './flight.js'
import { createSunlight } from './sunlight.js'

function compile(material){
  const shader={...T.ShaderLib.lambert,uniforms:{}}
  material.onBeforeCompile(shader,{})
  return shader
}

test('wrapped slopes match the seeded height field, including both seams',()=>{
  const tile=grainTile(), {data,width:n}=tile.image
  assert.deepEqual(data,grainTile().image.data)
  assert.equal(tile.wrapS,T.RepeatWrapping)
  assert.equal(tile.wrapT,T.RepeatWrapping)
  assert.equal(tile.minFilter,T.LinearMipmapLinearFilter)
  const h=(x,y)=>data[4*((x+n)%n+n*((y+n)%n))+3]
  for(let j=0;j<n;j++)for(let i=0;i<n;i++){
    const k=4*(j*n+i)
    for(const [channel,delta] of [[0,h(i-1,j)-h(i+1,j)],[1,h(i,j-1)-h(i,j+1)]])
      assert.ok(Math.abs(data[k+channel]-Math.min(255,Math.max(0,127.5+2*delta)))<3)
    assert.ok(Math.abs(data[k+2]-Math.min(255,Math.max(0,127.5+1.35*(127.5-h(i,j)))))<2)
  }
})

test('contact atlas respects rotated footprints and isolates scenes',()=>{
  const get=s=>compile(finish(s,new T.MeshLambertMaterial(),1)).uniforms.contactTile.value.image.data
  const s=new T.Scene(), a=get(s), mid=792*1024+512
  contact(s,.125,.125,1,.1,0,1)
  assert.equal(a[mid],255)
  assert.equal(a[mid+1024*4],255)
  assert.ok(a[mid+1]>a[mid+2]&&a[mid+2]>0)
  assert.equal(a[mid+4],0)
  assert.equal(get(new T.Scene())[mid],0)
})

test('six islands share packed maps, retaining trail, ink and canopy masks',()=>{
  const s=new T.Scene()
  s.userData.daylight={time:{value:0}}
  addTerrain(s,islands)
  addScenery(s,islands)
  createSunlight(s,[])
  assert.equal(s.children.length,12)
  const keys=new Set(), tiles=new Set()
  for(const mesh of s.children){
    const shader=compile(mesh.material)
    tiles.add(shader.uniforms.grainTile.value)
    keys.add(mesh.material.customProgramCacheKey())
    assert.match(shader.fragmentShader,/leafCanopy/)
    if(!mesh.userData.pathVertices)continue
    assert.match(shader.fragmentShader,/fwidth\(inkUV\)/)
    const {finishKind,canopy,onTrail}=mesh.geometry.attributes
    for(let k=0;k<finishKind.count;k++){
      if(onTrail.getX(k))assert.equal(finishKind.getX(k),4)
      if(canopy.getX(k))assert.equal(finishKind.getX(k),0)
    }
  }
  assert.equal(tiles.size,1)
  assert.equal(keys.size,4)
})

test('marking rocks preserves face order',()=>{
  const g=new T.BoxGeometry()
  const pos=g.attributes.position
  markSurfaces(g,[[0,3,5,30]])
  assert.equal(g.attributes.position,pos)
  assert.deepEqual([...g.attributes.finishKind.array.slice(0,8)],[5,120,5,120,5,120,0,0])
})
