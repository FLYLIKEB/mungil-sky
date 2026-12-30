// Exercise browser focus and keyboard shortcuts without controlling any OS apps.
// --measure records known failures before a fix. The default run fails regressions.
const { chromium } = require('playwright')
const { pathToFileURL } = require('node:url')
const { resolve } = require('node:path')
const assert = require('node:assert/strict')
const sleep = ms => new Promise(done => setTimeout(done, ms))

const url = pathToFileURL(resolve('Mungil-Tea.html')).href

// Playwright forces page focus in its managed contexts. Use an isolated CDP
// context with two tabs in one window for a real visibilitychange transition.
async function switchTabs(browser, check, errors) {
  const root = await browser.newBrowserCDPSession()
  const { browserContextId } = await root.send('Target.createBrowserContext')
  let id = 0
  const pending = new Map()
  root.on('Target.receivedMessageFromTarget', ({message}) => {
    const m = JSON.parse(message)
    if (m.method === 'Runtime.exceptionThrown') errors.push(m.params.exceptionDetails.text)
    if (m.method === 'Network.requestWillBeSent' && !/^(file:|data:image\/|blob:)/.test(m.params.request.url))
      errors.push(m.params.request.url)
    pending.get(m.id)?.(m)
  })
  async function tab(newWindow) {
    const target = await root.send('Target.createTarget',{url:'about:blank',browserContextId,newWindow})
    const { sessionId } = await root.send('Target.attachToTarget',target)
    function send(method,params={}) {
      const serial = ++id
      return new Promise((resolve,reject) => {
        const timeout = setTimeout(()=>{ pending.delete(serial);reject(Error(method+' timed out')) },12000)
        pending.set(serial, m => {
          pending.delete(serial)
          clearTimeout(timeout)
          if (m.error || m.result.exceptionDetails) reject(Error(JSON.stringify(m)))
          else resolve(m.result)
        })
        root.send('Target.sendMessageToTarget',{sessionId,message:JSON.stringify({id:serial,method,params})}).catch(reject)
      })
    }
    await send('Runtime.enable')
    await send('Network.enable')
    await send('Network.emulateNetworkConditions',{offline:true,latency:0,downloadThroughput:0,uploadThroughput:0})
    const evaluate = async expression => (await send('Runtime.evaluate',{expression,returnByValue:true})).result.value
    const focus = () => root.send('Target.activateTarget',target)
    return {send,evaluate,focus}
  }
  try {
    const game = await tab(true), other = await tab(false)
    await other.evaluate('document.body.innerHTML="<textarea></textarea>";document.querySelector("textarea").focus()')
    await game.focus()
    await game.send('Page.navigate',{url})
    async function waitFor(expression) {
      const deadline=Date.now()+20000
      while(Date.now()<deadline) {
        if(await game.evaluate(expression)) return
        await sleep(80)
      }
      throw Error('Timed out: '+expression)
    }
    await waitFor("window.gameState?.mode==='intro'")
    const {x,y} = await game.evaluate('(()=>{const b=document.querySelector("#start").getBoundingClientRect();return {x:b.x+b.width/2,y:b.y+b.height/2}})()')
    for(const type of ['mousePressed','mouseReleased'])
      await game.send('Input.dispatchMouseEvent',{type,x,y,button:'left',clickCount:1})
    await waitFor("gameState.mode==='play'")
    for(const type of ['keyDown','keyUp'])
      await game.send('Input.dispatchKeyEvent',{type,key:'p',code:'KeyP',windowsVirtualKeyCode:80})
    await waitFor('gameState.tour')
    // The renderer snapshot intentionally stays frozen in a hidden tab. Read the
    // actual DOM label written by the simulation on its background timer as well.
    const state = () => game.evaluate(`({
      visible: document.visibilityState, focus:document.hasFocus(),
      label:document.getElementById('tour').textContent,
      pressed:document.getElementById('tour').getAttribute('aria-pressed'),
      rendered: gameState.task, elapsed:gameState.elapsed, water:gameState.journey.water
    })`)
    const before=await state()
    await other.focus()
    await waitFor("document.hidden && !document.hasFocus()")
    const away=await state()
    for (const key of ['w','a','s','d','p']) {
      for (const type of ['keyDown','keyUp'])
        await other.send('Input.dispatchKeyEvent',{type,key,code:'Key'+key.toUpperCase(),text:type==='keyDown'?key:''})
    }
    assert.equal(await other.evaluate('document.querySelector("textarea").value'),'wasdp')
    await sleep(3200)
    const hidden=await state()
    await game.focus()
    await waitFor("!document.hidden && document.hasFocus()")
    await sleep(420)
    const resumed=await state()
    console.log('real tab',JSON.stringify({before,away,hidden,resumed}))
    check(hidden.visible==='hidden' && hidden.label!==away.label,'no task progress while hidden')
    check(hidden.pressed==='true' && resumed.pressed==='true' && resumed.water>0,'tour failed on return')
  } finally {
    await root.send('Target.disposeBrowserContext',{ browserContextId })
    await root.detach()
  }
}

