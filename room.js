import * as T from 'three'
import { addHomeDetails } from './home-details.js'
import { height } from './terrain.js'

const spec={width:4.8,depth:4.2,height:3.1,entryWidth:2}
const wood=0x663e2d, cedar=0xa06b45
export function buildRoom(scene,island,site,f,wall,trim) {
  const {box,solid}=f
  const {x,y,z,angle,kind}=site
  const group=new T.Group()
  group.position.set(x,y,z)
  group.rotation.y=angle
  group.name=site.title

  box(0,-3,0,5.08,2.88,4.48,0x6b6761)
  for(let k=0;k<14;k++) box(0,-.13,(k-6.5)*.3,5,.13,.299,k%2?0xc48b58:0xb9804f)
  const panel=(u,v,w,d)=>{
    box(u,0,v,w,3.1,d,wall)
    solid(u,v,w/2,d/2,-3,3.1)
    for(const h of [0,.62,2.46,2.92]) box(u,h,v,w+.046,.115,d+.046,h===.62?cedar:wood)
  }
  panel(0,-2.18,4.96,.16)
  for(const side of [-1,1]){
    panel(side*2.48,0,.16,4.2)
    panel(side*1.74,2.18,1.48,.16)
    box(side*1.05,0,2.18,.1,2.48,.25,wood)
    for(const v of [-1.95,-.85,.85,1.95]) box(side*2.39,0,v,.085,3.1,.12,wood)
    box(side*2.387,.88,0,.03,1.24,1.55,0xffe4aa)
    for(let n=-3;n<=3;n++) box(side*2.36,.88,n*.22,.038,1.24,.034,trim)
    for(const h of [.86,1.5,2.1]) box(side*2.36,h,0,.04,.05,1.6,trim)
  }
  box(0,2.38,2.18,2.04,.72,.16,wall)
  box(0,2.38,2.18,2.24,.11,.28,wood)
  solid(0,2.18,1,.09,2.38,3.1)
  box(0,3.06,0,4.96,.08,4.36,0x996544)
  for(let v=-2;v<=2;v++) box(0,2.93,v,4.86,.14,.14,wood)
  for(let n=0;n<9;n++){
    const v=2.3+n*.2, q=site.at(0,v)
    const h=(height(island,q.x,q.z)-y)*(v-2.2)/1.8
    box(0,h-1.55,v,2.16,1.55,.202,n%2?0x9a9180:0x847d70)
  }
  for(const b of addHomeDetails(T,group,{...spec,kind})) solid(b.x,b.z,b.w,b.d,-.1,1.42)
  // Each sliding screen is a single draw call. Both players can hold it open.
  if(typeof document==="undefined")return group
  const geo=new T.BoxGeometry(1,2.35,.055)
  const canvas=document.createElement('canvas')
  canvas.width=128
  canvas.height=256
  const ctx=canvas.getContext('2d')
  ctx.fillStyle='#6a412d'
  ctx.fillRect(0,0,128,256)
  ctx.fillStyle='#ffdf9e'
  for(let k=0;k<5;k++) for(let j=0;j<7;j++) ctx.fillRect(8+k*23,9+j*28,20,25)
  ctx.fillStyle='#af7342'
  ctx.fillRect(8,208,112,39)
  const map=new T.CanvasTexture(canvas)
  map.colorSpace=T.SRGBColorSpace
  const material=new T.MeshLambertMaterial({map})
  const screens=[-1,1].map(()=>new T.Mesh(geo,material))
  group.add(...screens)
  let slide=0
  function update(dt,p,q){
    const close=a=>{
      if(a?.ground!==site.i) return false
      const {u,v}=site.local(a)
      return Math.abs(u)<2.45 && v>=-2.1 && v<4.45
    }
    const open=close(p)||close(q)
    slide=T.MathUtils.clamp(slide+(open?1:-1)*dt*6,0,1)
    screens.forEach((door,n)=>door.position.set((n?1:-1)*(.5+slide*1.01),1.18,2.085))
  }
  update(0,null,null)
  scene.userData.doors.push(update)
  return group
}
