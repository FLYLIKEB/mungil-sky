import { islands, distance } from './flight.js'
import { gap, height } from './terrain.js'
import { scenerySolids } from './scenery.js'

const { sin, cos, atan2, hypot, abs, max, min } = Math
// Radius, rear and forward spine endpoints, standing height. Tails and
// animated attack extensions are deliberately outside the support volume.
const profiles = {
  player: [.29, 0, 0, 1.65], fox: [.26, -.31, .42, .84],
  표범: [.43, -.65, .96, 1.35], 호랑이: [.49, -.73, 1.06, 1.52],
  멧돼지: [.47, -.58, .89, 1.22], 반달가슴곰: [.57, -.65, .92, 1.68],
  늑대: [.38, -.6, .86, 1.23],
}
export function shape(p, kind, yaw) {
  const [r, rear, front, h] = profiles[kind] || profiles.player
  const count = Math.ceil((front - rear) / .27)
  const nodes = []
  for (let i=0; i<=count; i++) {
    const s = rear + (front - rear) * i / (count || 1)
    nodes.push({x:sin(yaw)*s,z:cos(yaw)*s})
  }
  return { p, r, h, nodes }
}

// Consume the intended displacement in short pieces. Project just the
// inward component away. No stored impulse or spring on ordinary contact.
export function moveBody(home, body, goal, solids, others) {
  const { p, r, h, nodes } = body
  const n = max(1, Math.ceil(distance(p,goal)/.12))
  const dx = (goal.x-p.x)/n, dz = (goal.z-p.z)/n
  const boxes = scenerySolids.filter(o=>abs(o.x-p.x)<7+n*.12 && abs(o.z-p.z)<7+n*.12)
  let depth, pushX, pushZ
  function circle(x,z,radius) {
    const d = hypot(x,z)
    if (radius-d <= depth) return
    depth = radius-d
    pushX = d ? x/d : 1
    pushZ = d ? z/d : 0
  }
  for (let step=0;step<n;step++) {
    const x0=p.x,z0=p.z
    p.x+=dx
    p.z+=dz
    for (let iteration=0;iteration<10;iteration++) {
      depth=.00001
      const floor = height(home,p.x,p.z)
      for (const u of nodes) {
        const x=p.x+u.x,z=p.z+u.z
        for (const o of solids) {
          if (abs(x-o.x)>o.r+r || abs(z-o.z)>o.r+r) continue
          const base=height(home,o.x,o.z)
          if (floor >= base+o.height || floor+h < base) continue
          circle(x-o.x,z-o.z,r+o.r)
        }
        for (const a of others) {
          if (a.p.y>=floor+h || a.p.y+a.h<=floor) continue
          for (const v of a.nodes) circle(x-a.p.x-v.x,z-a.p.z-v.z,r+a.r)
        }
        for (const o of boxes) {
          if (floor>=o.top || floor+h<=o.bottom) continue
          const a=(x-o.x)*o.c-(z-o.z)*o.s,b=(x-o.x)*o.s+(z-o.z)*o.c
          const du=o.w+r-abs(a),dv=o.d+r-abs(b)
          if (min(du,dv)<=depth) continue
          depth=min(du,dv)
          const sx=du<dv?Math.sign(a||1):0,sz=du<dv?0:Math.sign(b||1)
          pushX=sx*o.c+sz*o.s
          pushZ=sz*o.c-sx*o.s
        }
        const edge=gap(home,x,z)+r
        if (edge>depth) {
          const d=hypot(x-home.x,z-home.z)||1
          depth=edge
          pushX=(home.x-x)/d
          pushZ=(home.z-z)/d
        }
      }
      if (depth<=.00001) break
      if (iteration===9) {
        p.x=x0
        p.z=z0
        break
      }
      p.x+=depth*pushX
      p.z+=depth*pushZ
    }
  }
  p.y=height(home,p.x,p.z)
}

