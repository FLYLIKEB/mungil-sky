import test from 'node:test'
import assert from 'node:assert/strict'
import { labTrial } from './lab.js'

function run(sim, frames, x=0, z=0) {
  for(let i=0;i<frames;i++) sim.step(1/60,x,z)
}

test('named techniques are isolated, validated and recalled by slash commands',()=>{
  const a=labTrial(), b=labTrial()
  const untouched=b.state()
  assert.equal(a.equip(' / ',['jump']),false)
  assert.equal(a.equip('오류',['jump','other']),false)
  assert.equal(a.equip('초과',['jump','rush','chain','auto']),false)
  assert.equal(a.equip('빛의 길',['bolt','chain']),true)
  assert.equal(a.equip('새싹',['float']),true)
  assert.equal(a.cast('/없는 이름'),false)
  assert.equal(a.cast('/빛의 길'),true)
  assert.equal(a.cast('/새싹'),false)
  assert.deepEqual(a.state().skills,['bolt','chain'])
  assert.deepEqual(b.state(),untouched)
})

test('split lightning branches to separate targets, grows and respawns without campaign rewards',()=>{
  const a=labTrial()
  a.cast()
  assert.equal(a.state().kills,3)
  const arcs=a.events.filter(e=>e.type==='bolt')
  assert.ok(arcs.length>3)
  assert.equal(new Set(arcs.map(e=>e.endX+','+e.endZ)).size,arcs.length)
  run(a,180)
  assert.ok(a.targets.every(t=>t.hp>0))
  a.cast()
  assert.ok(a.state().slots>=4)
  assert.ok(a.equip('폭풍',['split','bolt','chain','blast']))
  for(let i=0;i<5;i++){run(a,180);a.cast()}
  assert.equal(a.state().slots,6)
  assert.ok(a.events.length<=80)
})

test('the second jump expands the landing ring and weak gravity extends airtime',()=>{
  const a=labTrial(), b=labTrial()
  a.equip('달',['jump','land','float'])
  assert.ok(a.jump())
  b.jump()
  run(a,15);run(b,15)
  assert.ok(a.body.y>b.body.y)
  assert.ok(a.jump())
  assert.equal(a.jump(),false)
  assert.equal(b.jump(),false)
  run(a,120)
  assert.equal(a.body.y,0)
  assert.equal(a.state().jumps,0)
  assert.ok(a.events.some(e=>e.type==='land'&&e.radius===5))
  assert.ok(a.state().kills>0)
})

test('rush hits on contact, kill recharges the technique and explosions can cascade',()=>{
  const a=labTrial(),b=labTrial()
  a.equip('돌진',['rush','ram'])
  run(a,30,0,-1);run(b,30,0,-1)
  assert.ok(a.body.z<b.body.z)
  assert.ok(a.state().kills>0)
  run(a,120,1,0)
  assert.equal(a.body.x,6.3)
  b.equip('불씨',['bolt','kill','blast'])
  for(const f of b.targets)f.hp=1
  b.cast()
  assert.equal(b.state().cooldown,0)
  assert.ok(b.state().kills>1)
  assert.equal(b.events.filter(e=>e.type==='blast').length,b.state().kills)
})

test('time dilation slows the arena but the giant spin expires on real time',()=>{
  const a=labTrial()
  a.equip('바람',['giant','spin','slow'])
  a.cast()
  run(a,60)
  assert.ok(a.state().age<.25)
  assert.ok(a.state().giant&&a.state().spin&&a.state().slow)
  assert.ok(a.state().kills>0)
  run(a,65)
  assert.ok(!a.state().giant&&!a.state().spin&&!a.state().slow)
})

test('the echo attacks independently and automatic strikes alternate with cooldown',()=>{
  const a=labTrial()
  a.equip('그림자',['twin','auto'])
  run(a,90)
  assert.ok(a.events.some(e=>e.type==='beam'))
  assert.ok(a.events.some(e=>e.type==='cut'))
  assert.ok(a.state().kills>0)
  assert.notEqual(a.body.x,a.twin().x)
})
