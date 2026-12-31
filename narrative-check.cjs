const { chromium } = require('playwright')
const assert = require('node:assert/strict')
const { pathToFileURL } = require('node:url')
const path = require('node:path')
const fs = require('node:fs')
const capture = path.join(__dirname, 'v2-captures')
const game = pathToFileURL(path.join(__dirname, 'Mungil-Tea.html')).href

async function check(browser, mobile) {
  const kind = mobile ? 'mobile' : 'desktop'
  const page = await browser.newPage({
    viewport: mobile ? { width: 390, height: 844 } : { width: 1280, height: 800 },
    hasTouch: mobile,
    isMobile: mobile,
    offline: true,
  })
  const failures = []
  page.on('pageerror', (e) => failures.push(e.message))
  page.on('console', (m) => {
    if (m.type() === 'error') failures.push(m.text())
  })
  page.on('request', (r) => {
    if (!r.url().startsWith('file:')) failures.push(r.url())
  })
  const wait = (fn, arg) => page.waitForFunction(fn, arg, { timeout: 30000 })
  const scene = (id) =>
    wait((id) => gameState.narrative.current === id && !document.getElementById('teaStory').hidden, id)
  const snap = async (name) => {
    await page.waitForTimeout(440)
    const view = await page.evaluate(() => {
      const box = document.getElementById('teaStory'),
        r = box.getBoundingClientRect()
      const overlap = [
        ...document.querySelectorAll('#hud button,#stick,#toast:not(:empty),#mission,#keys'),
      ]
        .filter((el) => {
          const b = el.getBoundingClientRect()
          return (
            b.width &&
            b.height &&
            b.right > r.left &&
            b.left < r.right &&
            b.top < r.bottom &&
            b.bottom > r.top
          )
        })
        .map((el) => el.id)
      return {
        id: gameState.narrative.current,
        visible: r.width > 0 && r.height > 0,
        fits:
          r.left >= 0 &&
          r.top >= 0 &&
          r.right <= innerWidth &&
          r.bottom <= innerHeight &&
          box.scrollWidth <= box.clientWidth,
        pass: getComputedStyle(box).pointerEvents === 'none',
        overlap,
        text: box.innerText,
      }
    })
    await page.screenshot({ path: path.join(capture, 'story-' + kind + '-' + name + '.png') })
    console.log(kind, name, JSON.stringify(view))
    assert(view.visible && view.fits && view.pass)
    assert(!view.text.includes('센리큐'))
    if (view.overlap.length) failures.push(name + ' overlaps ' + view.overlap.join(','))
  }
  try {
    await page.goto(game)
    await wait(() => window.gameState?.mode === 'intro')
    if (mobile) await page.tap('#start')
    else await page.click('#start')
    await scene('kettle')
    await snap('start')
    if (mobile) {
      const cdp = await page.context().newCDPSession(page)
      const stick = await page.locator('#stick').boundingBox()
      const touch = (type, touchPoints) => cdp.send('Input.dispatchTouchEvent', { type, touchPoints })
      await touch('touchStart', [{ x: stick.x + stick.width / 2, y: stick.y + stick.height * 0.14 }])
      try {
        await wait(() => gameState.z < -1.5)
      } finally {
        await touch('touchEnd', [])
      }
    } else {
      await page.keyboard.down('w')
      try {
        await wait(() => gameState.z < -1.5)
      } finally {
        await page.keyboard.up('w')
      }
    }
    await wait(() => gameState.near === 'pick')
    if (mobile) await page.tap('#use')
    else await page.keyboard.press('e')
    await wait(() => gameState.journey.water > 0)
    await scene('map')
    await snap('spring')
    if (mobile) await page.tap('#guide')
    else await page.keyboard.press('f')
    await wait(() => gameState.glide)
    await scene('crossing')
    await snap('flight')
    await wait(() => gameState.ground === 1)
    await scene('oribe')
    await snap('landing')
    await wait(() => gameState.stage === 1)
    assert.deepEqual(failures, [])
  } catch (e) {
    console.error(
      kind,
      failures,
      await page.evaluate(() => {
        const s = window.gameState
        return [s?.mode, s?.ground, s?.stage, s?.near, s?.x, s?.z, s?.narrative]
      }),
    )
    throw e
  } finally {
    await page.close()
  }
}
;(async () => {
  fs.mkdirSync(capture, { recursive: true })
  const browser = await chromium.launch({ channel: 'chrome' })
  try {
    const failures = []
    for (const mobile of [false, true])
      try {
        await check(browser, mobile)
      } catch (e) {
        failures.push(e)
      }
    if (failures.length) throw new AggregateError(failures)
    console.log('STORY PASS')
  } finally {
    await browser.close()
  }
})()
