// Run with --before after copying the original build to light-captures/before.html.
// Both runs use real-time, offline Chrome contexts and navigate solely via the UI.
const {chromium} = require('playwright')
const {pathToFileURL} = require('node:url')
const {resolve} = require('node:path')
const {mkdirSync, writeFileSync} = require('node:fs')
const assert = require('node:assert/strict')
const which = process.argv.includes('--before') ? 'before' : 'after'
const dir = resolve('light-captures')
mkdirSync(dir,{recursive:true})
const file = process.env.MUNGIL_HTML || (which==='before' ? 'light-captures/before.html' : 'Mungil-Tea.html')

async function check(browser, touch) {
  const device = touch ? 'touch' : 'desktop'
  const page = await browser.newPage({offline:true,hasTouch:touch,isMobile:touch,
    viewport:touch ? {width:390,height:844} : {width:1280,height:800}})
  page.setDefaultTimeout(60000)
  const errors = [], audioWarnings = [], results = {file,device,which,errors,audioWarnings}
  page.on('pageerror',e=>errors.push(e.message))
  page.on('console',m=>{
    if(m.type()!=='error') return
    if(m.text().startsWith('The AudioContext encountered an error from the audio device')) audioWarnings.push(m.text())
    else errors.push(m.text())
  })
  page.on('request',r=>{if(!r.url().startsWith('file:')) errors.push(r.url())})
  const name = n => resolve(dir, which+'-'+device+'-'+n+'.png')
  const click = id => touch ? page.tap(id) : page.click(id)
  const pos = () => page.evaluate(()=>{
    const {x,y,z,hour,ground,view}=gameState
    return {x,y,z,hour,ground,yaw:view.yaw,pitch:view.pitch}
  })
  async function measure() {
    return page.evaluate(()=>new Promise(done=>{
      let start,prev,calls=0
      const gaps=[]
      function frame(now) {
        if (prev!==undefined) {
          gaps.push(now-prev)
          calls+=gameState.calls
        } else start=now
        prev=now
        if(now-start<3500) return requestAnimationFrame(frame)
        gaps.sort((a,b)=>a-b)
        done({frames:gaps.length,ms:Math.round(now-start),
          fps: +(gaps.length*1000/(now-start)).toFixed(1),
          p95ms: +gaps[Math.floor(gaps.length*.95)].toFixed(1),
          draws: Math.round(calls/gaps.length)})
      }
      requestAnimationFrame(frame)
    }))
  }
  async function cycle(site) {
    await page.waitForTimeout(650)
    results[site]={position:await pos(),noon:await measure()}
    console.log(device,which,site,results[site])
    for(const [light,h] of [['noon',12],['sunset',18.28],['evening',20.1],['morning',6.7]]) {
      await page.waitForFunction(hour=>gameState.hour===hour,h,{timeout:15000})
      await page.waitForTimeout(360)
      await page.screenshot({path:name(site+'-'+light)})
      await click('#hour')
    }
  }
  try {
    await page.goto(pathToFileURL(resolve(file)).href)
    await click('#start')
    await page.waitForFunction(()=>gameState.mode==='play')
    await cycle('clearing')
    for(let stage=1;stage<=2;stage++) {
      await click('#guide')
      await page.waitForFunction(n=>gameState.stage===n,stage,{timeout:60000})
    }
    await click('#back')
    await page.waitForFunction(()=>gameState.x===7 && gameState.z===-89)
    // Take a short step north before walking east to the autumn road.
    // Dispatch normal directional keys inside the frame loop so a delayed
    // automation round-trip cannot leave movement held past the cliff.
    await page.evaluate(async()=>{
      const frame=()=>new Promise(resolve=>requestAnimationFrame(resolve))
      for(const [code,axis,goal,sign] of [['KeyW','z',-89.68,-1],['KeyD','x',17.94,1]]) {
        const deadline=performance.now()+15000
        window.dispatchEvent(new KeyboardEvent('keydown',{code,key:code[3].toLowerCase()}))
        while((gameState[axis]-goal)*sign<0 && performance.now()<deadline) await frame()
        window.dispatchEvent(new KeyboardEvent('keyup',{code,key:code[3].toLowerCase()}))
        while(Math.hypot(gameState.vx,gameState.vz)>.08 && performance.now()<deadline) await frame()
      }
    })
    const x=touch?146:460, y=touch?460:355
    await page.mouse.move(x,y)
    await page.mouse.down()
    await page.mouse.move(x+45,y+14,{steps:10})
    await page.mouse.up()
    const p=await pos()
    assert.equal(p.ground,2)
    assert.ok(Math.hypot(p.x-18.9,p.z+90.4)<1.6, JSON.stringify(p))
    await cycle('forest')
    assert.deepEqual(errors,[])
    results.passed=true
  } catch(e) {
    results.failure=e.message
    console.error(e,errors,await pos().catch(()=>null))
    await page.screenshot({path:name('failure')}).catch(()=>{})
    throw e
  } finally {
    writeFileSync(resolve(dir,which+'-'+device+'.json'),JSON.stringify(results,null,2))
    await page.close()
  }
}
;(async()=>{
  const browser=await chromium.launch({channel:'chrome',headless:true})
  try {
    if (!process.argv.includes('--touch')) await check(browser,false)
    if (!process.argv.includes('--desktop')) await check(browser,true)
  } finally {await browser.close()}
})().catch(()=>{process.exitCode=1})
