const { chromium } = require('playwright')
const { pathToFileURL } = require('node:url')
const assert = require('node:assert/strict')
;(async () => {
  const browser = await chromium.launch({channel:'chrome'})
  try {
    for (const mobile of [true,false]) {
      const page = await browser.newPage({offline:true,hasTouch:true,isMobile:mobile,viewport:mobile?{width:390,height:844}:{width:1200,height:740}})
      const errors=[]
      page.on('pageerror',e=>errors.push(e.message))
      await page.clock.install({time:new Date(2026,0,1)})
      await page.clock.pauseAt(new Date(2026,0,1,0,1))
      await page.goto(pathToFileURL(process.cwd()+'/Mungil-Tea.html').href)
      const frames=async n=>{for(let i=0;i<n;i++)await page.clock.fastForward(80)}
      const tap=async id=>{
        const box=await page.locator('#'+id).boundingBox()
        assert.ok(box,id)
        await page.touchscreen.tap(box.x+box.width/2,box.y+box.height/2)
        await frames(2)
      }
      const snap=async name=>{
        console.log(name,await page.evaluate(()=>{const {ground,y,glide,swim,party,divided}=gameState;return [ground,y,glide,swim,party.ground,party.y,party.swim,divided]}))
        await page.screenshot({path:'v2-captures/'+name+'.png'})
      }
      await frames(2)
      await tap('start')
      if(mobile){
        await tap('jump')
        await frames(2)
        await snap('mobile-fall')
        assert.ok(await page.evaluate(()=>gameState.ground<0))
        await tap('jump')
        await frames(3)
        await snap('mobile-glide')
        assert.ok(await page.evaluate(()=>gameState.glide))
        await frames(14)
        await snap('mobile-land')
        assert.ok(await page.evaluate(()=>gameState.ground===0 && !gameState.glide))
      }else{
        await tap('partyOpen')
        await tap('splitView')
        await tap('partyOpen')
        await page.keyboard.press('0')
        await page.keyboard.press('Space')
        await frames(4)
        await snap('split-fall')
        assert.ok(await page.evaluate(()=>gameState.divided && gameState.party.ground<0 && gameState.ground<0))
        await frames(8)
        await snap('split-land')
        assert.ok(await page.evaluate(()=>gameState.party.ground===0 && gameState.ground===0))
        await page.keyboard.down('5')
        await page.keyboard.down('s')
        await frames(52)
        await snap('split-swim')
        assert.ok(await page.evaluate(()=>gameState.swim && gameState.party.swim))
        await page.keyboard.down('0')
        await page.keyboard.down('Space')
        await frames(9)
        await snap('split-deep')
        assert.ok(await page.evaluate(()=>gameState.y < -17 && gameState.party.y < -17))
        for(const key of ['5','s','0','Space'])await page.keyboard.up(key)
        await frames(16)
        await snap('split-surface')
        assert.ok(await page.evaluate(()=>gameState.y > -16.1 && gameState.party.y > -16.1))
      }
      assert.deepEqual(errors,[])
      await page.close()
    }
  } finally {await browser.close()}
})()
