const {chromium}=require('playwright'),{pathToFileURL}=require('node:url'),assert=require('node:assert/strict')
;(async()=>{
 const b=await chromium.launch({channel:'chrome'}),page=await b.newPage({offline:true,viewport:{width:850,height:540}})
 const errors=[];page.on('pageerror',e=>errors.push(e.message));page.on('request',r=>{if(!r.url().startsWith('file:'))errors.push(r.url())})
 try{
 await page.goto(pathToFileURL(process.cwd()+'/Mungil-Tea.html').href)
 await page.click('#start');await page.keyboard.press('p')
 let prev='',seen=new Set()
 for(let n=0;n<900;n++){
 await page.waitForTimeout(480)
 const s=await page.evaluate(()=>{let {elapsed,home,task,tour,mode,journey:j,fox,petting,narrative}=gameState;return [Math.floor(elapsed),home,task,tour,mode,j.phase,j.kills,j.cups,fox.trust,petting.kind,Object.keys(j.questDone||{}).join(''),narrative.seen.length,j.build,j.introduced]})
 if(prev!==s.slice(1).join()){console.log(s.join('/'));prev=s.slice(1).join()}
 if(s[9])seen.add(s[9])
 if(s[10].length===4&&s[13]){
 assert.ok(s[6]>=3&&s[8]===3&&seen.size===3);await page.keyboard.press('p');await page.waitForFunction(()=>!gameState.tour);assert.deepEqual(errors,[]);console.log('PASS');return
 }
 }
 throw Error('unfinished')
 }finally{console.log(errors);await b.close()}
})()
