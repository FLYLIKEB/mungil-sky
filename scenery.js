import * as T from 'three'
import { height, radius, routes } from './terrain.js'

// Local axes run along the facade and towards the road. Collision and the
// camera use those same axes, including when a shop turns with the road.
export const sceneryPlots = [], scenerySolids = []
const solids = scenerySolids, overhead = []
export function resolveScenery(p) {
  for (const b of solids) {
    if (p.y > b.top || p.y + 1.6 < b.bottom) continue
    const dx = p.x - b.x, dz = p.z - b.z
    const u = dx * b.c - dz * b.s, v = dx * b.s + dz * b.c
    const du = b.w + .23 - Math.abs(u), dv = b.d + .23 - Math.abs(v)
    if (du <= 0 || dv <= 0) continue
    const x = du < dv ? Math.sign(u || 1) * du : 0
    const z = du < dv ? 0 : Math.sign(v || 1) * dv
    p.x += x * b.c + z * b.s
    p.z += z * b.c - x * b.s
  }
}

// Share the oriented footprints with the fox's stride and portrait camera.
export function sceneryHit(p, eye, pad, camera = false) {
  const focus = p.y
  let t = 1, hit = null
  const dx = eye.x - p.x, dy = eye.y - focus, dz = eye.z - p.z
  for (let k=0;k<solids.length+(camera ? overhead.length : 0);k++) {
    const b = k < solids.length ? solids[k] : overhead[k-solids.length]
    const x = p.x - b.x, z = p.z - b.z
    if (Math.abs(x) > Math.abs(dx) + 6 || Math.abs(z) > Math.abs(dz) + 6) continue
    let lo = 0, hi = t
    const slab = (offset, change, min, max) => {
      if (Math.abs(change) < 1e-6) return offset >= min && offset <= max
      const a = (min - offset) / change, k = (max - offset) / change
      lo = Math.max(lo, Math.min(a, k))
      hi = Math.min(hi, Math.max(a, k))
      return lo <= hi
    }
    if (slab(x*b.c-z*b.s, dx*b.c-dz*b.s, -b.w-pad, b.w+pad) &&
        slab(x*b.s+z*b.c, dx*b.s+dz*b.c, -b.d-pad, b.d+pad) &&
        (!camera || (slab(focus, dy, b.bottom, b.top+.13) && lo > 0))) {
      t = lo
      hit = b
    }
  }
  return hit && {x:hit.x, z:hit.z, r:Math.hypot(hit.w,hit.d), t}
}

export function avoidScenery(eye, p, focus) {
  const start = {x:p.x, y:focus, z:p.z}
  const hit = sceneryHit(start, eye, .1, true)
  if (hit) eye.lerp(start, 1-Math.max(.075, hit.t-.035))
}

const { sin, cos, PI, hypot, atan2 } = Math
const wood = 0x663e2d, cedar = 0xa06b45, tile = 0x394955, gold = 0xe9ad58, vermilion = 0xaa4931

