// Run offline against a standalone game. Only the fresh browser context gets a save.
const fs = require('node:fs')
const path = require('node:path')
const {pathToFileURL} = require('node:url')
const {chromium} = require('playwright')
const assert = require('node:assert/strict')
const source = path.resolve(process.argv[2] || 'Mungil-Tea.html')
const out = path.resolve(process.argv[3] || 'v2-captures/hare')
fs.mkdirSync(out,{recursive:true})
const log = path.join(out,'frames.jsonl')
fs.writeFileSync(log,JSON.stringify({source,sha256:require('node:crypto').createHash('sha256').update(fs.readFileSync(source)).digest('hex')})+'\n')

function observe(save) {
  if (localStorage.getItem('mungil.tea.v2') === null) localStorage.setItem('mungil.tea.v2',JSON.stringify(save))
  const dev = window.__THREE_DEVTOOLS__ = new EventTarget()
  dev.addEventListener('observe',({detail:renderer})=>{
    if (!renderer.isWebGLRenderer) return
    const render = renderer.render.bind(renderer)
    renderer.render = (scene,camera)=>{
      render(scene,camera)
      const hare = scene.userData.wildAnimals?.find(a=>a.island===3 && !a.fox && !a.bird)
      if (!hare) return
      window.extraView = angle=>{
        const eye = camera.clone()
        const {x,y,z} = gameState
        const center = hare.root.position.clone().lerp({x,y,z},.5)
        center.y += .54
        eye.position.sub(center).applyAxisAngle(eye.up.clone().set(0,1,0),angle)
          .setLength(eye.aspect<.85 ? 2.1 : 1.45).add(center)
        eye.position.y = center.y+.9
        center.y -= .12
        eye.lookAt(center)
        render(scene,eye)
        const png = renderer.domElement.toDataURL()
        render(scene,camera)
        return png.split(',')[1]
      }
    }
  })
}
async function check(browser,touch,j) {
  const label = touch ? 'phone' : 'desktop'
  const page = await browser.newPage({offline:true,hasTouch:touch,
    viewport:touch ? {width:390,height:844} : {width:1120,height:700}})
  const errors = []
  page.on('pageerror',e=>errors.push(e.message))
  page.on('request',r=>{if(!r.url().startsWith('file:')) errors.push(r.url())})
  let s
  const tick = async()=>{
    await page.clock.fastForward(96)
    s = await page.evaluate(()=>{
      const {ground,stage,mode,bond,elapsed,journey} = gameState
      return {ground,stage,mode,bond,elapsed,trust:journey.animalTrust?.산토끼}
    })
  }
  const snap = async(name,angle=0)=>{
    const file = label+'-'+name+'.png'
    if (angle) fs.writeFileSync(path.join(out,file),Buffer.from(await page.evaluate(a=>window.extraView(a),angle),'base64'))
    else await page.screenshot({path:path.join(out,file)})
    fs.appendFileSync(log,JSON.stringify({file,angle,...s})+'\n')
  }
  const press = async(id,key)=>{
    if (!touch && key) return page.keyboard.press(key)
    const box = await page.locator('#'+id).boundingBox()
    assert.ok(box,id+' must be visible')
    const x = box.x+box.width/2, y = box.y+box.height/2
    if (touch) await page.touchscreen.tap(x,y)
    else await page.mouse.click(x,y)
  }
  try {
    await page.addInitScript(observe,{version:2,stage:3,home:3,hour:12,elapsed:0,split:false,outfit:'ink',j})
    const anchor = new Date('2026-12-30T00:00:00Z')
    await page.clock.install({time:anchor})
    await page.clock.pauseAt(new Date(+anchor+60000))
    await page.goto(pathToFileURL(source).href,{timeout:120000})
    await tick()
    await press('resume')
    await tick()
    assert.deepEqual([s.mode,s.stage,s.ground],['play',3,3])
    for (let k=0;k<70 && s.bond.name!=='산토끼';k++) await tick()
    assert.equal(s.bond.name,'산토끼')
    await snap('nearby')
    for (const [kind,id,key] of [['greet','bond','1'],['stroke','bond','1'],['play','bondPlay','2']]) {
      await press(id,key)
      for (let n=0;n<=15;n++) {
        await tick()
        assert.equal(s.bond.kind,kind)
        assert.equal(s.bond.name,'산토끼')
        if (n%3===0) await snap(kind+'-'+n)
        if (n===9) {
          await snap(kind+'-opposite',Math.PI)
          await snap(kind+'-side',-Math.PI/2)
          await snap(kind+'-front',Math.PI/2)
        }
      }
      assert.equal(s.trust,kind==='greet'?1:2)
      console.log(label,kind,s.trust)
    }
    await press('bondExit','Escape')
    await tick()
    assert.ok(!s.bond.kind)
    await snap('exit')
    assert.deepEqual([s.mode,s.stage,s.ground,s.trust],['play',3,3,2])
    await page.reload({timeout:120000})
    await tick()
    await press('resume')
    await tick()
    assert.deepEqual([s.mode,s.stage,s.ground,s.trust],['play',3,3,2])
    assert.ok(!s.bond.kind)
    await snap('resume')
    assert.deepEqual(errors,[])
    console.log(label,'resume',s)
  } finally { await page.close() }
}
;(async()=>{
  const {fresh} = await import('./journey.js')
  const browser = await chromium.launch({channel:'chrome',headless:true,
    args:['--disable-background-networking','--disable-audio-output']})
  try {
    for (const touch of [false,true]) await check(browser,touch,fresh())
    console.log('PASS',out)
  } finally { await browser.close() }
})().catch(e=>{console.error(e);process.exitCode=1})
