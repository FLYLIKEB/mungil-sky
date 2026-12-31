import test from 'node:test'
import assert from 'node:assert/strict'
import {gate,launch,bloom,steer,fly,bank} from './wind-run.js'
function pass(r,hard=false,pulse=false,dt=.05) {
  const i=r.i,g=gate(i)
  steer(r,hard?g.stone:-g.stone)
  for(let n=0;n<120 && r.i===i && r.phase==='fly';n++) {
    if(pulse && g.at-r.s<=2.45 && !r.burst) bloom(r)
    fly(r,dt)
  }
}
test('safe landing and single claim',()=>{
 const r=launch(0,false)
 pass(r);pass(r)
 assert.equal(r.phase,'rest')
 const empty={high:0,tool:false}
 assert.equal(bank(r,empty),empty)
 r.phase='land'
 const one=bank(r,empty)
 assert.equal(one.tool,true)
 assert.equal(one.high,4)
 assert.equal(bank(r,one),one)
})
test('two misses lose only the run',()=>{
 const r=launch(1,false)
 for(let n=0;n<90;n++)fly(r,.1)
 assert.equal(r.phase,'lost')
 assert.match(r.message,/m 부족/)
})
test('pulse chain, rescue, shortcuts and best ghost at variable frame rates',()=>{
 for(const dt of [.016,.05,.1]){
  const r=launch(2,true)
  while(r.i<6 && r.phase!=='lost'){
   if(r.phase==='rest')r.phase='fly'
   pass(r,true,true,dt)
  }
  assert.equal(r.phase,'land')
  assert.ok(r.shortcut && r.rescue && r.combo===5)
  const best=bank(r,{high:0})
  assert.ok(best.trace.length>100)
  assert.equal(bank({...r,phase:'land',time:99},best).trace,best.trace)
 }
})
test('gust affinity, timed spend and a faster unlocked passage',()=>{
 const a=launch(1,false),b=launch(2,false)
 pass(a,true);pass(b,true)
 assert.ok(Math.abs(a.x-2.18)<Math.abs(b.x-2.18))
 const times=[false,true].map(tool=>{
   const r=launch(2,tool)
   while(r.i<6 && r.phase!=='lost'){
     if(r.phase==='rest')r.phase='fly'
     pass(r,true,true)
   }
   assert.equal(r.phase,'land')
   return r.time
 })
 assert.ok(times[1]<times[0])
})
