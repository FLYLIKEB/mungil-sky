import * as T from 'three'
import { createHero } from './character.js'

// A separate simulation. Nothing here has a reference to a campaign save.
const pairs = [
  ['jump', '이단 점프', 'land', '착지 충격파', '하늘딛기'],
  ['bolt', '번개', 'chain', '연쇄', '뇌광'],
  ['rush', '질주', 'ram', '충돌', '유성보'],
  ['kill', '처치 시 재충전', 'blast', '폭발', '잔불'],
  ['giant', '거대화', 'spin', '회전 베기', '큰 소용돌이'],
  ['auto', '자동 공격', 'twin', '분신', '그림자검'],
  ['split', '세 갈래 분열', 'float', '약한 중력', '떠도는 별'],
]
const labels = new Map()
for (const [a, b, c, d] of pairs) { labels.set(a, b); labels.set(c, d) }
labels.set('slow','시간 지연')
const gap = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
const clamp = (n, max) => Math.min(max, Math.max(-max, n))
const tau = 2 * Math.PI
const clean = (s) => s.trim().replace(/^\/+/, '').trim().slice(0, 18)
export function labTrial() {
  const body = { x: 0, y: 0, z: 1.6, vy: 0, yaw: Math.PI }
  const targets = Array.from({ length: 9 }, (_, i) => {
    const a = i * tau / 9, r = i % 2 ? 5 : 3
    return { x: Math.sin(a)*r, z: -Math.cos(a)*r, hp: 3, rest: 0, hit: 0, phase: a }
  })
  const events = [], saved = new Map()
  let skills = new Set(['bolt', 'chain', 'split']), name = '갈래 번개'
  let kills = 0, jumps = 0, cooldown = 0, surge = 0, slash = 0, auto = 0, age = 0, walking = false
  const level = () => 1 + Math.floor(kills/4)
  const slots = () => Math.min(6, level()+2)
  const has = key => skills.has(key)
  const emit = (type, a, b = a, radius = 1) => {
    if (events.length < 80) events.push({type, x:a.x,z:a.z, y:a.y||0, endX:b.x,endZ:b.z,radius})
  }
  function equip(title, keys) {
    const combo = new Set(keys), id = clean(title)
    if (!id || !combo.size || combo.size > slots() || [...combo].some(k => !labels.has(k))) return false
    skills = combo
    name = id
    saved.set(id, [...skills])
    surge = 0
    return true
  }
  function near(a, range) {
    return targets.filter(b=>b.hp>0 && gap(a,b)<=range).sort((b,c)=>gap(a,b)-gap(a,c))
  }
  function hit(f, damage) {
    if (!f.hp) return
    f.hp = Math.max(0, f.hp-damage)
    f.hit = .2
    emit('spark', f)
    if (f.hp) return
    f.rest = 2.8
    kills++
    if (has('kill')) cooldown = 0
    if (has('blast')) {
      emit('blast', f, f, 3.5)
      for (const other of near(f,3.5)) hit(other,2)
    }
  }
  function strike() {
    if (slash > 0) return false
    slash = .38
    const r = surge && has('giant') ? 4.6 : 2.55
    emit('cut',body,body,r)
    for(const f of near(body,r)) hit(f,1 + Number(level()>=4))
    return true
  }
  function jump() {
    if (jumps >= (has('jump') ? 2 : 1)) return false
    body.vy = 7
    jumps++
    emit('jump',body,body,1.3)
    return true
  }
  function cast(command = '') {
    if (cooldown > 0) return false
    if (command && !equip(command,saved.get(clean(command)) || [])) return false
    cooldown = Math.max(1.15, 2.6-.14*(level()-1))
    surge = 2
    const visited = new Set()
    // Spread the initial strike over distinct targets before chaining outward.
    const first = near(body,has('bolt') ? 15 : has('split') ? 9 : 3.3).slice(0,has('split') ? 3 : 1)
    for (const f of first) visited.add(f)
    for (const start of first) {
      let from = {x:body.x,z:body.z}, to = start
      for(let n=0;to && n<(has('chain') ? 4 : 1);n++){
        visited.add(to)
        emit(has('bolt')?'bolt':'beam',from,to)
        hit(to,has('bolt') && !n ? 3 : 2)
        from=to
        to=near(from,4.6).find(f=>!visited.has(f))
      }
    }
    emit('jump',body,body,2)
    return true
  }
  function step(dt, x=0, z=0) {
    const delta = Math.min(.1,Math.max(0,dt))
    const slow = has('slow') && surge>0 ? .22 : 1
    cooldown = Math.max(0,cooldown-delta)
    surge = Math.max(0,surge-delta)
    slash = Math.max(0,slash-delta)
    auto -= delta
    age += delta*slow
    const len = Math.hypot(x,z)
    walking = len>.05
    if (walking) {
      const stride = delta*(has('rush')?10:5)/Math.max(1,len)
      body.x = clamp(body.x+x*stride,6.3)
      body.z = clamp(body.z+z*stride,6.3)
      body.yaw = Math.atan2(x,z)
    }
    if (jumps) {
      body.vy -= delta*(has('float') ? 10 : 20)
      body.y = Math.max(0,body.y+delta*body.vy)
      if (!body.y) {
        if (has('land')) {
          const r = 3+jumps
          emit('land',body,body,r)
          for(const f of near(body,r)) hit(f,3)
        }
        jumps = body.vy = 0
      }
    }
    for (const f of targets) {
      f.hit = Math.max(0,f.hit-delta)
      if(!f.hp) {
        f.rest -= delta*slow
        if(f.rest<=0) f.hp=3
        continue
      }
      const a = f.phase + age*.23
      const r = 3.75+1.34*Math.sin(age*.77+f.phase*4)
      f.x = Math.sin(a)*r
      f.z = -Math.cos(a)*r
      if(walking && has('ram') && body.y<1 && gap(body,f)<1.35 && !f.hit) hit(f,3)
    }
    if(auto<=0){
      auto=.52
      if (has('auto') && near(body,2.55).length) strike()
      if (has('twin')) {
        const clone = twin()
        const f=near(clone,has('auto') ? 6 : 3)[0]
        if(f){emit('beam',clone,f);hit(f,2)}
      }
      if(surge && has('spin')) {
        const r = has('giant') ? 5.7 : 3.4
        emit('cut',body,body,r)
        for(const f of near(body,r)) hit(f,2)
      }
    }
  }
  const twin = () => ({x:body.x+1.8*Math.sin(age*2),z:body.z+1.8*Math.cos(age*2),y:body.y})
  const state = () => ({name,skills:[...skills],kills,level:level(),slots:slots(),jumps,cooldown,surge,slash,walking,age,
    saved:[...saved.keys()], giant:!!(surge && has('giant')), spin:!!(surge && has('spin')), slow:!!(surge && has('slow'))})
  equip(name,skills)
  return {body,targets,events,equip,cast,step,jump,strike,state,twin,has,saved}
}

