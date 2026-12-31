import { islands, distance } from './flight.js'
import { height } from './terrain.js'
import { near, places } from './journey.js'

const { sin, cos, atan2, PI } = Math
const turn = (a,b,w) => a + atan2(sin(b-a),cos(b-a))*w
const spring = places[0].spring
const bank = {x:spring.x-1.35,z:spring.z,ground:0}
const bend = {x:spring.x-2.82,z:spring.z+.77}

// A single curved flight around the shoulder, ending on the grassy bank.
// The existing post-play cooldown is the entire window. Never extend it.
export function springFlight(a,p,j,space) {
  const f = j.foes[0], start = a.root.position.clone()
  const limit = distance(p,bank)+.55
  const ready = () => p.ground===0 && !p.auto && !j.phase && !f.active && !f.wind &&
    !f.swing && !j.slash && !j.hurt && !j.dodge && !j.harvest && !a.alarm &&
    !j.regrow[0] && a.cooldown>0 && distance(p,islands[0])<2.35 && distance(p,bank)<limit
  if (!ready() || near(p,j)==='pick' || near(bank,j)!=='pick' || distance(start,bank)>4.5 ||
      !space.clear(0,p,bank) || !space.safe(0,bank)) return null
  const safe = point => !f.hp || distance(f,point)>3.35
  const point = u => ({
    x:(1-u)**2*start.x+2*u*(1-u)*bend.x+u*u*bank.x,
    z:(1-u)**2*start.z+2*u*(1-u)*bend.z+u*u*bank.z,
  })
  let prev = start
  for(let k=1;k<=10;k++) {
    const next = point(k/10)
    if (!safe(next) || !space.clear(0,prev,next) || !space.safe(0,next) ||
        distance(p,next)<.68) return null
    prev=next
  }
  if (!safe(p) || !safe(start)) return null
  // Check the direct walk too, even if the wolf has moved since spawning.
  const dx=bank.x-p.x, dz=bank.z-p.z
  const u=Math.max(0,Math.min(1,((f.x-p.x)*dx+(f.z-p.z)*dz)/(dx*dx+dz*dz)))
  if (!safe({x:p.x+u*dx,z:p.z+u*dz})) return null
  let age=0, yaw=a.root.rotation.y
  const takeoff = a.body.position.y
  return (t,dt)=>{
    if (!ready() || !safe(p) || !space.clear(0,p,bank)) return false
    age+=dt
    // Rise beside the shoulder, glance back in the turn and push off again.
    const rise=Math.min(1,age/.65), u=Math.min(1,Math.max(0,(age-.94)/.68))
    const glance=sin(PI*Math.min(1,Math.max(0,(age-.42)/.56)))**2
    const v=.24*rise*rise*(3-2*rise)+.76*u*u*(3-2*u)
    const next=point(v), pos=a.root.position
    if (!safe(next) || !space.clear(0,pos,next)) return false
    pos.set(next.x,height(islands[0],next.x,next.z)+.015,next.z)
    const toward = atan2(p.x-pos.x,p.z-pos.z)
    const direction = u<.83 ? atan2((1-v)*(bend.x-start.x)+v*(bank.x-bend.x),
      (1-v)*(bend.z-start.z)+v*(bank.z-bend.z)) : toward
    yaw=turn(yaw,turn(direction,toward,.68*glance),Math.min(1,dt*13))
    a.root.rotation.y=yaw
    const air=sin(PI/2*(rise+u*u))
    a.body.position.y=a.lift=takeoff*(1-rise)+1.78*air-.16*glance+.65*sin(PI*u)
    a.wings.forEach((wing,i)=>wing.rotation.z=(i?1:-1)*(.04+Math.min(1,air*4)*(1.35+sin(t*28))))
    a.head.rotation.set(-.18+.35*glance,.15*sin(6*t)+glance*(turn(yaw,toward,1)-yaw),u===1?.29:.3*glance)
    return age<1.7
  }
}