;(async () => {
  const browser = await chromium.launch({
    channel: 'chrome',
    headless: true,
    ignoreDefaultArgs: [
      '--disable-background-timer-throttling',
      '--disable-backgrounding-occluded-windows',
      '--disable-renderer-backgrounding',
    ],
  })
  const errors = [], failures = []
  const context = await browser.newContext({ offline: true, viewport:{ width: 960, height: 600 } })
  context.on('request', r => { if (!r.url().startsWith('file:')) errors.push(r.url()) })
  const page = await context.newPage()
  const cdp = await context.newCDPSession(page)
  page.on('pageerror', e => errors.push(e.message))
  page.on('console', m => { if (m.type()==='error') errors.push(m.text()) })
  const check = (value, description) => { if (!value) failures.push(description) }
  const wait = fn => page.waitForFunction(fn, null, { timeout: 18000 })
  const snapshot = () => page.evaluate(() => {
    const {tour,mode,task,elapsed,x,z,journey} = gameState
    return {
      visibility:document.visibilityState, focus:document.hasFocus(), tour, mode, task,
      elapsed:+elapsed.toFixed(3), x:+x.toFixed(2), z:+z.toFixed(2), water:journey.water,
      pressed:document.getElementById('tour').getAttribute('aria-pressed'),
    }
  })
  const start = async () => {
    await page.goto(url)
    await wait(() => window.gameState?.mode === 'intro')
    await page.click('#start')
    if (await page.isVisible('#restart')) await page.click('#replaceSave')
    await wait(() => gameState.mode === 'play')
    await page.keyboard.press('p')
    await wait(() => gameState.tour)
  }
  try {
    console.log('Headless Chrome',browser.version())
    await switchTabs(browser,check,errors)
    await page.bringToFront()
    await start()
    await page.evaluate(() => {
      window.tourChanges=[]
      new MutationObserver(records=>window.tourChanges.push(...records.map(r=>r.oldValue)))
        .observe(document.querySelector('#tour'),{attributes:true,attributeOldValue:true,attributeFilter:['aria-pressed']})
    })
    for (const chord of ['Meta+Tab','Alt+Tab','Control+Tab','Meta+KeyP','Shift']) {
      await page.keyboard.press(chord)
      await sleep(130)
      const s = await snapshot()
      console.log(chord,JSON.stringify(s))
      check(s.tour && s.pressed==='true',chord+' cancelled the tour')
      if (!s.tour || s.mode!=='play' || s.pressed!=='true') await start()
    }
    check(!await page.evaluate(()=>window.tourChanges?.length), 'modifier changed tour even briefly')
    await page.keyboard.press('w')
    await wait(() => !gameState.tour)
    console.log('manual W',JSON.stringify(await snapshot()))
    await start()
    await page.keyboard.press('p')
    await wait(() => !gameState.tour)
    console.log('manual P',JSON.stringify(await snapshot()))
    await start()
    // CDP freeze stops JS entirely. Verify resumption, not wall-clock progress during suspension.
    const active = await snapshot()
    await cdp.send('Page.setWebLifecycleState',{state:'frozen'})
    await sleep(1100)
    await cdp.send('Page.setWebLifecycleState',{state:'active'})
    await page.bringToFront()
    await sleep(750)
    const thawed = await snapshot()
    console.log('freeze/thaw',JSON.stringify({active,thawed}))
    check(thawed.tour && thawed.elapsed>active.elapsed,'tour failed to resume after freeze')
    console.log(JSON.stringify({errors,failures}))
    assert.deepEqual(errors,[])
    if (!process.argv.includes('--measure')) assert.deepEqual(failures,[])
  } finally {
    await browser.close()
  }
})().catch(err => { console.error(err); process.exitCode=1 })