function makeArena(renderer, sim) {
  const world=new T.Scene(), camera=new T.PerspectiveCamera(43,1,.1,110)
  world.background=new T.Color(0x476d7e)
  world.fog=new T.FogExp2(0x557f90,.028)
  const sun=new T.DirectionalLight(0xffe0a4,2.25)
  sun.position.set(-6,10,4)
  world.add(sun,new T.HemisphereLight(0xfff6e4,0x81bbdd,1.85))
  const lit=(color)=>new T.MeshStandardMaterial({color,roughness:.9})
  const flat=(color)=>new T.MeshBasicMaterial({color})
  function mesh(geo,material,x=0,y=0,z=0) {
    const m=new T.Mesh(geo,material)
    m.position.set(x,y,z)
    world.add(m)
    return m
  }
  const rock=new T.ConeGeometry(1,1,7), far=lit(0x24465b)
  for(let i=0;i<48;i++){
    const a=tau*i/48,r=19+9*Math.cos(i*3.6)**2
    const h=11+13*Math.sin(i*4.3)**2
    mesh(rock,far,r*Math.sin(a),-8,r*Math.cos(a)).scale.set(5,h,6)
  }
  mesh(new T.CylinderGeometry(9.4,8,3,48),lit(0x254345),0,-1.52)
  const bronze=flat(0xc5ab70)
  for(const r of [2.6,6.55,8.9,9.04]){
    const line=mesh(new T.RingGeometry(r,r+.035,96),bronze)
    line.rotation.x=-Math.PI/2
  }
  const tile=new T.BoxGeometry(.065,.024,.45)
  for(let n=0;n<36;n++){
    const a=tau*n/36
    mesh(tile,bronze,8.45*Math.sin(a),0,8.45*Math.cos(a)).rotation.y=a
  }
  const pad=new T.CircleGeometry(1,32)
  const shade=new T.MeshBasicMaterial({color:0x09141d,transparent:true,opacity:.48,depthWrite:false})
  function shadow(size){
    const m=mesh(pad,shade)
    m.rotation.x=-Math.PI/2
    m.scale.set(size,size*.65,1)
    return m
  }
  const hero=createHero(), ground=shadow(.68)
  world.add(hero.root)
  const echo=hero.root.clone()
  const ghost=new T.MeshBasicMaterial({color:0x7feede,depthWrite:false,transparent:true,opacity:.23})
  const model=[],copy=[]
  hero.root.traverse(n=>model.push(n))
  echo.traverse(n=>{copy.push(n);if(n instanceof T.Mesh)n.material=ghost})
  world.add(echo)
  const jewel=new T.OctahedronGeometry(.54), frame=new T.EdgesGeometry(jewel)
  const rim=new T.LineBasicMaterial({color:0xffdf96})
  const gems=sim.targets.map(()=>{
    const m=mesh(jewel,lit(0x49acc8))
    const edges=new T.LineSegments(frame,rim)
    edges.scale.setScalar(1.18)
    m.add(edges)
    m.scale.y=1.55
    return {m,base:shadow(.6)}
  })
  const motes=new T.BufferGeometry()
  motes.setAttribute('position',new T.Float32BufferAttribute(Array.from({length:540},(_,i)=>Math.sin(i*76.32)*(i%3===1?5:13)),3))
  const dust=new T.Points(motes,new T.PointsMaterial({size:.045,color:0xffe7ae}))
  world.add(dust)
  const ring=new T.RingGeometry(.94,1,64)
  const effects=[]
  function show(e) {
    const bolt=e.type==='bolt'||e.type==='beam'
    let fx=effects.find(x=>x.bolt===bolt && !x.node.visible)
    if(!fx){
      if(effects.length>=64)return
      const node=bolt?new T.Line(new T.BufferGeometry().setAttribute('position',new T.BufferAttribute(new Float32Array(39),3)),new T.LineBasicMaterial({transparent:true})):
        new T.Mesh(ring,new T.MeshBasicMaterial({transparent:true,side:T.DoubleSide,depthWrite:false}))
      node.frustumCulled=false
      world.add(node)
      fx={node,bolt}
      effects.push(fx)
    }
    const m=fx.node
    fx.life=fx.duration=bolt?.32:.48
    fx.radius=e.radius
    m.visible=true
    m.material.fog=false
    m.material.color.set(({bolt:0x9bfbff,beam:0xffeda4,cut:0xf8d375,blast:0xff6c3a,spark:0xfffbdf,land:0x9eeccf})[e.type]||0x8bcfff)
    if(bolt){
      const line=m.geometry.attributes.position
      for(let i=0;i<13;i++){
        const w=i/12, jitter=(i===0||i===12||e.type==='beam')?0:.3
        // The first stroke forks down from the sky, then runs to its target.
        const fork=e.type==='bolt' && i>=9 ? (i-9)*1.65 : 0
        const u=e.type==='bolt' ? Math.min(1,i/9) : w
        line.setXYZ(i,e.x+(e.endX-e.x)*u+jitter*Math.sin(i*5),1+e.y*(1-u)+jitter*Math.cos(i*2)+fork,e.z+(e.endZ-e.z)*u)
      }
      line.needsUpdate=true
    }else{
      m.position.set(e.x,e.y+(e.type==='cut'?.84:e.type==='spark'?1:.08),e.z)
      m.rotation.x=e.type==='spark'?-.65:-Math.PI/2
    }
  }
  const pose={swim:false,climb:false,speed:0,diveDepth:0,wallYaw:NaN,slash:0,dodge:0,hurt:0,drink:0,harvest:0,combo:1,counter:0,bright:0}
  return (dt)=>{
    const s=sim.state(), b=sim.body
    pose.slash=s.slash
    pose.speed=s.walking?5:0
    hero.root.position.set(b.x,b.y,b.z)
    hero.root.scale.setScalar(s.giant?1.85:1)
    hero.root.rotation.y=b.yaw+(s.spin?14*s.surge:0)
    hero.update(s.age,dt,s.spin||s.slash?'slash':b.y?'dive':s.walking?'run':'idle',pose)
    ground.position.set(b.x,.025,b.z)
    echo.visible=sim.has('twin')
    if(echo.visible){
      for(let i=1;i<model.length;i++){
        copy[i].position.copy(model[i].position)
        copy[i].quaternion.copy(model[i].quaternion)
        copy[i].scale.copy(model[i].scale)
        copy[i].visible=model[i].visible
      }
      const q=sim.twin()
      echo.position.set(q.x,q.y,q.z)
      echo.rotation.y=hero.root.rotation.y
    }
    gems.forEach(({m,base},i)=>{
      const f=sim.targets[i]
      m.visible=base.visible=!!f.hp
      m.position.set(f.x,1+.14*Math.sin(s.age*2+i),f.z)
      m.rotation.y=s.age+i
      base.position.set(f.x,.02,f.z)
      m.material.color.set(f.hit?0xffffff:f.hp===1?0xed7949:f.hp===2?0xdca341:0x49acc8)
    })
    dust.rotation.y=s.age*.08
    for(const e of sim.events)show(e)
    sim.events.length=0
    for(const fx of effects)if(fx.node.visible){
      fx.life-=dt
      fx.node.visible=fx.life>0
      fx.node.material.opacity=Math.max(0,fx.life/fx.duration)
      if(!fx.bolt)fx.node.scale.setScalar(fx.radius*(1-(fx.life/fx.duration)**2))
    }
    if(world.background instanceof T.Color)world.background.set(s.slow?0x272452:0x476d7e)
    camera.aspect=innerWidth/innerHeight
    const zoom=Math.max(1,.83/camera.aspect)
    const cx=b.x*.7,cz=b.z*.7
    camera.position.set(cx,11*zoom,cz+11*zoom)
    camera.lookAt(cx,1,cz)
    camera.updateProjectionMatrix()
    renderer.render(world,camera)
  }
}

