// water-look: web (WebGL2, WebKit) frame time at a beach (the screen is all shallow water), water.caustic/clear off and on, twice interleaved.
// (copy of sea_look_perf.cjs)
//   node tools/water_look_perf.cjs <web export dir> <tune house json> [seconds=10] [WxH=390x844] [pixel ratio=1.5]
// Writes tune-off.json / tune-on.json (house values + sea.new) and index-sea.html (holds the swimmer
// with --sea_hold), serves the folder, samples requestAnimationFrame intervals after a warm-up,
// and saves a screenshot of each run next to the export.
const fs = require('fs'), path = require('path'), http = require('http')
const { pw } = require('./ref/lib.cjs')
const [dir, house, secs = '10', size = '390x844', ratio = '1.5'] = process.argv.slice(2)
const [width, height] = size.split('x').map(Number)
const spots = { beach: '-23.31,-15.2,33.29,2.3,0.5' }
const base = JSON.parse(fs.readFileSync(house, 'utf8'))
const extra = JSON.parse(process.env.EXTRA || '{}')  // EXTRA='{"sea.fish":0}': more keys on the "on" run (what costs what)
for (const on of [0, 1]) fs.writeFileSync(path.join(dir, `tune-${on ? 'on' : 'off'}.json`), JSON.stringify({ ...base, ...(on ? extra : { 'water.caustic': 0, 'water.clear': 0 }) }))
const html = fs.readFileSync(path.join(dir, 'index.html'), 'utf8')
for (const [name, at] of Object.entries(spots))
  fs.writeFileSync(path.join(dir, `index-${name}.html`), html.replace('"args":[]', `"args":${JSON.stringify(['--', '--mode=play', '--ratio=' + ratio, '--grass=1', '--trees=1', '--canopy=1', '--sea_hold=' + at])}`))
const types = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.pck': 'application/octet-stream', '.png': 'image/png', '.json': 'application/json' }
const server = http.createServer((q, r) => {
  const f = path.join(dir, decodeURIComponent(q.url.split('?')[0]))
  if (!fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); return r.end() }
  r.writeHead(200, { 'Content-Type': types[path.extname(f)] || 'application/octet-stream', 'Cache-Control': 'no-store' })
  fs.createReadStream(f).pipe(r)
})
server.listen(0, '127.0.0.1', async () => {
  const port = server.address().port, out = {}
  const browser = await pw.webkit.launch({ headless: true })
  for (const spot of Object.keys(spots)) for (const [on, run] of [['off', 1], ['on', 1], ['off', 2], ['on', 2]]) {
    const name = `${spot}-${on}-${run}`
    if (process.env.RUNS && !process.env.RUNS.split(',').includes(name)) continue  // RUNS=floor-off,... picks some
    const ctx = await browser.newContext({ viewport: { width, height }, deviceScaleFactor: 3, hasTouch: true })
    const page = await ctx.newPage()
    const logs = []
    page.on('console', (m) => logs.push(m.text()))
    page.on('pageerror', (e) => logs.push('PAGEERROR ' + e.message))
    try {
      await page.goto(`http://127.0.0.1:${port}/index-${spot}.html?tune=tune-${on}.json`)
      await page.waitForTimeout(30000)  // load, shader compile, settle under water
      const d = await page.evaluate((ms) => new Promise((done) => {
        const t = []; let last = 0; const end = performance.now() + ms
        const tick = (now) => { if (last) t.push(now - last); last = now; now < end ? requestAnimationFrame(tick) : done(t) }
        requestAnimationFrame(tick)
      }), Number(secs) * 1000)
      d.sort((a, b) => a - b)
      const mean = d.reduce((a, b) => a + b, 0) / d.length
      out[name] = { frames: d.length, mean_ms: +mean.toFixed(2), p50_ms: +d[Math.floor(d.length * 0.5)].toFixed(2), p90_ms: +d[Math.floor(d.length * 0.9)].toFixed(2), max_ms: +d[d.length - 1].toFixed(2) }
      await page.screenshot({ path: path.join(dir, `perf-${name}.png`) })
    } catch (e) { out[name] = { error: String(e) } }
    out[name].errors = logs.filter((l) => /ERROR|error/.test(l)).slice(0, 5)
    console.log(name, JSON.stringify(out[name]))
    await ctx.close()
  }
  await browser.close()
  server.close()
  fs.writeFileSync(path.join(dir, process.env.RUNS ? 'water-look-perf-rerun.json' : 'water-look-perf.json'), JSON.stringify(out, null, 1))
})
