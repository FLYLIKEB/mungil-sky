// HUD overlay for desktop recordings (no original function). Desktop Godot draws no
// Korean text (ui/web_layer.gd is web only), so this replays a Hud.put log on the
// real ui/web/play.html + styles.css in Chromium, exactly as WebLayer's glue would,
// and screenshots the DOM with a transparent background whenever it changes.
//   node tools/ref/hud-overlay.cjs <hud.json from a demo --hud=> <out dir> [fps=30] [scale=2]
// Writes <out dir>/NNNNN.png and list.txt (ffmpeg concat with durations). Then:
//   ffmpeg -i game.avi -f concat -safe 0 -i <out dir>/list.txt \
//     -filter_complex "[0:v]scale=780:1688[b];[b][1:v]overlay=format=auto" out.mp4
const fs = require('fs')
const path = require('path')
const ORIGINAL = process.env.MUNGIL_ORIGINAL || '/Users/jwp/Developer/mungil-sky'
const pw = require(ORIGINAL + '/node_modules/playwright')
const [logPath, out, fpsArg, scaleArg] = process.argv.slice(2)
const fps = Number(fpsArg || 30), scale = Number(scaleArg || 2)
const log = JSON.parse(fs.readFileSync(logPath, 'utf8'))
const web = path.join(__dirname, '../../ui/web')
// the play fragments ui/web_layer.gd adds (lily.css, garden_making, combat_turn, guest_tea)
const read = (f) => (fs.existsSync(path.join(web, f)) ? fs.readFileSync(path.join(web, f), 'utf8') : '')
const css = ['styles.css', 'lily.css', 'garden_making.css', 'combat_turn.css', 'guest_tea.css'].map(read).join('\n')
const html = ['play.html', 'garden_making.html', 'combat_turn.html', 'guest_tea.html'].map(read).join('\n')
fs.mkdirSync(out, { recursive: true })

;(async () => {
  const browser = await pw.chromium.launch({ channel: 'chrome' })  // the installed Chrome, as lib.cjs
  const page = await browser.newPage({ viewport: { width: 390, height: 844 }, deviceScaleFactor: scale, hasTouch: true, isMobile: true })
  await page.setContent(`<!doctype html><html class="touchInput"><head><meta name="viewport" content="width=device-width,initial-scale=1">
<style>${css}</style><style>html,body{background:transparent!important;margin:0}*{animation-play-state:paused!important;transition:none!important}</style></head>
<body><div id="mgUi">${html}</div></body></html>`)
  await page.evaluate(() => {
    // ui/web_layer.gd GLUE put()
    window.put = (id, prop, value) => {
      const el = document.getElementById(id)
      if (!el) return
      if (prop === 'text') el.textContent = value
      else if (prop === 'html') el.innerHTML = value
      else if (prop === 'hidden') el.hidden = !!value
      else if (prop === 'modal') { if (value && !el.open) el.showModal(); else if (!value && el.open) el.close() }
      else if (prop.startsWith('class:')) el.classList.toggle(prop.slice(6), !!value)
      else if (prop.startsWith('attr:')) value === null ? el.removeAttribute(prop.slice(5)) : el.setAttribute(prop.slice(5), value)
      else if (prop.startsWith('style:')) el.style.setProperty(prop.slice(6), value)
    }
  })
  const puts = log.puts
  const step = log.fps / fps
  const total = Math.floor(log.frames / step)
  let k = 0, shot = -1, n = 0
  const list = []
  for (let f = 0; f < total; f++) {
    const upto = f * step
    const batch = []
    while (k < puts.length && puts[k][0] <= upto) batch.push(puts[k++])
    if (batch.length) await page.evaluate((b) => { for (const [, id, prop, v] of b) window.put(id, prop, v) }, batch)
    if (batch.length || shot < 0) {
      if (shot >= 0) list.push(`file '${path.join(out, String(n - 1).padStart(5, '0') + '.png')}'\nduration ${((f - shot) / fps).toFixed(4)}`)
      await page.screenshot({ path: path.join(out, String(n).padStart(5, '0') + '.png'), omitBackground: true })
      shot = f
      n++
    }
  }
  list.push(`file '${path.join(out, String(n - 1).padStart(5, '0') + '.png')}'\nduration ${((total - shot) / fps).toFixed(4)}`)
  list.push(`file '${path.join(out, String(n - 1).padStart(5, '0') + '.png')}'`)
  fs.writeFileSync(path.join(out, 'list.txt'), list.join('\n') + '\n')
  console.log(`hud-overlay: ${n} states over ${total} frames at ${fps} fps`)
  await browser.close()
})()
