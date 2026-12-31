import { homeSites } from './homes.js'
import { buildRoom } from './room.js'
import { finish, contact, markSurfaces } from './surfaces.js'
import { timber } from './contour.js'
import soljae from './soljae.json' with { type: 'json' }
import * as T from 'three'
import { plantGrove, shadeLobes, sway } from './grove.js'
import { height, radius, routes } from './terrain.js'

// Local axes run along the facade and towards the road. Collision and the
// camera use those same axes, including when a shop turns with the road.
export const sceneryPlots = [], scenerySolids = []
const solids = scenerySolids, overhead = []
export function resolveScenery(p) {
  for (const b of solids) {
    if (b.raised && p.y == null) continue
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
export function sceneryHit(p, eye, pad, camera = false, canopy = true) {
  const focus = p.y
  let t = 1, hit = null
  const dx = eye.x - p.x, dy = eye.y - focus, dz = eye.z - p.z
  for (let k=0;k<solids.length+(camera && canopy ? overhead.length : 0);k++) {
    const b = k < solids.length ? solids[k] : overhead[k-solids.length]
    if (!camera && b.raised) continue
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
  const hit = sceneryHit(start, eye, .1, true, false)
  if (hit) eye.lerp(start, 1-Math.max(.075, hit.t-.035))
}

const { sin, cos, PI, hypot, atan2 } = Math
const wood = 0x663e2d, cedar = 0xa06b45, tile = 0x394955, gold = 0xe9ad58, vermilion = 0xaa4931

// One static, flat-shaded mesh per island. Keep this seed separate from
// the campaign's trees and forage spots.
// Paper panes and lantern cores keep their exact baked colours, so they can
// light up after dusk inside the same island draw, without extra lights.
const panes = [0xffe4aa, 0xe8ca8f, 0xffdb89, 0xe19245]
function windowLight(material, day) {
  if (!day) return
  const previous = material.onBeforeCompile, key = material.customProgramCacheKey()
  const keys = panes.map(c => new T.Vector3(...new T.Color(c).toArray()))
  material.customProgramCacheKey = () => key + '/panes'
  material.onBeforeCompile = (shader, renderer) => {
    previous.call(material, shader, renderer)
    Object.assign(shader.uniforms, { paneKeys: { value: keys }, paneNight: day.night, paneWarmth: day.warmth })
    shader.fragmentShader = 'uniform vec3 paneKeys[4];\nuniform float paneNight, paneWarmth;\n' + shader.fragmentShader
      .replace('#include <emissivemap_fragment>', `
        #include <emissivemap_fragment>
        float pane = 0.;
        for (int k = 0; k < 4; k++) pane = max(pane, 1. - step(.004, distance(vColor.rgb, paneKeys[k])));
        totalEmissiveRadiance += pane * vColor.rgb * vec3(1., .72, .42) * (1.15 * paneNight + .18 * paneWarmth);
      `)
  }
}

export function addScenery(scene, islands) {
  solids.length = sceneryPlots.length = overhead.length = 0
  const sites=homeSites(islands)
  scene.userData.doors=[]
  scene.userData.crowns = []
  scene.userData.groves = []
  let seed = 50433
  const rand = () => (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296
  const pick = a => a[Math.floor(rand() * a.length)]
  const material = new T.MeshLambertMaterial({ vertexColors:true, side:T.DoubleSide })
  sway(material, scene.userData.daylight?.time ?? {value:0})
  timber(material)
  finish(scene,material)
  windowLight(material, scene.userData.daylight)
  const tint = new T.Color()
  islands.forEach((a,i) => {
    const autumn=i===2, snow=i===5
    const lines = routes(a), road = lines.flat()
    const xyz = [], colors = [], borders = [], finishes = []
    let building = false, details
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
        const stone=col===0x6b6761||col===0x9a9180||col===0x847d70
        if(stone||col===wood||col===cedar||col===vermilion||col===0x554435||col===0xb88958||col===0xc79762){
          const first=xyz.length/3
          finishes.push([first,first+36,stone?5:6,y])
          if(h<=0 && h+b>.15) {
            const [X,,Z]=at(u,0,v)
            contact(scene,X,Z,w/2,d/2,c,s)
          }
        }
        if(building && Math.max(w,b,d) > .8 && Math.min(w,b,d) >= .1)
          for(let k=0;k<6;k++) borders.push([xyz.length/3+6*k, false])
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
    finishes.push([0,pathVertices,4])
    // The uphill branch repeats the shop curtain's paired tea leaves.
    // Keep the post off the gravel and in the island's existing mesh.
    if(i===0){
      const path=lines[0], k=12, angle=direction(path,k)
      const {at,box,solid}=frame(path[k].x+2.32*cos(angle),path[k].z-2.32*sin(angle),angle+PI)
      box(0,-.26,0,.088,2.71,.088,wood)
      box(.36,2.29,0,1.06,.065,.072,cedar)
      box(0,2.4,0,.11,.065,.11,gold)
      solid(0,0,.044,.044,-.26,2.45)
      for(const u of [.2,.68])box(u,2.11,0,.052,.23,.065,wood)
      box(.44,1.11,0,.77,1.08,.03,0x225960)
      box(.44,1.16,0,.77,.039,.038,0xe5ad58)
      for(const side of [-1,1])for(const face of [-.02,.02]){
        const leaf=(u,h)=>at(.44+u*side,1.48+h,face)
        const tip=leaf(.25,.46), stem=leaf(.015,0)
        quad(stem,leaf(.007,.18),leaf(.095,.35),tip,0xffe5ae)
        quad(tip,leaf(.25,.27),leaf(.16,.09),stem,0xffe5ae)
      }
    }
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

    // High eaves block the lily and the camera, but leave the fox's
    // ground route open. Upper tiers narrow towards the ridge.
    function raised(f,u,v,w,d,low,high) {
      f.solid(u,v,w,d,low,high)
      solids.at(-1).raised = true
    }
    // Upturned corners and a short ridge, with a lighter drip edge. Each
    // tier is a continuous strip so the eaves work from below as well.
    function roof(f,w,d,h,rise,metal,tea=false) {
      // A low camera can still look through the open pavilion.
      raised(f,0,0,w,d,h-.09,h+rise*.36)
      raised(f,0,0,w*.79,d*.65,h+rise*.36,h+rise*.77)
      raised(f,0,0,w*.54,d*.26,h+rise*.77,h+rise+.17)
      // Keep the existing collision volumes and the island's single draw call.
      if(tea) {
        const points=soljae.vertices.map(([x,y,z])=>f.at(x/1000,h+y/1000,z/1000))
        for(const [a,b,c,color] of soljae.faces)tri(points[a],points[b],points[c],color)
        return
      }
      let last
      for(const [scale,level,lift,col] of [[1,0,.28],[1,.1,.28,cedar],[1.02,.18,.28,tile],[.62,.38,.12,metal],[.22,.74,.04,tile],[0,1,0,metal]]) {
        const rim=[]
        for(let side=0;side<4;side++)for(let j=0;j<8;j++){
          const t=j/4-1, u=[t,1,-t,-1][side],v=[-1,t,1,-t][side]
          rim.push(f.at(u*w*(.38+.62*scale),h+rise*level+lift*Math.abs(t)**3,v*d*scale))
        }
        if(last)for(let k=0;k<32;k++){
          const j=(k+1)%32
          if(level===.1 || level===.74) borders.push([xyz.length/3,true])
          quad(last[k],rim[k],rim[j],last[j],snow&&level>.18?(level<.74?0xb3c9d4:0xe8f3f6):col)
        }
        last=rim
      }
      // Exposed rafter tails, ridged tile seams and a copper drip line.
      for(const side of [-1,1]) {
        for(let k=-6;k<=6;k++) {
          const t=k/6, e=h+.28*Math.abs(t)**3
          f.box(t*w*.95,e-.073,side*(d-.23),.068,.091,.47,k%3?cedar:wood)
          const drip=(q,l,r)=>f.at(w*t*(.38+.62*q)+r,h+rise*l+.008+Math.abs(t)**3*(q===1.02?.28:.12),side*d*q)
          quad(drip(1.02,.18,-.021),drip(1.02,.18,.021),drip(.62,.38,.018),drip(.62,.38,-.018),snow?0xd8e4e8:0x384653)
        }
        f.box(0,h-.115,side*d*.78,1.67*w,.115,.16,wood)
      }
      f.box(0,h+rise-.07,0,w*.89,.18,.2,snow?0xe1ebed:tile)
      for(const side of [-1,1])f.box(side*w*.43,h+rise,0,.15,.21,.19,metal)
    }
    function lantern(f,u,h,v){
      f.box(u,h,v,.045,.43,.045,wood)
      f.vessel(u,h-.4,v,.18,.18,[[0,.45],[.07,.6,wood],[.17,1,0xe19245],[.35,1,0xffdb89],[.43,.56,0xe19245],[.5,.53,wood],[.5,0,wood]])
    }
    function house(f,kind,color,site) {
      const {box,solid,jar,vessel}=f
      const open=kind==='pavilion', temple=kind==='temple', tower=kind==='bell'||temple
      const warehouse=kind==='warehouse', workshop=autumn&&kind==='store'&&plots.length===2
      const large=workshop||temple||(i===0&&plots.length===2)||i===4
      const w=site?2.48:temple?1.86:large?1.93:tower?1.49:warehouse?1.34:open?1.79:1.57
      const d=site?2.18:large?1.41:open?1.34:warehouse?1.04:1.16
      const h=site?3.1:temple?4.14:tower?3.81:open?3.02:large?3.31:warehouse?2.48:2.78
      const wall=temple?0x933c30:tower?0xaa5039:warehouse?0x846046:workshop?0xcd955e:i===4?0xd5c893:0xead8ae
      const trim=temple?0x427570:i===4?0x577c59:i===1?0x406272:0x4d6169
      const beam=tower||open?vermilion:warehouse?0x554435:wood
      const sill=temple?.93:large?.67:.47
      if(site) {
        for(let n=0;n<10;n++)rand()
        details=buildRoom(scene,a,site,f,wall,trim)
      } else if(!open) {
        // Plinth stone courses and split timber joinery. Keep the original
        // five glaze draws so the distant gardens retain their seed.
        const wares=warehouse?[]:Array.from({length:5},()=>[.16+rand()*.065,pick([0x527d72,0xaa6444,0x65402d,0xb2aa75])])
        box(0,-2.9,0,2*w+.14,2.9+sill,2*d+.16,0x6b6761)
        box(0,sill-.14,0,2*w+.24,.15,2*d+.24,0x9a9180)
        box(0,sill,0,2*w,h-sill,2*d,wall)
        solid(0,0,w+.11,d+.1,-3,h)
        for(const side of [-1,1]) {
          for(let k=0;k<7;k++) {
            const u=(k-3)*w*.28
            box(u,sill-.42,side*(d+.08),w*.27,.26,.044,[0x8e8576,0x777069,0x857d71][k%3])
          }
          const edge=side*(w+.04)
          box(edge,sill+.04,0,.09,.13,2*d,beam)
          box(edge,h-.49,0,.09,.11,2*d,cedar)
          box(edge,sill+.39,0,.09,.97,1.43,beam)
          box(edge+side*.058,sill+.46,0,.03,.82,1.28,warehouse?0x584737:0xe8ca8f)
          for(let k=-3;k<=3;k++)box(edge+side*.08,sill+.46,k*.176,.04,.82,.034,wood)
          box(edge+side*.079,sill+.91,0,.05,.042,1.32,wood)
          box(edge+side*.06,sill+1.37,0,.31,.08,1.6,tile)
          box(side*w*.48,sill,-d-.025,.12,h-sill,.104,beam)
          box(0,sill+.48,-d-.04,2*w,.09,.13,beam)
        }
        if(temple||warehouse){
          for(const side of [-1,1]){
            box(side*w*.42,sill,d+.075,w*.83,h-sill-.46,.14,warehouse?0x614431:0x702e28)
            for(let k=0;k<6;k++)box(side*w*(.08+k*.14),sill,d+.155,.074,h-sill-.47,.045,k%2?cedar:0x9b6546)
            for(const y of [sill+.24,h-.85])box(side*w*.42,y,d+.18,w*.85,.115,.082,beam)
            box(side*.17,sill+.78,d+.23,.084,.24,.046,gold)
          }
          if(temple) {
            // Stepped stone threshold to the closed sanctuary, kept off the through path.
            for(let n=0;n<4;n++){
              const v=d+.24+n*.27, top=sill-.155*n
              box(0,-.84,v,2.43,top+.84,.29,0x706e69)
              box(0,top-.082,v,2.48,.09,.31,snow?0xdfe5df:0xa9a192)
              solid(0,v,1.24,.145,-.84,top)
            }
            for(const side of [-1,1]){
              box(side*1.35,-.65,d+.65,.23,1.89,.94,0x8c8273)
              box(side*1.35,1.24,d+.65,.29,.1,1.04,0xdbe4e4)
              lantern(f,side*1.28,h-.52,d+.62)
            }
          } else {
            for(const side of [-1,1]){
              box(side*.68,-.74,d+.35,.93,1.61,.58,0x966843)
              for(const u of [-.33,.33])box(side*.68+u,-.58,d+.655,.062,1.46,.045,0x493b33)
              box(side*.68,.82,d+.35,.99,.11,.62,0xb18559)
            }
            solid(0,d+.36,1.2,.33,-.75,.94)
          }
        }else{
          for(let k=-3;k<=3;k++) {
            const u=w*k/4
            box(u,sill,d,w*.24,1.63,.085,k%2?wood:0x8f5e40)
            box(u,sill+.47,d+.053,w*.2,.92,.041,0xffe4aa)
            box(u,sill+.48,d+.086,.036,.89,.022,wood)
          }
          for(const y of [sill+.82,sill+1.11])box(0,y,d+.085,2*w,.041,.027,wood)
          for(let k=0;k<6;k++)box((k-2.5)*w*.29,h-.85,d+.32,w*.273,.56+.06*sin(k),.034,color)
          box(0,-.82,d+.28,w*1.77,sill+1.17,.52,cedar)
          solid(0,d+.28,w*.89,.27,-.82,sill+.36)
          wares.forEach(([r,col],k)=>jar((k-2)*.52,sill+.35,d+.24,r,col))
        }
      }
      for(const side of [-1,1])for(const front of [-1,1]){
        const u=w*side,v=d*front
        box(u,-2.9,v,.19,h+2.9,.19,beam)
        box(u,h-.43,v,.32,.16,.31,trim)
        box(u,h-.28,v,.56,.14,.39,cedar)
        box(u,h-.14,v,.39,.14,.68,trim)
        if(open){
          box(u,-1.3,v,.33,1.66,.33,0x847d70)
          solid(u,v,.165,.165,-3,h)
        }
        if(front===1)lantern(f,u,h-.55,d+.33)
      }
      for(const front of [-1,1]){
        box(0,h-.29,d*front,2*w+.87,.19,.25,beam)
        box(0,h-.10,d*front,2*w+.96,.08,.27,trim)
        if(open){
          // Short rail returns leave both the sea view and middle aisle open.
          for(const side of [-1,1]){
            const u=side*(w-.39)
            box(u,.73,front*d,.83,.095,.105,beam)
            box(u,.28,front*d,.83,.08,.095,cedar)
            for(const n of [0,.31,-.31])box(u+n,.31,front*d,.066,.43,.067,beam)
            solid(u,front*d,.415,.065,-.2,.84)
          }
        }
      }
      roof(f,w+.62,d+.64,h,large?1.35:1.14,trim,i===0&&open)
      if(large&&!temple){
        // A smaller set-back loft breaks the skyline of the trading house,
        // pottery workshop and herb-drying house.
        const y=h+.66
        box(0,y,0,2.48,1.61,1.68,wall)
        solid(0,0,1.24,.84,y,y+1.61)
        for(const side of [-1,1]){
          box(0,y+.54,side*.86,2.51,.82,.075,wood)
          for(let k=-4;k<=4;k++)box(k*.257,y+.64,side*.91,.188,.61,.038,workshop?0xe6a65a:0xffe1a1)
          for(const v of [-.83,.83])box(side*1.21,y,v,.13,1.62,.13,beam)
        }
        roof(f,1.84,1.3,y+1.54,1.04,trim)
      }
      if(tower){
        const width=temple?1.17:.86
        for(const u of [-width,width])for(const v of [-.77,.77])box(u,h+.57,v,.155,2.12,.155,vermilion)
        vessel(0,h+1.28,0,.59,.59,[[0,.98],[.13,1,0x916740],[.74,.69,0x6e826d],[1,0,gold]])
        raised(f,0,0,width+.08,.86,h+.86,h+2.65)
        roof(f,width+.73,1.49,h+2.61,1.13,trim)
        if(temple){
          box(0,h+3.32,0,1.36,1.25,1.05,0x793a2c)
          for(let k=-2;k<=2;k++)box(k*.23,h+3.71,.538,.155,.58,.075,0xf5c374)
          roof(f,1.23,1.06,h+4.54,.93,trim)
          vesselCrown(f,h+5.45)
          raised(f,0,0,.68,.53,h+3.32,h+4.54)
          raised(f,0,0,.24,.24,h+5.34,h+6.58)
        }
      }
    }
    function vesselCrown(f,h) {
      f.vessel(0,h,0,.19,.19,[[0,.7],[.16,1.5,gold],[.32,.63,0xb0783d],[.47,1,gold],[1.13,0,gold]])
    }
    function kiln(f) {
      const {box,vessel,solid,jar}=f
      vessel(0,0,0,1.8,1.35,[[-3,.97],[.32,1,0x886453],[1.25,.93,0xb26b47],[1.91,.68,0xc88256],[2.3,.29,0xb57353],[2.3,0,0x804633]],14)
      solid(0,0,1.67,1.27,-3,2.1)
      // A lean-to of split logs beside each kiln. Cut ends face the road.
      for(const side of [-1,1]){
        const u=side*2.02
        box(u,-1.2,.12,.77,1.49,1.48,wood)
        for(const v of [-.56,.78])for(const k of [-1,1])box(u+.32*k,.24,v,.078,1.54,.09,cedar)
        box(u,1.68,.13,.96,.13,1.76,0x654131)
        for(let j=0;j<5;j++)box(u+(j-2)*.18,1.81,.13,.174,.064,1.76,j%2?0x92643f:0xac7b48)
        for(let row=0;row<5;row++)for(let k=-1;k<=1;k++){
          const x=u+.183*k, y=.42+row*.205, z=.73+.052*sin(row*5+k)
          box(x,y-.086,.14,.165,.17,2*(z-.14),row%2?0x563924:0x6c4128)
          box(x,y-.067,z,.142,.139,.018,k===0?0xc4955a:0xb68048)
        }
        solid(u,.12,.408,.768,-1.2,1.88)
      }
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
      const home=sites[i]
      const room=home?.room && hypot(best.x-home.x,best.z-home.z)<.01 ? home : null
      const f=frame(best.x,best.z,best.angle,room?.y)
      if(kind==='kiln')kiln(f)
      else { building=true; house(f,kind,color,room); building=false }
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

    if(i===1||i===3||i===4)place(1,.37,1,'warehouse',0)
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

    const grove=plantGrove({a,i,lines,plots,crowns:scene.userData.crowns,overhead,frame,xyz,tri,quad})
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
      if(autumn&&wave>.32){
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
        f.vessel(0,0,0,w,w*.85,[[-.16,.72],[.19,1,0x557440],[.46*size,.61,0x839d55],[.52*size,0,0xa3af64]],5)
      } else {
        const col=snow?0x8ea7ab:autumn?0xbd8a39:wave>0?0xaeb76c:0x6f8c47
        for(let n=-1;n<=1;n++)tri(f.at(n*.1-.047,-.07,0),f.at(n*.1+.047,-.07,0),f.at(n*.21,.31*size,n*.1),col)
        if(!snow&&j%6===0)f.vessel(0,.24*size,0,.09,.09,[[-.065,0],[.015,1,0xffd87e],[.07,0,i===4?0xffb6b0:0xfff3ce]],4)
      }
    }
    const geometry=new T.BufferGeometry()
    geometry.setAttribute('position',new T.Float32BufferAttribute(xyz,3))
    geometry.setAttribute('color',new T.Float32BufferAttribute(colors,3))
    const border=new Uint8Array(xyz.length/3*2).fill(128)
    for(const [first,eave] of borders) {
      const lo=eave?128:0, hi=eave?128:255
      border.set([0,lo,255,lo,255,hi,0,lo,255,hi,0,hi],first*2)
    }
    geometry.setAttribute('border',new T.BufferAttribute(border,2,true))
    const flex=new Float32Array(xyz.length/3)
    const mask = new T.BufferAttribute(new Uint8Array(flex.length),1).setUsage(T.DynamicDrawUsage)
    geometry.setAttribute('hiddenCrown',mask)
    scene.userData.groves.push([grove.trees,mask])
    flex.set(grove.flex,grove.start)
    geometry.setAttribute('flex',new T.BufferAttribute(flex,1))
    geometry.computeVertexNormals()
    geometry.setAttribute('canopy',new T.BufferAttribute(new Uint8Array(flex.length),1))
    shadeLobes(geometry,grove.lobes)
    for(const tree of grove.trees){
      finishes.push([tree.first,tree.end,6,tree.y])
      contact(scene,tree.x,tree.z,tree.girth)
    }
    markSurfaces(geometry,finishes)
    const mesh=new T.Mesh(geometry,material)
    mesh.userData.grove = grove.trees
    mesh.userData.leafLight = true
    mesh.userData.pathVertices = pathVertices
    mesh.name='찻길 '+i
    mesh.castShadow=mesh.receiveShadow=true
    mesh.userData.plots=plots.filter(p=>p.r>2)
    if(details) mesh.add(details)
    scene.add(mesh)
  })
}
