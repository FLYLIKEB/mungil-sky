const { chromium } = require('playwright')
const { pathToFileURL } = require('node:url')
const assert = require('node:assert/strict')
;(async () => {
  const browser = await chromium.launch({ channel: 'chrome', headless: true })
  const tag = process.argv[2] || 'after'
  const url = pathToFileURL(process.cwd() + '/' + (process.argv[3] || 'Mungil-Tea.html')).href
  const errors = []
  try {
    for (const side of [true, false]) {
      const page = await browser.newPage({ offline: true, viewport: { width: 1100, height: 740 } })
      page.on('pageerror', e => errors.push(e.message))
      await page.clock.install({ time: new Date(2026, 0, 1) })
      await page.clock.pauseAt(new Date(2026, 0, 1, 0, 1))
      await page.goto(url)
      const frames = async count => {
        for (let i = 0; i < count; i++) await page.clock.fastForward(80)
      }
      const snap = async (name, glide, ground = -1) => {
        const key = tag + '-' + (side ? 'side' : 'rear') + '-' + name
        const data = await page.evaluate(() => {
          const { ground, y, glide, folded, swim, view } = gameState
          return { ground, y, glide, folded, swim, view }
        })
        console.log(key, JSON.stringify(data))
        assert.equal(data.ground, ground)
        assert.equal(data.glide, glide)
        assert.equal(data.folded, name === 'fold')
        assert.equal(data.swim, false)
        assert.ok(Math.abs(data.view.yaw - (side && ground < 0 ? 1.572 : 0)) < .01)
        await page.screenshot({ path: 'v2-captures/' + key + '.png' })
      }
      await frames(2)
      const start = await page.locator('#start').boundingBox()
      await page.mouse.click(start.x + start.width/2, start.y + start.height/2)
      await page.mouse.move(550, 370)
      await page.mouse.wheel(0, -740)
      await page.keyboard.down('w')
      await frames(17)
      await page.keyboard.up('w')
      if (side) {
        await page.mouse.down()
        await page.mouse.move(288, 325)
        await page.mouse.up()
      }
      await frames(5)
      await snap('fall', false)
      await page.keyboard.press('Space')
      await frames(9)
      await snap('glide', true)
      await page.keyboard.press('Space')
      await frames(6)
      await snap('fold', false)
      await page.keyboard.press('Space')
      await frames(8)
      await snap('reopen', true)
      await page.keyboard.press('r')
      await frames(2)
      await snap('reset', false, 0)
      await page.close()
    }
    assert.deepEqual(errors, [])
  } finally {
    await browser.close()
  }
})()
