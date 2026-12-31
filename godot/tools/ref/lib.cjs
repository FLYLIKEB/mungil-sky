// Shared helpers for the reference tools. The original folder is only read.
const fs = require('fs')
const path = require('path')
const { execFileSync } = require('child_process')
const ORIGINAL = process.env.MUNGIL_ORIGINAL || '/Users/jwp/Developer/mungil-sky'
const REFERENCE = process.env.MUNGIL_REFERENCE || '/Users/jwp/Developer-Previews/mungil-godot/reference'
const BASELINE = process.env.MUNGIL_BASELINE || '4586c6b7'
const pw = require(ORIGINAL + '/node_modules/playwright')
const tmp = '/tmp/mungil-ref'
fs.mkdirSync(tmp, { recursive: true })

// A hooked copy of the baseline HTML in /tmp (window.__mg). Cached per sha.
function hooked(sha = BASELINE) {
  const src = `${REFERENCE}/Mungil-Tea-${sha}.html`
  const dst = `${tmp}/hooked-${sha}.v2.html` // v2: + window.__mgAnimal (patch-ref.cjs)
  if (!fs.existsSync(dst)) execFileSync('node', [path.join(__dirname, 'patch-ref.cjs'), src, dst], { stdio: 'inherit' })
  return dst
}

function exporterSource() {
  const out = `${tmp}/exporter.js`
  if (!fs.existsSync(out))
    execFileSync(ORIGINAL + '/node_modules/.bin/esbuild', [path.join(__dirname, 'exporter-entry.mjs'), '--bundle', '--minify', '--format=iife', '--outfile=' + out],
      { env: { ...process.env, NODE_PATH: ORIGINAL + '/node_modules' }, stdio: 'inherit' })
  return fs.readFileSync(out, 'utf8')
}

// Fixed clock: every page sees the same performance.now/rAF time, advanced only
// by advance(ms). Wind, water and idle poses then match the Godot capture.
const clockInit = `(() => {
  let now = 0; const queue = [];
  performance.now = () => now; Date.now = () => 1798732800000 + now;
  window.requestAnimationFrame = (f) => { queue.push(f); return queue.length };
  window.cancelAnimationFrame = () => {};
  window.__advance = (ms, step = 1000 / 60) => {
    for (let t = 0; t < ms; t += step) { now += step; const run = queue.splice(0); for (const f of run) f(now) }
  };
})()`

async function open({ sha = BASELINE, width = 1280, height = 800, touch = false, fixedClock = true, dsf = touch ? 3 : 1 } = {}) {
  const browser = await pw.chromium.launch({ channel: 'chrome', args: ['--enable-gpu', '--ignore-gpu-blocklist'] })
  const ctx = await browser.newContext({ viewport: { width, height }, hasTouch: touch, isMobile: touch, deviceScaleFactor: dsf, offline: true })
  if (fixedClock) await ctx.addInitScript(clockInit)
  const page = await ctx.newPage()
  page.on('pageerror', (e) => console.error('pageerror', e.message))
  await page.goto('file://' + hooked(sha))
  const step = async (ms) => (fixedClock ? page.evaluate((m) => window.__advance(m), ms) : page.waitForTimeout(ms))
  await step(1500)
  return { browser, page, step, touch }
}

// States the original can reach from a clean profile.
async function reach(s, state) {
  const { page, step } = s
  const tap = (sel) => (s.touch ? page.tap(sel) : page.click(sel))
  if (state === 'title') return
  await tap('#start')
  for (let i = 0; i < 600 && !(await page.evaluate(() => window.gameState && gameState.mode === 'prologue')); i++) await step(50)
  await step(1200)
  if (state === 'prologue') return
  await page.locator('#ruins header button').nth(1).click()
  for (let i = 0; i < 600 && (await page.evaluate(() => __mg.mode)) !== 'play'; i++) await step(50)
  await step(2500)
}

module.exports = { ORIGINAL, REFERENCE, BASELINE, pw, hooked, exporterSource, open, reach, tmp }
