import { actionLabel } from './action-label.js'
import * as T from 'three'

// A short path along the surviving bridge abutment. Distances are in metres.
/** @type {[number,string,string,string][]} */
const beats = [
  [0, '백합교가 끊긴 지 일곱 해', '문길　돌이 무너졌나… 갈비뼈가 울린다. 저건 누이가 보낸 사발인데.', '몸 일으키기'],
  [3, '불탄 구호소', '문길　아직도 포성이 들려. 가만… 여우 귀에 들리는 건 물 끓는 소리잖아.', '상처 감싸고 차 마시기'],
  [6, '되감기는 첫 잔', '문길　분명 다 마셨는데. 잔이 다시 찼다. 저기, 재 위에 발자국이 하나 늘었다.', '발자국 살피기'],
  [9, '아홉 갈래 꼬리 자국', '문길　아홉 자국이 다 여기서 끊겼어. 구미호 아버지가 날 여기 내려놓으셨나? 발자국 끝에 흰 종이가 있다.', '접힌 백합 줍기'],
  [11, '끊어진 다리', '연이의 글씨　「문길아. 이번엔 밧줄을 놓아. 백합을 펴면 바람이 솔재까지 데려다줄 거야.」', '백합 펴기'],
]
const sipLines = ['문길　이 향… 아버지가 밤새 내 곁을 지키실 때 우리던 차다.', '문길　손 떨림이 멎었다. 그런데 빈 잔에…']
// [speaker, line] for voices.mjs; the subtitle shows them as 'speaker　line'.
export const prologueLines = [...beats.map((b) => b[2]), ...sipLines].map((s) => s.split('　'))
export function canResume(d) {
  const q = d.prologue
  return d.stage === 0 && d.home === 0 && q?.version === 1 &&
    Number.isInteger(q.step) && !!beats[q.step] && Number.isFinite(q.x) && q.x >= 0 && q.x <= beats[q.step][0]
}

