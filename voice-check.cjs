const { chromium } = require('playwright'),
  { pathToFileURL } = require('node:url'),
  assert = require('node:assert/strict')
;(async () => {
  const b = await chromium.launch({ channel: 'chrome' })
  try {
    const page = await b.newPage({ offline: true, viewport: { width: 1280, height: 800 } })
    const errors = []
    page.on('pageerror', (e) => errors.push(e.message))
    page.on('request', (r) => {
      if (!/^(file:|data:|blob:)/.test(r.url())) errors.push(r.url())
    })
    // Track decoded dialogue buffers only, excluding ambient sound and music.
    await page.addInitScript(() => {
      const voices = new WeakSet(),
        active = new Set()
      window.audioTest = { peak: 0, active: 0, stops: 0, finished: 0, starts: [], delay: 0, decodes: 0 }
      let meter
      window.voiceLevel = () => {
        const data = new Float32Array(meter.fftSize)
        meter.getFloatTimeDomainData(data)
        return Math.max(...data.map(Math.abs))
      }
      const decoder = AudioContext.prototype.decodeAudioData
      AudioContext.prototype.decodeAudioData = async function (...args) {
        audioTest.decodes++
        const audio = await decoder.apply(this, args)
        if (audioTest.delay) await new Promise((resolve) => setTimeout(resolve, audioTest.delay))
        voices.add(audio)
        return audio
      }
      const proto = AudioBufferSourceNode.prototype
      const start = proto.start,
        stop = proto.stop
      proto.start = function (...args) {
        if (voices.has(this.buffer) && !this.loop) {
          meter ??= this.context.createAnalyser()
          this.connect(meter)
          audioTest.starts.push({ at: this.context.currentTime, seconds: this.buffer.duration })
          active.add(this)
          audioTest.active = active.size
          audioTest.peak = Math.max(audioTest.peak, active.size)
          this.addEventListener('ended', () => {
            if (active.delete(this)) audioTest.finished++
            audioTest.active = active.size
          })
        }
        return start.apply(this, args)
      }
      proto.stop = function (...args) {
        if (active.delete(this)) {
          audioTest.stops++
          audioTest.active = active.size
        }
        return stop.apply(this, args)
      }
    })
    await page.goto(pathToFileURL(process.cwd() + '/' + (process.argv[2] || 'Mungil-Tea.html')).href)
    await page.click('#start')
    await page.waitForFunction(() => gameState.elapsed > 0.5)
    await page.evaluate(() => {
      const k = 'mungil.tea.v2',
        d = JSON.parse(localStorage.getItem(k))
      d.stage = d.home = 3
      Object.assign(d.j, { finished: true, style: 'open', build: 3, storySeen: { host: true } })
      localStorage.setItem(k, JSON.stringify(d))
    })
    await page.reload()
    await page.click('#resume')
    await page.waitForFunction(() => gameState.home === 3)
    await page.keyboard.down('w')
    await page.waitForFunction(() => gameState.near === 'guest')
    await page.keyboard.up('w')
    await page.keyboard.press('e')
    await page.waitForFunction(() => audioTest.active === 1)
    await page.click('#nextLine')
    await page.waitForFunction(() => audioTest.stops === 1 && audioTest.active === 1)
    await page.click('#muteTalk')
    await page.waitForFunction(() => !audioTest.active && voiceLevel() === 0)
    await page.click('#muteTalk')
    await page.waitForFunction(() => audioTest.active === 1)
    await page.evaluate(() => {
      audioTest.delay = 380
    })
    // Cancel before the delayed decode resolves even on a busy machine.
    await page.evaluate(() => {
      document.getElementById('nextLine').click()
      document.getElementById('bye').click()
    })
    await page.waitForTimeout(550)
    const result = await page.evaluate(() => audioTest)
    console.log(result)
    assert.equal(result.peak, 1)
    assert.equal(result.active, 0)
    assert.ok(result.stops >= 2)
    assert.equal(result.starts.length, 3)
    assert.equal(await page.evaluate(() => voiceLevel()), 0)

    // Isolate a real automatic visit to the completed hall. No control inputs
    // between pressing P and the tour closing the three-line conversation.
    await page.evaluate(() => {
      const k = 'mungil.tea.v2',
        d = JSON.parse(localStorage.getItem(k))
      delete d.j.promise
      delete d.j.introduced
      delete d.j.sharedTea
      localStorage.setItem(k, JSON.stringify(d))
    })
    await page.reload()
    await page.click('#resume')
    await page.waitForFunction(() => gameState.mode === 'play' && gameState.home === 3)
    await page.keyboard.press('p')
    await page.waitForFunction(
      () => gameState.tour && gameState.mode === 'talk' && audioTest.active && voiceLevel() > 0.002,
    )
    await page.waitForFunction(
      () => gameState.mode !== 'talk' && !audioTest.active,
      {},
      { timeout: 50000 },
    )
    await page.waitForTimeout(220)
    const auto = await page.evaluate(() => ({ ...audioTest, level: voiceLevel(), tour: gameState.tour }))
    console.log('automatic', auto)
    assert.equal(auto.tour, true)
    assert.equal(auto.peak, 1)
    assert.equal(auto.starts.length, 3)
    assert.equal(auto.finished, 3, 'Automatic tour must hear each full line')
    assert.equal(auto.level, 0)
    assert.equal(auto.stops, 0)
    // A resumed tour must wait for the current snowfield memory, including
    // its two lines of narration before the monk speaks.
    await page.evaluate(() => {
      const k = 'mungil.tea.v2', d = JSON.parse(localStorage.getItem(k))
      d.home = 5
      Object.assign(d.j, { spring: true, memories: {}, storySeen: { forest: true, host: true } })
      localStorage.setItem(k, JSON.stringify(d))
    })
    await page.reload()
    await page.click('#resume')
    await page.waitForFunction(() => gameState.home === 5 && gameState.mode === 'play')
    await page.keyboard.press('p')
    for (const speaker of ['설원 다실의 빈자리', '무차우', '승려']) {
      await page.waitForFunction(
        name => document.getElementById('speaker').textContent === name &&
          audioTest.active && voiceLevel() > 0.002 && gameState.mode === 'talk', speaker,
      )
      await page.keyboard.press('p')
      await page.waitForFunction(() => !gameState.tour)
      await page.keyboard.press('p')
      await page.waitForFunction(() => gameState.tour)
      assert.equal(await page.textContent('#speaker'), speaker)
    }
    await page.waitForFunction(() => gameState.mode !== 'talk' && !audioTest.active)
    const snow = await page.evaluate(() => audioTest)
    assert.equal(snow.finished, 3)
    assert.equal(snow.starts.length, 3)
    assert.equal(snow.stops, 0)
    assert.equal(snow.peak, 1)
    assert.deepEqual(errors, [])
  } finally {
    await b.close()
  }
})()
