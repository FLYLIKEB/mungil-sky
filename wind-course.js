import { actionLabel } from './action-label.js'
import * as T from 'three'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'
import { gate, launch, steer, bloom, fly, bank } from './wind-run.js'

function courseModel(scene) {
  const root=new T.Group(), flags=[], arches=[], gates=[]
  scene.add(root)
  const stone=new T.MeshLambertMaterial({color:0x504f48})
  const mint=new T.MeshBasicMaterial({color:0x84ffe1})
  const gold=new T.MeshBasicMaterial({color:0xffcf56})
  const white=new T.MeshBasicMaterial({color:0xfffce1})
  function mesh(parent,shape,material,x,y,z) {
    const m=new T.Mesh(shape,material)
    m.position.set(x,y,z)
    parent.add(m)
    return m
  }
  function flower(parent,material) {
    const parts=[]
    for(let n=0;n<6;n++) parts.push(new T.SphereGeometry(1,6,4).scale(.19,.48,.12).translate(0,.38,0).rotateZ(n*Math.PI/3))
    return mesh(parent,mergeGeometries(parts),material,0,0,0)
  }
  const shadow=flower(root,new T.MeshBasicMaterial({color:0xbff6ff,transparent:true,opacity:.54,depthWrite:false}))
  for(let i=0;i<6;i++) {
    const group=new T.Group(), stones=[]
    root.add(group)
    gates.push(group)
    const g=gate(i),z=-g.at
    const x=g.stone*2.18
    for(const sign of [-1,1]){
      const px=x+sign*(g.narrow+.22)
      stones.push(new T.CylinderGeometry(.24,.43,5,6).translate(px,40,z))
      const reeds=[]
      for(let k=0;k<8;k++) reeds.push(new T.ConeGeometry(.055,.5+k*.055,4).rotateZ(-.45*g.wind).translate(k*.08,0,0))
      flags.push(mesh(group,mergeGeometries(reeds),mint,px-.28,42.84,z))
    }
    stones.push(new T.BoxGeometry(2*g.narrow+1.4,.42,.84).translate(x,42.42,z))
    const arch=mesh(group,new T.TorusGeometry(1,.043,5,44),gold,x,40.85,z)
    arch.scale.set(g.narrow,1.35,1)
    arches.push(arch)
    const safe=mesh(group,new T.TorusGeometry(1,.041,5,48),mint,-x,40.85,z)
    safe.scale.set(g.safe,1.82,1)
    for(const side of [-1,1]) {
      const leaf=mesh(group,new T.OctahedronGeometry(.26),side===1?gold:mint,x*side,40.85,z)
      leaf.scale.set(.68,1.52,.78)
    }
    mesh(group,mergeGeometries(stones),stone,0,0,0)
  }
  const secret=flower(root,white)
  secret.position.set(2.18,44.25,-42)
  const dock=new T.Group()
  root.add(dock)
  mesh(dock,new T.CylinderGeometry(2.7,1.45,1.5,9),stone,0,-.76,0)
  mesh(dock,new T.CylinderGeometry(2.74,2.7,.13,12),new T.MeshLambertMaterial({color:0x82af56}),0,-.06,0)
  mesh(dock,new T.CylinderGeometry(.35,.23,.42,14),white,1,.21,-.6)
  mesh(dock,new T.CircleGeometry(.32,14),gold,1,.43,-.6).rotation.x=-Math.PI/2
  return {root,gates,dock,shadow,secret,arches,flags,gold,white}
}

