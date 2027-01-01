// tools/ref/bake.cjs at another hour: node render/look/bake_hour.cjs <hour> <state> <outdir>
// (world.js setHour via the __mg hook, then the lead's bake runs unchanged.)
const lib = require('../../tools/ref/lib.cjs')
const reach = lib.reach
const hour = Number(process.argv.splice(2, 1)[0])
lib.reach = async (s, state) => {
  await reach(s, state)
  await s.page.evaluate((h) => window.__mg.setHour(h), hour)
  await s.step(2000)
}
require('../../tools/ref/bake.cjs')
