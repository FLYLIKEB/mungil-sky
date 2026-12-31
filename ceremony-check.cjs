const {chromium}=require('playwright'),{pathToFileURL}=require('node:url'),assert=require('node:assert/strict')
;(async()=>{
 const b=await chromium.launch({channel:'chrome'}),page=await b.newPage({offline:true,viewport:{width:1280,height:800},hasTouch:true})
 const errors=[];page.on('pageerror',e=>errors.push(e.message));page.on('request',r=>{if(!r.url().startsWith('file:'))errors.push(r.url())})
 const wait=fn=>page.waitForFunction(fn,null,{timeout:25000}), snap=async n=>{console.log(n);await page.screenshot({path:'v2-captures/'+n+'.png'})}
 try{
 await page.goto(pathToFileURL(process.cwd()+'/Mungil-Tea.html').href)
 await page.tap('#start')
 for(const id of ['oolong','matcha']){
 if(id==='matcha')await page.setViewportSize({width:390,height:844})
 await page.keyboard.down('w');await wait(()=>gameState.near==='pick');await page.keyboard.up('w');await page.keyboard.press('e');await page.keyboard.press('r');await page.tap('#use')
 await snap(id+'-host')
 await page.tap('#'+id)
 await wait(()=>['whisk','steep'].includes(gameState.journey.phase)&&gameState.journey.clock>.45);await snap(id+'-water')
 if(id==='matcha')await wait(()=>gameState.journey.strokes===3)
 else await wait(()=>gameState.journey.phase==='pour'&&gameState.journey.clock>.69)
 await snap(id+'-hands')
 await wait(()=>gameState.journey.phase==='sip'&&gameState.journey.clock>1.35)
 await snap(id+'-lips')
 await wait(()=>!gameState.journey.phase);await page.waitForTimeout(450)
 }
 assert.deepEqual(errors,[]);assert.equal(await page.evaluate(()=>gameState.journey.cups),2)
 }finally{console.log(errors);await b.close()}
})()
