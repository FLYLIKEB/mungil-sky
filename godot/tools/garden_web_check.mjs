// Web side of the G1 check: the re-saved JSON must load in the original game (main.js resume:
// inspectSave, then j = {...fresh(), ...data.j}) with every original field unchanged.
//   node tools/garden_web_check.mjs <original web repo> <old-save.json> <resaved.json>
import { readFileSync } from 'node:fs'
const [web, oldPath, newPath] = process.argv.slice(2)
const { inspectSave } = await import(`${web}/save-guard.js`)
const { fresh } = await import(`${web}/journey.js`)
const oldRaw = readFileSync(oldPath, 'utf8'), newRaw = readFileSync(newPath, 'utf8')
const before = JSON.parse(oldRaw), saved = inspectSave(newRaw)
let fails = 0
const ok = (c, what) => { if (!c) { fails++; console.error('FAIL', what) } }
ok(saved?.data, 'inspectSave accepts the Godot save')
const j = { ...fresh(), ...saved.data.j }
const same = (a, b) => typeof a === 'number' ? Math.abs(a - b) <= Math.abs(b) * 1e-15 : JSON.stringify(a) === JSON.stringify(b)
let exact = 0, near = 0
for (const k of Object.keys(before.j)) {
  ok(same(j[k], before.j[k]), `j.${k}`)
  JSON.stringify(j[k]) === JSON.stringify(before.j[k]) ? exact++ : near++
}
for (const k of Object.keys(before)) if (k !== 'j') {
  ok(same(saved.data[k], before[k]), k)
  JSON.stringify(saved.data[k]) === JSON.stringify(before[k]) ? exact++ : near++
}
ok(j.garden?.v === 1 && Array.isArray(j.pantry) && j.ware?.kiln && j.brewWith, 'garden fields present')
console.log(`garden_web_check: ${fails ? 'FAIL' : 'PASS'} (${exact} fields byte-equal, ${near} within 1 ulp, ${fails} fails)`)
process.exit(fails ? 1 : 0)