function ruins() {
  const scene = new T.Scene()
  scene.background = new T.Color(0xffd6ac)
  scene.fog = new T.FogExp2(0xf4c8ac, .066)
  const sun = new T.DirectionalLight(0xffdeb0, 2.6)
  sun.position.set(5, 5, -2)
  sun.castShadow=true
  sun.shadow.mapSize.set(1024,1024)
  Object.assign(sun.shadow.camera,{left:-7,right:7,top:7,bottom:-7,near:.2,far:24})
  sun.shadow.normalBias=.008
  sun.shadow.bias=-.00018
  scene.add(sun, new T.HemisphereLight(0xffece0, 0x948198, 1.95))
  const cube = new T.BoxGeometry(), rock = new T.DodecahedronGeometry(.5),
    materials = new Map()
  /** @param {T.BufferGeometry} [geo] */
  function part(color, x,y,z, w,h,d, angle=0, geo=cube) {
    if (!materials.has(color)) materials.set(color, new T.MeshStandardMaterial({color,flatShading:true}))
    const obj = new T.Mesh(geo, materials.get(color))
    obj.position.set(x,y,z)
    obj.scale.set(w,h,d)
    obj.rotation.z = angle
    scene.add(obj)
    return obj
  }
  const wood = 0x382c31, stone = 0x67555a, ash = 0x423c45, ivory = 0xffefc3
  for (let i=0;i<22;i++) {
    part(0x504460, i*2-12,-3,-13-i%5, 8,9+6*Math.sin(i*5),7,.2,rock)
    part(ash,i*.74-4,-1.54,0,1.1,3,5,.02)
    part(stone,i*.74-4,-.12,0,.72,.22,4.8,.01).receiveShadow=true
    const h = .6+Math.abs(Math.sin(i*4))*1.2
    part(ash,i*.7-3,h*.35,-2,1.6,h,1,i*.7,rock)
    part(wood,i*.8-5,-.18,2,1.2,.55,.65,i*.7,rock)
  }
  for (let i=0;i<90;i++) {
    const x = -3+i*.16, z = Math.sin(i*33)
    part(i%2 ? stone : ash,x,.02,Math.sign(z)*(.75+Math.abs(z)),.14+i%4*.1,.12+i%3*.1,.38,i,rock)
  }
  for (const x of [-2,2,7,10]) {
    part(wood,x,1.48,-1.65,.28,3.3,.3,.13)
    part(wood,x+.2,2.86,-1.66,3.6,.24,.32,x===2?-.53:.18)
    part(0x923f30,x+.4,2.28,-1.44,.64,1.12,.05,.12)
    for(let i=0;i<4;i++) part(0x923f30,x+.12+i*.16,1.74-i%2*.08,-1.44,.13,.33+i%2*.15,.05,.12)
    part(wood,x-1,.66,-1.35,.16,2.9,.16,-1.12)
  }
  // Open lip and a tapered interior. The foot sits on the stone at y=.31.
  const bowl = new T.Group()
  scene.add(bowl)
  const ceramic = part(ivory,0,0,0,1,1,1,0,new T.LatheGeometry(
    [[0,0],[.072,0],[.074,.021],[.118,.062],[.142,.136],[.13,.136],[.099,.063],[.06,.032],[0,.032]]
      .map(([x,y])=>new T.Vector2(x,y)),32))
  const tea = part(0xa55c1c,0,.124,0,1,1,1,0,new T.CylinderGeometry(1,1,.004,32))
  ceramic.castShadow=true
  bowl.add(ceramic,tea)
  part(ash,3.59,.15,-.47,1.35,.32,.9).receiveShadow=true
  const glow = new T.PointLight(0xffa052,1.6,3)
  glow.position.set(3.93,.92,.06)
  scene.add(glow)
  for(let i=0;i<9;i++){
    const a=(i-4)*.31
    part(ivory,6+.47*Math.sin(a),.015,-.28-.47*Math.cos(a),.064,.02,.94).rotation.y=-a
  }
  for(let i=0;i<7;i++) part(wood,4.03+i*.27,.02,i%2*.24-.28,.13,.03,.19,0,rock)
  for(let i=0;i<6;i++){
    const petal=part(ivory,9,.36,-.26,.22,.87,.25,.84,rock)
    petal.rotation.order='YXZ'
    petal.rotation.y=i*Math.PI/3
    petal.position.x-=.23*Math.cos(petal.rotation.y)
    petal.position.z+=.23*Math.sin(petal.rotation.y)
  }
  for (let i=0;i<4;i++) part(wood,11.7,-.2,i*.46-.7,2,.18,.38,-.1*i)
  const shadow = new T.Mesh(new T.CircleGeometry(1,24),
    new T.MeshBasicMaterial({color:0x201a26,transparent:true,opacity:.17}))
  shadow.rotation.x=-Math.PI/2
  scene.add(shadow)
  const mark = part(0xffce57,0,0,0,.24,.35,.24,0,new T.OctahedronGeometry(.5))
  const motes = Array.from({length:80},(_,i)=>part(i%3?ivory:wood,i%19-4,0,Math.sin(i)*1.4-1.65,.045,.018,.03))
  return {scene,mark,motes,tea,shadow,bowl}
}

