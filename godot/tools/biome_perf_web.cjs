// systems/biomes: web frame time, biome.on 0 vs 1, in WebKit (tree_perf_web.cjs, same method).
//   node tools/biome_perf_web.cjs <web export dir> [seconds=8] [WxH=390x844] [pixel ratio=1.5]
// Tune files tune-<spot>-<on>.json in the export dir (?tune=, the build's own test files; never live/tune.json).
const fs = require('fs'), path = require('path'), http = require('http')
const { pw } = require('./ref/lib.cjs')
const [dir, secs = '8', size = '390x844', ratio = '1.5'] = process.argv.slice(2)
const [width, height] = size.split('x').map(Number)
const spots = (process.env.SPOTS || '솔바람뜰.fire,빈 다실.den').split(',')
const runs = []
for (const s of spots) for (const on of [0, 1, 0, 1]) runs.push([s, on])
const html = fs.readFileSync(path.join(dir, 'index.html'), 'utf8')
fs.writeFileSync(path.join(dir, 'index-perf.html'), html.replace('"args":[]', `"args":${JSON.stringify(['--', '--mode=play', '--ratio=' + ratio, '--grass=1', '--trees=1', '--biomes=1'])}`))
const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png', '.json': 'application/json' }
const server = http.createServer((q, r) => {
  const f = path.join(dir, decodeURIComponent(q.url.split('?')[0]))
  if (!fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); return r.end() }
  r.writeHead(200, { 'Content-Type': types[path.extname(f)] || 'application/octet-stream' })
  fs.createReadStream(f).pipe(r)
})
server.listen(0, '127.0.0.1', async () => {
  const port = server.address().port, out = {}
  const browser = await pw.webkit.launch({ headless: true })
  for (const [spot, on] of runs) {
    const name = `${spot}-${on}`
    const tune = `tune-${runs.findIndex((r) => r[0] === spot)}-${on}.json`
    fs.writeFileSync(path.join(dir, tune), JSON.stringify({ 'biome.on': on, goto: spot }))
    const ctx = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: 3, hasTouch: true })
    const page = await ctx.newPage()
    const logs = []
    page.on('console', (m) => logs.push(m.text()))
    try {
      await page.goto(`http://127.0.0.1:${port}/index-perf.html?tune=${tune}`)
      await page.waitForTimeout(25000)  // load + shader compile + the trees and the kinds' maps + settle
      const d = await page.evaluate((ms) => new Promise((done) => {
        const t = []; let last = 0; const end = performance.now() + ms
        const tick = (now) => { if (last) t.push(now - last); last = now; now < end ? requestAnimationFrame(tick) : done(t) }
        requestAnimationFrame(tick)
      }), Number(secs) * 1000)
      d.sort((a, b) => a - b)
      const q = (p) => +d[Math.min(d.length - 1, Math.floor(p * d.length))].toFixed(2)
      const r = { frames: d.length, mean: +(d.reduce((a, b) => a + b, 0) / d.length).toFixed(2), p50: q(0.5), p90: q(0.9), p99: q(0.99), max: q(1) }
      ;(out[name] = out[name] || []).push(r)
      await page.screenshot({ path: path.join(dir, `perf-${spot.replace(/\W+/g, '_')}-${on}.png`) })
      console.log(name, JSON.stringify(r), logs.filter((l) => /Biomes|ERROR/.test(l)).slice(0, 3).join(' | '))
    } catch (e) {
      console.log(name, 'FAILED', String(e.message).split('\n')[0])
    }
    await ctx.close().catch(() => {})
  }
  await browser.close(); server.close()
  fs.writeFileSync(path.join(dir, `perf-r${ratio}.json`), JSON.stringify(out, null, 1))
})
