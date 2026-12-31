import { setHidden } from './action-label.js'
// Original 32-unit ink drawings. The same marks identify a petal and its action.
const strokes = {
  lily:'M16 26C9 26 4 21 2 13Q11 13 16 23Q21 13 30 13C28 21 23 26 16 26ZM16 22Q7 13 16 3Q25 13 16 22ZM6 13L5 7Q10 8 12 12M26 13L27 7Q22 8 20 12M11 29Q16 27 21 29',
  jump:'M5 23Q10 14 16 9Q22 14 27 23M10 24L16 18L22 24M16 17V5M12 8L16 4L20 8',
  eye:'M2 16Q16 0 30 16Q16 32 2 16ZM21 16A5 5 0 1 1 11 16A5 5 0 1 1 21 16M16 3V6M5 6L8 9M27 6L24 9',
  hand:'M10 27L4 17Q3 13 7 15L11 19V8Q13 4 15 8V15V5Q17 2 19 5V15V7Q21 4 23 7V16V11Q26 8 27 12L26 22L22 28Z',
  cup:'M4 15H28Q26 25 19 25H13Q6 25 4 15ZM11 28H21M11 11C7 7 15 7 12 3M19 11C15 7 23 7 20 3',
  leaf:'M5 28L22 11M9 22Q2 7 28 4Q28 29 9 22M16 17V11M16 17H22',
  blade:'M5 27L12 20M7 16L16 25M10 18L23 5L29 3L27 10L14 22M6 24L9 27',
  roll:'M3 16H11M5 21H9M13 26A10 10 0 1 0 11 10L18 10M11 10L12 4M22 15Q20 10 16 15T20 21',
  foot:'M10 20C2 17 5 6 10 6Q16 6 13 16L13 20ZM9 23L13 23Q13 29 10 28ZM20 15C15 4 23 1 26 7Q29 12 24 16ZM19 19L23 20Q21 25 18 23Z',
  chat:'M4 7Q16 3 28 7V22Q20 24 14 23L8 28L9 23L4 22ZM10 13H22M10 17H17',
  path:'M16 2L27 28L16 22L5 28ZM16 22V11',
  wind:'M3 12H20C28 12 28 3 21 4Q18 4 18 7M3 17H26M7 22H18C25 22 24 30 18 28',
  book:'M3 6Q10 4 16 9Q22 4 29 6V25Q22 23 16 27Q10 23 3 25ZM16 9V27M7 11L12 12M7 15L12 16',
  sun:'M23 16A7 7 0 1 1 9 16A7 7 0 1 1 23 16M16 2V5M16 27V30M2 16H5M27 16H30M6 6L8 8M24 24L26 26M6 26L8 24M24 8L26 6',
  tune:'M4 9H11M17 9H28M4 22H17M23 22H28M17 9A3 3 0 1 1 11 9A3 3 0 1 1 17 9M23 22A3 3 0 1 1 17 22A3 3 0 1 1 23 22',
  home:'M3 15L16 5L29 15M7 14V26H25V14M13 26V18H19V26',
  back:'M12 6L4 14L12 22M5 14H21Q29 14 27 21Q26 26 18 26',
  close:'M8 8L24 24M8 24L24 8',
  music:'M12 22V8L26 5V19M12 22C12 28 3 29 4 24Q5 20 12 22M26 19C26 25 17 26 18 21Q19 17 26 19',
  sound:'M4 12H10L17 6V26L10 20H4ZM21 11Q26 16 21 21M25 7Q33 16 25 25',
  robe:'M11 5L16 12L21 5L30 10L27 17L23 15V27H9V15L5 17L2 10ZM16 12L12 19M9 19H23',
  paw:'M9 18Q16 10 23 18C31 29 21 27 16 25C11 27 1 29 9 18ZM5 9Q1 11 6 15Q10 15 5 9ZM12 4Q8 6 13 11Q17 9 12 4ZM20 4Q24 6 19 11Q15 9 20 4ZM27 9Q31 11 26 15Q22 15 27 9Z',
  pair:'M3 26Q4 17 11 17Q18 17 19 26M16 10A5 5 0 1 1 6 10A5 5 0 1 1 16 10M21 6Q29 9 21 15M21 18Q28 18 29 26',
}
const glyph = (name) => '<svg aria-hidden="true" viewBox="0 0 32 32" stroke-width="1.7"><path d="'+strokes[name]+'"/></svg>'
const marks = Object.fromEntries(Object.keys(strokes).map(name => [name, 'url("data:image/svg+xml,' +
  encodeURIComponent(glyph(name).replace('<svg ', '<svg xmlns="http://www.w3.org/2000/svg" fill="none" stroke="black" stroke-linecap="round" stroke-linejoin="round" ')) + '")']))