export function createLab(scene,hero,renderer) {
  const sim=labTrial(), keys=new Set()
  let open=false, editing=false, draw, selected=new Set(sim.state().skills), dx=0,dz=0
  const ui=document.createElement('div')
  ui.id='lab'
  ui.hidden=true
  ui.innerHTML=`<style>
    body.lab-open > :is(section,#shade,#hud){visibility:hidden}
    #lab{position:fixed;inset:0;z-index:200;color:#fff4d8;font:500 15px/1.5 var(--serif,serif);padding:16px;pointer-events:auto;isolation:isolate}
    #lab button{padding:7px 13px;color:inherit;background:#112b33e8;border:1px solid #c9af777d;font:inherit;border-radius:3px;min-height:42px;cursor:pointer}
    #lab button:hover,#lab button:focus-visible{border-color:#ffe1a0}
    #lab button[aria-pressed=true],#lab .primary{color:#16292e;background:#eacd91;text-shadow:none}
    #lab button:disabled{opacity:.5}
    #lab header,#lab footer,#lab .labrow{display:flex;align-items:center;gap:8px}
    #lab header{justify-content:space-between;flex-wrap:wrap}
    #lab output{background:#0d222ad9;padding:8px 15px;border-left:2px solid #e3c988;font-size:14px}
    #lab footer{position:absolute;bottom:max(16px,env(safe-area-inset-bottom));right:16px}
    #lab footer button{min-height:50px}
    #lab .stick{position:absolute;bottom:20px;left:20px;width:100px;height:100px;border-radius:50%;border:1px solid #edd29199;background:#0f282c66;touch-action:none}
    #lab .stick i{display:block;margin:auto;width:34px;height:34px;border-radius:50%;background:#f0e4c7a8;border:1px solid #fff2bc}
    #lab .sheet{position:absolute;inset:0;display:grid;place-items:center;background:#06172066;padding:12px}
    #lab article{background:linear-gradient(125deg,#203c40fa,#10232df7);border:1px solid #ddc080a8;padding:20px;width:min(490px,100%);max-height:calc(100dvh - 24px);overflow:auto;touch-action:pan-y;box-shadow:inset 0 0 0 4px #142a31,inset 0 0 0 5px #ac9d7659}
    #lab article *{touch-action:pan-y}
    #lab strong{font-size:20px;color:#f9d793}
    #lab p{margin:5px 0 10px;font:13px/1.5 system-ui;color:#d4e4da}
    #lab .mix{display:grid;grid-template-columns:1fr 1fr;gap:5px;margin:10px 0}
    #lab .mix button{font-size:14px;min-height:37px;padding:5px}
    #lab .mix button:last-child{grid-column:1/-1}
    #lab input,#lab select{flex:1;min-width:0;font:16px var(--serif,serif);color:#fff5d7;user-select:text;-webkit-user-select:text;touch-action:auto;background:#0e242c;border:1px solid #e6d29870;padding:9px;border-radius:2px}
    #lab .cmd{position:absolute;top:25%;left:50%;transform:translateX(-50%);padding:10px;background:#142c32;width:min(420px,95%)}
    #lab .note{position:absolute;top:21%;left:50%;transform:translateX(-50%);padding:6px 15px;background:#0e292ed9;max-width:92%;color:#ffdc94;text-align:center}
    #lab .note:empty{display:none}
    #lab .keys{position:absolute;bottom:16px;left:50%;transform:translateX(-50%);font:13px system-ui;text-shadow:0 1px 4px black}
    @media(max-width:850px),(pointer:coarse){#lab .keys,#lab kbd{display:none}}
    @media(max-width:540px),(max-height:500px){
      #lab{padding:8px;font-size:14px}#lab article{padding:13px}#lab button{padding:6px 9px}
      #lab output{font-size:12px;padding:6px}#lab header{gap:4px}#lab .labrow{gap:5px}
      #lab .stick{width:85px;height:85px;left:10px;bottom:15px}#lab footer{right:8px;gap:4px}
      #lab footer button{max-width:30vw;overflow:hidden;text-overflow:ellipsis}
    }
    #lab:has(.sheet:not([hidden])) > :is(header,footer,.keys,.stick,.note){visibility:hidden}
    #lab .sheet article form{position:sticky;bottom:0;background:#142b33;padding-block:4px}
    @media(max-height:640px) and (min-width:520px){
      #lab article{width:min(625px,100%);padding:12px 15px}
      #lab .mix{grid-template-columns:repeat(3,1fr);gap:4px;margin:5px 0}
      #lab .mix button:last-child{grid-column:auto}
      #lab p{margin:4px 0}#lab p br{display:none}
    }
    </style>
    <header><output></output><div class="labrow"><button data-edit>조합</button><button data-exit>본편 복귀 <kbd>I</kbd></button></div></header>
    <div class="note" role="status"></div>
    <div class="keys">WASD 이동　·　/ 기술명　·　Esc 복귀</div>
    <button class="stick" aria-label="이동"><i></i></button>
    <footer><button data-jump>점프 <kbd>Space</kbd></button><button data-hit>베기 <kbd>J</kbd></button><button data-cast class="primary"></button></footer>
    <form class="cmd labrow" hidden><input aria-label="기술 명령" placeholder="/기술 이름" maxlength="19"><button>실행</button><button type="button" data-cancel>닫기</button></form>
    <div class="sheet" hidden><article role="dialog" aria-label="기술 조합">
      <div class="labrow"><strong>별동 연무장</strong><span style="flex:1"></span><button data-back>본편 복귀</button></div>
      <p>실험 전용 · 본편에 저장되지 않습니다. <br>결정 네 개를 깨면 능력 한 칸이 더 열립니다. 최대 여섯 칸.</p>
      <div class="labrow"><select aria-label="추천 조합"></select><span data-count></span></div>
      <div class="mix"></div>
      <p data-help></p>
      <form class="labrow"><input aria-label="기술 이름" maxlength="18" placeholder="기술 이름" required><button class="primary">이름 저장 · 시작</button></form>
    </article></div>`
  document.body.append(ui)
  const find=selector=>ui.querySelector(selector)
  const sheet=find('.sheet'), input=find('article input'), picker=find('select'), cmd=find('.cmd'), slash=find('.cmd input')
  let remaining=0, previousLevel=1, previousKills=0
  function notify(msg) {find('.note').textContent=msg;remaining=1.65}
  function clear(){
    keys.clear()
    dx=dz=0
    find('.stick i').style.transform=''
  }
  function options() {
    const n=sim.state().slots
    find('[data-count]').textContent=selected.size+' / '+n
    for(const button of ui.querySelectorAll('.mix button')){
      if(!(button instanceof HTMLButtonElement))continue
      button.setAttribute('aria-pressed',String(selected.has(button.dataset.key)))
      button.disabled=selected.size>=n&&!selected.has(button.dataset.key)
    }
    find('article form button').disabled=!selected.size
    find('[data-help]').textContent='금빛 능력을 눌러 빼거나 바꾸세요. /이름 으로 다시 실행합니다.'
  }
  for(const [key,label] of labels){
    const btn=document.createElement('button')
    btn.type='button'
    btn.dataset.key=key
    btn.textContent=label
    btn.onclick=()=>{
      if(selected.has(key))selected.delete(key)
      else if(selected.size<sim.state().slots)selected.add(key)
      options()
    }
    find('.mix').append(btn)
  }
  function edit(){
    clear()
    editing=true
    sheet.hidden=false
    cmd.hidden=true
    const s=sim.state()
    selected=new Set(s.skills)
    input.value=s.name
    picker.replaceChildren(new Option('저장한 기술 · '+s.name,'current'))
    pairs.forEach((pair,i)=>picker.add(new Option(pair[4]+' · '+pair[1]+' + '+pair[3],'p'+i)))
    s.saved.forEach((key,i)=>picker.add(new Option('저장 · '+key,'s'+i)))
    options()
  }
  picker.onchange=()=>{
    const v=picker.value, n=Number(v.slice(1))
    if(v==='current')return edit()
    if(v.startsWith('p')){
      const [a,,b,,title]=pairs[n]
      selected=new Set([a,b])
      input.value=title
    }else{
      input.value=sim.state().saved[n]
      selected=new Set(sim.saved.get(input.value))
    }
    options()
  }
  find('article form').onsubmit=e=>{
    e.preventDefault()
    if(!sim.equip(input.value,selected)){
      find('[data-help]').textContent='능력을 고르고 이름을 지어 주세요.'
      return
    }
    input.blur()
    sheet.hidden=true
    editing=false
    notify(sim.state().name+' · O 기술')
  }
  function toggle(){
    open=!open
    ui.hidden=!open
    document.body.classList.toggle('lab-open',open)
    clear()
    if(open)edit()
    else {editing=false;cmd.hidden=true;sheet.hidden=true}
    return open
  }
  function cast(command=''){
    if(!open||editing)return false
    const ok=sim.cast(command)
    notify(ok?sim.state().name:sim.state().cooldown>0?'다시 힘을 모으는 중':'저장한 기술 이름을 입력하세요')
    return ok
  }
  function closeCmd(){cmd.hidden=true;slash.blur()}
  cmd.onsubmit=e=>{
    e.preventDefault()
    if(clean(slash.value)&&cast(slash.value))closeCmd()
    else if(!clean(slash.value))closeCmd()
  }
  find('[data-cancel]').onclick=closeCmd
  find('[data-exit]').onclick=find('[data-back]').onclick=toggle
  find('[data-edit]').onclick=edit
  find('[data-cast]').onclick=()=>cast()
  find('[data-jump]').onclick=sim.jump
  find('[data-hit]').onclick=sim.strike
  const stick=find('.stick')
  function move(e){
    if(!stick.hasPointerCapture(e.pointerId))return
    const bounds=stick.getBoundingClientRect()
    dx=(e.clientX-bounds.left-bounds.width/2)/30
    dz=(e.clientY-bounds.top-bounds.height/2)/30
    const len=Math.max(1,Math.hypot(dx,dz))
    dx/=len;dz/=len
    find('.stick i').style.transform='translate('+dx*24+'px,'+dz*24+'px)'
  }
  stick.onpointerdown=e=>{stick.setPointerCapture(e.pointerId);move(e)}
  stick.onpointermove=move
  stick.onlostpointercapture=clear
  window.addEventListener('blur',clear)
  window.addEventListener('keydown',e=>{
    if(!open)return
    if(e.code==='Escape'){
      e.preventDefault();e.stopImmediatePropagation()
      if(!e.repeat){if(!cmd.hidden)closeCmd();else toggle()}
      return
    }
    if(e.target instanceof HTMLInputElement||e.target instanceof HTMLSelectElement)return
    if(e.code==='KeyI'||e.code==='KeyO')return
    e.stopImmediatePropagation()
    if(editing||!cmd.hidden||e.code==='Tab')return
    if(e.target instanceof HTMLButtonElement && e.code==='Enter')return
    e.preventDefault()
    keys.add(e.code)
    if(e.repeat)return
    if(e.code==='Space')sim.jump()
    if(e.code==='KeyJ')sim.strike()
    if(e.code==='Slash'){clear();cmd.hidden=false;slash.value='/';slash.focus()}
  },true)
  window.addEventListener('keyup',e=>keys.delete(e.code))
  function update(t,dt,p,j,active){
    if(!open)return
    if(!draw)draw=makeArena(renderer,sim)
    const held=(a,b)=>Number(keys.has(a)||keys.has(b))

    if(!editing&&cmd.hidden){
      sim.step(dt,dx+held('KeyD','ArrowRight')-held('KeyA','ArrowLeft'),dz+held('KeyS','ArrowDown')-held('KeyW','ArrowUp'))
    }
    draw(editing||!cmd.hidden?0:dt)
    const s=sim.state()
    if(s.level>previousLevel)notify('경지 '+s.level+(previousLevel<4?' · 조합 칸 추가':''))
    else if(s.kills>previousKills)notify(s.name+' · 결정 × '+(s.kills-previousKills))
    previousLevel=s.level
    previousKills=s.kills
    if((remaining-=dt)<=0)find('.note').textContent=''
    const output='경지 '+s.level+'　◆ '+s.kills+(s.slow?'　시간 지연':'')
    if(find('output').textContent!==output)find('output').textContent=output
    const action=find('[data-cast]')
    const text=s.name+' '+(s.cooldown>0?s.cooldown.toFixed(1):'· O')
    if(action.textContent!==text)action.textContent=text
    action.disabled=s.cooldown>0
  }
  return {update,toggle,cast,state:()=>({...sim.state(),open,editing})}
}
