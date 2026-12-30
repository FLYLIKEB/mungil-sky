import { createDomestic } from './domestic.js'
import * as T from 'three'
import { createAnimal } from './enemy-skins.js'
import { createFox } from './fox-model.js'
import { createMeadow } from './meadow-models.js'

const entries = [
  ['붉은여우', '솔재에서 천천히 손을 내밀어 보세요. 세 번 마음을 나누면 섬을 건너 따라옵니다.'],
  ['산토끼', '걸음을 멈추면 기다란 귀를 세우고 조심스레 다가옵니다.'],
  ['산새', '발소리가 가까워지면 작은 날개를 펼쳐 풀숲 위로 날아오릅니다.'],
  ['늑대', '목덜미의 짙은 갈기와 발끝까지 이어지는 옅은 털을 살펴보세요.'],
  ['표범', '옆구리의 꽃처럼 둥근 무늬가 꼬리 끝에서는 검은 띠로 바뀝니다.'],
  ['반달가슴곰', '짙은 털 사이로 밝은 초승달 하나가 가슴을 가로지릅니다.'],
  ['멧돼지', '등을 따라 선 갈기 아래로 단단한 어깨와 짧은 다리가 드러납니다.'],
  ['호랑이', '등에서 옆구리로 굽어 내리는 줄무늬는 양쪽이 조금씩 다릅니다.'],
  ['고양이', '솔재에서 오른쪽 개울 건너로 가세요. 멈춰서 G로 손을 내밀고 한 번 더 쓰다듬으면 2로 놀 수 있어요.'],
  ['강아지', '솔재에서 시작 지점 뒤쪽 풀밭으로 가세요. G로 인사하고 쓰다듬은 뒤 2로 놀아 주세요.'],
]
const { sin, cos, PI } = Math
const clamp = T.MathUtils.clamp

function meadow(scene) {
  scene.background = new T.Color(0xc2e4e5)
  scene.fog = new T.FogExp2(0xc4e3dc, .065)
  const sun = new T.DirectionalLight(0xffebc8, 1.95)
  sun.position.set(-4, 6, 3)
  sun.castShadow = true
  sun.shadow.mapSize.set(1024,1024)
  Object.assign(sun.shadow.camera, {left:-2.4,right:2.4,top:2.4,bottom:-2.4,near:1,far:14})
  sun.shadow.normalBias=.005
  sun.shadow.bias=-.00025
  scene.add(sun, new T.HemisphereLight(0xfffbef,0xc2cfdf,1.85))
  const ground = new T.Mesh(new T.CircleGeometry(65,80),new T.MeshLambertMaterial({color:0xa0ba69}))
  ground.rotation.x=-PI/2
  ground.receiveShadow=true
  scene.add(ground)

  // Distant ridges, wind-shaped pines and small flowers share one low-cost batch.
  let seed=7331
  const random=()=>((seed=seed*16807%2147483647)-1)/2147483646
  const pieces=[]
  function dab(c,x,y,z,w,h,d,roll=0) {
    pieces.push({c,x,y,z,w,h,d,roll})
  }
  for(let i=0;i<44;i++){
    const a=i*2.4,r=11+random()*19
    dab(i%2 ? 0x539490 : 0x6a978b,r*sin(a),-1,r*cos(a),4+random()*4,2+random()*5,5)
  }
  for(let i=0;i<18;i++){
    const a=i*2.4,r=6.8+random()*6,x=r*sin(a),z=r*cos(a),h=1+random()*1.9
    dab(0x70563c,x,h*.43,z,.09,h*.62,.095,.12)
    for(let k=0;k<4;k++){
      const side=(k%2 ? -.19 : .15)*(3-k)
      dab(k<2 ? 0x426e53 : 0x618954,x+side,h*(.61+.14*k),z,.85-.11*k,.28,.71,-side*.17)
    }
  }
  for(let i=0;i<1050;i++){
    const a=i*2.4,r=1.7+random()**1.7*7,x=r*sin(a),z=r*cos(a),h=.025+random()*.081
    dab(i%3 ? 0x89a849 : 0xc0cc64,x,h*.4,z,.016,h,.024,random()-.5)
    if(i%9===0)dab(i%2 ? 0xffebad : 0xffc643,x,h*1.34,z,.048,.021,.046)
  }
  const scenery=new T.InstancedMesh(new T.IcosahedronGeometry(1,0),new T.MeshLambertMaterial(),pieces.length)
  const tmp=new T.Object3D(), tint=new T.Color()
  pieces.forEach(({c,x,y,z,w,h,d,roll},i)=>{
    tmp.position.set(x,y,z)
    tmp.scale.set(w,h,d)
    tmp.rotation.z=roll
    tmp.updateMatrix()
    scenery.setMatrixAt(i,tmp.matrix)
    scenery.setColorAt(i,tint.setHex(c))
  })
  scene.add(scenery)
}

