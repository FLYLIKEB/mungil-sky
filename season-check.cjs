const { chromium } = require('playwright')
const { pathToFileURL } = require('node:url')
const { mkdirSync, writeFileSync } = require('node:fs')
const { resolve } = require('node:path')
const assert = require('node:assert/strict')

const output = resolve('season-captures')
mkdirSync(output, { recursive: true })
const url = pathToFileURL(resolve(process.env.MUNGIL_HTML || 'Mungil-Tea.html')).href
const dist = (a,b) => Math.hypot(a.x-b.x, a.z-b.z)
const pos = p => [p.x,p.y,p.z].map(v=>+v.toFixed(2))
const towards = (p,q) => Math.atan2(p.x-q.x,p.z-q.z)
const wrap = v => Math.atan2(Math.sin(v),Math.cos(v))

async function run(browser, index, island, lines, plots, height) {
  const [road, branch, pass] = lines
  const name = index === 2 ? 'autumn' : 'winter'
  const page = await browser.newPage({ offline: true, hasTouch: true, viewport: {width: 1440, height: 900} })
  page.setDefaultTimeout(60000)
  const errors = []
  page.on('pageerror', e=>errors.push(e.message))
  page.on('request', r=>{ if (!r.url().startsWith('file:')) errors.push(r.url()) })
  page.on('console', m=>{ if(m.type()==='error') errors.push(m.text()) })
  const snap = id => page.screenshot({path:resolve(output,name+'-'+id+'.png')})
  const read = () => page.evaluate(()=>{
    const { x,y,z,vx,vz,view,ground,elapsed,glide,swim,mode } = gameState
    return { x,y,z,vx,vz,view,ground,elapsed,glide,swim,mode }
  })
  const wait = fn=>page.waitForFunction(fn,null,{timeout:25000})
  const report = { name, island:index, walked:0, heightError:0, errors }
  // Keep joystick commands on the presentation clock. Remote driver latency
  // can otherwise exceed an entire short glide when GPU contention is high.
  async function drive(points, flying=false, tolerance=.86) {
    const box = await page.locator('#stick').boundingBox()
    await page.mouse.move(box.x+box.width/2, box.y+box.height/2)
    await page.mouse.down()
    try {
      return await page.evaluate(async ({points,flying,tolerance})=>{
        const stick=document.getElementById('stick'), rect=stick.getBoundingClientRect()
        const next=()=>new Promise(resolve=>requestAnimationFrame(resolve))
        const sample=()=>{const {x,y,z,ground,elapsed}=gameState;return {x,y,z,ground,elapsed}}
        const taken=[sample()]
        const initial=gameState.ground
        let jumped=false, gliding=false, takeoff, since=gameState.elapsed
        for(const pt of points){
          for(;;){
            const {x,z,vx,vz,view,ground,elapsed,glide}=gameState
            const d=Math.hypot(pt.x-x,pt.z-z)
            if(!flying && d<=tolerance)break
            if(!flying && ground!==initial)throw Error('left trail '+JSON.stringify(sample()))
            if(elapsed-since>8)throw Error('blocked '+JSON.stringify({pt,x,z,fox:gameState.fox}))
            const c=Math.cos(view.yaw),s=Math.sin(view.yaw)
            const dx=pt.x-x-vx*(flying?.17:.08),dz=pt.z-z-vz*(flying?.17:.08)
            const mag=Math.hypot(dx,dz)
            const scale=35*Math.min(1,(flying?1:.63)/Math.max(.001,mag))
            stick.dispatchEvent(new PointerEvent('pointermove',{pointerId:1,
              clientX:rect.x+rect.width/2+(dx*c-dz*s)*scale,
              clientY:rect.y+rect.height/2+(dz*c+dx*s)*scale}))
            if(flying){
              if(!jumped && elapsed-since>=.11){
                takeoff=sample()
                document.getElementById('jump').click()
                jumped=true
              } else if(jumped && ground<0 && !glide && !gliding)document.getElementById('jump').click()
              if(glide)gliding=true
              if(gliding && ground>=0)break
            }
            await next()
            taken.push(sample())
          }
          since=gameState.elapsed
        }
        stick.dispatchEvent(new PointerEvent('pointermove',{pointerId:1,
          clientX:rect.x+rect.width/2,clientY:rect.y+rect.height/2}))
        return {taken,takeoff,gliding}
      }, {points,flying,tolerance})
    } finally {await page.mouse.up()}
  }
  async function look(yaw,pitch) {
    const {view} = await read()
    const dx = -wrap(yaw-view.yaw)/.006, dy = (pitch-view.pitch)/.005
    await page.mouse.move(720-dx/2,450-dy/2)
    await page.mouse.down()
    await page.mouse.move(720+dx/2,450+dy/2,{steps:10})
    await page.mouse.up()
    await page.waitForTimeout(220)
  }
  function check(p) {
    assert.equal(p.ground,index,'left road at '+pos(p))
    report.heightError = Math.max(report.heightError,Math.abs(height(island,p.x,p.z)-p.y))
    assert.ok(report.heightError < .15,'terrain source and build differ')
  }
  async function walk(line, tolerance=.86) {
    const {taken}=await drive(line,false,tolerance)
    let p=taken[0]
    for(const q of taken){
      check(q)
      report.walked+=dist(p,q)
      p=q
    }
    await page.waitForTimeout(340)
    p=await read()
    check(p)
    return p
  }
  try {
    await page.goto(url)
    await page.click('#start')
    await wait(()=>gameState.mode==='play')
    // Set the checkpoint, stage and an already tamed fox in this disposable context.
    // All subsequent movement, flight and camera actions use the game's UI.
    await page.click('#home')
    await page.evaluate(home=>{
      const slot='mungil.tea.v2', save=JSON.parse(localStorage.getItem(slot))
      save.j.pet={owner:1,trust:3,tamed:true}
      localStorage.setItem(slot,JSON.stringify({...save,home,stage:3}))
    },index)
    await page.reload()
    await page.click('#resume')
    await wait(()=>gameState.mode==='play' && gameState.elapsed>.35)
    const start=await read()
    check(start)
    assert.ok(dist(start,island)<.1)
    const building=plots.find(b=>b.kind===(index===2?'kiln':'temple'))
    assert.ok(building)
    const gate=road.reduce((best,p,i)=>dist(p,building)<dist(road[best],building)?i:best,0)
    await look(towards(start,road[20]),.21)
    // Skirt the pushable boulder just west of the winter checkpoint.
    const bypass=index===5?[{x:island.x,z:island.z+2.3},{x:island.x-4.5,z:island.z+2.3}]:[]
    let p=await walk(bypass.concat(road.slice(0,gate+1)))
    await look(towards(p,building)+(index===2?.55:-.55),.095)
    report.building={ kind:building.kind, position:pos(p), distance:dist(p,building) }
    console.log(name, report.building)
    assert.ok(dist(p,building)<5.4,'building unreachable')
    await snap('eye')
    await wait(()=>gameState.fox.island===gameState.ground&&Math.hypot(gameState.fox.x-gameState.x,gameState.fox.z-gameState.z)<2)
    await page.keyboard.press('g')
    await wait(()=>gameState.petting.contact)
    const fox=await page.evaluate(()=>({ ...gameState.fox, gap:gameState.petting.handGap }))
    report.fox={position:pos(fox),handGap:fox.gap,groundError:Math.abs(fox.y-height(island,fox.x,fox.z)-.015)}
    assert.ok(report.fox.groundError<.05)
    console.log(name,'fox',report.fox)
    await snap('fox')
    await wait(()=>!gameState.petting.kind)
    await look(towards(p,road.at(-1)),.15)
    await snap('path')
    await page.mouse.wheel(0,480)
    await look(index===2?-1.37:1.52,1.28)
    await snap('panorama')
    await page.mouse.wheel(0,-480)
    await look(towards(p,road.at(-1)),.3)
    p=await walk(road.slice(gate+1))
    report.summit=pos(p)
    assert.ok(p.y>island.y+2)
    const target=pass.find(q=>dist(q,p)>=7)
    await look(towards(p,target),.28)
    await snap('summit')
    p=await read()
    const shot=page.waitForFunction(()=>gameState.glide && gameState.ground<0,null,{timeout:25000})
      .then(()=>snap('glide')).then(()=>true,()=>false)
    const {takeoff,gliding,taken}=await drive([target],true)
    assert.ok(gliding)
    p=taken.at(-1)
    await shot
    check(p)
    report.flight={start:pos(takeoff),end:pos(p),metres:dist(takeoff,p),miss:dist(p,target)}
    console.log(name,report.flight)
    assert.ok(await shot && report.flight.metres>4 && report.flight.miss<3)
    await snap('landing')
    const join=pass.reduce((best,q,i)=>dist(q,p)<dist(pass[best],p)?i:best,0)
    p=await walk(pass.slice(join))
    report.shelf=pos(p)
    await look(towards(p,island),.18)
    await snap('pass')
    p=await walk([...branch].reverse().concat([...bypass].reverse(),island))
    report.return=pos(p)
    assert.ok(dist(p,island)<1.5)
    assert.ok(report.walked>island.r*5)
    assert.deepEqual(errors,[])
    console.log(name,'PASS',report)
  } catch(e) {
    console.error(name,e,errors,await read().catch(()=>null))
    await snap('failure').catch(()=>{})
    throw e
  } finally {
    writeFileSync(resolve(output,name+'.json'),JSON.stringify(report,null,2))
    await page.close()
  }
}

;(async()=>{
  const {Scene} = await import('three')
  const {routes,height} = await import('./terrain.js')
  const {islands} = await import('./flight.js')
  const {addScenery} = await import('./scenery.js')
  const scene=new Scene()
  addScenery(scene,islands)
  const browser=await chromium.launch({channel:'chrome',headless:true})
  try {
    for (const index of [2,5]) {
      if(process.argv[2] && +process.argv[2]!==index) continue
      const plots=scene.getObjectByName('찻길 '+index).userData.plots
      try { await run(browser,index,islands[index],routes(islands[index]),plots,height) }
      catch { process.exitCode=1 }
    }
  } finally { await browser.close() }
})().catch(e=>{console.error(e);process.exitCode=1})
