// Offline Chrome. Each viewport starts in a separate, empty browser context.
const { chromium } = require('playwright')
const { pathToFileURL } = require('node:url')
const assert = require('node:assert/strict')

;(async () => {
  const browser = await chromium.launch({ channel: 'chrome' })
  try {
    for (const [width, height, touch] of [[390, 844, true], [844, 390, true], [1280, 800, false]]) {
      const page = await browser.newPage({
        viewport: { width, height }, offline: true, hasTouch: touch, isMobile: touch,
      })
      const errors = []
      page.on('pageerror', error => errors.push(error.message))
      const press = selector => touch ? page.tap(selector) : page.click(selector)
      const check = async (selector, keys, action) => {
        const button = page.locator(selector)
        const expected = touch ? action : keys
        assert.equal(await button.innerText(), expected)
        assert.ok(await page.getByRole('button', { name: expected, exact: true }).isVisible())
      }
      await page.goto(pathToFileURL(touch ? 'Mungil-Preview.html' : 'Mungil-Tea.html').href)
      await press('#start')
      await check('#ruins header button:first-of-type', '▷ 자동 P', '▷ 자동')
      await press('#ruins header button:last-child')
      await page.waitForSelector('#lilyMenu')
      const menu = page.getByRole('button', { name: '백합 메뉴' })
      const box = await menu.boundingBox()
      assert.ok(box.width >= 44 && box.height >= 44)
      await page.keyboard.press('Shift')
      assert.deepEqual(await menu.boundingBox(), box)
      await press('#lilyMenu')
      await press('[data-pick=travel]')
      await press('[data-pick=windEntry]')
      await check('#windUI .exit', '나가기 Esc', '나가기')
      await press('#windUI article button:first-of-type')
      const flower = '#windUI footer button:nth-child(2)'
      await page.waitForSelector(flower)
      assert.equal((await page.innerText(flower)).includes('␣'), !touch)
      await press('#windUI .exit')
      await page.waitForSelector('#lilyMenu')
      assert.deepEqual(await menu.boundingBox(), box)
      assert.deepEqual(errors, [])
      await page.close()
      console.log('PASS', width, height)
    }
  } finally {
    await browser.close()
  }
})()