const keys = { use:'E', pet:'G', pet2:'U', jump:'␣', guide:'F', cut:'J', roll:'K', heavy:'L', earth:'Y', team:'N', bond:'1', bondPlay:'2', bondExit:'Esc', observe:'X', belly:',', playFox:'.', hug:'H', kiss:'V', tour:'P', windEntry:'O', route:'Q', trail:'M', back:'R', journal:'B', partyOpen:'/', animals:'Z', labOpen:'I', hour:'T', change:'C' }
const icons = { pet:'paw', pet2:'paw', bond:'paw', bondPlay:'foot', bondExit:'back', observe:'eye', belly:'hand', playFox:'foot', team:'pair', earth:'hand', cut:'blade', heavy:'blade', roll:'roll', guide:'wind', jump:'jump', hug:'pair', kiss:'pair' }
const $ = id => document.getElementById(id)
const names = { hug:'껴안기', kiss:'뽀뽀' }
function label(id) {
  const button = $(id)
  const box = button.querySelector('.actionLabel>span')
  return box ? [...box.childNodes].filter(n=>n.nodeType===3).map(n=>n.textContent).join('') : button.textContent
}

// Key hints teach once. After a key has been used a few times its hint is dropped.
const learned = new Set((() => { try { return JSON.parse(localStorage.getItem('mungil.ui.keys') || '[]') } catch { return [] } })())
const hint = k => k && /^[A-Z]$/.test(k) && !learned.has(k) ? k : ''

