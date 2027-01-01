// Frame time of a web export in WebKit, per Look profile (render/look REPORT).
//   node render/look/perf_web.cjs <web export dir> [seconds=10] [WxH=390x844] [pixel ratio=1.5]
// Writes index-<name>.html copies whose Godot args differ only in --look/--quality,
// serves the folder, and samples requestAnimationFrame intervals after a warm-up.
const fs = require('fs'), path = require('path'), http = require('http')
const { pw } = require('../../tools/ref/lib.cjs')
const [dir, secs = '10', size = '390x844', ratio = '1.5'] = process.argv.slice(2)
const [width, height] = size.split('x').map(Number)
const all = { original: ['--look=original'], 'new-high': ['--look=new', '--quality=high'], 'new-medium': ['--look=new', '--quality=medium'], 'new-low': ['--look=new', '--quality=low'],
  'new-nostencil': ['--look=new', '--look_skip=stencil'], 'new-nograss': ['--look=new', '--look_skip=grass'], 'new-nopost': ['--look=new', '--look_skip=post'], 'new-cel-only': ['--look=new', '--look_skip=stencil,grass,post'], 'new-noair': ['--look=new', '--look_skip=air'], 'new-nocel': ['--look=new', '--look_skip=cel'] }
// RUNS=original,new-nostencil picks a subset (default: the four profiles)
const runs = Object.fromEntries((process.env.RUNS || 'original,new-high,new-medium,new-low').split(',').map((k) => [k, all[k]]))
const html = fs.readFileSync(path.join(dir, 'index.html'), 'utf8')
for (const [name, args] of Object.entries(runs))
  fs.writeFileSync(path.join(dir, `index-${name}.html`), html.replace('"args":[]', `"args":${JSON.stringify(['--', '--mode=play', '--ratio=' + ratio, ...args])}`))
const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png' }
const server = http.createServer((q, r) => {
  const f = path.join(dir, decodeURIComponent(q.url.split('?')[0]))
  if (!fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); return r.end() }
  r.writeHead(200, { 'Content-Type': types[path.extname(f)] || 'application/octet-stream' })
  fs.createReadStream(f).pipe(r)
})
server.listen(0, '127.0.0.1', async () => {
  const port = server.address().port, out = {}
  const browser = await pw.webkit.launch({ headless: process.env.HEADED !== '1' })
  for (const name of Object.keys(runs)) {
    const ctx = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: 3, hasTouch: true })
    const page = await ctx.newPage()
    const logs = []
    page.on('console', (m) => logs.push(m.text()))
    page.on('pageerror', (e) => logs.push('PAGEERROR ' + e.message))
    let crashed = false
    page.on('crash', () => { crashed = true })
    try {
    await page.goto(`http://127.0.0.1:${port}/index-${name}.html`)
    await page.waitForFunction(() => /SHOT|LOOK|Soljae/.test(document.title) || performance.now() > 25000, null, { timeout: 120000 }).catch(() => {})
    await page.waitForTimeout(15000)  // load + shader compile + settle
    const d = await page.evaluate((ms) => new Promise((done) => {
      const t = []; let last = 0; const end = performance.now() + ms
      const tick = (now) => { if (last) t.push(now - last); last = now; now < end ? requestAnimationFrame(tick) : done(t) }
      requestAnimationFrame(tick)
    }), Number(secs) * 1000)
    d.sort((a, b) => a - b)
    const q = (p) => +d[Math.min(d.length - 1, Math.floor(p * d.length))].toFixed(2)
    out[name] = { frames: d.length, mean: +(d.reduce((a, b) => a + b, 0) / d.length).toFixed(2), p50: q(0.5), p90: q(0.9), p99: q(0.99), max: q(1), look: logs.filter((l) => l.startsWith('LOOK')).join(' ') }
    await page.screenshot({ path: path.join(dir, `perf-${name}-r${ratio}.png`) })
    console.log(name, JSON.stringify(out[name]))
    } catch (e) {
      out[name] = { error: String(e.message).split('\n')[0], crashed }
      console.log(name, 'FAILED', out[name].error)
    }
    fs.writeFileSync(path.join(dir, `log-${name}.txt`), logs.join('\n'))
    await ctx.close().catch(() => {})
  }
  await browser.close(); server.close()
  fs.writeFileSync(path.join(dir, `perf-r${ratio}.json`), JSON.stringify(out, null, 1))
})
