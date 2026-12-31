const {chromium}=require('playwright')
const assert=require('node:assert/strict')
const {pathToFileURL}=require('node:url')
;(async()=>{
 const b=await chromium.launch({channel:'chrome',timeout:120000})
 try{
 const mobile=process.argv.includes('mobile')
 const p=await b.newPage({offline:true,hasTouch:mobile,viewport:mobile?{width:390,height:844}:{width:1280,height:800}})
 p.setDefaultTimeout(120000)
 const errors=[]
 p.on('pageerror',e=>{console.error(e);errors.push(e.message)})
 p.on('request',r=>{if(!/^(file|data|blob):/.test(r.url())) errors.push(r.url())})
 const snap=async name=>{await p.screenshot({path:(process.env.WIND_CAPTURE_DIR || 'v2-captures')+'/wind-'+(mobile?'phone-':'desk-')+name+'.png'});console.log(name)}
 if(mobile){
  const {fresh}=await import('./journey.js')
  const save={version:2,home:3,stage:3,split:true,hour:18.28,outfit:'snow',elapsed:120,party:{enabled:true,follow:true,home:3,ground:3,x:1,z:-139,dest:2},j:{...fresh(),build:3,finished:true,style:'open',cups:11,leaves:7,water:8}}
  await p.addInitScript(save=>localStorage.setItem('mungil.tea.v2',JSON.stringify(save)),save)
 }
 await p.goto(pathToFileURL(process.cwd()+(mobile?'/Mungil-Preview.html':'/Mungil-Tea.html')).href)
 const tap=async s=>mobile?p.tap(s):p.click(s)
 await tap(mobile?'#resume':'#start')
 if(!mobile) await tap('#ruins header button:last-child')
 await p.waitForSelector('#lilyMenu',{timeout:120000})
 await snap('entry')
 await (mobile?tap('#lilyMenu').then(()=>tap('[data-pick=travel]')).then(()=>tap('[data-pick=windEntry]')):p.keyboard.press('o'))
 await p.waitForSelector('#windUI article')
 await snap('choose')
 const saved=()=>p.evaluate(()=>localStorage.getItem('mungil.tea.v2'))
 const before=await saved()
 const choice=async n=>mobile?tap('#windUI article button:nth-of-type('+n+')'):p.keyboard.press(String(n))
 const side=async right=>mobile?tap('#windUI footer button:nth-of-type('+(right?3:1)+')'):p.keyboard.press(right?'ArrowRight':'ArrowLeft')
 const waitGate=i=>p.waitForFunction(i=>document.querySelector('#windUI b').innerText.startsWith(i+'/'),i)
 await p.evaluate(()=>{
   const frames=[]
   window.windFrames=frames
   function sample(now){frames.push(now);requestAnimationFrame(sample)}
   requestAnimationFrame(sample)
 })
 await choice(3)
 await side(false)
 await p.waitForTimeout(800)
 await snap('flight')
 if(!mobile){await waitGate(2); await side(true)}
 await p.waitForSelector('#windUI article')
 await snap('rest')
 await choice(2)
 await p.waitForSelector('#windUI article')
 await snap('bank')
 assert.equal(await saved(),before)
 assert.equal(await p.evaluate(()=>JSON.parse(localStorage.getItem('mungil.wind.ridge.1')).tool),true)
 console.log('frame rate',await p.evaluate(()=>Math.round(1000*(window.windFrames.length-1)/(window.windFrames.at(-1)-window.windFrames[0]))))
 {
   await choice(1)
   for(const i of [1,2,3,5,6]){
     await waitGate(i)
     await side([1,3,6].includes(i))
     await p.waitForFunction(()=>parseFloat(document.querySelector('#windUI small').innerText.split('　').at(-1))<=2.4)
     await (mobile?tap('#windUI footer button:nth-of-type(2)'):p.keyboard.press('Space'))
     if(i===2||i===3){
       await p.waitForSelector('#windUI article')
       await snap(i===2?'chain':'cloud')
       await choice(1)
     }
   }
   await p.waitForSelector('#windUI article')
   await snap('finish')
   const record=await p.evaluate(()=>JSON.parse(localStorage.getItem('mungil.wind.ridge.1')))
   assert.ok(record.time>0 && record.trace.length>100)
   await choice(1)
   await waitGate(1)
   await snap('ghost')
   await p.waitForSelector('#windUI article')
   for(let k=0;k<2 && (await p.innerText('#windUI strong')).includes('숨');k++){
      await choice(1)
      await p.waitForSelector('#windUI article')
   }
   await snap('lost')
   assert.match(await p.innerText('#windUI p'),/m 부족/)
   assert.equal(await saved(),before)
   await choice(1)
   await (mobile?tap('#windUI .exit'):p.keyboard.press('Escape'))
 }
 await p.waitForSelector('#lilyMenu')
 await (mobile?tap('#lilyMenu').then(()=>tap('[data-pick=tour]')):p.keyboard.press('p'))
 await p.waitForFunction(()=>gameState.tour)
 await p.waitForSelector('#lilyMenu',{state:'hidden'})
 await (mobile?tap('#stopTrip'):p.keyboard.press('p'))
 await p.waitForFunction(()=>!gameState.tour)
 await p.reload()
 await p.waitForFunction(()=>gameState.mode==='intro')
 await tap((await p.isVisible('#resume'))?'#resume':'#start')
 await p.waitForFunction(()=>gameState.mode==='play' && gameState.ground>=0)
 const jump=()=>mobile?tap('#jump'):p.keyboard.press('Space')
 await jump()
 await p.waitForFunction(()=>gameState.ground<0)
 await jump()
 await p.waitForFunction(()=>gameState.glide)
 await snap('normal-flight')
 await p.waitForFunction(()=>gameState.ground>=0 && !gameState.glide)
 assert.deepEqual(errors,[])
 console.log('PASS')
 }finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
