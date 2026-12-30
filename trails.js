import * as T from 'three'
import {islands,distance} from './flight.js'

// Flags move between attempts, but a saved journey keeps its landmarks.
export function createTrail(scene){
 const flag = new T.Group()
 scene.add(flag)
 const pole = new T.Mesh(new T.CylinderGeometry(.017,.027,1.75,7),new T.MeshLambertMaterial({color:0x634529}))
 pole.position.y=.87;flag.add(pole)
 const cloth = new T.Mesh(new T.PlaneGeometry(.66,.34,12,2),new T.MeshLambertMaterial({side:T.DoubleSide,color:0xe6bb60}))
 cloth.position.set(.33,1.51,0);flag.add(cloth)
 const pos=cloth.geometry.attributes.position
 let run=null,journey=null
 function point(i,n,j){
   const a=islands[i],angle=(j.pathSeed%997)*.0063+i*1.31+n*2.04
   const r=a.r*(n===0?.59:n===1?.72:.85)
   return {x:a.x+Math.sin(angle)*r,z:a.z+Math.cos(angle)*r,y:a.y}
 }
 function start(p,j) {
   if(run){run=null;return '깃길을 내려놓았다 · 다시 도전 가능'}
   if(p.ground<0)return '섬에 내려서 시작하세요'
   if(j.pathsWon?.includes(p.ground))return '여기서는 깃길을 마쳤습니다'
   run={i:p.ground,n:0,clock:22,choice:false}
   return '바람길 · 금빛 깃발을 찾아가세요'
 }
 function claim(j,risk){
   if(!run?.choice)return ''
   if(risk){run.choice=false;run.n=1;run.clock=8;return '절벽길 · 여덟 초 안에 깃발 두 곳'}
   return finish(j,1)
 }
 function finish(j,count){
   ;(j.pathsWon??=[]).push(run.i)
   j.leaves+=count
   j.water+=count
   if(count>1)j.timber++
   run=null
   return '찻잎과 샘물 +'+count+(count>1?' · 목재 +1':'')
 }
 function update(t,dt,p,other,j,active){
  if(j!==journey){run=null;journey=j;j.pathSeed??=Math.floor(Math.random()*1000000)}
  flag.visible=!!run&&active&&!run.choice
  if(!run||!active)return ''
  if(p.swim||p.auto||p.home!==run.i||(!run.choice&&(run.clock-=dt)<=0)){run=null;return '깃길 종료 · M 다시 도전'}
  if(run.choice)return ''
  const spot=point(run.i,run.n,j)
  flag.position.copy(spot); flag.rotation.y=t*.35
  for(let i=0;i<pos.count;i++)pos.setZ(i,.16*(pos.getX(i)+.33)*Math.sin(t*6-7*pos.getX(i)))
  pos.needsUpdate=true
  if([p,other].some(q=>q&&q.ground===run.i&&distance(q,spot)<1.35)){
   if(run.n===0){run.choice=true;return '안전하게 받을까, 절벽길에 걸어 볼까?'}
   if(++run.n===3)return finish(j,3)
   return '한 곳 더!'
  }
  return ''
 }
 return {start,claim,update,state:()=>run&&({...run,...point(run.i,run.n,journey)})}
}
