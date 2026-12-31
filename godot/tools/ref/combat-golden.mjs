// node tools/ref/combat-golden.mjs [out.json]
// Golden fights for tools/combat_check.gd, computed by the original modules
// (reference src-<BASELINE>, read only, copied to /tmp). Same scenario as
// autoplay-combat.test.js: the tour fights each island's first animal with
// fight()/tick()/step() at 60 Hz, with and without tea. One row per tick.
import fs from 'node:fs'
import path from 'node:path'
import { execFileSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'

const here = path.dirname(fileURLToPath(import.meta.url))
const BASELINE = process.env.MUNGIL_BASELINE || '4586c6b7'
const REFERENCE = process.env.MUNGIL_REFERENCE || '/Users/jwp/Developer-Previews/mungil-godot/reference'
const ORIGINAL = process.env.MUNGIL_ORIGINAL || '/Users/jwp/Developer/mungil-sky'
const out = process.argv[2] || path.join(here, '../golden/combat.json')
const src = `/tmp/mungil-combat-${BASELINE}`
execFileSync('rsync', ['-a', '--delete', '--exclude', 'node_modules', `${REFERENCE}/src-${BASELINE}/`, src + '/'])
if (!fs.existsSync(src + '/node_modules')) fs.symlinkSync(ORIGINAL + '/node_modules', src + '/node_modules')
const { createTour } = await import(src + '/autoplay.js')
const { reset, step } = await import(src + '/flight.js')
const { fresh, tick, fight } = await import(src + '/journey.js')

function duel(home, tea) {
  const p = {}
  reset(p, 3, home)
  const j = Object.assign(fresh(), { cups: 1, kills: 1, felled: [1] })
  if (tea) j.roast = j.bright = j.strong = 120
  const f = j.foes[home]
  if ([2, 5].includes(home)) { p.x = f.x + 1.8; p.z = f.z; f.active = true }
  const rows = []
  let press = '', said = ''
  const tour = createTour((id) => {
    press = id
    const kind = { cut: 'slash', heavy: 'heavy', roll: 'dodge' }[id]
    said = kind ? fight(p, j, kind) : ''
  }, [])
  tour.toggle(p, true)
  const dt = 1 / 60
  for (let n = 0; n < 60 * 40 && (f.hp || f.exit > 0); n++) {
    press = said = ''
    const move = tour.update(dt, p, j, 'play')
    const msg = tick(p, j, dt)
    for (let d = dt; d > 1e-8; d -= 1 / 120) step(p, Math.min(d, 1 / 120), move?.x || 0, move?.z || 0)
    rows.push([p.x, p.z, p.vx, p.vz, f.x, f.z, f.hp, f.wind || 0, !!f.active, f.cool || 0, j.hp, j.rest, tour.label, press, said, msg])
  }
  return { home, tea, rows }
}
const fights = []
for (const home of [4, 1, 2, 5, 0]) for (const tea of [false, true]) fights.push(duel(home, tea))
fs.mkdirSync(path.dirname(out), { recursive: true })
fs.writeFileSync(out, JSON.stringify({ baseline: BASELINE, fights }))
console.log(JSON.stringify({ out, fights: fights.map((f) => [f.home, f.tea, f.rows.length, f.rows.at(-1)[6]]) }))