function smallAnimal(root,index) {
  function joint(parent,x=0,y=0,z=0){
    const part=new T.Group()
    part.position.set(x,y,z)
    parent.add(part)
    return part
  }
  const body=joint(root),head=joint(body),tail=joint(body),ears=[],legs=[],wings=[]
  if(!index)createFox(root,body,head,tail,ears,legs,joint)
  else createMeadow(index===2,root,body,head,tail,ears,legs,wings,joint)
  return t=>{
    body.scale.y=1+.007*sin(t*2.6)
    head.rotation.set(.026*sin(2.2*t),.095*sin(1.6*t),.046*sin(1.1*t))
    tail.rotation.set(.045+.033*sin(2*t),.15*sin(t*2),0)
    ears.forEach((ear,i)=>{
      ear.rotation.x=-.08-.2*Math.max(0,sin(2.4*t+i))**18
      ear.rotation.z=(i ? -1 : 1)*(.19+.04*sin(2*t+i))
    })
    wings.forEach((wing,i)=>{wing.rotation.z=(i ? 1 : -1)*(.04+.08*Math.max(0,sin(t*3))**9)})
  }
}

export function createFieldGuide(renderer) {
  const panel=document.createElement('div')
  panel.id='fieldGuide'
  panel.hidden=true
  panel.setAttribute('role','dialog')
  panel.setAttribute('aria-modal','true')
  panel.setAttribute('aria-label','하늘섬 동물도감')
  panel.innerHTML=`
    <style>
      body.field-open > :not(canvas):not(#fieldGuide):not(script):not(style){display:none!important}
      #fieldGuide{position:fixed;inset:0;z-index:500;touch-action:none;cursor:grab;background:linear-gradient(180deg,#142d3596,transparent 24%,transparent 72%,#102723bf);color:#fff9e8;text-shadow:0 2px 4px #172520b0}
      #fieldGuide button{min-height:40px;padding:6px 13px;background:#142b2fd6;border:1px solid #e5c88150;font-size:14px;letter-spacing:0;box-shadow:none}
      #fieldGuide button[aria-pressed=true]{background:#f6dfaa;color:#1e312c;text-shadow:none;font-weight:700}
      #fieldGuide .fg-title{position:absolute;left:var(--pad);top:var(--edge);pointer-events:none}
      #fieldGuide .fg-title small{font-size:13px;letter-spacing:.16em;color:#fff1c2}
      #fieldGuide .fg-title strong{display:block;font:600 clamp(28px,4vw,49px)/1.3 var(--serif);letter-spacing:.05em}
      #fieldGuide .fg-title p{max-width:min(39vw,340px);font-size:15px;margin:5px 0}
      #fieldGuide .fg-close{position:absolute;right:var(--pad);top:var(--edge)}
      #fieldGuide .fg-controls{position:absolute;right:var(--pad);top:46%;transform:translateY(-50%);display:grid;gap:5px}
      #fieldGuide .fg-controls button{min-width:43px;font-size:18px;padding:4px}
      #fieldGuide .fg-foot{position:absolute;bottom:max(15px,env(safe-area-inset-bottom));left:50%;transform:translateX(-50%);width:min(96%,850px);text-align:center}
      #fieldGuide .fg-foot small{display:block;font-size:13px;margin:0 0 9px;letter-spacing:.05em}
      #fieldGuide .fg-tabs{display:grid;grid-template-columns:repeat(10,1fr);gap:4px}
      @media(max-width:790px){#fieldGuide .fg-tabs{grid-template-columns:repeat(5,1fr)}#fieldGuide .fg-tabs button{padding:5px 1px;font-size:12px}#fieldGuide .fg-title p{max-width:72vw;font-size:13px}#fieldGuide .fg-controls{right:10px}}
      @media(max-height:520px){#fieldGuide .fg-title p,#fieldGuide .fg-foot small{display:none}#fieldGuide .fg-tabs{grid-template-columns:repeat(10,1fr);gap:2px}#fieldGuide .fg-tabs button{font-size:12px;padding:3px 1px;min-height:35px}#fieldGuide .fg-foot{bottom:7px}#fieldGuide .fg-title{top:10px}}
    </style>
    <div class="fg-title" aria-live="polite"><small></small><strong></strong><p></p></div>
    <button class="fg-close" aria-label="동물도감 닫기">닫기　×</button>
    <div class="fg-controls"><button aria-label="확대">＋</button><button aria-label="시점 초기화">↺</button><button aria-label="축소">−</button></div>
    <div class="fg-foot"><small>드래그로 둘러보기　·　두 손가락 또는 휠로 확대</small>
    <div class="fg-tabs">${entries.map(([name])=>`<button data-species="${name}">${name}</button>`).join('')}</div></div>`
  document.body.append(panel)
  const scene=new T.Scene(), camera=new T.PerspectiveCamera(31,1,.015,90)
  const tabs=Array.from(panel.querySelectorAll('.fg-tabs button'))
  const close=panel.querySelector('button.fg-close')
  const actors=new Map(), pointers=new Map()
  let open=false,index=0,yaw=.65,pitch=.125,zoom=1,actor,previousFocus
  function reset(){yaw=.65;pitch=.125;zoom=1}
  function select(i){
    index=(i+entries.length)%entries.length
    const [type,note]=entries[index]
    if(actor)actor.root.visible=false
    if(!actors.has(index)){
      const root=new T.Group()
      scene.add(root)
      let animate
      if(index<3)animate=smallAnimal(root,index)
      else if (type==='고양이' || type==='강아지') {
        const pet=createDomestic(type==='강아지')
        root.add(pet.root)
        animate=t=>pet.animate(t,0)
      } else {
        const step=createAnimal(root), target={x:0,z:3}, foe={x:0,z:0,type,hp:3}
        animate=t=>step(t,target,{},foe,0)
      }
      animate(0)
      const bounds=new T.Box3().setFromObject(root,true)
      const size=bounds.getSize(new T.Vector3())
      root.position.y=-bounds.min.y
      root.position.z=-(bounds.max.z+bounds.min.z)*.5
      actors.set(index,{root,animate,size})
    }
    actor=actors.get(index)
    actor.root.visible=true
    reset()
    panel.querySelector('.fg-title small').textContent='하늘섬 동물도감　'+String(index+1).padStart(2,'0')+' / '+entries.length
    panel.querySelector('.fg-title strong').textContent=type
    panel.querySelector('.fg-title p').textContent=note + (index>=3 && index<8 ?
      ' 섬의 전투를 모두 마친 뒤 굴 근처에서 1로 인사하고 쓰다듬으세요.' :
      index===1 || index===2 ? ' 조금 떨어져 멈춘 뒤 1로 손을 내밀어 보세요.' : '')
    tabs.forEach((b,k)=>b.setAttribute('aria-pressed',String(k===index)))
  }
  function toggle(){
    open=!open
    panel.hidden=!open
    document.body.classList.toggle('field-open',open)
    pointers.clear()
    if(open){
      previousFocus=document.activeElement
      if(!actors.size)meadow(scene)
      select(index)
      if(close instanceof HTMLElement)close.focus({preventScroll:true})
    }else previousFocus?.focus?.({preventScroll:true})
    return open
  }
  function magnify(factor){zoom=clamp(zoom*factor,.68,2.85)}
  tabs.forEach((b,i)=>b.addEventListener('click',()=>select(i)))
  close.addEventListener('click',toggle)
  panel.querySelectorAll('.fg-controls button').forEach((b,i)=>b.addEventListener('click',()=>i===1 ? reset() : magnify(i ? .8 : 1.25)))
  window.addEventListener('keydown',e=>{
    if(!open || e.code==='KeyZ')return
    e.stopImmediatePropagation()
    if(e.code==='Escape')toggle()
    else if(e.code==='ArrowRight')select(index+1)
    else if(e.code==='ArrowLeft')select(index-1)
    else if(e.code==='Equal')magnify(1.1)
    else if(e.code==='Minus')magnify(.91)
    else return
    e.preventDefault()
  },true)
  panel.addEventListener('wheel',e=>{e.preventDefault();magnify(Math.exp(-e.deltaY*.0013))},{passive:false})
  panel.addEventListener('pointerdown',e=>{
    if(e.target instanceof Element && e.target.closest('button'))return
    panel.setPointerCapture(e.pointerId)
    pointers.set(e.pointerId,[e.clientX,e.clientY])
  })
  function pinch(){
    const [a,b]=pointers.values()
    return Math.max(1,Math.hypot(a[0]-b[0],a[1]-b[1]))
  }
  panel.addEventListener('pointermove',e=>{
    const prev=pointers.get(e.pointerId)
    if(!prev)return
    const d=pointers.size===2 ? pinch() : 0
    pointers.set(e.pointerId,[e.clientX,e.clientY])
    if(d)magnify(pinch()/d)
    else if(pointers.size===1){
      yaw-=(e.clientX-prev[0])*.009
      pitch=clamp(pitch+(e.clientY-prev[1])*.006,.025,1.08)
    }
  })
  for(const event of ['pointerup','pointercancel','lostpointercapture'])
    panel.addEventListener(event,e=>{if(e instanceof PointerEvent)pointers.delete(e.pointerId)})

  function update(t,dt){
    if(!open)return
    actor.animate(t)
    const w=renderer.domElement.clientWidth || innerWidth,h=renderer.domElement.clientHeight || innerHeight
    const {x,y,z}=actor.size
    const ratio=w/h, portrait=ratio<.9
    const span=Math.abs(z*sin(yaw))+Math.abs(x*cos(yaw))
    const depth=Math.abs(z*cos(yaw))+Math.abs(x*sin(yaw))
    const view=Math.max((y*cos(pitch)+depth*sin(pitch)*.72)/(portrait ? .54 : .66),span/(ratio*(portrait ? .78 : .81)))
    const distance=(view/(2*Math.tan(camera.fov*PI/360))+.32*depth)/zoom
    const focus=y*.51
    camera.position.set(distance*sin(yaw)*cos(pitch),focus+distance*sin(pitch),distance*cos(yaw)*cos(pitch))
    camera.lookAt(0,focus,0)
    camera.setViewOffset(w,h,0,h*(portrait ? .005 : .036),w,h)
    renderer.render(scene,camera)
  }
  return {toggle,update,state:()=>({open,type:entries[index][0],index,yaw,pitch,zoom})}
}