export function createWindCourse(scene,renderer,hero,available,clear,atmosphere) {
  const eye=new T.PerspectiveCamera(53,1,.08,950)
  const style=document.createElement('style')
  style.textContent=`
  #windEntry{position:absolute;top:calc(25% + 40px);left:var(--pad);font-size:13px;color:#ffe4a3;min-height:38px;padding:6px 12px}
  @media(max-width:700px){#windEntry{top:calc(31% + 40px);font-size:12px}}
  body:is(.observing,.petting,.bonding) #windEntry,body.inWind :is(#hud,#teaStory){display:none}
  #windUI{z-index:60;text-align:center;pointer-events:auto;color:#fff9df}
  #windUI header,#windUI article{background:#112f35ed;box-shadow:0 5px 20px #11262e36;border:1px solid #f6d38b70;border-radius:14px}
  #windUI header{margin:max(10px,env(safe-area-inset-top)) auto 0;width:min(96%,530px);padding:9px;font-size:14px}
  #windUI article{position:absolute;left:50%;top:50%;transform:translate(-50%,-50%);width:min(93%,405px);padding:18px;max-height:98%;overflow:auto;touch-action:pan-y}
  #windUI strong{font:700 22px var(--serif);color:#ffe29b}
  #windUI p{margin:9px 0;white-space:pre-line}
  #windUI article button{display:block;width:100%;margin-top:6px}
  #windUI footer{position:absolute;bottom:max(18px,env(safe-area-inset-bottom));width:100%;display:flex;justify-content:center;gap:6px}
  #windUI button{min-height:46px;padding:8px 12px;border-radius:10px;font-size:14px}
  #windUI button.on{background:#ffd572;color:#112f35;text-shadow:none}
  #windUI small{display:block;color:#aef8dc;font-size:13px}
  #windUI .exit{position:absolute;right:3%;top:30%;min-height:40px;font-size:12px}
  @media(max-width:940px) and (min-height:561px){#windEntry{top:calc(max(44%,338px) + 40px)}}
  @media(max-height:480px){#windUI article{padding:8px;font-size:13px}#windUI article button{min-height:36px;margin-top:3px}#windUI footer{bottom:5px}#windUI header{margin-top:4px;padding:4px}}
  `
  document.head.append(style)
  const entry=document.createElement('button')
  entry.id='windEntry'
  actionLabel(entry,'','O　','이슬 비행')
  entry.hidden=true
  document.getElementById('hud').append(entry)
  const ui=document.createElement('section')
  ui.id='windUI'
  ui.hidden=true
  ui.innerHTML='<header><b></b><small></small><div></div></header><article></article><footer></footer><button class="exit">나가기</button>'
  document.body.append(ui)
  const panel=ui.querySelector('article'),bar=ui.querySelector('footer'),head=ui.querySelector('header')
  const leave=ui.querySelector('button')
  actionLabel(leave,'나가기',' Esc')
  let model,r,record={high:0,tool:false,time:0,trace:null},phase='',age=0,ghost=0
  const key='mungil.wind.ridge.1'
  try {
    const a=JSON.parse(localStorage.getItem(key))
    if (a && Number.isFinite(a.high) && Number.isFinite(a.time) && typeof a.tool==='boolean' &&
        (!a.trace || (Array.isArray(a.trace) && a.trace.length<400 && a.trace.every(v=>Array.isArray(v)&&v.length===4&&v.every(Number.isFinite))))) record=a
  } catch { /* A private window can play in memory. */ }
  function close(){
    if (!r) return
    ui.hidden=true
    document.body.classList.remove('inWind')
    model.root.visible=false
    hero.root.rotation.copy(rotation)
    clear()
    phase=''
    r=null
  }
  const rotation=new T.Euler()
  function open(){
    if (!available() || r) return
    clear()
    rotation.copy(hero.root.rotation)
    model??=courseModel(scene)
    model.root.visible=true
    document.body.classList.add('inWind')
    ui.hidden=false
    r={...launch(0,record.tool),phase:'choose'}
    show()
  }
  function start(n) {
    r=launch(n,record.tool)
    ghost=0
    show()
  }
  function act(n) {
    if(!r)return
    if(r.phase==='choose')return start(n)
    if(r.phase==='fly')return n===1?bloom(r):steer(r,n-1)
    if(r.phase==='rest') {
      r.phase=n===0?'fly':'land'
      show()
    } else if (['lost','done'].includes(r.phase)) {
      if(n===0)start(r.ally)
      else if(n===1){r.phase='choose';show()}
      else close()
    }
  }
  function show(){
    phase=r.phase
    age=0
    const play=phase==='fly'
    head.hidden=bar.hidden=!play
    panel.hidden=play || phase==='land'
    leave.hidden=!play && phase!=='choose' && phase!=='rest'
    const summary='이슬 '+r.dew+' · 최고 '+record.high+(record.time?' · 최단 '+record.time.toFixed(1)+'초':'')
    let title='',body='',labels=[]
    if(phase==='choose'){
      title='솔재  ·  이슬 비행'
      body='← → 로 길을 고르면 백합이 날아요.\n넓은 옥빛 문 +1　좁은 돌문 +4\n2.5m 안에서 꽃을 펴면 바람을 눌러요.\n이슬 1 사용 · 정중앙 통과 시 다음 꽃 무료\n'+(record.tool?'이슬차 돛 · 세 번째 돌문 위 꽃을 타세요':'두 문마다 귀환 가능 · 이슬 3으로 차 돛 열기')
      labels=['여우  ·  왼바람을 흘려요','산새  ·  오른바람을 흘려요','반요  ·  연속 완벽 보상 두 배']
    } else if(play)labels=['← 왼쪽','꽃 펴기','오른쪽 →']
    else if(phase==='rest'){
      title=r.i+'문  ·  숨 고르기'
      body=r.message+'\n'+summary+'\n'+(r.rescue?'꼬리 구출 1회 남음':'다음 실수에 도전 이슬을 잃어요')+(r.tool&&r.i===2?'\n오른쪽 돌문 2m 앞에서 꽃을 펴 보세요.':'')
      labels=['더 날기 · 문이 좁아져요','이슬차 우리고 귀환']
    } else if(phase!=='land'){
      title=phase==='lost'?'바람에 놓친 자리':r.i===6?'솔바람뜰  ·  완주':'이슬차 한 잔'
      body=(phase==='lost'?r.message+'\n이번 비행의 이슬만 사라졌어요':summary+'\n'+(r.shortcut?'구름샘 지름길로 통과':record.tool?'차 돛 장착 · 세 번째 돌문 위에 꽃이 핍니다':'차 돛까지 이슬 3 필요'))
      labels=['바로 다시 날기','동행 바꾸기','여정으로']
    }
    panel.innerHTML='<strong>'+title+'</strong><p>'+body+'</p>'
    bar.replaceChildren()
    labels.forEach((label,i)=>{
      const b=document.createElement('button')
      if(!play) actionLabel(b,'',(i+1)+'  ',label)
      else if(i===1) actionLabel(b,label,' ␣')
      else b.textContent=label
      b.onclick=()=>act(i)
      ;(play?bar:panel).append(b)
    })
  }
  entry.onclick=open
  leave.onclick=close
  window.addEventListener('keydown',e=>{
    if(e.metaKey||e.ctrlKey||e.altKey||e.isComposing)return
    if(!r && (e.code!=='KeyO'||entry.hidden||!available()))return
    e.preventDefault()
    e.stopImmediatePropagation()
    if(e.repeat)return
    if(!r)return open()
    if(e.code==='Escape')return close()
    const n=phase==='fly'?['ArrowLeft','Space','ArrowRight'].indexOf(e.code):['Digit1','Digit2','Digit3'].indexOf(e.code)
    if(n>=0 && (phase!=='rest'||n<2))act(n)
  },true)
  return (dt,t)=>{
    entry.hidden=!!r || !available()
    if(!r)return false
    if(document.hidden)return true
    age+=dt
    const {x:prevX,lift:prevY,s:prevS}=r
    fly(r,dt)
    if(phase!==r.phase)show()
    const {dock,shadow,arches,secret,flags,gold,white}=model
    if(phase==='land' && age>=1){
      record=bank(r,record)
      try {localStorage.setItem(key,JSON.stringify(record))}catch { /* session only */ }
      show()
    }
    const down=phase==='done'?1:phase==='land'?age:0
    const y=40+r.lift*(1-down)-down*2,z=-r.s-3.5*down
    dock.visible=phase==='land'||phase==='done'
    dock.position.set(r.x,38,-r.s-3.5)
    hero.root.position.set(r.x,y,z)
    hero.root.rotation.y=Math.PI
    hero.update(t,dt,down===1?'drink':'glide')
    const g=gate(Math.min(r.i,5)),left=g.at-r.s
    model.gates.forEach((group,i)=>group.visible=i>=r.i && i<=r.i+1 && !dock.visible)
    secret.visible=r.tool && r.i===2
    secret.rotation.z=t
    flags.forEach((f,i)=>f.rotation.z=.22*Math.sin(t*7+i))
    arches.forEach((a,i)=>a.material=i===r.i && left<=2.5?white:gold)
    shadow.visible=phase==='fly' && !!record.trace?.length
    let lead=''
    if(shadow.visible){
      const a=record.trace
      while(ghost+1<a.length && a[ghost+1][0]<=r.time)ghost++
      const [,x,s,h]=a[ghost]
      shadow.position.set(x,41.8+h,-s)
      lead=' · 잔상 '+(r.s>=s?'+':'')+(r.s-s).toFixed(1)+'m'
    }
    if(phase==='fly'){
      head.querySelector('b').textContent=(r.i+1)+'/6　이슬 '+r.dew+'　'+(r.rescue?'꼬리 1':'구출 없음')+lead
      head.querySelector('small').textContent='바람 '+(g.wind>0?'→':'←')+'　'+(g.stone===1?'← 능선　돌문 →':'← 돌문　능선 →')+'　'+left.toFixed(1)+'m'
      head.querySelector('div').textContent=left<=2.5&&!r.burst?'지금 꽃 펴기！':r.time<r.until?r.message:'옥빛 +1　돌문 +4 · 정중앙을 노리세요'
      actionLabel(bar.children[1],r.free?'무료 꽃':'꽃 −1',' ␣')
      for(let i=0;i<3;i++)bar.children[i].classList.toggle('on',i===1?left<=2.5&&!r.burst:r.aim===i-1)
    }
    eye.aspect=innerWidth/innerHeight
    eye.updateProjectionMatrix()
    const back=eye.aspect<.8?10:6.2
    eye.position.set(r.x*.53,y+3.45,z+back)
    eye.lookAt(r.x*.52,40.7+down*1.1,z-5)
    renderer.render(scene,eye)
    if(phase==='fly' && dt>0) atmosphere(eye,{x:r.x,y,z,glide:true,vx:(r.x-prevX)/dt,
      vy:(r.lift-prevY)/dt,vz:(prevS-r.s)/dt},dt,true)
    return true
  }
}
