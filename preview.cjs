const fs = require('node:fs'),
  { chromium } = require('playwright')
const { pathToFileURL } = require('node:url')
;(async () => {
  const temp = 'v2-captures/candidate.html'
  process.env.MUNGIL_OUTPUT = temp
  require('./build.cjs')
  const b = await chromium.launch({ channel: 'chrome' })
  try {
    const page = await b.newPage({ offline: true, viewport: { width: 1280, height: 800 } })
    const errors = []
    page.on('pageerror', (e) => errors.push(String(e)))
    page.on('console', (m) => {
      if (m.type() === 'error') errors.push(m.text())
    })
    await page.goto(pathToFileURL(process.cwd() + '/' + temp).href)
    await page.waitForFunction(() => window.gameState?.mode === 'intro', null, { timeout: 6000 })
    await page.screenshot({ path: 'v2-captures/' + process.argv[2] + '-face.png' })
    await page.click('#profile')
    await page.waitForTimeout(120)
    await page.screenshot({ path: 'v2-captures/' + process.argv[2] + '-profile.png' })
    for (const id of ['ink', 'rust', 'river', 'ember']) {
      await page.click('#' + id)
      for (const side of ['front', 'back']) {
        if (side === 'back') await page.click('#turn')
        await page.waitForTimeout(130)
        await page.screenshot({ path: 'v2-captures/' + id + '-' + side + '.png' })
      }
      await page.click('#turn')
    }
    await page.click('#ink')
    await page.click('#start')
    await page.waitForFunction(() => gameState.elapsed > 0.6)
    await page.screenshot({ path: 'v2-captures/' + process.argv[2] + '.png' })
    await page.click('#change')
    for (const id of ['ink', 'rust', 'moss', 'ash', 'plum', 'snow']) {
      await page.click('#' + id)
      await page.waitForFunction((id) => gameState.outfit === id, id)
    }
    await page.screenshot({ path: 'v2-captures/closet.png' })
    await page.click('#wear')
    await page.reload()
    await page.click('#resume')
    await page.waitForFunction(() => gameState.outfit === 'snow' && gameState.mode === 'play')
    await page.click('#partyOpen');await page.click('#splitView');await page.click('#partyOpen')
    await page.waitForFunction(()=>gameState.divided)
    const view=()=>page.evaluate(()=>gameState.view)
    const drag=async(x,y)=>{await page.mouse.move(x,y);await page.mouse.down();await page.mouse.move(x+100,y-40,{steps:5});await page.mouse.up();await page.waitForTimeout(130)}
    const a=await view()
    await drag(955,385);const b1=await view()
    if(a.yaw!==b1.yaw||a.pitch!==b1.pitch||b1.rightYaw===a.rightYaw||b1.rightPitch===a.rightPitch)throw Error('right camera')
    await drag(240,440);const c=await view()
    if(c.rightYaw!==b1.rightYaw||c.rightPitch!==b1.rightPitch||c.yaw===b1.yaw)throw Error('left camera')
    await page.screenshot({path:'v2-captures/independent.png'})
    await page.click('#partyOpen');await page.click('#partyToggle');await page.click('#partyOpen');await page.click('#back')
    await page.keyboard.down('w')
    await page.waitForFunction(() => gameState.z < -1.4)
    await page.keyboard.up('w')
    await page.waitForFunction(() => gameState.near === 'pick')
    await page.click('#use')
    await page.click('#back')
    await page.waitForFunction(() => gameState.near === 'fire')
    await page.click('#use')
    await page.click('#green')
    await page.waitForFunction(() => gameState.journey.phase === 'heat')
    await page.screenshot({ path: 'v2-captures/' + process.argv[2] + '-porcelain.png' })
    await page.click('#leave')
    await page.click('#use')
    await page.click('#matcha')
    await page.waitForFunction(() => gameState.journey.tea === 'matcha')
    await page.screenshot({ path: 'v2-captures/' + process.argv[2] + '-ido.png' })
    if (errors.length) throw Error(errors.join('\n'))
    fs.renameSync(temp, 'Mungil-Preview.html')
    console.log('Published', process.argv[2])
  } finally {
    await b.close()
  }
})()
