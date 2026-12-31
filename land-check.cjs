const { chromium } = require('playwright')
const { pathToFileURL } = require('node:url')
const { mkdirSync, writeFileSync } = require('node:fs')
const { resolve } = require('node:path')
const assert = require('node:assert/strict')

const baseline = process.argv.includes('--before')
const label = baseline ? 'before' : 'after'
const out = resolve('route-captures')
mkdirSync(out, {recursive: true})
const url = pathToFileURL(resolve(process.env.MUNGIL_HTML || 'Mungil-Tea.html')).href

async function run(browser, touch) {
  const device = touch ? 'touch' : 'desktop'
  const page = await browser.newPage({
    offline: true, hasTouch: touch, isMobile: touch,
    viewport: touch ? {width: 390, height: 844} : {width: 1280, height: 800}
  })
  const errors = []
  page.on('pageerror', e => errors.push(e.message))
  page.on('request', r => { if (!r.url().startsWith('file:')) errors.push(r.url()) })
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()) })
  const wait = fn => page.waitForFunction(fn, null, {timeout: 30000})
  const snap = name => page.screenshot({path: resolve(out, [label, device, name].join('-') + '.png')})
  const state = () => page.evaluate(() => {
    const { x,y,z,vx,vy,vz,ground,glide,stage,auto,elapsed,view,mode,swim } = gameState
    return {x,y,z,vx,vy,vz,ground,glide,stage,auto,elapsed,view,mode,swim}
  })
  const click = id => touch ? page.tap(id) : page.click(id)
  const report = {device, label}
  try {
    await page.goto(url)
    await click('#start')
    await wait(() => gameState.mode === 'play' && gameState.elapsed > .7)
    report.performance = await page.evaluate(() => new Promise(done => {
      const frames = [], start = performance.now()
      let last = start, calls = 0
      function draw() {
        const now = performance.now()
        frames.push(now-last)
        last = now
        calls += gameState.calls
        if (now-start < 4000) return requestAnimationFrame(draw)
        frames.sort((a,b) => a-b)
        done({frames: frames.length, ms: Math.round(now-start),
          fps: +(1000*frames.length/(now-start)).toFixed(1),
          p95ms: Math.round(frames[Math.floor(frames.length*.95)]),
          drawCalls: Math.round(calls/frames.length)})
      }
      requestAnimationFrame(draw)
    }))
    console.log(device, label, report.performance)
    await snap('start')
    if (!baseline) await routesTest()
    assert.deepEqual(errors, [])
  } catch (e) {
    console.error(e, errors, await state().catch(() => null))
    await snap('failure').catch(() => {})
    throw e
  } finally {
    writeFileSync(resolve(out, label + '-' + device + '.json'), JSON.stringify({...report, errors},null,2))
    await page.close()
  }
  async function routesTest() {
    const cdp = touch && await page.context().newCDPSession(page)
    const stick = touch && await page.locator('#stick').boundingBox()
    let held = [], dragging = false
    const jump = () => touch ? click('#jump') : page.keyboard.press('Space')
    const guide = () => touch ? click('#guide') : page.keyboard.press('f')
    const back = () => touch ? click('#back') : page.keyboard.press('r')
    async function move(x = 0, z = 0) {
      const n = Math.hypot(x,z)
      if (touch) {
        if (!n && !dragging) return
        const type = !n ? 'touchEnd' : dragging ? 'touchMove' : 'touchStart'
        dragging = !!n
        const point = { x: stick.x+stick.width/2+38*x/n, y: stick.y+stick.height/2+38*z/n, id:1 }
        await cdp.send('Input.dispatchTouchEvent', {type, touchPoints:n ? [point] : []})
      } else {
        const keys = []
        if (Math.abs(x) > n*.38) keys.push(x>0?'d':'a')
        if (Math.abs(z) > n*.38) keys.push(z>0?'s':'w')
        for (const k of held) if (!keys.includes(k)) await page.keyboard.up(k)
        for (const k of keys) if (!held.includes(k)) await page.keyboard.down(k)
        held = keys
      }
    }
    const dist = (a,b) => Math.hypot(a.x-b.x,a.z-b.z)
    const point = a => [a.x,a.y,a.z].map(x => +x.toFixed(2))
    // Keep the UI as the only input. No save injection, teleports or patched clocks.
    if (!process.argv.includes('--crossing-only')) {
      const { routes, height } = await import('./terrain.js')
      const { islands } = await import('./flight.js')
      const a = islands[0], [main, branch] = routes(a)
      const landing = branch.at(-1)
      if (!touch) {
        await page.mouse.move(970,320)
        await page.mouse.down()
        await page.mouse.move(645,350,{steps:8})
        await page.mouse.up()
        await page.mouse.wheel(0,500)
      }
      let p = await state(), walked = 0, error = 0
      const start = p
      for (const target of main) {
        while (dist(p,target) > 1.1) {
          assert.equal(p.ground,0,'left trail at '+point(p))
          assert.ok(p.elapsed-start.elapsed < 18,'blocked en route to '+JSON.stringify(target))
          const dx = target.x-p.x-p.vx*.06, dz = target.z-p.z-p.vz*.06
          const c = Math.cos(p.view.yaw), s = Math.sin(p.view.yaw)
          await move(dx*c-dz*s, dz*c+dx*s)
          await page.waitForTimeout(50)
          const prev = p
          p = await state()
          walked += dist(prev,p)
          error = Math.max(error,Math.abs(p.y-height(a,p.x,p.z)))
        }
      }
      await move()
      await page.waitForTimeout(420)
      p = await state()
      report.walk = {metres:+walked.toFixed(2), summit:point(p), maxGroundError:error}
      console.log(device, report.walk)
      assert.ok(walked > a.r*2 && p.y>a.y+1 && p.ground===0 && error<.2)
      await snap('summit')
      if (!touch) {
        // Look back down over the route.
        const yaw = Math.atan2(p.x-landing.x,p.z-landing.z)
        await page.mouse.move(320,300)
        await page.mouse.down()
        await page.mouse.move(320+(p.view.yaw-yaw)/.006,355,{steps:10})
        await page.mouse.up()
        await page.waitForTimeout(210)
        await snap('ridge')
      }
      p = await state()
      const dx = landing.x-p.x, dz = landing.z-p.z
      const c = Math.cos(p.view.yaw), s = Math.sin(p.view.yaw)
      await move(dx*c-dz*s, dz*c+dx*s)
      await page.waitForTimeout(245)
      if (touch) await move()
      const takeoff = await state()
      await jump()
      await wait(() => gameState.ground<0)
      await jump()
      await wait(() => gameState.glide)
      let shot
      for (;;) {
        p = await state()
        if (p.ground>=0 || p.swim) break
        assert.ok(p.elapsed-takeoff.elapsed<10)
        const dx = landing.x-p.x, dz = landing.z-p.z
        const c = Math.cos(p.view.yaw), s = Math.sin(p.view.yaw)
        if (dist(p,landing)<2.3) await move()
        else await move(dx*c-dz*s, dz*c+dx*s)
        if (!shot && dist(takeoff,p)>5) shot = snap('glide')
        await page.waitForTimeout(45)
      }
      await move()
      await shot
      report.glide = {metres:dist(takeoff,p), end:point(p), target:landing, miss:dist(p,landing)}
      console.log(device,report.glide)
      assert.equal(p.ground,0)
      assert.ok(report.glide.metres>5 && report.glide.miss<3)
      await snap('landing')
      if (!touch) {
        await page.mouse.move(530,310)
        await page.mouse.down()
        await page.mouse.move(785,530,{steps:8})
        await page.mouse.up()
        await page.waitForTimeout(500)
        await snap('panorama')
      }
      await back()
      await wait(()=>gameState.ground===0 && gameState.z===0)
    }
    await move(0,-1)
    await wait(()=>gameState.ground<0 && gameState.z < -12)
    if (touch) await move()
    await jump()
    await wait(()=>gameState.glide)
    await move(-1,-1)
    await wait(()=>gameState.x < -2.3)
    await move(0,-1)
    await wait(()=>gameState.z < -25)
    const crossing = snap('crossing')
    await wait(()=>gameState.z < -38)
    await move()
    if ((await state()).glide) await jump()
    await crossing
    await wait(()=>gameState.ground === 1 || gameState.swim)
    assert.equal((await state()).ground,1)
    report.manual = point(await state())
    if ((await state()).stage===0) await guide()
    await wait(()=>gameState.stage===1)
    await guide()
    await wait(()=>gameState.stage===2)
    report.guided = point(await state())
    await back()
    await wait(()=>gameState.z===-89)
    await move(0,1)
    await wait(()=>gameState.y<25 && gameState.ground<0)
    await move()
    await jump()
    await wait(()=>gameState.y<22)
    await guide()
    await wait(()=>gameState.rescueWind)
    report.lowReturn = point(await state())
    await snap('low-return')
    await wait(()=>gameState.stage===3)
    report.finish = point(await state())
    console.log(device,'manual, guided, low return, finish', report.manual,report.guided,report.lowReturn,report.finish)
  }

}
;(async () => {
  const browser = await chromium.launch({channel:'chrome',headless:true})
  try {
    if (!process.argv.includes('--touch')) await run(browser,false)
    if (!process.argv.includes('--desktop')) await run(browser,true)
  } finally { await browser.close() }
})().catch(e => { console.error(e); process.exitCode = 1 })
