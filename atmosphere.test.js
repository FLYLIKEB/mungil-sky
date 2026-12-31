import test from 'node:test'
import assert from 'node:assert/strict'
import { blurStrength, gapSites } from './atmosphere.js'

test('flight only, speed threshold, reduction and cap',()=>{
  assert.equal(blurStrength(20,false,false,false),0)
  assert.equal(blurStrength(9,true,false,false),0)
  assert.equal(blurStrength(16,true,false,true),0)
  assert.equal(blurStrength(0,true,true,false),0)
  assert.ok(blurStrength(4.65,true,true,false)>0)
  assert.ok(blurStrength(12,true,false,false)<blurStrength(18,true,false,false))
  assert.equal(blurStrength(50,true,false,false),1)
})
test('a taller crown above the gap occludes the beam',()=>{
  const crown={x:0,y:34,z:0,r:2}, sun={x:0,y:1,z:0}
  assert.ok(gapSites([crown],sun).length)
  assert.ok(gapSites([crown,{...crown,y:40,r:8}],sun).every(p=>p.y===40))
})