export function createPrologue(hero, renderer, save, toggle, automatic, finish, speaking = () => false) {
  const ui = document.createElement('div')
  ui.id='ruins'
  ui.hidden=true
  ui.innerHTML=`<style>
  #ruins{position:fixed;inset:0;z-index:20;background:linear-gradient(#191624a6,transparent 26%,transparent 60%,#171728d9);text-shadow:0 2px 4px #18101d}
  #ruins header,#ruins nav{display:flex;align-items:center;justify-content:space-between;margin:var(--edge) 4vw;gap:6px}
  #ruins header{font-size:14px;color:#ffdfac}#ruins header span{flex:1}
  #ruins article{position:absolute;bottom:var(--foot);width:100%;text-align:center}
  #ruins p{font:600 clamp(16px,1.55vw,22px)/1.55 var(--serif);max-width:36em;margin:6px auto 16px;padding:0 14px}
  #ruins strong{color:#ffde93;letter-spacing:.1em}
  #ruins nav{justify-content:center;margin:0 8px}#ruins button{padding:8px 12px}
  @media(max-width:600px){#ruins button{font-size:13px;padding:7px 9px}#ruins header{font-size:12px}#ruins nav button:nth-child(2){min-width:48vw}}
  @media(max-height:520px){#ruins header{margin:5px 2vw}#ruins article{bottom:6px}#ruins p{font-size:14px;margin:2px auto}#ruins strong{font-size:12px}}
  </style><header><span></span><button></button><button>건너뛰기</button></header>
  <article aria-live="polite"><strong></strong><p></p><nav><button aria-label="뒤로">◀</button><button class="gold"></button><button aria-label="앞으로">▶</button></nav></article>`
  document.body.append(ui)
  const [auto,skip,left,use,right]=ui.querySelectorAll('button')
  const parent=hero.root.parent, camera=new T.PerspectiveCamera(43,1,.03,80)
  let rising=0, sip=0
  let world, q, dir=0, age=0, flight=0, walking=false
  function refresh(){
    const [goal,title,text,action]=beats[q.step]
    ui.querySelector('span').textContent='반요 문길　'+(q.step<2?'부상  2 / 6':'회복  6 / 6')
    ui.querySelector('strong').textContent='서막　·　'+title
    ui.querySelector('p').textContent=text
    if(flight) use.textContent='솔재에 닿기'
    else if(goal-q.x>.35) actionLabel(use,'걷기 ▶','　D / →')
    else actionLabel(use,action,innerWidth>600?'　'+(q.step===4?'Space':'E'):'')
    if(sip) {
      ui.querySelector('span').textContent='반요 문길　'+(sip<1.15?'부상  2 / 6':'회복 중  4 / 6')
      ui.querySelector('p').textContent=sipLines[sip<1.55?0:1]
      actionLabel(use,'계속','　E')
    }
    actionLabel(auto,automatic()?'Ⅱ 멈춤':'▷ 자동',' P')
    left.disabled=right.disabled=!q.step||!!flight
  }
  function end(completed){
    if(!q)return
    for(const {arm,pleats,sleeve} of hero.teaRig.limbs) arm.scale.y=pleats.scale.y=sleeve.scale.x=1
    hero.express(null,0,0)
    parent.add(hero.root)
    hero.root.rotation.set(0,Math.PI,0)
    ui.hidden=true
    q=null
    dir=0
    finish(completed)
  }
  function act(){
    if(flight)return end(true)
    const goal=beats[q.step][0]
    if(sip){sip=0;q.step=2}
    else if(goal-q.x>.35) {rising=0;q.x=Math.min(goal,q.x+1)}
    else if(q.step===1){ q.x=goal; sip=.001 }
    else if(!q.step){ q.step=1;rising=1.8 }
    else if(q.step===4) flight=.001
    else { q.x=goal; q.step++ }
    age=0
    refresh()
    save()
  }
  auto.onclick=()=>{dir=0;toggle(!automatic());refresh()}
  skip.onclick=()=>end(false)
  use.onclick=()=>{toggle(false);act()}
  for(const button of [left,right]){
    const d=button===left?-1:1
    button.onpointerdown=e=>{button.setPointerCapture(e.pointerId);toggle(false);dir=d;refresh()}
    button.onlostpointercapture=()=>{dir=0;if(q)save()}
  }
  window.addEventListener('blur',()=>{dir=0;if(q)save()})
  window.addEventListener('keydown',e=>{
    if(!q||e.metaKey||e.altKey||e.ctrlKey)return
    e.stopImmediatePropagation()
    if(e.code==='Tab'||(e.target instanceof HTMLButtonElement && e.code==='Enter'))return
    e.preventDefault()
    if(e.repeat)return
    if(e.code==='KeyP')return auto.click()
    if(e.code==='Escape')return skip.click()
    toggle(false)
    if(['Space','Enter','KeyE'].includes(e.code))return act()
    if(['KeyA','ArrowLeft','ArrowDown','KeyS'].includes(e.code))dir=-1
    if(['KeyD','ArrowRight','ArrowUp','KeyW'].includes(e.code))dir=1
    refresh()
  },true)
  window.addEventListener('keyup',e=>{
    if(q&&/^(Key[WASD]|Arrow)/.test(e.code)){dir=0;save()}
  })
  return {
    checkpoint:()=>q ? {...q,sip:sip||undefined} : undefined,
    health:()=>q.step>=2?6:sip>=1.15?4:2,
    start(state={version:1,step:0,x:0,sip:0}){
      world??=ruins()
      world.scene.add(hero.root)
      hero.root.visible=true
      q=state
      age=flight=dir=rising=0
      sip=q.step===1&&q.x===3&&q.sip>0&&q.sip<3.2&&Number.isFinite(q.sip)?q.sip:0
      ui.hidden=false
      refresh()
    },
    update(dt,t,background){
      age+=dt
      const goal=beats[q.step][0], old=q.x
      if(sip){
        const was=sip
        // Hold at a subtitle change until its line has been read.
        if(!(speaking()&&((was<1.55&&was+dt>=1.55)||was+dt>=3.2)))sip+=dt
        if(sip>=3.2)return act()
        if((was<1.15&&sip>=1.15)||(was<1.55&&sip>=1.55)){refresh();save()}
      }else if(rising)rising=Math.max(0,rising-dt)
      else if(flight){
        flight+=dt
        if(flight>=2)return end(true)
      }else if(automatic()&&age>3.25&&goal-q.x<=.35&&!speaking()) return act()
      else if(q.step)q.x=T.MathUtils.clamp(q.x+(automatic()?1:dir)*dt*(q.step===1?1.45:2.3),0,goal)
      walking=old!==q.x
      if((goal-old>.35)!==(goal-q.x>.35)){refresh();save()}
      if(background)return
      const x=q.x+flight*3, y=flight?Math.sin(flight*1.6)*1.15:0
      const {scene,mark,motes,tea,shadow}=world
      shadow.visible=!flight
      const wake=q.step?1-rising/1.8:0, up=T.MathUtils.smoothstep(wake,0,1)
      shadow.position.set(x+.78*(1-up),.001,.19*(1-up))
      shadow.scale.set(1.03-.6*up,.47-.15*up,1)
      mark.visible=!!q.step&&!flight&&!sip
      mark.position.set(goal,1.18+.11*Math.sin(t*3),-.4)
      mark.rotation.y=t*2

      motes.forEach((m,i)=>{m.position.y=(i*1.71+t*.37)%5;m.rotation.z=i+t;m.position.x=i%19-4+.6*Math.sin(t+i)})
      const close=sip?T.MathUtils.smoothstep(sip,0,.52)*(1-T.MathUtils.smoothstep(sip,2.62,3.2)):0
      hero.root.position.set(x,y,0)
      hero.root.rotation.set(0,(dir<0&&!sip?-1.2:1.15)*T.MathUtils.smoothstep(wake,.51,1),0)
      hero.update(t,dt,flight?'glide':walking?'run':'idle')
      // Silent subtitles. Keep the lips still through the sip and Yeoni's letter.
      const mood = sip ? (sip < .68 ? 'surprise' : sip < 1.55 ? 'sad' : sip < 2.46 ? 'joy' : 'surprise')
        : [
          age < 1.95 ? 'pain' : 'worry',
          age < 1.42 ? 'pain' : age < 2.18 ? 'surprise' : 'calm',
          age < .95 ? 'calm' : age < 2.01 ? 'surprise' : 'resolve',
          age < 1.04 ? 'worry' : age < 2.36 ? 'sad' : 'surprise',
          age < 1.47 ? 'sad' : flight ? 'resolve' : 'joy',
        ][q.step]
      hero.express(mood,0,dt)
      for(const {pleats,sleeve} of hero.teaRig.limbs)pleats.scale.y=sleeve.scale.x=1
      if(wake<1)wakePose(hero,wake,t)
      else if(q.step===1&&!walking)hero.teaRig.torso.rotation.x=.21+.018*Math.sin(t*3)
      serve(hero,world.bowl,tea,sip)
      camera.aspect=innerWidth/innerHeight
      camera.updateProjectionMatrix()
      const r=(flight?6.1:2.91+2.39*up-2.24*close)*Math.max(1,.78/camera.aspect)
      camera.position.set(x+.53+.67*up-.82*close,y+1.53+1.07*up-.57*close,r)
      camera.lookAt(x+(flight?0:.8-.22*up-.32*close),y+.23+.51*up+.19*close,.15*(1-up))
      renderer.render(scene,camera)
    }
  }
}

