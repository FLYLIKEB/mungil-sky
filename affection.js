import * as T from 'three'
import {distance} from './flight.js'
import {setHidden} from './action-label.js'

// Animate toward the midpoint without moving either player's collision capsule.
export function createAffection(sound,scene){
 const heart=new T.Shape()
 heart.moveTo(0,-.75)
 heart.bezierCurveTo(-1.55,.35,-.52,1.06,0,.4)
 heart.bezierCurveTo(.52,1.06,1.55,.35,0,-.75)
 const mote=new T.Mesh(new T.ShapeGeometry(heart),new T.MeshBasicMaterial({color:0xff9565,side:T.DoubleSide}))
 scene.add(mote)
 const gaze=new T.Vector3()

 const panel=document.getElementById('pair')
 let kind='',age=0,available=false
 function start(name){
  if(!available||kind)return
  kind=name;age=0;sound.cue('pair')
 }
 document.getElementById('hug').onclick=()=>start('hug')
 document.getElementById('kiss').onclick=()=>start('kiss')
 const mid=new T.Vector3(),side=new T.Vector3(),along=new T.Vector3(),target=new T.Vector3(),focus=new T.Vector3()
 function update(dt,p,q,hero,partner,cam,cam2,allowed,split){
  const d=distance(p,q)
  available=allowed&&p.ground>=0&&p.ground===q.ground&&d<2.7&&!p.auto&&!q.auto
  setHidden(panel,!available||!!kind)
  age+=dt
  const kiss=kind==='kiss',duration=kiss?2.22:3.9
  if(!available||age>duration||Math.hypot(p.vx,p.vz,q.vx,q.vz)>4)kind=''
  mote.visible=false
  if(!kind||!partner)return
  const ease=T.MathUtils.smoothstep,w=ease(age,0,.88)*(1-ease(age,duration-.88,duration))
  const peck=kiss?ease(age,.68,1.03)*(1-ease(age,1.16,1.54)):0
  mid.set((p.x+q.x)/2,p.y,(p.z+q.z)/2)
  along.set(q.x-p.x,0,q.z-p.z).normalize()
  if(!along.lengthSq())along.set(1,0,0)
  side.set(-along.z,0,along.x)
  const facing=Math.atan2(along.x,along.z)
  for(const [actor,sign] of [[hero,1],[partner,-1]]){
    const root=actor.root
    target.copy(mid).addScaledVector(along,-sign*(kiss?.315-.084*peck:.178)).addScaledVector(side,sign*(kiss?.048:.123))
    root.position.lerp(target,w)
    const angle=facing+(sign<0?Math.PI:0)
    root.rotation.y+=Math.atan2(Math.sin(angle-root.rotation.y),Math.cos(angle-root.rotation.y))*w
    actor.affection(w,kiss,sign,peck)
  }
  focus.copy(mid);focus.y+=kiss?1.12:1.17
  if(kiss&&age>1&&age<2){
   mote.visible=true;mote.position.copy(mid);mote.position.y+=1.93+.38*(age-1)
   mote.rotation.y=Math.atan2(side.x,side.z)
   mote.scale.setScalar(.115*Math.sin((age-1)*Math.PI))
  }
  for(const [camera,sign] of [[cam,1],[cam2,-1]]){
    if(sign<0&&!split)continue
    const r=(kiss?2.93:2.45)*Math.max(1,.76/camera.aspect)
    const off=target.subVectors(camera.position,focus)
    const a=Math.atan2(off.x,off.z),dest=Math.atan2(side.x*sign,side.z*sign)+.13
    const angle=a+Math.atan2(Math.sin(dest-a),Math.cos(dest-a))*w
    const radius=T.MathUtils.lerp(Math.hypot(off.x,off.z),r,w)
    const h=T.MathUtils.lerp(off.y,.32,w)
    camera.getWorldDirection(gaze).multiplyScalar(off.length()).add(camera.position).lerp(focus,w)
    camera.position.set(focus.x+Math.sin(angle)*radius,focus.y+h,focus.z+Math.cos(angle)*radius)
    camera.lookAt(gaze)
  }
 }
 return {start,update,get kind(){return kind},get age(){return age}}
}
