// ride-giant: capture the web build in a headless browser (never a visible window).
//   node tools/ride_web.cjs <web export dir> <out dir> <shots|demo> [WxH=390x844] [extra godot args...]
// shots: a page screenshot on every "SHOT <name>" console line. demo, tour: a video (webm) of the whole run
// plus a screenshot on every "RIDE <step>" line. touch: --ride=play --watch=1 with the HUD, played by taps on
// #use and #jump and a drag on #stick (phone touch events), screenshots on each "RIDE play-<x>" line.
const fs = require('fs'), path = require('path'), http = require('http')
const { pw } = require('./ref/lib.cjs')
const [dir, out, runMode, size = '390x844', ...extraIn] = process.argv.slice(2)
const touch = runMode === 'touch'
const mode = touch ? 'play' : runMode
const extra = touch ? ['--watch=1', ...extraIn] : extraIn
const [width, height] = size.split('x').map(Number)
fs.mkdirSync(out, { recursive: true })
const args = ['--', '--ride=' + mode, '--mode=play', '--ratio=1.5', '--grass=1', '--trees=1', '--mountains=1', '--biomes=1', '--canopy=1', '--ext=1', '--hour=10.5', ...extra]
const html = fs.readFileSync(path.join(dir, 'index.html'), 'utf8').replace('"args":[]', `"args":${JSON.stringify(args)}`)
fs.writeFileSync(path.join(dir, `ride-${mode}.html`), html)
const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png' }
const server = http.createServer((q, r) => {
  const f = path.join(dir, decodeURIComponent(q.url.split('?')[0]))
  if (!fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); return r.end() }
  r.writeHead(200, { 'Content-Type': types[path.extname(f)] || 'application/octet-stream', 'Cross-Origin-Opener-Policy': 'same-origin', 'Cross-Origin-Embedder-Policy': 'require-corp' })
  fs.createReadStream(f).pipe(r)
})
server.listen(0, '127.0.0.1', async () => {
  const port = server.address().port
  const browser = await pw.chromium.launch({ channel: 'chrome', headless: true, args: ['--enable-gpu', '--ignore-gpu-blocklist', '--use-angle=metal', '--autoplay-policy=no-user-gesture-required'] })
  const ctx = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: 2, hasTouch: true, isMobile: true,
    ...(mode === 'demo' || mode === 'tour' || touch ? { recordVideo: { dir: out, size: { width, height } } } : {}) })
  const page = await ctx.newPage()
  const log = []
  let busy = Promise.resolve(), done = false, shots = 0
  const cdp = touch ? await ctx.newCDPSession(page) : null
  const centre = async (sel) => { const b = await page.locator(sel).boundingBox(); return b ? { x: b.x + b.width / 2, y: b.y + b.height / 2 } : null }
  const tap = async (sel) => { const c = await centre(sel); log.push(`TAP ${sel} ${c ? 'at ' + Math.round(c.x) + ',' + Math.round(c.y) : 'missing'}`); if (c) await page.touchscreen.tap(c.x, c.y) }
  const drag = async (sel, dx, dy, ms) => {  // a thumb on the stick, pushed and held, then let go
    const c = await centre(sel); if (!c) return log.push(`DRAG ${sel} missing`)
    const pt = (x, y) => [{ x, y, id: 1, radiusX: 8, radiusY: 8, force: 1 }]
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: pt(c.x, c.y) })
    for (let k = 1; k <= 6; k++) await cdp.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: pt(c.x + dx * k / 6, c.y + dy * k / 6) })
    await page.waitForTimeout(ms)
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] })
    log.push(`DRAG ${sel} ${dx},${dy} ${ms}ms`)
  }
  const onTouch = (t) => {
    if (/^RIDE ready/.test(t)) busy = busy.then(() => page.waitForTimeout(900)).then(() => page.screenshot({ path: path.join(out, 'step-00-before-call.png') })).then(() => tap('#use'))
    if (/^RIDE play-reach/.test(t)) busy = busy.then(() => tap('#jump'))
    if (/^RIDE play-ride/.test(t)) busy = busy.then(() => page.waitForTimeout(2500)).then(() => drag('#stick', -40, 0, 2500)).then(() => drag('#stick', 0, -45, 2000)).then(() => page.waitForTimeout(1500)).then(() => tap('#jump'))
  }
  page.on('console', (m) => {
    const t = m.text()
    log.push(t)
    const s = t.match(/^(SHOT|RIDE) (\S+)/)
    if (s && !/DONE/.test(s[2])) { const n = String(++shots).padStart(2, '0'); busy = busy.then(() => page.screenshot({ path: path.join(out, s[1] === 'SHOT' ? `${s[2]}.png` : `step-${n}-${s[2]}.png`) })).catch((e) => log.push('SHOTERR ' + e.message)) }
    if (touch) onTouch(t)
    if (/DONE/.test(t)) done = true
  })
  page.on('pageerror', (e) => log.push('PAGEERROR ' + e.message))
  await page.goto(`http://127.0.0.1:${port}/ride-${mode}.html`)
  if (process.env.HUD !== '1' && !touch) await page.addStyleTag({ content: 'body > *:not(canvas) { visibility: hidden !important }' }).catch(() => {})  // clean frames: no HUD or subtitles
  const t0 = Date.now()
  while (!done && Date.now() - t0 < 240000) await page.waitForTimeout(500)
  await busy
  await page.waitForTimeout(500)
  const video = page.video()
  await ctx.close()
  if (video) fs.renameSync(await video.path(), path.join(out, `ride-${runMode}.webm`))
  fs.writeFileSync(path.join(out, `log-${runMode}.txt`), log.join('\n'))
  console.log(done ? 'OK' : 'TIMEOUT', log.filter((l) => /SHOT|RIDE|ERROR|TAP|DRAG/.test(l)).join(' | '))
  await browser.close()
  server.close()
})
