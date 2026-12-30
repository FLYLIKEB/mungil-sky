import {createRikyu} from './rikyu.js'
import * as T from 'three'

// The actual field avatar kneels behind the tray. Each grip is evaluated in
// the current vessel's local coordinates, then solved back to each shoulder.
// The master and the player work with the same real bowl, whisk and water.
export function createLesson(scene){
 const root=new T.Group(),pivot=new T.Group()
 scene.add(root);root.add(pivot)
 const actor=createRikyu(pivot)
 actor.position.set(0,-.145,0)
 const {body,head,bowl,leftArm,rightArm}=actor.userData
 const limbs=[{arm:leftArm,s:1,leg:new T.Group()},{arm:rightArm,s:-1,leg:new T.Group()}]
 const teaRig={pivot,torso:body,head,limbs,sheath:bowl,cup:bowl,skin:0xf1bb88,dyes:{master:{coat:0x37353d}}}
 const perform=createCeremony(scene,{root,teaRig})
 return (t,dt,tools,a,j)=>{
   root.visible=!!tools
   perform(t,dt,tools,a,j,'master')
 }
}
export function createCeremony(scene,hero){
 const {pivot,torso,head,limbs,sheath,cup,skin,dyes}=hero.teaRig
 const rig=new T.Group();scene.add(rig)
 const fabric=new T.MeshLambertMaterial(), flesh=new T.MeshLambertMaterial({color:skin})
 const ball=new T.SphereGeometry(1,16,10)
 function piece(parent,material,x,y,z,w,h,d){
  const m=new T.Mesh(ball,material);m.castShadow=true;m.position.set(x,y,z);m.scale.set(w,h,d);parent.add(m);return m
 }
 const arms=limbs.map(({arm,s})=>{
   const upper=piece(rig,fabric,0,0,0,.126,1,.126)
   const fore=piece(rig,fabric,0,0,0,.092,1,.094)
   const wrist=piece(rig,flesh,0,0,0,.044,1,.044)
   const hand=new T.Group();rig.add(hand)
   piece(hand,flesh,0,0,0,.049,.053,.061)
   for(let n=0;n<4;n++){
    const len=.038-.003*Math.abs(n-1)
    piece(hand,flesh,-s*.018,(n-1.5)*.021,.047,.016,.013,len).rotation.y=-s*.57
    piece(hand,flesh,-s*.046,(n-1.5)*.021,.07,.022,.012,.013).rotation.y=-s*.27
   }
   piece(hand,flesh,-s*.034,.045,.004,.038,.018,.022).rotation.z=-s*.37
   const palm=hand.children[0]
   const rest=hand.children.map(m=>[m.position.clone(),m.quaternion.clone(),m.scale.clone()])
   return {arm,s,upper,fore,wrist,hand,palm,rest}
 })
 const up=new T.Vector3(0,1,0)
 function link(m,a,b){
   m.position.lerpVectors(a,b,.5)
   m.scale.y=a.distanceTo(b)*.5+m.scale.x*.62
   m.quaternion.setFromUnitVectors(up,b.clone().sub(a).normalize())
 }
 const at=(node,x,y,z)=>node.localToWorld(new T.Vector3(x,y,z))
 const smooth=(t,a,b)=>T.MathUtils.smoothstep(t,a,b)
 let first=true
 return (t,dt,tools,a,j,outfit)=>{
  rig.visible=!!tools
  for(const {arm,leg} of limbs) {arm.visible=!tools;leg.visible=!tools}
  if(!tools){first=true;return}
  fabric.color.setHex(dyes[outfit].coat)
  const {phase,clock}=j, matcha=j.tea==='matcha'&&phase!=='choose'
  const lift=phase==='sip'?smooth(clock,matcha?.31:.2,matcha?1.16:1.25)*(1-smooth(clock,2.04,matcha?2.54:2.59)):0
  const tilt=phase==='sip'?smooth(clock,1.13,1.58)*(1-smooth(clock,1.84,2.15)):0
  const {bowl,whisk,dipper}=tools
  const vessel=matcha?bowl:tools.cup
  hero.root.position.set(a.x+.66,a.y-.55,a.z-.52)
  hero.root.rotation.y=0
  pivot.position.set(0,.83,0);pivot.rotation.set(0,0,0)
  torso.position.set(0,.004*Math.sin(t*2),0)
  torso.rotation.set(.105-.068*lift,0,0)
  head.rotation.set(.26-.26*lift-.12*tilt,.05*Math.sin(t*1.53)*(1-lift),.03*Math.sin(t))
  sheath.visible=cup.visible=false
  const mouth=outfit==='master'?at(head,0,-.099,.132):at(head,0,-.132,.151)
  if(lift){
    const angle=matcha?vessel.rotation.x:-.09*lift-.31*tilt
    vessel.rotation.x=angle
    const rim=new T.Vector3(0,matcha?.329:.14,matcha?-.277:-.12).applyQuaternion(vessel.quaternion)
    const target=vessel.parent.worldToLocal(mouth).sub(rim)
    vessel.position.lerp(target,lift)
    vessel.position.y+=.06*Math.sin(Math.PI*lift)
  }
  const grip = phase==='pour'?smooth(clock,0,.12)*(1-smooth(clock,1.82,2)):0
  for(const {arm,s,hand,upper,fore,wrist,palm,rest} of arms){
    hand.children.forEach((m,i)=>{
      m.position.copy(rest[i][0]);m.quaternion.copy(rest[i][1]);m.scale.copy(rest[i][2])
    })
    const shoulder=arm.getWorldPosition(new T.Vector3())
    let goal=new T.Vector3(a.x+.65+s*.286,a.y+.318,a.z-.285)
    if(matcha&&s>0)goal.z-=.104
    let gripWeight=0
    if(matcha&&s<0&&(phase==='whisk'||(phase==='sip'&&clock<.31))){
      gripWeight=phase==='whisk'?smooth(clock,.28,.55):1-smooth(clock,.17,.31)
      goal.lerp(at(whisk,-.068,.344,-.021),gripWeight)
    }else if(matcha&&phase==='heat'&&clock<1.4&&s<0){
      gripWeight=1-smooth(clock,1.14,1.4)
      goal.lerp(at(tools.scoop,-.166,.03,-.015),gripWeight)
    }else if(matcha&&phase==='sip'){
      // The left palm moves under the foot as the right hand turns the rim.
      const hold=smooth(clock,s<0?.29:.05,s<0?.43:.27)*(1-smooth(clock,2.49,2.6))
      const support=smooth(lift,.04,.42)
      const grip=s>0?at(bowl,.282-.224*support,.149-.216*support,.01):
        at(bowl,-.278,.158,.008+.045*Math.sin(tools.ceramic.rotation.y*4))
      goal.lerp(grip,hold)
      gripWeight=hold
    }else if(phase==='sip'){
      const grip=at(vessel,s*(matcha?.268:.151),matcha?.15:.078,-.018)
      goal.lerp(grip,smooth(clock,0,.18))
    }else if(outfit==='master'&&matcha&&s>0){
      if(phase==='whisk')goal.lerp(at(bowl,.282,.169,-.018),smooth(clock,1.59,1.88))
    }else if(dipper.visible&&s===(matcha?1:-1)){
      goal=at(dipper,.31,.064,0)
    }else if(phase==='steep'&&s>0&&clock<1.28){
      goal=at(tools.lid,.043,.112,-.025)
    }else if(phase==='whisk'&&s>0){
      goal.lerp(at(bowl,.282,.169,-.018),smooth(clock,.94,1.17))
    }else if(phase==='pour'||phase==='steep'){
      // The lower hand cups the foot and flank, the other braces the lid.
      // Both grips rotate with the porcelain rather than sliding in world space.
      if(s<0)goal=at(bowl,-.18,.103,-.061)
      else goal=at(tools.lid,.063,.121,-.056)
      if(phase==='pour'){
        const anchor=s<0 ? at(bowl,-.116,.013,.044) : at(tools.lid,.066,.123,-.036)
        goal.lerp(anchor,grip)
        gripWeight=grip
      }
    }
    hand.position.lerp(goal,first||gripWeight>.95?1:1-Math.exp(-dt*(phase==='sip'||phase==='pour'||dipper.visible?64:26)))
    hand.rotation.set(-.09-.13*lift,-s*.1,s*.07)
    if(matcha&&phase==='sip'&&s>0)hand.rotation.z-=1.38*smooth(lift,.04,.42)
    if(matcha&&s<0&&gripWeight>0&&phase==='whisk')hand.rotation.z=whisk.rotation.z
    if(matcha&&s<0&&phase==='heat')hand.rotation.x=-.12+.57*gripWeight*tools.scoop.rotation.x
    if(outfit==='master'&&s>0&&tools.ladleGrip){
      // The handle passes through the curl of the fingers, ahead of the palm.
      const rotation=dipper.getWorldQuaternion(new T.Quaternion())
      const center=at(dipper,.31,.056,0)
      const palmOffset=new T.Vector3(-.026,0,.042).applyQuaternion(rotation)
      hand.quaternion.slerp(rotation,tools.ladleGrip)
      hand.position.lerpVectors(goal,center.sub(palmOffset),tools.ladleGrip)
    }
    if(grip>0){
      const orientation=(s<0?bowl:tools.lid).getWorldQuaternion(new T.Quaternion())
      hand.quaternion.slerp(orientation,grip)
      const thumb=hand.children[9]
      const target=new T.Vector3()
      const fingerRotation=new T.Quaternion()
      const move=(mesh,x,y,z,rx,ry,rz)=>{
        mesh.position.lerp(target.set(x,y,z),grip)
        mesh.quaternion.slerp(fingerRotation.setFromEuler(new T.Euler(rx,ry,rz)),grip)
      }
      if(s<0){
        palm.scale.lerp(target.set(.06,.045,.074),grip)
        move(thumb,-.018,.057,.021,-.55,.06,.27)
        for(let n=0;n<4;n++){
          const z=(n-1.5)*.021-.011
          move(hand.children[1+n*2],.047,-.027,z,0,1.57,.04)
          move(hand.children[2+n*2],.096,-.024,z,0,0,.18)
        }
      }else{
        move(thumb,-.036,.025,.031,0,.05,.16)
        for(let n=0;n<4;n++){
          const h=(n-1.5)*.018
          move(hand.children[1+n*2],.011,h,.04,.08,-.28,0)
          move(hand.children[2+n*2],-.007,h,.065,0,.24,.08)
        }
      }
    }
    const joint=hand.position.clone().add(new T.Vector3(.022*s,0,-.043))
    const elbow=shoulder.clone().lerp(joint,.49)
    const bend=Math.sqrt(Math.max(.003,.31**2-shoulder.distanceToSquared(joint)*.25))
    elbow.x+=s*bend*.69;elbow.y-=bend*.73;elbow.z-=.04
    link(upper,shoulder,elbow)
    link(fore,elbow,elbow.clone().lerp(joint,.71))
    link(wrist,elbow.clone().lerp(joint,.63),joint)
  }
  first=false
 }
}
