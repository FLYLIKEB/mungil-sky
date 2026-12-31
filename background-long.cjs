// Exercise browser focus and keyboard shortcuts without controlling any OS apps.
// Only a disposable browser context is used. No application state is written by the test.
const { chromium } = require('playwright')
const { pathToFileURL } = require('node:url')
const { resolve } = require('node:path')
const assert = require('node:assert/strict')
const sleep = (ms) => new Promise((done) => setTimeout(done, ms))

const windows = process.argv.includes('--windows')
const url = pathToFileURL(resolve('Mungil-Preview.html')).href

// Playwright forces page focus in its managed contexts. Use an isolated CDP
// context with two tabs in one window for a real visibilitychange transition.
async function switchTabs(browser, check, errors) {
  const root = await browser.newBrowserCDPSession()
  const flags = (await root.send('Browser.getBrowserCommandLine')).arguments
  assert.ok(
    !flags.some(
      (f) => ignored.includes(f) || /disable-features=.*(Throttle|Occlusion|BackgroundTimer)/.test(f),
    ),
  )
  const { browserContextId } = await root.send('Target.createBrowserContext')
  let id = 0
  const pending = new Map()
  root.on('Target.receivedMessageFromTarget', ({ message }) => {
    const m = JSON.parse(message)
    if (m.method === 'Runtime.exceptionThrown') errors.push(m.params.exceptionDetails.text)
    if (
      m.method === 'Network.requestWillBeSent' &&
      !/^(file:|data:image\/|blob:)/.test(m.params.request.url)
    )
      errors.push(m.params.request.url)
    pending.get(m.id)?.(m)
  })
  async function tab(newWindow) {
    const target = await root.send('Target.createTarget', {
      url: 'about:blank',
      browserContextId,
      newWindow,
    })
    const { sessionId } = await root.send('Target.attachToTarget', target)
    function send(method, params = {}) {
      const serial = ++id
      return new Promise((resolve, reject) => {
        const timeout = setTimeout(() => {
          pending.delete(serial)
          reject(Error(method + ' timed out'))
        }, 12000)
        pending.set(serial, (m) => {
          pending.delete(serial)
          clearTimeout(timeout)
          if (m.error || m.result.exceptionDetails) reject(Error(JSON.stringify(m)))
          else resolve(m.result)
        })
        root
          .send('Target.sendMessageToTarget', {
            sessionId,
            message: JSON.stringify({ id: serial, method, params }),
          })
          .catch(reject)
      })
    }
    await send('Runtime.enable')
    await send('Network.enable')
    await send('Network.emulateNetworkConditions', {
      offline: true,
      latency: 0,
      downloadThroughput: 0,
      uploadThroughput: 0,
    })
    const evaluate = async (expression) =>
      (await send('Runtime.evaluate', { expression, returnByValue: true })).result.value
    const focus = () => root.send('Target.activateTarget', target)
    return { send, evaluate, focus }
  }
  try {
    const game = await tab(true),
      other = await tab(windows)
    await other.evaluate(
      'document.body.innerHTML="<textarea></textarea>";document.querySelector("textarea").focus()',
    )
    await game.focus()
    await game.send('Page.navigate', { url })
    async function waitFor(expression) {
      const deadline = Date.now() + 20000
      while (Date.now() < deadline) {
        if (await game.evaluate(expression)) return
        await sleep(80)
      }
      throw Error('Timed out: ' + expression)
    }
    await waitFor("window.gameState?.mode==='intro'")
    const { x, y } = await game.evaluate(
      '(()=>{const b=document.querySelector("#start").getBoundingClientRect();return {x:b.x+b.width/2,y:b.y+b.height/2}})()',
    )
    for (const type of ['mousePressed', 'mouseReleased'])
      await game.send('Input.dispatchMouseEvent', { type, x, y, button: 'left', clickCount: 1 })
    await waitFor("gameState.mode==='play'")
    for (const type of ['keyDown', 'keyUp'])
      await game.send('Input.dispatchKeyEvent', {
        type,
        key: 'p',
        code: 'KeyP',
        windowsVirtualKeyCode: 80,
      })
    await waitFor('gameState.tour')
    const state = () =>
      game.evaluate(`(()=>{
      const s=gameState, j=s.journey, a=JSON.parse(localStorage.getItem('mungil.tea.v2')||'null')
      const info=j=>[j.cups,j.kills,j.timber,j.build,j.leaves,j.water,j.finished,j.felled.length,j.pet?.trust,Object.keys(j.questDone||{}),Object.keys(j.storySeen||{}).length]
      return {utc:new Date().toISOString(),vis:document.visibilityState,focus:document.hasFocus(),
        label:document.querySelector('#tour').textContent,on:document.querySelector('#tour').getAttribute('aria-pressed'),
        objective:document.querySelector('#objective').textContent,count:document.querySelector('#count').textContent,
        saved:a&&[a.home,a.stage,+a.elapsed.toFixed(2),...info(a.j)],
        frame:[s.mode,s.home,s.stage,+s.elapsed.toFixed(2),...info(j)],pos:[s.x,s.y,s.z].map(n=>+n.toFixed(2))}
    })()`)
    const log = async (name) => {
      const s = await state()
      console.log(name, JSON.stringify(s))
      return s
    }
    await log('start')
    await other.focus()
    if (windows) {
      await other.send('Page.bringToFront')
      await log('window probe')
      console.log('other', await other.evaluate('[document.visibilityState,document.hasFocus()]'))
    }
    const simulated = windows && (await game.evaluate('document.hasFocus()'))
    if (simulated) {
      console.log(
        'Headless Chrome gives both windows focus. Testing a simulated blur with real keyboard input in the other window.',
      )
      await game.evaluate('window.dispatchEvent(new Event("blur"))')
    }
    await waitFor(
      (windows ? '!document.hidden' : 'document.hidden') + (simulated ? '' : ' && !document.hasFocus()'),
    )
    const start = performance.now()
    const samples = []
    for (const seconds of [0, 15, 45, 90, 150, 210, 270, 302, 315, 330, 345, 355, 365]) {
      await sleep(Math.max(0, start + seconds * 1000 - performance.now()))
      for (const key of 'wasdp')
        for (const type of ['keyDown', 'keyUp'])
          await other.send('Input.dispatchKeyEvent', {
            type,
            key,
            code: 'Key' + key.toUpperCase(),
            text: type === 'keyDown' ? key : '',
          })
      assert.equal(
        await other.evaluate('document.querySelector("textarea").value'),
        'wasdp'.repeat(samples.length + 1),
      )
      const s = await log(
        (windows ? (simulated ? 'visible+blur ' : 'unfocused ') : 'hidden ') +
          ((performance.now() - start) / 1000).toFixed(2),
      )
      check(
        s.vis === (windows ? 'visible' : 'hidden') && (simulated || !s.focus) && s.on === 'true',
        'visibility or tour changed at ' + seconds,
      )
      samples.push(s)
    }
    if (windows)
      check(
        new Set(
          samples.filter((s) => s === samples.at(-1) || samples.indexOf(s) >= 7).map((s) => s.frame[3]),
        ).size > 1,
        'no frame progress after 5 min',
      )
    check(new Set(samples.map((s) => s.label)).size > 2, 'no hidden task changes')
    check(new Set(samples.map((s) => s.saved?.[2])).size > 2, 'no hidden save progress')
    await game.focus()
    await waitFor('!document.hidden && document.hasFocus()')
    const first = await log('return')
    await sleep(200)
    const second = await log('return+200ms')
    await sleep(800)
    const third = await log('return+1s')
    check(
      [first, second, third].every((s) => s.on === 'true'),
      'tour off on return',
    )
    const key = async (k) => {
      for (const type of ['keyDown', 'keyUp'])
        await game.send('Input.dispatchKeyEvent', {
          type,
          key: k,
          code: 'Key' + k.toUpperCase(),
          windowsVirtualKeyCode: k.toUpperCase().charCodeAt(0),
        })
    }
    await waitFor("gameState.mode==='play'&&!gameState.journey.phase")
    await key('w')
    await waitFor('!gameState.tour')
    await log('manual W')
    await key('p')
    await waitFor('gameState.tour')
    await key('p')
    await waitFor('!gameState.tour')
    await log('manual P')
  } finally {
    await root.send('Target.disposeBrowserContext', { browserContextId })
    await root.detach()
  }
}

const ignored = [
  '--disable-background-timer-throttling',
  '--disable-backgrounding-occluded-windows',
  '--disable-renderer-backgrounding',
  '--disable-hang-monitor',
  '--disable-ipc-flooding-protection',
  '--disable-popup-blocking',
  '--no-sandbox',
]
;(async () => {
  const browser = await chromium.launch({
    channel: 'chrome',
    args: ['--enable-automation'],
    headless: true,
    ignoreDefaultArgs: ignored,
    chromiumSandbox: true,
  })
  const errors = [],
    failures = []
  try {
    console.log('Offline Chrome', browser.version(), url, new Date().toISOString())
    await switchTabs(
      browser,
      (v, msg) => {
        if (!v) failures.push(msg)
      },
      errors,
    )
    console.log({ errors, failures })
    assert.deepEqual(errors, [])
    assert.deepEqual(failures, [])
  } finally {
    await browser.close()
  }
})().catch((e) => {
  console.error(e)
  process.exitCode = 1
})
