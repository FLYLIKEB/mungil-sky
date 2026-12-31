import test from 'node:test'
import assert from 'node:assert/strict'
import * as T from 'three'
import { kettle, greeting } from './merchant.js'
import data from './greeting.json' with {type:'json'}

test('kettle stays on the table, has five materials and is 32 cm tall',()=>{
  const y = data.vertices.map(v=>v[1])
  assert.equal(Math.min(...y),0)
  assert.equal(Math.max(...y),320)
  const colors=new Set()
  kettle((g,c,pos)=>{
    assert.equal(pos[1],.353)
    assert.ok(g.attributes.position.array.every(Number.isFinite))
    colors.add(c)
  })
  assert.equal(colors.size,5)
  assert.ok(data.faces.length<=1200)
})
test('one bow per approach, unchanged table, no split duplication or residual tilt',()=>{
  const g=new T.BufferGeometry()
  for(const name of ['position','normal'])g.setAttribute(name,new T.Float32BufferAttribute([0,.68,0,0,1.59,0],3))
  const p=g.attributes.position,initial=p.array.slice(),bow=greeting(g)
  bow(1,true)
  bow(1.6,true)
  assert.ok(p.getZ(1)>.14)
  assert.deepEqual(p.array.slice(0,3),initial.slice(0,3))
  const version=p.version
  bow(1.6,false)
  assert.equal(p.version,version)
  bow(2.6,true)
  bow(4,true)
  assert.deepEqual(p.array,initial)
  bow(5,false)
  bow(7,true)
  bow(7.6,true)
  assert.ok(p.getZ(1)>.14)
})
