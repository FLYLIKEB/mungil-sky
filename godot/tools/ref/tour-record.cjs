// node tools/ref/tour-record.cjs <outdir> [seconds]
// The original from the play start with ▷ 자동 여행 turned on (P key, or the
// lily menu's 자동 여행 petal with TOUCH=1), on the fixed clock: frames/NNNN.png at 30 fps,
// trace.json [t, x, y, z, task, ground, camX, camY, camZ, elapsed] every 1/60 s
// (elapsed: main.js play clock; its steps are the original's real dt) and
// start.json (journey, player, view) for game/soljae.gd --tour=<start.json>.
// env SIZE=390x844 TOUCH=1 DSF=2 for the phone view. FRAMES=0 skips pictures.
const fs = require('fs')
const { open, reach } = require('./lib.cjs')
const [out = '/tmp/mungil-tour', seconds = '8'] = process.argv.slice(2)
;(async () => {
  fs.rmSync(out, { recursive: true, force: true }); fs.mkdirSync(out + '/frames', { recursive: true })
  const [width, height] = (process.env.SIZE || '1280x800').split('x').map(Number), touch = !!process.env.TOUCH
  const s = await open({ width, height, touch, dsf: Number(process.env.DSF || (touch ? 2 : 1)) })
  await reach(s, 'play')
  const state = () => s.page.evaluate(() => { const g = window.gameState, c = __mg.camera.position; return { j: g.journey, task: g.task, tour: g.tour, elapsed: g.elapsed, p: { x: g.x, y: g.y, z: g.z, ground: g.ground, home: g.home, stage: g.stage, won: g.won }, view: __mg.view, cam: [c.x, c.y, c.z] } })
  fs.writeFileSync(out + '/start.json', JSON.stringify(await state()))
  // Phone: the lily menu's 자동 여행 petal (#tour itself is hidden in the HUD).
  if (touch) { await s.page.tap('#lilyMenu'); await s.step(400); await s.page.tap('[data-pick=tour]') } else await s.page.keyboard.press('KeyP')
  const trace = [], frames = process.env.FRAMES !== '0'
  for (let k = 0; k <= Math.round(Number(seconds) * 60); k++) {
    if (frames && k % 2 === 0) await s.page.screenshot({ path: `${out}/frames/${String(k / 2).padStart(4, '0')}.png` })
    const g = await state()
    trace.push([k / 60, g.p.x, g.p.y, g.p.z, g.task, g.p.ground, ...g.cam, g.elapsed])
    await s.step(1000 / 60)
  }
  fs.writeFileSync(out + '/trace.json', JSON.stringify(trace))
  const tasks = []
  for (const r of trace) if (tasks.at(-1)?.[1] !== r[4]) tasks.push([r[0], r[4]])
  console.log(JSON.stringify({ out, ticks: trace.length, tasks }))
  await s.browser.close()
})()