const eyes = new WeakMap()
export function battleView(camera,p,f,space,dt) {
  if (!f?.hp || !f.active || p.auto || distance(p,f)>6) {
    eyes.delete(camera)
    return
  }
  const eye=camera.position, home=islands[p.ground]
  const a={x:p.x,y:p.y+.73,z:p.z},b={x:f.x,y:height(home,f.x,f.z)+.68,z:f.z}
  const x=(a.x+b.x)/2,z=(a.z+b.z)/2,y=(a.y+b.y)/2
  const clear=e=>space.view(p.ground,a,b,e)
  const old=eyes.get(camera)
  if ((!old || old.lift < .015) && clear(eye) && distance(eye,p)>2.4) {
    eyes.delete(camera)
    return
  }
  const radius=max(4.3,hypot(eye.x-p.x,eye.z-p.z))
  const yaw=atan2(eye.x-p.x,eye.z-p.z)
  const rise=max(1.8,eye.y-y)
  const desired=old && old.i===p.ground ? old.lift*Math.exp(-dt*2.6) : 0
  const blend=min(1,desired*4)
  for (let lift=desired;lift<=1.05;lift+=.05) {
    const r=radius*max(.08,1-lift)
    const e={x:x+sin(yaw)*r,z:z+cos(yaw)*r,y:y+rise+lift*3.6}
    if (lift===desired && old && blend<1 && clear(eye)) {
      e.x=eye.x+(e.x-eye.x)*blend
      e.y=eye.y+(e.y-eye.y)*blend
      e.z=eye.z+(e.z-eye.z)*blend
      if (clear(e)) {
        eye.set(e.x,e.y,e.z)
        camera.lookAt(p.x+(x-p.x)*blend,p.y+1.15+(y-p.y-1.15)*blend,p.z+(z-p.z)*blend)
        eyes.set(camera,{i:p.ground,lift})
        return
      }
    }
    if (!clear(e) && lift<1) continue
    eye.set(e.x,e.y,e.z)
    camera.lookAt(x,y,z)
    eyes.set(camera,{i:p.ground,lift})
    break
  }
}

// Keep ephemeral collision data out of saves and shared journey snapshots.
const fields = new WeakMap()
export function blocked(p,f) {
  const solids=fields.get(f)
  if (!solids) return false
  const dx=p.x-f.x,dz=p.z-f.z
  const length=dx*dx+dz*dz||1
  for (const o of scenerySolids) {
    if (max(f.y,p.y)+1 < o.bottom || min(f.y,p.y)+.5 > o.top) continue
    const x=f.x-o.x,z=f.z-o.z
    if (abs(x)>abs(dx)+6 || abs(z)>abs(dz)+6) continue
    const u=x*o.c-z*o.s,v=x*o.s+z*o.c
    const du=dx*o.c-dz*o.s,dv=dx*o.s+dz*o.c
    const w=o.w+.08,d=o.d+.08
    if (abs(2*u+du)<=2*w+abs(du) && abs(2*v+dv)<=2*d+abs(dv) &&
        abs(u*dv-v*du)<=w*abs(dv)+d*abs(du)) return true
  }
  return solids.some(o=>{
    if (o.height<.58) return false
    const t=max(0,min(1,((o.x-f.x)*dx+(o.z-f.z)*dz)/length))
    return hypot(f.x+t*dx-o.x,f.z+t*dz-o.z)<o.r+.06
  })
}

function predator(f,p) {
  const yaw=(f.wind>0 || f.swing>0) && Number.isFinite(f.angle) ? f.angle : atan2(p.x-f.x,p.z-f.z)
  return shape(f,f.type,yaw)
}
export function combatStep(space,p,q,j,dt) {
  const people=[p,q].filter(a=>a && a.ground>=0 && !a.auto)
  const before=new Map()
  for (const a of people) {
    const f=j.foes[a.ground]
    before.set(a,{x:a.x,z:a.z,i:a.ground})
    if (f?.hp || f?.exit>0) {
      before.set(f,{x:f.x,z:f.z,i:a.ground})
      fields.set(f,space.solids(a.ground))
    }
  }
  return ()=>{
    for (const i of new Set(people.map(a=>a.ground))) {
      const f=j.foes[i], home=islands[i]
      if (!f?.hp || !f.active || !before.has(f)) continue
      const group=people.filter(a=>a.ground===i && before.get(a).i===i && !a.auto)
      if (!group.length) continue
      const obstacles=space.solids(i)
      const players=group.map(a=>shape(a,'player',0))
      const enemy=predator(f,p)
      const target=group.reduce((a,b)=>distance(a,f)<distance(b,f)?a:b)
      const goal={x:f.x,z:f.z}
      const old=before.get(f)
      // When the line is blocked, walk around the obstacle before winding up.
      if (blocked(target,f) && !f.wind && !f.broken && !f.swing) {
        const theta=atan2(target.x-old.x,target.z-old.z)
        const side=f.cycle%2 ? 1 : -1
        goal.x=old.x+side*cos(theta)*dt*2.5
        goal.z=old.z-side*sin(theta)*dt*2.5
      }
      Object.assign(f,{x:old.x,z:old.z})
      const goals=group.map(a=>({x:a.x,z:a.z}))
      for (const a of group) {
        const start=before.get(a)
        a.x=start.x
        a.z=start.z
      }
      moveBody(home,enemy,goal,obstacles,players)
      for (const [index,a] of players.entries()) {
        moveBody(home,a,goals[index],obstacles,[enemy,...players.filter(b=>b!==a)])
      }
    }
  }
}

