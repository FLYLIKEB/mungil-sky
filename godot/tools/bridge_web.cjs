// 끊긴 백합교: the web build in a headless browser (never a visible window), as tools/ride_web.cjs.
//   node tools/bridge_web.cjs <web export dir> <out dir> [WxH=390x844]
// Plays --bridge=walk: from the meadow behind the bridgehead along the deck, off the last plank, into the strait.
// A page screenshot on every "SHOT <name>" console line, a video (webm) of the whole run, log.txt; ends on "BRIDGE DONE".
const fs = require('fs'), path = require('path'), http = require('http')
const { pw } = require('./ref/lib.cjs')
const [dir, out, size = '390x844'] = process.argv.slice(2)
const [width, height] = size.split('x').map(Number)
fs.mkdirSync(out, { recursive: true })
const args = ['--', '--bridge=walk', '--mode=play', '--ratio=1.5', '--grass=1', '--trees=1', '--mountains=1', '--biomes=1', '--canopy=1', '--ext=1', '--hour=10.5']
const html = fs.readFileSync(path.join(dir, 'index.html'), 'utf8').replace('"args":[]', `"args":${JSON.stringify(args)}`)
fs.writeFileSync(path.join(dir, 'bridge-walk.html'), html)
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
  const ctx = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: 2, hasTouch: true, isMobile: true, recordVideo: { dir: out, size: { width, height } } })
  const page = await ctx.newPage()
  const log = []
  let busy = Promise.resolve(), done = false
  page.on('console', (m) => {
    const t = m.text()
    log.push(t)
    const s = t.match(/^SHOT (\S+)$/)
    if (s) busy = busy.then(() => page.screenshot({ path: path.join(out, `${s[1]}.png`) })).catch((e) => log.push('SHOTERR ' + e.message))
    if (/^BRIDGE DONE/.test(t)) done = true
  })
  page.on('pageerror', (e) => log.push('PAGEERROR ' + e.message))
  await page.goto(`http://127.0.0.1:${port}/bridge-walk.html`)
  const t0 = Date.now()
  while (!done && Date.now() - t0 < 240000) await page.waitForTimeout(500)
  await busy
  await page.waitForTimeout(500)
  const video = page.video()
  await ctx.close()
  if (video) fs.renameSync(await video.path(), path.join(out, 'bridge-walk.webm'))
  fs.writeFileSync(path.join(out, 'log.txt'), log.join('\n'))
  console.log(done ? 'OK' : 'TIMEOUT', log.filter((l) => /SHOT|BRIDGE|ERROR/.test(l)).join(' | '))
  await browser.close()
  server.close()
})