export function wakePose(hero,u,t) {
  const {pivot,torso,head,limbs}=hero.teaRig
  const rise=T.MathUtils.smoothstep(u,0,.65)
  const stand=T.MathUtils.smoothstep(u,.43,1)
  const curl=1-rise, crouch=rise*(1-stand)
  pivot.position.set(.77*curl,.372,0)
  pivot.rotation.set(0,0,-1.57*curl)
  torso.position.set(0,0,0)
  torso.rotation.set(.29+.45*rise-.53*stand+.012*Math.sin(2*t),0,-.188*curl)
  head.rotation.set(.24-.18*rise,0,0)
  for(const {s,arm,leg,knee,pleats,sleeve} of limbs){
    sleeve.scale.x=s>0?1-.19*curl:1
    arm.rotation.set(s>0?-1.32*curl:-.82*curl-.58*crouch,0,s>0?-.46*curl+.7*crouch:-.12+.91*curl)
    leg.rotation.set(-(.85+.11*s)*(1-stand)-.49*crouch,0,s>0?-.065*curl:.06*curl)
    knee.rotation.x=1.49*(1-stand)+.59*crouch
    pleats.scale.y=1-.31*crouch
    pleats.rotation.x=.18*knee.rotation.x
  }
  // Lift the pelvis only as far as the supporting sleeve, hem or sole allows.
  if(u>0){
    hero.root.updateMatrixWorld(true)
    let bottom=Infinity
    for(const part of [torso,...limbs.map(l=>l.leg)]){
      part.traverseVisible(m=>{
        if(!m.isMesh)return
        const p=m.geometry.attributes.position,e=m.matrixWorld.elements
        for(let i=0;i<p.count;i++)
          bottom=Math.min(bottom,e[1]*p.getX(i)+e[5]*p.getY(i)+e[9]*p.getZ(i)+e[13])
      })
    }
    pivot.position.y-=bottom+.008
  }
}