export function createLily(stopTour) {
  const hud = $('hud'), flower = $('lilyMenu'), wheel = /** @type {HTMLDialogElement} */ ($('petals')), dial = $('dial')
  const slots = [...$('act').getElementsByTagName('button')]
  flower.innerHTML = glyph('lily')
  let drawn = false, choices = [], focusUntil = 0, state, primary = '', previous = ''
  function close() {
    wheel.close()
    flower.setAttribute('aria-expanded','false')
  }
  function inspect() { focusUntil = performance.now()+5000 }
  function iconFor(id) {
    if(id==='use')return ({fire:'cup',pick:'leaf',growing:'leaf',villager:'chat',witness:'chat',guest:'chat'})[state.region] || 'eye'
    if(id==='jump' && label(id)==='나가기')return 'back'
    if(id==='jump' && state.air)return 'lily'
    return icons[id]
  }
  function display(id, slot) {
    const button = $(id), text = label(id)
    const action = text.split(' · ').at(id==='earth'?0:-1)
    const short = ({'지금! 받아치기':'받아치기','여우에게 손 내밀기':'손 내밀기','여우와 눈 맞추기':'눈 맞추기','여우 쓰다듬기':'쓰다듬기','인사 마치기':'마치기','다시 자라는 중':'자라는 중','잠수해 만나기':'잠수하기','솔잎에 불 붙이기':'불 붙이기','개울에 벼락 흘리기':'벼락 흘리기','황동 띠 돌을 찾아보세요':'돌 찾기','다가오는 중':'기다리기'})[action] || action
    const icon = iconFor(id)
    button.toggleAttribute('data-long',short.length>5)
    if(keys[id])button.setAttribute('aria-keyshortcuts',id==='jump'?'Space':id==='bondExit'?'Escape':keys[id])
    button.dataset.slot = slot
    button.dataset.short = short
    button.dataset.key = hint(keys[id])
    button.setAttribute('aria-label',text)
    button.style.setProperty('--mark',marks[icon])
  }
  function page(kind='root',offset=0) {
    const pages = {
      root:[['tour','자동 여행','foot'],['travel','비행','wind'],['draw',drawn?'납도':'발도','blade'],['nearby','주변','hand'],['life','여정','book'],['options','설정','tune']],
      travel:[['guide',label('guide'),'wind'],['route',label('route').split(' · ').pop().replace(' ↻','')+' ↻','path'],['windEntry','이슬 비행','lily'],['trail',label('trail').slice(2),'foot'],['back','섬 복귀','back']],
      life:[['journal','기록','book'],['animals','동물 도감','paw'],['partyOpen','동행','pair'],['change','옷장','robe'],['labOpen','연무장','blade']],
      options:[['hour',label('hour'),'sun'],['sound',label('sound'),'sound'],['music',label('music').replace('배경음악','음악'),'music'],['home','처음으로','home'],['help','조작법','book']],
      nearby:choices.map(id=>[id,id==='hug'||id==='kiss'?names[id]:label(id),iconFor(id)]),
    }
    const all=pages[kind].filter(([id])=> !(id==='windEntry' && $(id).hidden) && !(['route','draw'].includes(id) && state.air))
    const petals=all.length>6 ? [...all.slice(offset,offset+5),['next','다음','path']] : all
    dial.replaceChildren()
    const title = ({root:'',nearby:'주변',travel:'비행',options:'설정',life:'여정'})[kind]
    const name = text => () => { $('lilyInfo').textContent = text }
    $('lilyInfo').textContent = title
    const center=document.createElement('button')
    center.id='heart'
    center.innerHTML=glyph(kind==='root'?'close':'back')
    center.setAttribute('aria-label',kind==='root'?'닫기':'이전')
    center.onclick=()=> kind==='root'?close():page()
    center.onfocus=center.onpointerenter=name(title)
    dial.append(center)
    petals.forEach(([id,text,icon],i)=>{
      const button=document.createElement('button')
      button.dataset.pick=id
      button.style.setProperty('--angle',i*360/petals.length+'deg')
      button.innerHTML=glyph(icon)
      const caption=document.createElement('span')
      caption.textContent=text
      button.append(caption)
      button.onfocus=button.onpointerenter=name(text)
      if(keys[id]) {
        button.dataset.key=hint(keys[id])
        button.setAttribute('aria-keyshortcuts',keys[id])
      }
      button.onclick=()=>{
        if(pages[id])return page(id)
        if(id==='next')return page(kind,offset+5>=all.length?0:offset+5)
        if(id==='help')return wheel.classList.toggle('help')
        close()
        if(id==='draw'){drawn=!drawn;return}
        if(['guide','route','back','use'].includes(id))inspect()
        $(id).click()
      }
      dial.append(button)
    })
    wheel.classList.remove('help')
    center.focus({preventScroll:true})
  }
  flower.onclick=()=>{
    if (!state || state.running) return
    wheel.showModal()
    flower.setAttribute('aria-expanded','true')
    page()
  }
  wheel.onclick=e=>{ if(e.target===wheel)close() }
  wheel.oncancel=()=>close()
  window.addEventListener('keydown',e=>{
    if(!wheel.open)return
    if(e.code==='Escape'){e.preventDefault();e.stopImmediatePropagation();close();return}
    if(['Tab','Enter','Space'].includes(e.code)){e.stopImmediatePropagation();return}
    if(!e.repeat && !e.metaKey && !e.ctrlKey && !e.altKey && !e.code.startsWith('Shift'))close()
  },true)
  $('stopTrip').onclick=stopTour
  // After a few quiet seconds the fixed controls step back. Any touch or key brings them forward.
  let idle
  const wake=()=>{hud.classList.remove('idle');clearTimeout(idle);idle=setTimeout(()=>hud.classList.add('idle'),4000)}
  for(const type of ['pointerdown','keydown'])window.addEventListener(type,wake,true)
  wake()
  const root = document.documentElement
  const presses = {}
  root.classList.toggle('keysKnown', learned.has('E'))
  window.addEventListener('keydown',e=>{
    if(e.repeat)return
    const k=({Space:'␣',Escape:'Esc',Comma:',',Period:'.',Slash:'/'})[e.code] || e.code.replace(/^(Key|Digit)/,'')
    if(learned.has(k) || (presses[k]=(presses[k]||0)+1)<3)return
    learned.add(k)
    try { localStorage.setItem('mungil.ui.keys',JSON.stringify([...learned])) } catch { /* hints simply return next visit */ }
    root.classList.toggle('keysKnown', learned.has('E'))
    previous=''
  },true)
  // The goal lives behind one small mark.
  let goalTimer, goalSeen = null
  function peekGoal(ms=4000) {
    hud.classList.add('peekGoal')
    $('goalMark').setAttribute('aria-expanded','true')
    clearTimeout(goalTimer)
    goalTimer=setTimeout(()=>{hud.classList.remove('peekGoal');$('goalMark').setAttribute('aria-expanded','false')},ms)
  }
  $('goalMark').innerHTML = glyph('path')
  $('goalMark').onclick = () => peekGoal()
  $('use').addEventListener('click',inspect)
  $('route').addEventListener('click',inspect)
  // A release must refer to the same interaction, even if the player kept walking.
  const held = new Map()
  function pressKey(button) {
    const target=['jump','guide'].includes(button.id) ? '' : [state.region,state.tree,state.animal].join('/')
    return [button.id,button.dataset.slot,state.ground,target,label(button.id)].join('|')
  }
  $('act').addEventListener('pointerdown',e=>{
    const b=e.target instanceof Element && e.target.closest('button')
    if(!b || e.button!==0)return
    const instant=['cut','heavy','roll'].includes(b.id) && b.dataset.slot
    held.set(e.pointerId,{b,key:pressKey(b),instant})
    if(instant)b.click()
  },true)
  window.addEventListener('blur',()=>held.clear())
  window.addEventListener('pointercancel',e=>held.delete(e.pointerId),true)
  window.addEventListener('pointerup',e=>{
    const press=held.get(e.pointerId)
    if(!press)return
    held.delete(e.pointerId)
    if(press.instant || wheel.open || hud.hidden || !state.active || press.key!==pressKey(press.b))return
    if(press.b.contains(document.elementFromPoint(e.clientX,e.clientY)))press.b.click()
  },true)
  $('act').addEventListener('click',e=>{
    if(!e.isTrusted || !e.detail)return
    // Mouse and touch were handled above. Keyboard/assistive and game clicks pass through.
    e.preventDefault()
    e.stopImmediatePropagation()
  },true)
  return {
    get open(){return wheel.open},
    update(next) {
      state=next
      // Landing on a new island shows the goal once.
      if(next.ground>=0 && next.ground!==goalSeen){ if(goalSeen!=null) peekGoal(); goalSeen=next.ground }
      const {region,tree,air,running,enemy,active,animal,observing,petting,auto,path,ground}=state
      setHidden($('stopTrip'),!running)
      if(!active||running||['villager','witness'].includes(region))drawn=false
      const fight=!!enemy||drawn
      const available=id=>!$(id).hidden
      const nearby=['pet','bond','team','earth','observe','belly','playFox','bondPlay','pet2'].filter(available)
      if(available('pair'))nearby.push('hug','kiss')
      if(tree!=null)nearby.unshift('cut')
      if(!air)nearby.splice(region?0:nearby.length,0,'use')
      choices=[...new Set([...nearby,...(air?['guide']:['cut','roll','heavy'])])]
      if(auto) primary='guide'
      else if(['villager','witness'].includes(region)) primary='use'
      // Stream fish never take the main slot from the stream's own action.
      else if(available('bond') && !(animal==='물고기' && !air && available('earth'))) primary='bond'
      else if(available('pet') && (animal||available('observe'))) primary='pet'
      else if(tree!=null) primary='cut'
      else if(region && region!=='growing') primary='use'
      else primary=nearby.find(id=>['team','earth'].includes(id)) || nearby[0] || 'guide'
      const bonding=available('bondExit')
      if(bonding)primary=available('bond')?'bond':'pet'
      const focus=performance.now()<focusUntil
      hud.classList.toggle('showGoal',focus||!!path||!!auto||!!enemy||air)
      hud.classList.toggle('danger',!!enemy)
      hud.classList.toggle('travelling',running)
      flower.classList.toggle('hasChoices',nearby.length>1)
      if(!active||running||path?.choice)primary=''
      const layout = !primary ? [] : bonding ? [primary,'bondExit','bondPlay'].filter(available)
        : observing||petting ? ['pet','observe','belly','playFox'].filter(available)
        : fight&&!air ? ['cut','jump','roll','heavy']
        : [primary,'jump']
      const signature=[...layout.map(id=>id+label(id)),region,ground,drawn,enemy,observing,petting,bonding,active,running].join('|')
      for(const [id,press] of held) if(press.key!==pressKey(press.b))held.delete(id)
      if(signature===previous)return
      previous=signature
      flower.hidden=!primary||bonding||!!observing||!!petting
      $('heavy').hidden=!fight||air
      for(const button of slots) {
        if(!layout.includes(button.id)){
          delete button.dataset.slot
          button.removeAttribute('aria-label')
        }
      }
      layout.forEach((id,i)=>display(id,['action','jump','side','top'][i]))
    },
  }
}
