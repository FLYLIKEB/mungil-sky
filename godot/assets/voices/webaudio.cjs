// Render the noise-free cues with the original's Web Audio nodes (OfflineAudioContext in
// Chromium, same graph as sound.js tone()/bronze() + echo, before the compressor) and
// compare with Godot's offline render.   node assets/voices/webaudio.cjs <godot dump.json>
const { chromium } = require('/Users/jwp/Developer/mungil-sky/node_modules/playwright')
const fs = require('fs')
const dump = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'))
;(async () => {
  const browser = await chromium.launch({ channel: 'chrome' })
  const page = await browser.newPage()
  const out = await page.evaluate(async ({ rate, names }) => {
    const res = {}
    for (const name of names) {
      const ctx = new OfflineAudioContext(1, rate * 8, rate)
      const mix = ctx.createGain()
      mix.connect(ctx.destination)
      const echo = ctx.createDelay(0.5), tail = ctx.createGain(), shade = ctx.createBiquadFilter()
      echo.delayTime.value = 0.143; shade.frequency.value = 2300; tail.gain.value = 0.19
      echo.connect(shade).connect(tail).connect(mix); tail.connect(echo)
      const quiet = 0.00001
      const envelope = (amp, start, d, g, a) => { amp.gain.setValueAtTime(quiet, start); amp.gain.linearRampToValueAtTime(g, start + a); amp.gain.exponentialRampToValueAtTime(quiet, start + d) }
      const tone = (hz, end, d, g, delay = 0, type = 'sine', a = 0.006) => {
        const osc = ctx.createOscillator(), amp = ctx.createGain(), start = delay
        osc.type = type; osc.frequency.setValueAtTime(hz, start); osc.frequency.exponentialRampToValueAtTime(end, start + d)
        envelope(amp, start, d, g, a); osc.connect(amp).connect(mix); amp.connect(echo); osc.start(start); osc.stop(start + d)
      }
      const bronze = (hz, g, delay = 0, len = 1.5) => { tone(hz, hz * 0.998, len, g, delay); tone(hz * 2.68, hz * 2.68, len * 0.42, g * 0.31, delay); tone(hz * 4.12, hz * 4.12, len * 0.16, g * 0.15, delay) }
      ;({
        ceramic: () => { bronze(764, 0.063, 0, 0.68); tone(186, 132, 0.09, 0.067, 0, 'triangle') },
        ready: () => bronze(1190, 0.079, 0, 0.85),
        warn: () => tone(167, 82, 0.55, 0.11, 0, 'triangle'),
        updraft: () => tone(312, 715, 1.1, 0.026, 0, 'sine', 0.21),
        bell_open: () => bronze(724, 0.026, 0, 2.6),
        jump_up: () => tone(146, 281, 0.18, 0.045, 0, 'triangle'),
      })[name]()
      res[name] = Array.from((await ctx.startRendering()).getChannelData(0))
    }
    return res
  }, { rate: dump.rate, names: Object.keys(dump.cues) })
  await browser.close()
  if (process.env.WA_OUT) fs.writeFileSync(process.env.WA_OUT, JSON.stringify(out))
  let worst = 0
  for (const [name, g] of Object.entries(dump.cues)) {
    const w = out[name]
    let e = 0, p = 0, gp = 0, dot = 0
    for (let i = 0; i < w.length; i++) { const a = g[i] || 0; e += (a - w[i]) ** 2; p += w[i] ** 2; gp += a * a; dot += a * w[i] }
    const err = Math.sqrt(e / p), corr = dot / Math.sqrt(p * gp), level = 10 * Math.log10(gp / p)
    worst = Math.max(worst, err)
    console.log(name.padEnd(10), 'rel. error', err.toFixed(4), 'correlation', corr.toFixed(5), 'level', level.toFixed(2), 'dB')
  }
  console.log('webaudio check:', worst < 0.1 ? 'PASS' : 'FAIL', '(worst rel. error', worst.toFixed(4) + ')')
  process.exit(worst < 0.1 ? 0 : 1)
})()