// Keep the companion on the same safe flank until it becomes obstructed.
const refuge = new WeakMap()
export function flank(space,i,pos,leader,f) {
  if (!(f?.exit>0) && (!f?.hp || !f.active)) return leader
  const heading=atan2(leader.x-f.x,leader.z-f.z)
  const lane=f.wind && f.style==='rush' ? f.angle : heading
  function safe(point) {
    const x=point.x-f.x,z=point.z-f.z
    return distance(point,leader)>1.65 && distance(point,leader)<4.5 &&
      hypot(x,z)>2.45 && abs(x*cos(lane)-z*sin(lane))>1.75 && space.safe(i,point)
  }
  const prior=refuge.get(f)
  if (prior && safe(prior)) return prior
  let best=null,cost=Infinity
  for (const angle of [1.38,-1.38,.95,-.95,1.9,-1.9]) {
    const point={x:leader.x+sin(heading+angle)*2.8,z:leader.z+cos(heading+angle)*2.8}
    const d=distance(pos,point)
    if (d<cost && safe(point) && space.waypoint(i,pos,point)) {
      best=point
      cost=d
    }
  }
  refuge.set(f,best)
  return best || pos
}
export function guardFox(space,i,pos,goal,yaw,p,q,f) {
  const actors=[p,q].filter(a=>a?.ground===i).map(a=>shape(a,'player',0))
  if (f?.exit>0) actors.push(shape(f,f.type,f.exitYaw || 0))
  else if (f?.hp) actors.push(predator(f,p))
  moveBody(islands[i],shape(pos,'fox',yaw),goal,space.solids(i),actors)
  pos.y+=.015
}

// A defeated animal leaves the combat simulation immediately. Its short
// walk out uses the same collision footprints without affecting wave timing.
export function leaveField(p,f,dt,i,other) {
  const home=islands[i], solids=fields.get(f) || []
  const people=[p,other].filter(a=>a?.ground===i).map(a=>shape(a,'player',0))
  if (!Number.isFinite(f.exitYaw)) {
    f.exitYaw=atan2(p.x-f.x,p.z-f.z)
    const away=f.exitYaw+Math.PI
    let best=-Infinity
    for (const turn of [0,.68,-.68,1.3,-1.3,1.85,-1.85]) {
      const yaw=away+turn
      const trial={x:f.x,y:f.y,z:f.z}
      moveBody(home,shape(trial,f.type,yaw),
        {x:f.x+sin(yaw)*4.6,z:f.z+cos(yaw)*4.6},solids,people)
      const score=distance(trial,f)+.35*distance(trial,p)-.25*abs(turn)
      if (score>best) {
        best=score
        f.exitGoal=yaw
      }
    }
  }
  f.exit=max(0,f.exit-dt)
  const diff=f.exitGoal-f.exitYaw
  const turn=atan2(sin(diff),cos(diff))
  const speed=min(1,(2.5-f.exit)*3)
  f.exitYaw+=Math.sign(turn)*min(abs(turn),dt*5.3*speed)
  const stride=dt*2.6*speed*max(.08,cos(turn))
  moveBody(home,shape(f,f.type,f.exitYaw),
    {x:f.x+stride*sin(f.exitYaw),z:f.z+stride*cos(f.exitYaw)},solids,people)
}

// Idle animals can turn before the next combat step. Reserve the entire
// turning circle, even while the guide is taking the player off the island.
export function waveSite(space,i,den,type,people,fox) {
  const [r,rear,front,h]=profiles[type]
  const radius=r+max(-rear,front)+.04, home=islands[i]
  const solids=space.solids(i)
  for (let n=0;n<=64;n++) {
    const ring=Math.ceil(n/16)*.9, angle=n*Math.PI/8
    const x=den.x+ring*sin(angle),z=den.z+ring*cos(angle),y=height(home,x,z)
    if (gap(home,x,z)>-radius) continue
    if (solids.some(o=>hypot(o.x-x,o.z-z)<radius+o.r &&
      y<height(home,o.x,o.z)+o.height && y+h>height(home,o.x,o.z))) continue
    if (scenerySolids.some(o=>y<o.top && y+h>o.bottom &&
      abs((x-o.x)*o.c-(z-o.z)*o.s)<o.w+radius &&
      abs((x-o.x)*o.s+(z-o.z)*o.c)<o.d+radius)) continue
    if (people.some(a=>a && hypot(a.x-x,a.z-z)<radius+profiles.player[0])) continue
    if (fox?.island===i && hypot(fox.x-x,fox.z-z)<radius+profiles.fox[0]+profiles.fox[2]) continue
    return {x,y,z}
  }
  return null
}
