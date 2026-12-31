import { finish } from './surfaces.js'
import * as T from 'three'

// Angles face +X, turning towards +Z. Each valley opens away from the
// original harbours, leaving a clear lane under the lily's five wind paths.
// x,z, ridge & spur bearings, lengths, widths, north/south limits, ascent
const plans = [
  [0,0,150,217,46,34,56,48,18,49,8],
  [-5,-42,184,141,48,30,50,45,20,18,7],
  [7,-89,-36,37,55,45,36,36,25,23,4.5],
  [0,-139,-127,-50,50,41,75,50,55,20,10],
  [33,0,49,-40,47,34,45,35,18,48,9],
  [-28,-89,167,230,58,36,67,54,23,22,12],
]
const rad = Math.PI/180
const {sin,cos,atan2,hypot,min,max} = Math
const smooth = (x) => {
  const t = min(1,max(0,x))
  return t*t*(3-2*t)
}
function plan(a) {
  return plans.find(([x,z]) => a.x===x && a.z===z)
}
function lobe(angle, bearing, width) {
  const offset = angle - bearing*rad
  const d = Math.abs(atan2(sin(offset),cos(offset)))/(width*rad)
  return 1-smooth((d-.1)/.9)
}
export function radius(a,angle) {
  const [,,m,s,L,S,w,v,north,south] = plan(a)
  const main = (L-a.r)*lobe(angle,m,w)
  const spur = (S-a.r)*lobe(angle,s,v)
  const fold = 1 + .05*sin(11*angle+m)+.045*cos(7*angle+s)+.025*sin(18*angle)
  const limit = sin(angle)<0 ? -north/sin(angle) : south/(sin(angle)||.001)
  return min(limit+sin(9*angle)*.68,a.r+hypot(main,spur)*fold)
}
export function gap(a,x,z) {
  return hypot(x-a.x,z-a.z)-radius(a,atan2(z-a.z,x-a.x))
}

function point(a,angle,r) {
  return {x:a.x+r*cos(angle),z:a.z+r*sin(angle)}
}
const landmarks = new WeakMap()
function layout(a) {
  if (!landmarks.has(a)) {
    const [,,m,s,,,,,,,ascent] = plan(a)
    const summit = point(a,m*rad,radius(a,m*rad)-5)
    const shelf = point(a,s*rad,radius(a,s*rad)-4.5)
    landmarks.set(a,{summit,shelf,ascent,m:m*rad,s:s*rad})
  }
  return landmarks.get(a)
}
export function height(a,x,z) {
  const d = hypot(x-a.x,z-a.z)-a.r
  if (d<=0) return a.y
  const {summit,shelf,ascent,m,s} = layout(a)
  const h = hypot(x-summit.x,z-summit.z), l = hypot(x-shelf.x,z-shelf.z)
  const length = hypot(summit.x-a.x,summit.z-a.z)-a.r
  const u = ((x-a.x)*cos(m)+(z-a.z)*sin(m)-a.r)/length
  const side = (z-a.z)*cos(m)-(x-a.x)*sin(m)
  const ridge = (1-.6*smooth((side*Math.sign(sin(s-m))-7)/25))*ascent*(.45*smooth(u*2.2)+.55*smooth((u-.42)*1.96))
  const hollow = -1.65*smooth(d/8)*smooth((side*Math.sign(sin(s-m))-4)/10)
  const ripple = .34*sin(.33*x+.14*z)+.22*cos(.46*z-.1*x)
  let level = (ridge+hollow+ripple)*smooth(d/4)
  level += (ascent-level)*(1-smooth((h-3.2)/5))
  level += (-1.5-level)*(1-smooth((l-3.1)/8))
  return a.y+level
}
export function routes(a) {
  const {m,s,summit,shelf} = layout(a)
  const angle = atan2(sin(s-m),cos(s-m))
  const start = point(a,m+angle*.21,a.r*.58)
  function sample(f) {
    const out = [f(0)]
    for(let i=1;i<=80;i++){
      const v = f(i/80), u = out.at(-1)
      const count = Math.ceil(hypot(v.x-u.x,v.z-u.z))
      for(let j=1;j<=count;j++) out.push({x:u.x+(v.x-u.x)*j/count,z:u.z+(v.z-u.z)*j/count})
    }
    return out
  }
  const main = sample(t=>{
    const d = a.r*.58+(hypot(summit.x-a.x,summit.z-a.z)-a.r*.58)*t
    return point(a,m+angle*(.21*(1-t)+.095*sin(3*Math.PI*t)),d)
  })
  const lower = sample(t=>{
    const d = a.r*.58+(hypot(shelf.x-a.x,shelf.z-a.z)-a.r*.58)*t
    const b = s-angle*(.79*(1-t)**3+.065*sin(2*Math.PI*t))
    return point(a,b,min(d,radius(a,b)-1.9))
  })
  const shortcut = sample(t=>{
    const b = m+angle*t
    const d = (1-t)*hypot(summit.x-a.x,summit.z-a.z)+t*hypot(shelf.x-a.x,shelf.z-a.z)
    return point(a,b,min(d,radius(a,b)-2.8))
  })
  main[0] = lower[0] = start
  return [main,lower,shortcut]
}

// Use identical azimuths on the top mesh and on the cliff's first ring.
// Extra rings on long headlands keep the sampled surface close to the feet.
export const sectors = 224
export function addTerrain(scene,islands) {
  for(const a of islands){
    const positions = [], colors = [], indices = []
    const color = new T.Color(), moss = new T.Color(0x648c51)
    const winter = a.x===-28, autumn = a.x===7
    const highland = new T.Color(winter ? 0xecf4ef : 0xc0bd69)
    const valley = new T.Color(winter ? 0x8ca5a1 : 0xce9a48)
    const rings = 36
    for(let i=0;i<sectors;i++){
      const angle = i*Math.PI*2/sectors, edge = radius(a,angle)
      for(let j=0;j<=rings;j++){
        const d = j ? a.r+(edge-a.r)*(j-1)/(rings-1) : 0
        const {x,z} = point(a,angle,d)
        const y = height(a,x,z)
        positions.push(x,y,z)
        const shade = sin(x*.49+cos(z*.21))+cos(z*.84+sin(x*.42))
        color.setHex(0x8da950)
          .lerp(moss,smooth((a.y-y+.3)/2.7))
        if (autumn || winter) color.lerp(valley,smooth((d-a.r)/10))
        color.lerp(highland,winter ? smooth((y-a.y+.6*shade)/5) : smooth((y-a.y)/10))
          .multiplyScalar(1+shade*.071)
        colors.push(color.r,color.g,color.b)
        if(j){
          const u = i*(rings+1)+j, v = (i+1)%sectors*(rings+1)+j
          indices.push(u-1,v,u)
          if(j>1) indices.push(u-1,v-1,v)
        }
      }
    }
    const geo = new T.BufferGeometry()
    geo.setAttribute('position',new T.Float32BufferAttribute(positions,3))
    geo.setAttribute('color',new T.Float32BufferAttribute(colors,3))
    geo.setIndex(indices)
    geo.computeVertexNormals()
    const mesh = new T.Mesh(geo,finish(scene,new T.MeshLambertMaterial({vertexColors:true}),winter?3:autumn?2:1))
    mesh.userData.leafLight = true
    mesh.userData.snow = winter
    mesh.userData.reflectSea = true
    mesh.receiveShadow = mesh.castShadow = true
    scene.add(mesh)
  }
}
