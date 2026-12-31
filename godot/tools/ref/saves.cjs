// node tools/ref/saves.cjs <outdir>: the original's own localStorage save at
// fresh start (prologue step 0), after skipping the prologue, and after 3 s of play.
const fs = require('fs')
const { open, reach } = require('./lib.cjs')
const out = process.argv[2] || '/tmp/mungil-saves'
fs.mkdirSync(out, { recursive: true })
;(async () => {
  const s = await open({ width: 390, height: 844, touch: true })
  const get = () => s.page.evaluate(() => localStorage.getItem('mungil.tea.v2'))
  fs.writeFileSync(out + '/title.json', String(await get()))
  await reach(s, 'prologue')
  fs.writeFileSync(out + '/prologue.json', String(await get()))
  await s.page.locator('#ruins header button').nth(1).click()
  for (let i = 0; i < 600 && (await s.page.evaluate(() => __mg.mode)) !== 'play'; i++) await s.step(50)
  fs.writeFileSync(out + '/play.json', String(await get()))
  await s.step(3000)
  fs.writeFileSync(out + '/play3s.json', String(await get()))
  console.log('ok', out)
  await s.browser?.close?.()
  process.exit(0)
})()
