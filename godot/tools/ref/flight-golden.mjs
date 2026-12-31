// node tools/ref/flight-golden.mjs <out.json>: runs tools/golden/flight-cases.json
// through the original flight.js (read only) and records the pilot after every step.
import fs from 'fs'
const SRC = process.env.MUNGIL_SRC || '/Users/jwp/Developer/mungil-sky'
const F = await import(SRC + '/flight.js')
const H = await import(SRC + '/homes.js')
const cases = JSON.parse(fs.readFileSync(new URL('../golden/flight-cases.json', import.meta.url)))
const snap = (p, e) => [p.x, p.y, p.z, p.vx, p.vy, p.vz, p.ground, +!!p.glide, +!!p.swim, +!!p.climb, p.dive, p.stage, p.surge, p.plunge, p.trick || '', e || '', +!!p.leaving]
const out = {}
for (const [name, ops] of Object.entries(cases)) {
  const p = { cinematic: true }, rows = []
  for (const op of ops) {
    const [k, ...a] = op
    if (k === 'reset') F.reset(p, a[0], a[1])
    else if (k === 'set') Object.assign(p, a[0])
    else if (k === 'island') Object.assign(p, { ...F.islands[a[0]], ground: a[0] })
    else if (k === 'splash') {
      F.reset(p, 0, a[0]); const i = F.islands[a[0]]
      Object.assign(p, { x: i.x + i.r + 3, y: -14.95, vy: -10, ground: -1, glide: true })
      rows.push(snap(p, F.step(p, 1 / 60, 0, 0)))
    } else if (k === 'at_site') {
      const s = F.homes[a[0]], q = s.at(a[1], a[2]); p.x = q.x; p.z = q.z
      p.y = H.walkHeight(s, p, (await import(SRC + '/terrain.js')).height(F.islands[a[0]], p.x, p.z))
    } else if (k === 'action') { F.action(p); rows.push(snap(p)) }
    else if (k === 'step' || k === 'step_site') {
      let [dt, x, z, n, until] = a
      if (k === 'step_site') { const s = F.homes[p.ground]; [x, z] = [s.at(x, z).x - s.at(0, 0).x, s.at(a[1], a[2]).z - s.at(0, 0).z] }
      for (let i = 0; i < n; i++) {
        const e = F.step(p, dt, x, z); rows.push(snap(p, e))
        if (until === 'auto' && !p.auto) break
        if (until === 'summit' && e === 'summit') break
        if (e === 'rescue' && !until) break
      }
    }
  }
  out[name] = rows
}
fs.writeFileSync(process.argv[2] || '/tmp/flight-golden.json', JSON.stringify(out))
console.log(Object.entries(out).map(([k, v]) => k + ':' + v.length + ':' + [...new Set(v.map(r => r[15]).filter(Boolean))].join('/')).join('\n'))
