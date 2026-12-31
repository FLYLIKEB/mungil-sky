import { contour } from './contour.js'
import * as T from 'three'

const { sin, cos, PI, abs, max, min } = Math
const cream = 0xffefd7, ginger = 0xe8994c, chestnut = 0x725143, pink = 0xe9917c
const sable = 0xd98b48, biscuit = 0xffe7c3, ink = 0x2e211f
const material = contour(new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide }))
const cache = new Map()

// Dimensions are taken from the standing side views. Convert the drawing
// coordinates to metres here so all joint pivots live in world units.
export function createDomestic(dog) {
  const unit = dog ? .00215 : .00183
  const name = dog ? '강아지' : '고양이'
  const root = new T.Group()
  root.name = name
  function joint(parent, x, y, z) {
    const node = new T.Group()
    node.position.set(x*unit, y*unit, z*unit)
    parent.add(node)
    return node
  }

  // One indexed surface batch per joint, including all the painted markings.
  function sculpt(parent, part, draw) {
    const key = name + ' · ' + part
    if (!cache.has(key)) {
      const xyz = [], colors = [], indices = [], color = new T.Color()
      function surface(n, m, sample, reverse = false) {
        const start = xyz.length/3
        for (let j=0;j<=m;j++) for (let i=0;i<n;i++) {
          const [x,y,z,c] = sample(i*2*PI/n,j/m)
          xyz.push(x*unit, y*unit, z*unit)
          color.setHex(c)
          colors.push(color.r,color.g,color.b)
          if (!j) continue
          const a = start + (j-1)*n+i, b = start + (j-1)*n+(i+1)%n
          if (reverse) indices.push(a,a+n,b,b,a+n,b+n)
          else indices.push(a,b,a+n,b,b+n,a+n)
        }
      }
      // Each elliptical slice has an independent centre and two radii.
      function loft(rows, paint, n=24, steps=3, spine=false) {
        surface(n, (rows.length-1)*steps, (a,u) => {
          const f = u*(rows.length-1), i = min(rows.length-2,Math.floor(f)), v = f-i
          const [axis,w,h,mid,side=0] = rows[i].map((b,k) => {
            const a = rows[max(0,i-1)][k], c = rows[i+1][k], d = rows[min(rows.length-1,i+2)][k]
            return b + .5*v*(c-a+v*(2*a-5*b+4*c-d+v*(3*(b-c)+d-a)))
          })
          const x = side+w*sin(a), y = spine ? mid+h*cos(a) : axis, z = spine ? axis : mid+h*cos(a)
          return [x,y,z,typeof paint === 'function' ? paint(x,y,z) : paint]
        },spine)
      }
      function oval(c,x,y,z,w,h,d,turn=0,roll=0,n=14) {
        surface(n,Math.ceil(n*.65),(a,u)=>{
          const lat = PI*(u-.5), vx = w*sin(a)*cos(lat), vy = h*sin(lat), vz = d*cos(a)*cos(lat)
          const rx = vx*cos(roll)-vy*sin(roll)
          return [x+rx*cos(turn)+vz*sin(turn),y+vx*sin(roll)+vy*cos(roll),z+vz*cos(turn)-rx*sin(turn),c]
        })
      }
      function strand(points,radius,paint,n=8) {
        const curve = new T.CatmullRomCurve3(points.map(p=>new T.Vector3(...p)))
        const steps = points.length*4
        const { normals, binormals } = curve.computeFrenetFrames(steps,false)
        surface(n,steps,(a,u)=>{
          const i = Math.round(u*steps), r = typeof radius === 'function' ? radius(u) : radius
          const p = curve.getPointAt(u).addScaledVector(normals[i],r*cos(a)).addScaledVector(binormals[i],r*sin(a))
          return [p.x,p.y,p.z,typeof paint === 'function' ? paint(u,p) : paint]
        })
      }
      draw({loft,oval,strand})
      const g = new T.BufferGeometry()
      g.setAttribute('position',new T.Float32BufferAttribute(xyz,3))
      g.setAttribute('color',new T.Float32BufferAttribute(colors,3))
      g.setIndex(indices)
      g.computeVertexNormals()
      cache.set(key,g)
    }
    const mesh = new T.Mesh(cache.get(key),material)
    mesh.name = key
    mesh.castShadow = mesh.receiveShadow = true
    parent.add(mesh)
    return mesh
  }
  const body = joint(root,0,166,0)
  const head = joint(body,0,116,140)
  const ears = [], legs = []
  sculpt(body,'등과 가슴',({loft})=>{
    loft([
      [-130,1,1, -6],[-120,32,36,-6],[-99,48,53,-3],[-70,55,60,0],
      [-38,54,58,3],[5,52,61,0],[49,56,67,-2],[81,58,68,1],
      [104,50,61,10],[119,39,46,21],[127,26,32,28],[132,1,1,31],
    ],(x,y,z)=>{
      if (dog) return y < -42 + .72*max(0,z-44) - .3*abs(x) || z>128+.45*abs(x) ? biscuit : sable
      if (z>93+.3*abs(x) || y < -42+.13*z) return cream
      if (((z-70-.37*y)/31)**2+((y-37)/47)**2 < 1 ||
          ((z+16-.42*y)/39)**2+((y-15)/59)**2 < 1 || (y>28+.18*z && z<1)) return chestnut
      return ginger
    },60,8,true)
    loft([[-54,1,1,93],[-44,33,37,93],[-16,51,56,97],[18,55,62,101],[47,54,61,105],[72,52,56,113],[101,46,46,128],[130,36,32,139],[142,1,1,140]],
      (x,y,z)=>dog ? (z>98+.41*abs(x)+.32*(y-48) ? biscuit : sable) : z<84+.22*y-.11*abs(x) && y>4 ? chestnut : cream,48,5)
  })
  sculpt(head,'얼굴',({loft,oval,strand})=>{
    loft([[-50,1,1,7],[-45,28,30,7],[-36,46,44,5],[-24,58,52,1],[-11,65,57,0],
      [2,62,56,-1],[20,55,50,-3],[35,42,40,-4],[46,24,25,-5],[50,1,1,-5]],
      (x,y,z)=>{
        if (dog) return y < -9 + .23*abs(x) - .64*max(0,22-z) ? biscuit : sable
        if (y < -11-.13*abs(x) || (z>24 && abs(x+3) < 13-.4*y)) return cream
        if (x < -14+.22*y && (y>12+.2*x || z<17) || x>46-.37*y && (y>24-.19*x || z<10)) return chestnut
        return ginger
      },88,8)
    // The dog's longer bridge and the cat's paired whisker pads have
    // different profiles, even in silhouette.
    const tip = dog ? 82 : 68
    loft([[29,35,25,-18],[45,33,22,-18],[55,27,18,-18],[tip-7,18,13,-18],[tip,9,8,-16],[tip+2,1,1,-16]],
      dog?biscuit:cream,28,3,true)
    for (const s of [-1,1]) {
      oval(dog?biscuit:cream,s*10,-21,tip-9,14,10,11,s*.18)
      if (dog) oval(biscuit,s*20,17,47,8.5,6.3,3.2,s*.36,s*.55)
      else {
        oval(0xffc978,s*20,18,47,3,6,2,s*.36,s*.35)
        for(let i=0;i<3;i++) strand([[s*15,-20-i*2,62],[s*37,-18-i*4,65],[s*(69-i*4),-14-i*9,62]],u=>.69*(1-u)+.09,cream,4)
      }
      strand([[0,-25,tip+1],[s*9,-29,tip-1],[s*18,-28,tip-4],[s*25,-24,tip-12]],u=>1.25-.66*u,dog?0x634839:0xab6a60)
    }
    const nose = dog ? ink : 0xde816e
    loft([[-20,1,1,tip],[-17,dog?7:4,4,tip],[-12,dog?11:8,5,tip],[-9,dog?10:7,4,tip],[-8,1,1,tip]],nose,18)
    oval(dog?0x705450:0xffb6a4,0,-10,tip+4,4,.9,.7)
    strand([[0,-18,tip+2],[0,-22,tip+2],[0,-25,tip+1]],1,dog?ink:0x995850)
  })
  const eyes = joint(head,0,1,0)
  sculpt(eyes,'눈',({oval,strand})=>{
    for(const s of [-1,1]){
      const r=dog?9:11, x=dog?24:26
      function layer(c,depth,w,h,dx=0,dy=0){
        oval(c,s*(x+depth*.44)+dx,dy,50+depth*.9-s*dx*.44,w,h,2.8,s*.45,s*.09,20)
      }
      layer(ink,0,r+1.8,r+.4)
      layer(dog?0x705039:0xe7ab42,1.1,r-.9,r-.8,0,-.65)
      layer(0x241a19,2.2,r*.59,r*.79,0,.95)
      layer(0xfff9e7,4.8,1.85,2.05,-2.7,3.8)
      strand([[s*(x-10),2,54],[s*x, r+.1,50],[s*(x+9),r*.6,46],[s*(x+15),r*.36,41]],u=>1.8-u,ink)
    }
  })
  for (const s of [-1,1]) {
    const ear = joint(head,s*36,27,-7)
    ears.push(ear)
    sculpt(ear,'귀'+s,({loft})=>{
      const rows = [[-12,19,16,0,0],[1,23,15,0,0],[14,19,12,-1,s*4],
        [28,13,8,-2,s*9],[41,6,4,-3,s*14],[44,1,1,-3,s*15]]
      loft(rows,dog?sable:chestnut)
      loft(rows.map(([y,w,h,z,x])=>[y*.84,w*.73,h*.48,z+h*.81,x]),dog?0xfab679:pink)
      loft(rows.map(([y,w,h,z,x])=>[y*.61,w*.48,h*.34,z+h*1.03,x*.9]),dog?0xb76543:0xc97060)
    })
  }
  for(const front of [true,false]) for (const s of [-1,1]) {
    const hip = joint(body,s*33,-4,front?78:-82)
    const knee = joint(hip,0,-88,front?2:-21)
    legs.push(hip)
    sculpt(hip,'다리'+(front?'앞':'뒤')+s,({loft})=>{
      const rows = front ? [[-99,12,12,3],[-82,16,18,2],[-52,19,23,1],[-21,24,30,1],[8,25,31,0],[30,16,23,0],[41,1,1,0]]
        : [[-97,13,15,-21],[-82,17,19,-17],[-64,20,26,-4],[-44,23,38,5],[-15,26,43,1],[11,24,39,0],[33,16,27,0],[43,1,1,0]]
      loft(rows,(x,y,z)=>{
        if (dog) return y < -69+.67*abs(z)+.9*(16-s*x) ? biscuit : sable
        if (front) return s>0 && ((y+15)/25)**2+((z+7)/19)**2<1 && x>8 ? chestnut : cream
        return y < -45+.014*(z-6)**2 || s*x<0 ? cream : y>19+.3*z ? chestnut : ginger
      },26)
    })
    sculpt(knee,'발'+(front?'앞':'뒤'),({loft,oval})=>{
      const c=dog?biscuit:cream
      loft([[-69,12,14,6],[-60,14,14,5],[-34,13,13,1],[-7,15,16,0],[6,14,14,1],[14,1,1,2]],c)
      oval(c,0,-63,11,16,10.5,18)
      for(let i=-1;i<=1;i++) oval(c,i*8,-66,22-abs(i)*2,7.6,8,10)
    })
  }
  const tail = joint(body,0,14,-105)
  sculpt(tail,'꼬리',({strand})=>{
    if (dog) {
      strand([[0,0,0],[0,18,-21],[2,48,-32],[4,72,-19],[5,79,7],[7,68,27],[10,48,21],[14,44,7]],
        u=>(17+13*sin(PI*u))*min(1,Math.sqrt((1-u)*8)),(u,p)=>p.y>56 || p.z < -32 || u>.73 ? biscuit : 0xe6994f,24)
    } else {
      strand([[0,0,0],[0,-15,-27],[1,-36,-61],[3,-49,-99],[10,-50,-137],[20,-34,-174],[30,-8,-193],[34,7,-198]],
        u=>(20-3*u)*min(1,Math.sqrt((1-u)*9)),u=>u>.83?cream:u>.64?chestnut:u>.46?ginger:chestnut,18)
    }
  })
  let phase=0, last=0
  function animate(t,speed=0,kind='',weight=0) {
    const dt = min(.1,max(0,t-last))
    last=t
    const gait = min(1,speed*2), play = kind==='play'?weight:0, stroke=kind==='stroke'?weight:0, greet=kind==='greet'?weight:0
    phase += dt*min(21,5+speed*(dog?6:8))
    const bounce=max(0,sin(t*5.8))*play, bow=dog?play*max(0,-sin(t*5.8)):0
    body.position.y=unit*(166+1.3*sin(t*3)+gait*(dog?7:4)*sin(phase)**2+ (dog?47:12)*bounce-16*bow)
    body.rotation.x=.16*bow-.12*bounce
    body.rotation.y=(dog?.045:.065)*gait*sin(phase)
    head.rotation.set(.038*sin(t*2.4)+greet*.18-.19*stroke-.14*bounce,.095*sin(t*1.8)+.2*stroke*sin(t*4),greet*(dog?.29:-.16)+stroke*.19+.028*sin(t*2))
    eyes.scale.y=max(.055,1-max(0,1-abs((t+1)%4.8-2.4)*9)-stroke*.92)
    tail.rotation.y=dog?(.17+.58*greet+.5*play+.35*stroke+.2*gait)*sin(t*10):.31*sin(t*2.5)+.23*stroke
    tail.rotation.x=dog?.07*sin(t*7):.12*sin(t*2)+.65*greet+.31*stroke+.22*play
    ears.forEach((ear,i)=>{
      ear.rotation.x=-.04-.25*stroke-.18*max(0,sin(t*3+i))**18+.09*gait*cos(phase)
      ear.rotation.z=(i?1:-1)*(.04+.21*stroke+.07*greet)
    })
    legs.forEach((leg,i)=>{
      const a=phase+(i%2?PI:0)+(i>=2?(dog?PI:PI*.65):0)
      const lift = max(0,cos(a))*gait
      const reach = i===1&&!dog?1.17*bounce:0
      leg.rotation.x = -.53*gait*sin(a)-.21*lift-reach+(i<2?-.24:.36)*bounce-.28*bow
      leg.children[0].rotation.x=.49*lift+.48*reach
      // Compensate for the shortening of a swinging limb on its stance beat.
      const a1 = leg.rotation.x, a2 = a1+leg.children[0].rotation.x
      const base = 88*cos(a1)+(i<2?2:-21)*sin(a1)+66*cos(a2)+22*sin(a2)
      const planted = (base-154)*gait-gait*(dog?7:4)*sin(phase)**2
      leg.position.y=unit*(-4+planted+17*lift+(i<2?29:-3)*bow)
    })
  }
  animate(0)
  return {root,head,body,tail,ears,legs,animate}
}