function serve(hero,bowl,tea,sip){
  const smooth=T.MathUtils.smoothstep
  const {torso,head,limbs}=hero.teaRig
  const lift=smooth(sip,.35,1.04)*(1-smooth(sip,1.42,1.97))
  const grip=smooth(sip,0,.35)*(1-smooth(sip,1.97,2.37))
  const tilt=smooth(sip,.93,1.22)*(1-smooth(sip,1.36,1.63))
  const full=1-smooth(sip,.96,1.39)+smooth(sip,2.2,3.15)
  tea.visible=full>.015
  tea.position.y=.033+.092*full
  tea.scale.x=tea.scale.z=.059+.069*Math.sqrt(full)
  bowl.position.set(3.48,.31,-.27)
  bowl.rotation.set(0,1.15,0)
  for(const {arm} of limbs)arm.scale.y=1
  if(!sip)return
  torso.rotation.x=.21+.53*grip-.61*lift
  head.rotation.x=.18*grip-.32*tilt
  bowl.rotation.set(-.47*tilt,1.15,0,'YXZ')
  const mouth=head.localToWorld(new T.Vector3(0,-.123,.152))
  bowl.position.lerp(mouth.sub(new T.Vector3(0,.136,-.127).applyQuaternion(bowl.quaternion)),lift)
  bowl.position.x+=.08*Math.sin(Math.PI*lift)
  for(const {s,arm} of limbs){
    const hand=bowl.localToWorld(new T.Vector3(s*.154,.073,0))
    const reach=torso.worldToLocal(hand).sub(arm.position)
    arm.scale.y=T.MathUtils.lerp(1,reach.length()/.476,grip)
    arm.quaternion.slerp(new T.Quaternion().setFromUnitVectors(new T.Vector3(0,-1,0),reach.normalize()),grip)
  }
}
