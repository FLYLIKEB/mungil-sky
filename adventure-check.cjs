const {chromium}=require('playwright'),{pathToFileURL}=require('node:url'),assert=require('node:assert/strict')
;(async()=>{
 const b=await chromium.launch({channel:'chrome'}),page=await b.newPage({offline:true,viewport:{width:1280,height:800}})
 const errors=[];page.on('pageerror',e=>errors.push(e.message));page.on('request',r=>{if(!r.url().startsWith('file:'))errors.push(r.url())})
 const wait=fn=>page.waitForFunction(fn,null,{timeout:8000}), snap=async n=>{console.log(n);await page.screenshot({path:'v2-captures/'+n+'.png'})},key=k=>page.keyboard.press(k)
 try{
 await page.goto(pathToFileURL(process.cwd()+'/Mungil-Tea.html').href)
 await page.click('#start')
 await wait(()=>gameState.mode==='play')
 await key('y')
 await wait(()=>gameState.environment[0].rock.x < -3)
 await snap('rolling')
 await page.click('#more');await page.click('#labOpen')
 await wait(()=>window.labState?.open)
 await page.selectOption('#lab select','p1')
 await page.fill('#lab article input','풀잎')
 await snap('lab-open')
 await page.click('#lab article form button')
 await key('o')
 await page.waitForTimeout(150)
 await snap('lab-cast')
 await key('Escape')
 await wait(()=>window.labState===null)
 await key('m')
 await wait(()=>gameState.trail)
 const a=await page.evaluate(()=>gameState.trail)
 for(const [axis,pos,neg] of [['x','d','a'],['z','s','w']]){
  const d=a[axis]-await page.evaluate(axis=>gameState[axis],axis)
  if(Math.abs(d)<.5)continue
  const k=d>0?pos:neg
  await page.keyboard.down(k)
  await page.waitForFunction(({axis,a,d})=>gameState.trail?.choice||(a[axis]-gameState[axis])*Math.sign(d)<.61,{axis,a,d},{timeout:3500})
  await page.keyboard.up(k)
 }
 await wait(()=>gameState.trail?.choice);await snap('trail-choice')
 await key('1');await wait(()=>gameState.journey.pathsWon?.includes(0))
 assert.deepEqual(errors,[]);console.log('PASS')
 }finally{console.log(errors);await b.close()}
})()
