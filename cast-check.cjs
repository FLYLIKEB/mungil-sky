const { chromium } = require('playwright'),
  { pathToFileURL } = require('node:url'),
  assert = require('node:assert/strict')
;(async () => {
  const b = await chromium.launch({ channel: 'chrome' }),
    page = await b.newPage({ offline: true, viewport: { width: 1152, height: 720 } })
  const errors = []
  page.on('pageerror', (e) => {
    errors.push(e.message)
    console.log(e.message)
  })
  page.on('request', (r) => {
    if (!r.url().startsWith('file:')) errors.push(r.url())
  })
  const wait = (fn) => page.waitForFunction(fn, null, { timeout: 6000 }),
    snap = async (n) => {
      console.log(n)
      await page.screenshot({ path: 'v2-captures/' + n + '.png' })
    },
    key = (k) => page.keyboard.press(k)
  try {
    await page.goto(pathToFileURL(process.cwd() + '/Mungil-Tea.html').href)
    await page.click('#start')
    await wait(() => gameState.elapsed > 0.38)
    for (const [i, name] of [
      [3, 'yeoni'],
      [1, 'oribe'],
      [0, 'merchant'],
      [2, 'potter'],
      [4, 'father'],
      [1, 'daimyo'],
      [5, 'monk'],
      [4, 'master'],
    ]) {
      if (process.argv[2] && !process.argv.slice(2).includes(name)) continue
      await page.evaluate((i) => {
        const slot = 'mungil.tea.v2',
          d = JSON.parse(localStorage.getItem(slot))
        d.stage = 3
        d.home = i
        Object.assign(d.j, { finished: true, build: 3, style: 'quiet' })
        localStorage.setItem(slot, JSON.stringify(d))
      }, i)
      await page.reload()
      await page.click('#resume')
      await wait(() => gameState.mode === 'play')
      const witness = ['daimyo', 'monk', 'master'].includes(name)
      if (witness) {
        await page.keyboard.down('s')
        await wait(() => gameState.near === 'witness')
        await page.keyboard.up('s')
      } else if (i === 3) {
        await page.keyboard.down('a')
        await wait(() => gameState.x < -0.61)
        await page.keyboard.up('a')
        await page.keyboard.down('w')
        await wait(() => gameState.near === 'guest')
        await page.keyboard.up('w')
      } else {
        await page.keyboard.down('s')
        await page.keyboard.down('d')
        await wait(() => gameState.near === 'villager')
        await page.keyboard.up('s')
        await page.keyboard.up('d')
      }
      await key('e')
      await wait(() => gameState.mode === 'talk')
      await snap('cast-' + name)
      await key('ArrowLeft')
      await snap('cast-' + name + '-side')
      if (witness) {
        for (let n = 0; n < 3 && (await page.evaluate(() => gameState.mode === 'talk')); n++) {
          await key('e')
          await page.waitForTimeout(120)
        }
        assert.ok(
          await page.evaluate(
            (i) => JSON.parse(localStorage.getItem('mungil.tea.v2')).j.memories?.[i],
            i,
          ),
        )
      } else await key('Escape')
      await wait(() => gameState.mode === 'play')
    }
    assert.deepEqual(errors, [])
    console.log('PASS')
  } finally {
    console.log(errors)
    await b.close()
  }
})()
