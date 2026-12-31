// Walk from a new save. No scene injection or player relocation.
const {chromium} = require('playwright')
const {pathToFileURL} = require('node:url')
const assert = require('node:assert/strict')

;(async () => {
  const browser = await chromium.launch({channel:'chrome'})
  try {
    const page = await browser.newPage({offline:true,hasTouch:true,viewport:{width:1024,height:680}})
    const errors=[]
    page.on('pageerror',e=>errors.push(e.message))
    page.on('request',r=>{if(!r.url().startsWith('file:'))errors.push(r.url())})
    const wait = (fn,arg) => page.waitForFunction(fn,arg,{timeout:30000})
    const snap = label => page.screenshot({path:'v2-captures/route-'+label+'.png'})
    const summary = () => page.evaluate(()=>{
      const {x,z,bond,fox,mode,ground}=gameState
      return {x,z,bond,fox,mode,ground}
    })
    try {
      for(const [name,key,axis] of [['고양이','d','x'],['강아지','s','z']]){
        await page.goto(pathToFileURL(process.argv[2] || process.cwd()+'/Mungil-Tea.html').href, {timeout:90000})
        await page.reload()
        await page.tap('#start')
        if (await page.isVisible('#restart')) await page.tap('#replaceSave')
        await wait(()=>gameState.mode==='play')
        await page.keyboard.down(key)
        await wait(a=>gameState[a]>2.15,axis)
        await page.keyboard.up(key)
        await wait(n=>gameState.bond?.name===n,name)
        console.log('walk',name,await summary())
        await snap(name+'-arrival')
        const greet = () => key==='d' ? page.keyboard.press('g') : page.tap('#pet')
        await greet()
        await wait(()=>gameState.bond.kind==='greet'&&gameState.bond.age>.95)
        await greet()
        await wait(()=>gameState.bond.kind==='stroke'&&gameState.bond.age>1)
        await snap(name+'-stroke')
        await page.tap('#bondExit')
        await wait(()=>!gameState.bond.kind)
        await page.reload()
        await page.tap('#resume')
        await wait(n=>gameState.journey.animalTrust?.[n]===2,name)
        await page.keyboard.press('z')
        await page.tap('[data-species="'+name+'"]')
        await wait(n=>window.fieldState?.type===n,name)
        await page.mouse.move(690,360)
        await page.mouse.down()
        await page.mouse.move(762,360,{steps:4})
        await page.mouse.up()
        await snap(name+'-front')
        await page.mouse.down()
        await page.mouse.move(588,360,{steps:5})
        await page.mouse.up()
        await snap(name+'-side')
        await page.keyboard.press('Escape')
        console.log(name,'save, resume and guide passed')
      }
      assert.deepEqual(errors,[])
    } catch(e) {
      console.error(errors,await summary())
      await snap('failure')
      throw e
    }
  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