// One static, flat-shaded mesh per island. Keep this seed separate from
// the campaign's trees and forage spots.
export function addScenery(scene, islands) {
  solids.length = sceneryPlots.length = overhead.length = 0
  scene.userData.crowns = []
  let seed = 50433
  const rand = () => (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296
  const pick = a => a[Math.floor(rand() * a.length)]
  const material = new T.MeshLambertMaterial({ vertexColors:true, side:T.DoubleSide })
  const tint = new T.Color()
  islands.forEach((a,i) => {
    const autumn=i===2, snow=i===5
    const lines = routes(a), road = lines.flat()
    const xyz = [], colors = []
    function tri(A,B,C,col) {
      xyz.push(...A,...B,...C)
      tint.setHex(col)
      for(let k=0;k<3;k++) colors.push(tint.r,tint.g,tint.b)
    }
    const quad = (A,B,C,D,col) => {tri(A,B,C,col);tri(A,C,D,col)}
    const ground = (x,z,offset=0) => [x,height(a,x,z)+offset,z]
    const margin = (x,z) => radius(a,atan2(z-a.z,x-a.x))-hypot(x-a.x,z-a.z)
    function frame(x,z,angle,y=height(a,x,z)) {
      const c=cos(angle),s=sin(angle)
      const at=(u,h,v)=>[x+c*u+s*v,y+h,z+c*v-s*u]
      const solid=(u,v,w,d,low,high,bounds=solids)=>{
        const [X,,Z]=at(u,0,v)
        bounds.push({x:X,z:Z,c,s,w,d,bottom:y+low,top:y+high})
      }
      function box(u,h,v,w,b,d,col) {
        const corner=(k,H)=>at(u+(k===0||k===3?-w:w)/2,H,v+(k<2?-d:d)/2)
        for(let k=0;k<4;k++){
          const j=(k+1)%4
          quad(corner(k,h),corner(k,h+b),corner(j,h+b),corner(j,h),col)
        }
        quad(corner(0,h+b),corner(3,h+b),corner(2,h+b),corner(1,h+b),col)
        quad(corner(0,h),corner(1,h),corner(2,h),corner(3,h),col)
      }
      function vessel(u,h,v,r,d,layers,n=8) {
        let last
        for (const [level,width,col] of layers) {
          const ring=Array.from({length:n},(_,k)=>at(u+r*width*cos(2*PI*k/n),h+level,v+d*width*sin(2*PI*k/n)))
          if(last)for(let k=0;k<n;k++) {
            const j=(k+1)%n
            if(width===0)tri(last[k],ring[k],last[j],col)
            else quad(last[k],ring[k],ring[j],last[j],col)
          }
          last=ring
        }
      }
      const jar=(u,h,v,r,col)=>vessel(u,h,v,r,r,[[0,.6],[r*.9,1,col],[r*1.45,.62,col],[r*1.68,.69,0xb58354],[r*1.68,0,0x352829]])
      return {at,box,vessel,solid,jar}
    }
    function direction(line,k) {
      const b=line[Math.max(0,k-1)],c=line[Math.min(line.length-1,k+1)]
      return atan2(c.x-b.x,c.z-b.z)
    }
    // Raked earth with broken gravel shoulders. Sample across the width as
    // well as along the path so the inside shoulder follows the hillside.
    lines.forEach((line,index)=>{
      let last
      line.forEach(({x,z},k)=>{
        const angle=direction(line,k), width=[1.04,.79,.49][index] || .55
        const edge=width*(.92+.07*sin(k*.61)+rand()*.08)
        const row=[-1.11,-.82,-.36,.36,.8,1.12].map((q,n)=>{
          const d=edge*q+(rand()-.5)*(n===0||n===5?.2:.05)
          return ground(x+cos(angle)*d,z-sin(angle)*d,.034+.004*index)
        })
        if(last)for(let n=0;n<5;n++){
          const col=snow&&hypot(x-a.x,z-a.z)>a.r+1?(n===0||n===4?0xc2c9bf:0xbaa990):n===0||n===4?pick([0xb2a65e,0xafa75e,0x99a14f]):n===2?0xdac28a:pick([0xcab275,0xd0b97e])
          quad(last[n],row[n],row[n+1],last[n+1],col)
        }
        if(k%2===0){
          const d=(rand()-.5)*width*1.6, X=x+cos(angle)*d,Z=z-sin(angle)*d
          tri(ground(X-.15,Z,.052),ground(X,Z+.08,.052),ground(X+.18,Z-.07,.052),pick([0xefdaa4,0xb59e69]))
        }
        last=row
      })
    })
    const pathVertices = xyz.length / 3
    // Amber streamers frame each landing, leaving the centre and approach
    // open. The inlaid lily points towards the other cape.
    for(let k=0;k<2;k++){
      const end=lines[k].at(-1), other=lines[1-k].at(-1)
      const angle=atan2(other.x-end.x,other.z-end.z)
      const {box,at,vessel}=frame(end.x,end.z,angle)
      for(let j=-5;j<=5;j++){
        const w=Math.sqrt(4.55-(j*.38)**2)*2
        box(0,.002,j*.38,w,.052,.36,j%2?0xb88958:0xc79762)
      }
      for(const side of [-1,1]){
        box(1.84*side,-.13,0,.092,2.68,.092,wood)
        vessel(1.84*side,2.51,0,.11,.11,[[0,1],[.19,0,gold]])
        for(let n=0;n<4;n++) {
          const hem=(q,h)=>at(side*(1.84+.08*sin(q*1.75)),h-q*.097,q*.38)
          quad(hem(n,2.44),hem(n,2.13),hem(n+1,2.16),hem(n+1,2.44),n===2?0xfdebb8:vermilion)
        }
        tri(at(0,.068,-.94),at(.79*side,.068,.54),at(.3*side,.068,.18),0xffefbf)
      }
      quad(at(0,.069,-.59),at(-.22,.069,.31),at(0,.069,1.18),at(.22,.069,.31),0xfff4cf)
    }

    // Upturned corners and a short ridge, with a lighter drip edge. Each
    // tier is a continuous strip so the eaves work from below as well.
    function roof(f,w,d,h,rise,metal) {
      // A low camera can still look through the open pavilion.
      f.solid(0,0,w,d,h,h+rise,overhead)
      let last
      for(const [scale,level,lift,col] of [[1,0,.28],[1,.1,.28,cedar],[1.02,.18,.28,tile],[.62,.38,.12,metal],[.22,.74,.04,tile],[0,1,0,metal]]) {
        const rim=[]
        for(let side=0;side<4;side++)for(let j=0;j<8;j++){
          const t=j/4-1, u=[t,1,-t,-1][side],v=[-1,t,1,-t][side]
          rim.push(f.at(u*w*(.38+.62*scale),h+rise*level+lift*Math.abs(t)**3,v*d*scale))
        }
        if(last)for(let k=0;k<32;k++){
          const j=(k+1)%32
          quad(last[k],rim[k],rim[j],last[j],snow&&level>.18?(level<.74?0xb3c9d4:0xe8f3f6):col)
        }
        last=rim
      }
      f.box(0,h+rise-.07,0,w*.89,.18,.2,snow?0xe1ebed:tile)
      for(const side of [-1,1])f.box(side*w*.43,h+rise,0,.15,.21,.19,metal)
    }
    function lantern(f,u,h,v){
      f.box(u,h,v,.045,.43,.045,wood)
      f.vessel(u,h-.4,v,.18,.18,[[0,.45],[.07,.6,wood],[.17,1,0xe19245],[.35,1,0xffdb89],[.43,.56,0xe19245],[.5,.53,wood],[.5,0,wood]])
    }
    function house(f,kind,color) {
      const {box,solid,jar}=f
      const open=kind==='pavilion', tower=kind==='bell'||kind==='temple', w=tower?1.13:1.57,d=tower?1:1.16,h=tower?3.75:2.53
      if(!open){
        box(0,-2.9,0,2*w,.3+2.9,2*d,0x786e61)
        box(0,.3,0,2*w,h-.3,2*d,tower?0x984333:0xe2cda4)
        solid(0,0,w,d,-3,h+.99)
        for(let j=-3;j<=3;j++){
          const u=w*j/4
          box(u,.56,d,.31,1.37,.08,j%2?wood:0x986640)
          box(u,1.09,d+.05,.245,.72,.035,0xffe3ac)
          box(u,1.1,d+.071,.028,.72,.018,wood)
        }
        // The gable lattice is visible long before the counter comes into view.
        for(const side of [-1,1]){
          const wall=side*(w+.026)
          box(wall,.52,0,.075,.1,2*d,wood)
          box(wall,h-.42,0,.077,.095,2*d,cedar)
          box(wall,1.01,0,.09,.92,1.43,wood)
          box(wall+side*.055,1.08,0,.03,.78,1.26,tower?0xe4a65f:0xe5c996)
          for(let n=-3;n<=3;n++)box(wall+side*.077,1.08,n*.175,.048,.78,.032,wood)
          box(wall+side*.077,1.53,0,.05,.046,1.31,wood)
          box(wall+side*.059,1.94,0,.28,.073,1.61,tile)
          if(tower)for(let n=-2;n<=2;n++)box(wall,2.61,n*.33,.069,.57,.061,cedar)
        }
        box(0,1.39,d+.073,2*w,.037,.027,wood)
        for(let k=0;k<6;k++)box((k-2.5)*.44,1.79,d+.31,.412,.56+.06*sin(k),.034,color)
        box(0,.09,d+.27,w*1.77,.6,.51,cedar)
        solid(0,d+.25,w*.88,.25,-1,.72)
        for(let j=0;j<5;j++)jar((j-2)*.51,.69,d+.24,.16+rand()*.065,pick([0x527d72,0xaa6444,0x65402d,0xb2aa75]))
      }
      for(const side of [-1,1])for(const front of [-1,1]){
        box(w*side,-2.9,d*front,.17,h+2.9,.17,open?vermilion:wood)
        box(w*side,h-.31,d*front,.35,.22,.36,0x30655c)
        box(w*side,h-.12,d*front,.48,.16,.43,cedar)
        if(open)solid(w*side,d*front,.09,.09,-3,h)
        if(front===1)lantern(f,w*side,h-.55,d+.33)
      }
      for(const front of [-1,1])box(0,h-.21,d*front,2*w+.87,.19,.25,wood)
      roof(f,w+.61,d+.68,h,1.18,open?0x477674:0x526573)
      if(kind==='temple'){
        // Twin snow roofs shelter an open bell chamber and bronze finial.
        for(const side of [-1,1]){
          box(side*.59,.32,d+.11,.87,2.48,.12,0x80402c)
          for(let k=-2;k<=2;k++)box(side*.59+k*.158,.34,d+.2,.027,2.32,.047,0xc37f50)
          box(side*.59,2.34,d+.23,.97,.1,.08,gold)
          box(side*.59,.76,d+.23,.97,.1,.08,gold)
          lantern(f,side*.86,h-.94,d+.59)
        }
        box(0,h+2.88,0,.86,1.63,.78,0x793a2c)
        roof(f,1.07,.97,h+4.23,.83,0x56737b)
        vesselCrown(f,h+5.02)
        solid(0,0,.93,.85,h+.7,h+6.06)
      }
      if(tower) {
        for(const u of [-.7,.7])for(const v of [-.61,.61])box(u,h+.61,v,.14,1.69,.14,vermilion)
        f.vessel(0,h+1.11,0,.48,.48,[[0,.98],[.13,1,0x916740],[.74,.69,0x6e826d],[1,0,gold]])
        roof(f,1.56,1.37,h+2.23,1.03,0x477674)
      }
    }
    function vesselCrown(f,h) {
      f.vessel(0,h,0,.19,.19,[[0,.7],[.16,1.5,gold],[.32,.63,0xb0783d],[.47,1,gold],[1.13,0,gold]])
    }
    function kiln(f) {
      const {box,vessel,solid,jar}=f
      vessel(0,0,0,1.8,1.35,[[-3,.97],[.32,1,0x886453],[1.25,.93,0xb26b47],[1.91,.68,0xc88256],[2.3,.29,0xb57353],[2.3,0,0x804633]],14)
      solid(0,0,1.64,1.25,-3,2.1)
      solid(0,-.48,.42,.42,2.1,4.74)
      box(0,.03,1.24,1.29,1.06,.18,0x6d3628)
      box(0,.04,1.35,1,.83,.045,0x352727)
      box(0,.09,1.39,.86,.16,.05,0xe07338)
      for(let j=0;j<9;j++)box(0,1.7+.32*j,-.48,.69,.31,.71,j%2?0x99543f:0xb76f4a)
      box(0,4.56,-.48,.9,.16,.87,0x644338)
      box(0,4.72,-.48,.55,.01,.54,0x33272a)
      for(const side of [-1,1]) {
        box(side*1.13,-.86,1.01,.89,1.28,.58,wood)
        for(let j=0;j<2;j++)jar(side*(.94+.39*j),.42,1.01,.17,side===1?0x6f9991:0xefdaac)
      }
    }
    const plots=[]
    const distant=(x,z,r)=>road.every(p=>(x-p.x)**2+(z-p.z)**2>r*r)
    const clear=(x,z,r)=>plots.every(p=>hypot(x-p.x,z-p.z)>p.r+r)
    function place(index,t,side,kind,color) {
      const line=lines[index], candidates=[]
      for(let k=4;k<line.length-5;k+=2)for(const sign of [side,-side]) {
        const angle=direction(line,k),x=line[k].x+sign*4.12*cos(angle),z=line[k].z-sign*4.12*sin(angle)
        if(margin(x,z)<2.9||hypot(x-a.x,z-a.z)<a.r+2.6||!distant(x,z,3.35)||!clear(x,z,2.97))continue
        const y=height(a,x,z)
        let slope=0
        for(let n=0;n<8;n++){
          const X=x+cos(n*PI/4)*2.2,Z=z+sin(n*PI/4)*2.2
          if(margin(X,Z)<.25)slope=10
          slope=Math.max(slope,Math.abs(height(a,X,Z)-y))
        }
        if(slope<1.6)candidates.push({x,z,angle:angle-sign*PI/2,score:slope+Math.abs(k/line.length-t)*3+(sign===side?0:.48)})
      }
      const best=candidates.sort((u,v)=>u.score-v.score)[0]
      if(!best)return
      const site={...best,r:2.8,island:i,kind}
      plots.push(site)
      sceneryPlots.push(site)
      const f=frame(best.x,best.z,best.angle)
      if(kind==='kiln')kiln(f)
      else house(f,kind,color)
    }
    if(i===0) {
      place(0,.34,-1,'store',0x365268)
      place(0,.52,1,'store',0xa94935)
      place(1,.68,-1,'store',0x447666)
      place(0,.8,-1,'pavilion',0)
    } else if(i===1) {
      place(0,.73,1,'bell',0x853e2d)
      place(1,.57,-1,'pavilion',0)
    } else if(i===2) {
      place(0,.54,1,'kiln',0)
      place(0,.67,-1,'store',0x4f6767)
      place(1,.62,1,'kiln',0)
      place(1,.43,-1,'store',0xa56732)
      place(0,.82,1,'store',0x733d32)
    } else if(i===3) {
      place(0,.76,-1,'bell',0x6b5950)
      place(1,.72,1,'pavilion',0)
    } else if(i===4) {
      place(0,.55,1,'store',0x58794b)
    } else {
      place(0,.72,-1,'temple',0x742f27)
      place(1,.67,1,'pavilion',0)
    }

    if(i===5) {
      // The stone-lined spring runs down the steepest side of the pass.
      const path=lines[0]
      // Cross the road clear of the temple footing, even when the pass bends.
      let k=Math.floor(path.length*.47)
      while(k>10&&!clear(path[k].x,path[k].z,4.2))k--
      const angle=direction(path,k)
      const {x,z}=path[k], f=frame(x,z,angle)
      const follow=(u,v,h)=>{
        const [X,,Z]=f.at(u,0,v)
        return ground(X,Z,h)
      }
      let last
      for(let j=-20;j<=20;j++){
        const u=j*.26, bend=.34*sin(u*1.26)
        const row=[-.67,-.54,-.41,.45,.52,.68].map((v,k)=>follow(u,v+bend,k===0||k===5?.14:.064))
        if(last)for(let n=0;n<5;n++)quad(last[n],row[n],row[n+1],last[n+1],[0x7a8076,0xb8e7d9,0x4da9ae,0xa4e1d7,0x848775][n])
        last=row
      }
      for(let j=-6;j<=6;j++){
        const v=j*.24
        for(let n=-3;n<3;n++){
          const u=n*.41
          quad(follow(u,v-.116,.113),follow(u,v+.116,.113),follow(u+.41,v+.116,.113),follow(u+.41,v-.116,.113),j%2?cedar:0xbc8d59)
        }
      }
      for(const side of [-1,1]){
        const u=side*1.16
        f.solid(u,0,.055,1.48,-.4,.77)
        for(const v of [-1.48,0,1.48]){
          const h=follow(u,v,0)[1]-height(a,x,z)
          f.box(u,h-.15,v,.13,1.06,.13,vermilion)
          f.box(u,h+.88,v,.17,.09,.17,gold)
          f.solid(u,v,.066,.066,h,h+.95)
        }
        for(const v of [-1.48,0])for(const h of [.32,.73]){
          const rail=(z,d)=>follow(u+d,z,h)
          quad(rail(v,-.055),rail(v,.055),rail(v+1.48,.055),rail(v+1.48,-.055),vermilion)
          quad(rail(v,.055),rail(v+1.48,.055),follow(u+.055,v+1.48,h+.09),follow(u+.055,v,h+.09),wood)
        }
      }
    }

    // Tea hedges follow the contour. Keep clear of both the flight lanes
    // and the traversable path widths, including on hairpin bends.
    for(let j=0;j<(autumn||snow?1750:1100);j++){
      const angle=2*PI*rand(), edge=radius(a,angle)
      if(edge<a.r+3)continue
      const d=a.r+.6+(edge-a.r-1.6)*rand()
      const x=a.x+d*cos(angle),z=a.z+d*sin(angle)
      if(!distant(x,z,1.49)||!clear(x,z,.22))continue
      const f=frame(x,z,angle), size=.6+rand()*.69
      const wave=sin(x*.53+sin(z*.21))+cos(z*.68)
      if(j<(autumn||snow?440:106)&&distant(x,z,3.2)&&clear(x,z,1.45)&&margin(x,z)>2) {
        const s=size*(i===4?1.33:autumn||snow?1.38:1)
        plots.push({x,z,r:1.05})
        f.vessel(0,0,0,.16*s,.16*s,[[-.3,1.24],[2.7*s,.58,wood]],5)
        f.solid(0,0,.12*s,.12*s,-.3,2.6*s)
        const crown=(autumn?1.63:snow?.88:1.15)*s
        scene.userData.crowns.push({x,y:height(a,x,z)+s*2.75,z,r:crown*1.18})
        f.solid(0,0,crown,crown,(snow?.91:1.88)*s,(snow?4.3:autumn?4.13:3.62)*s,overhead)
        if(snow){
          for(let n=0;n<3;n++){
            const h=(.94+n*.9)*s,w=(1.18-.237*n)*s
            f.vessel(0,h,0,w,w,[[-.15*s,0],[0,1,0x214447],[.24*s,.86,0x33615c],[.29*s,.94,0xcbdee4],[1.77*s,0,0xeff5ed]],7)
          }
        }else if(autumn){
          const tones=pick([[0x8b3824,0xc34d28,0xe26e27],[0xb75621,0xe79126,0xf3b939],[0x6b312c,0xb13a25,0xd44629],[0x85532d,0xbf6b28,0xda8b39]])
          for(let n=0;n<5;n++){
            const u=[-.91,.85,-.39,.54,0][n]*s, v=[.11,-.15,-.66,.59,0][n]*s
            const h=(1.96+n*.37)*s,w=(1.07+rand()*.29)*s
            if(n<4){
              const start=f.at(0,h-.83*s,0),end=f.at(u,h,v)
              tri(start,f.at(.16*s,h-.83*s,.11*s),end,wood)
              tri(start,f.at(-.12*s,h-.83*s,.15*s),end,wood)
            }
            f.vessel(u,h,v,w,w*.89,[[-.39*s,0],[0,.95,tones[0]],[.47*s,1,tones[1]],[.82*s,.64,tones[2]],[.92*s,0,tones[2]]],7)
          }
        }else for(let n=0;n<3;n++){
          const u=(n-1)*.56*s,h=(2.08+n*.44)*s,w=(1.17-.12*n)*s
          const col=i===1&&j%3===0?pick([0xbb5832,0xe58644]):i===4&&j%3===0?0xf0c3ab:pick([0x497948,0x658d47,0x3d7352])
          f.vessel(u,h,0,w,w*.82,[[-.33*s,0],[0,1,0x305d49],[.38*s,.84,col],[.67*s,0,col]],7)
        }
      } else if(autumn&&wave>.32){
        for(let n=-1;n<=1;n++){
          const h=size*(.42+.31*rand()),u=n*.15
          tri(f.at(u-.035,-.08,0),f.at(u+.035,-.08,0),f.at(u+.11,h,.07),0xb17b27)
          tri(f.at(u+.05,h-.19,.07),f.at(u+.16,h-.19,.07),f.at(u+.21,h+.13,.07),0xffda79)
        }
      } else if(snow&&wave>.24){
        const w=.39*size
        f.vessel(0,0,0,w,w*.72,[[-.19,.77],[.13,1,0x63767a],[.19,.94,0xcedde0],[.32*size,0,0xf3f5ef]],5)
      } else if(wave>.84&&j%3===0){
        const w=.49*size
        f.vessel(0,0,0,w,w*.85,[[-.16,.72],[.19,1,0x537c37],[.46*size,.61,0x82ac4d],[.52*size,0,0xa5bd56]],5)
      } else {
        const col=snow?0x8ea7ab:autumn?0xbd8a39:wave>0?0xb2c665:0x6f933e
        for(let n=-1;n<=1;n++)tri(f.at(n*.1-.047,-.07,0),f.at(n*.1+.047,-.07,0),f.at(n*.21,.31*size,n*.1),col)
        if(!snow&&j%6===0)f.vessel(0,.24*size,0,.09,.09,[[-.065,0],[.015,1,0xffd87e],[.07,0,i===4?0xffb6b0:0xfff3ce]],4)
      }
    }
    const geometry=new T.BufferGeometry()
    geometry.setAttribute('position',new T.Float32BufferAttribute(xyz,3))
    geometry.setAttribute('color',new T.Float32BufferAttribute(colors,3))
    geometry.computeVertexNormals()
    const mesh=new T.Mesh(geometry,material)
    mesh.userData.leafLight = true
    mesh.userData.pathVertices = pathVertices
    mesh.name='찻길 '+i
    mesh.castShadow=mesh.receiveShadow=true
    mesh.userData.plots=plots.filter(p=>p.r>2)
    scene.add(mesh)
  })
}
