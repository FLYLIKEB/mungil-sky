// node tools/ref/record.cjs <drive> <outdir> [seconds]
// Plays a key timeline (tools/ref/drives.json) into the original from the play
// start, with the fixed clock: frames/NNNN.png at 30 fps and trace.json
// (player and camera every 1/60 s) for comparison with game/soljae.gd --track.
// env SIZE=390x844 TOUCH=1 DSF=2 for the phone view.
const fs = require('fs')
const path = require('path')
const { open, reach } = require('./lib.cjs')
const [drive = 'walk', out = '/tmp/mungil-rec', seconds = '8'] = process.argv.slice(2)
const KEY = { move_forward: 'KeyW', move_back: 'KeyS', move_left: 'KeyA', move_right: 'KeyD', jump: 'Space' }
;(async () => {
  const timeline = JSON.parse(fs.readFileSync(path.join(__dirname, 'drives.json'), 'utf8'))[drive].slice()
  fs.rmSync(out, { recursive: true, force: true }); fs.mkdirSync(out + '/frames', { recursive: true })
  const [width, height] = (process.env.SIZE || '390x844').split('x').map(Number)
  const s = await open({ width, height, touch: !!process.env.TOUCH, dsf: Number(process.env.DSF || 2) })
  await reach(s, 'play')
  const trace = []
  const ticks = Math.round(Number(seconds) * 60)
  for (let k = 0; k <= ticks; k++) {
    const t = k / 60
    while (timeline.length && timeline[0][0] <= t + 1e-9) {
      const [, action, down] = timeline.shift()
      await (down ? s.page.keyboard.down(KEY[action]) : s.page.keyboard.up(KEY[action]))
    }
    if (k % 2 === 0) await s.page.screenshot({ path: `${out}/frames/${String(k / 2).padStart(4, '0')}.png` })
    trace.push(await s.page.evaluate((t) => { const p = __mg.p, c = __mg.camera.position; return [t, p.x, p.y, p.z, c.x, c.y, c.z] }, t))
    await s.step(1000 / 60)
  }
  fs.writeFileSync(out + '/trace.json', JSON.stringify(trace))
  console.log(JSON.stringify({ frames: Math.floor(ticks / 2) + 1, out }))
  await s.browser.close()
})()
