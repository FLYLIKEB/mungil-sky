// node fox-contact-check.cjs /path/to/Mungil-Preview.html /path/to/captures
// No fixture injection. Real P/G/, inputs and canvas orbit, with a paused clock for captures.
const fs = require('node:fs')
const path = require('node:path')
const { pathToFileURL } = require('node:url')
const { chromium } = require('playwright')
const assert = require('node:assert/strict')
const source = path.resolve(process.argv[2] || 'Mungil-Preview.html')
const out = path.resolve(process.argv[3] || __dirname + '/../fox-before')
fs.mkdirSync(out, { recursive: true })
const log = path.join(out, 'frames.jsonl')
const metadata = { source, sha256: require('node:crypto').createHash('sha256').update(fs.readFileSync(source)).digest('hex') }
fs.writeFileSync(log, JSON.stringify(metadata) + '\n')
console.log(out, metadata)
;(async () => {
  const browser = await chromium.launch({ headless: true, channel: 'chrome', args: ['--disable-background-networking', '--disable-audio-output'] })
  const page = await browser.newPage({ offline: true, viewport: {width: 1120, height: 700} })
  const errors = []
  page.on('pageerror', e => { errors.push(e.message); console.error(e.message) })
  page.on('request', r => { if (!r.url().startsWith('file:')) errors.push(r.url()) })
  let n = 0, lastTask = '', state
  const tick = async (ms = 96) => {
    await page.clock.fastForward(ms)
    state = await page.evaluate(() => {
      const { task, elapsed, mode, tour, fox, petting, x, y, z } = window.gameState
      return { task, elapsed, mode, tour, fox, ...petting, x, y, z }
    })
    if (lastTask !== state.task) console.log('task', lastTask = state.task, state.elapsed)
    return state
  }
  const snap = async label => {
    const file = String(++n).padStart(3,'0') + '-' + label + '.png'
    await page.screenshot({ path: path.join(out, file) })
    fs.appendFileSync(log, JSON.stringify({ file, ...state }) + '\n')
    console.log(file, state.age.toFixed(3), state.handGap.toFixed(4))
  }
  const orbit = async dx => {
    await page.mouse.move(560, 410)
    await page.mouse.down()
    await page.mouse.move(560 + dx, 410)
    await page.mouse.up()
    await tick(18)
  }
  const angles = async name => {
    await orbit(-115)
    await snap(name + '-side')
    await orbit(393)
    await snap(name + '-opposite')
    await orbit(-278)
  }
  try {
    const anchor = new Date('2026-12-30T00:00:00Z')
    await page.clock.install({ time: anchor })
    await page.clock.pauseAt(new Date(+anchor + 60000))
    await page.goto(pathToFileURL(source).href, {timeout:90000})
    await tick()
    await page.keyboard.press('Enter')
    await tick()
    assert.equal(state.mode, 'play')
    await page.keyboard.press('p')
    await tick()
    assert.ok(state.tour)
    const captured = new Set()
    let previous = '', next = 0
    for (let i = 0; i < 390; i++) {
      await tick(!state.kind && !state.task.includes('여우') ? 265 : 90)
      const label = state.kind === 'back' ? ['','sniff','eyes','back'][state.fox.trust] : state.kind
      if (!label) {
        if (state.elapsed > 30 && !state.task.includes('여우')) break
        continue
      }
      if (label !== previous) {
        await snap('p-' + label + '-enter')
        previous = label
        next = state.age + .31
      }
      if (!captured.has(label) && state.contact && state.handGap < .001) {
        captured.add(label)
        await snap('p-' + label + '-contact')
        if (label !== 'play') await angles('p-' + label)
      } else if (state.age >= next) {
        await snap('p-' + label + '-motion')
        next = state.age + .32
      }
      if (label === 'play' && state.age > .75) break
    }
    console.log('auto contacts', [...captured])
    if (state.tour) await page.keyboard.press('p')
    await tick()
    // Auto advances directly to the next action. Let each full recovery play out separately.
    for (const [label, key] of [['back','g'], ['belly',',']]) {
      await page.keyboard.press(key)
      let started = false, contact = false, next = 0
      for (let i = 0; i < 70; i++) {
        await tick()
        if (state.kind !== label) {
          if (started) {
            await snap('manual-' + label + '-released')
            break
          }
          continue
        }
        started = true
        if (state.contact && state.handGap < .001 && !contact) {
          contact = true
          await snap('manual-' + label + '-contact')
          await angles('manual-' + label)
        } else if (state.age >= next) {
          await snap('manual-' + label + (next ? '-motion' : '-enter'))
          next = state.age + (state.age > 3.6 ? .16 : .36)
        }
      }
      assert.ok(started && contact && !state.kind, label + ' did not complete')
    }
    assert.deepEqual(errors, [])
    console.log('complete', n, out)
  } catch (e) {
    console.error(state, errors)
    await page.screenshot({path:path.join(out,'failure.png')}).catch(()=>{})
    throw e
  } finally {
    await browser.close()
  }
})().catch(e => { console.error(e); process.exitCode = 1 })
