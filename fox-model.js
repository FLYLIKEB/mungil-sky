import { contour } from './contour.js'
import * as THREE from 'three'

// Dimensions follow the standing profile. The local units below are 2 mm,
// with the sole at 0, the nose facing +Z and the ear tips at about 455.
const ginger = 0xdf8037, gold = 0xf29a49, cream = 0xffe4b9
const umber = 0x553723, shadow = 0x402b22, coal = 0x271a14
const material = contour(new THREE.MeshLambertMaterial({vertexColors:true,side:THREE.DoubleSide}))
const cache = new Map()
const {sin,cos,PI} = Math
const mix = (a,b,t) => a+(b-a)*t
const limit = x => Math.max(0,Math.min(1,x))

// A single smooth, vertex-painted mesh per articulated joint. Index wrapping
// keeps the normals continuous along the back of each cross-section.
function sculpt(name, parent, origin, build) {
  if (!cache.has(name)) {
    const xyz=[], rgb=[], indices=[], paint = new THREE.Color()
    function surface(n,m,sample,closed=true,reverse=false) {
      const start = xyz.length/3, stride = closed ? n : n+1
      for(let j=0;j<=m;j++) for(let i=0;i<stride;i++) {
        const [x,y,z,c,light=1] = sample(i/n,j/m)
        xyz.push(x-origin[0],y-origin[1],z-origin[2])
        paint.setHex(c).multiplyScalar(light)
        rgb.push(paint.r,paint.g,paint.b)
        if(j===m || (!closed && i===n)) continue
        const a=start+j*stride+i, b=start+j*stride+(i+1)%stride
        if(reverse) indices.push(a,a+stride,b,b,a+stride,b+stride)
        else indices.push(a,b,a+stride,b,b+stride,a+stride)
      }
    }
    // Each ring is [height, width radius, forward centre, depth radius, horizontal centre].
    function loft(rows,c,n=20,modify=null) {
      surface(n,rows.length-1,(u,v)=>{
        const row = Math.round(v*(rows.length-1))
        const [y,w,z,d,x=0] = rows[row], angle = u*2*PI
        const pt = [x+w*sin(angle),y,z+d*cos(angle),c,1]
        if (modify) modify(pt,angle,row)
        return pt
      })
    }
    function oval(x,y,z,w,h,d,c,lean=0) {
      surface(14,9,(u,v)=>{
        const a = u*2*PI, b = PI*(v-.5)
        return [x+w*sin(a)*cos(b)+lean*sin(b),y+h*sin(b),z+d*cos(a)*cos(b),c]
      })
    }
    // Feathered coat: a shallow folded ribbon lies tangent to the pelt.
    function lock(from,to,width,depth,color,bend=0) {
      const start = new THREE.Vector3(...from), end = new THREE.Vector3(...to)
      const axis = end.clone().sub(start).normalize()
      const normal = new THREE.Vector3(0,0,1)
      if (name==='몸' && color===ginger) normal.set(Math.sign(to[0]),.55,-.35)
      if (name==='얼굴' && to[2]<130) normal.set(Math.sign(to[0]),.15,-1)
      const side = normal.cross(axis).normalize()
      const front = axis.clone().cross(side)
      surface(4,5,(u,v)=>{
        const a=2*u-1, r=(1-v)**.8
        const point=start.clone().lerp(end,v).addScaledVector(side,width*r*a)
          .addScaledVector(front,(1-a*a)*r*depth*.19+bend*sin(v*PI)*.43)
        return [point.x,point.y,point.z,color,.96+.06*v]
      },false,true)
    }
    build({surface,loft,oval,lock})
    const geometry = new THREE.BufferGeometry()
    geometry.setAttribute('position',new THREE.Float32BufferAttribute(xyz,3))
    geometry.setAttribute('color',new THREE.Float32BufferAttribute(rgb,3))
    geometry.setIndex(indices)
    geometry.computeVertexNormals()
    geometry.computeBoundingSphere()
    cache.set(name,geometry)
  }
  const mesh = new THREE.Mesh(cache.get(name),material)
  mesh.name='붉은여우 · '+name
  mesh.scale.setScalar(.002)
  mesh.castShadow=mesh.receiveShadow=true
  parent.add(mesh)
}

function torso({loft,lock,surface}) {
  // Continuous haunch, tucked flank, shoulder and lower chest.
  const rows=[[-137,215,1,1],[-127,218,39,48],[-106,218,60,75],[-76,216,68,88],
    [-43,216,66,83],[-12,213,65,77],[27,208,66,76],[65,207,69,81],[96,209,71,87],
    [122,214,68,86],[146,219,54,72],[164,226,34,53],[178,237,1,1]]
  surface(36,rows.length-1,(u,v)=>{
    const [z,y,w,h]=rows[Math.round(v*(rows.length-1))], a=2*PI*u
    return [w*sin(a),y+h*cos(a),z,cos(a)<-.59+.035*sin(41*v) ? cream : ginger,.86+.15*cos(a)]
  },true,true)
  loft([[144,2,111,2],[167,41,112,44],[205,63,112,63],[244,73,111,80],
    [273,76,115,88],[309,65,132,66],[344,47,144,46],[362,1,148,1]],ginger,32,
    (p,a,i)=>{if(cos(a)>.57 && i<6) p[3]=cream})
  loft([[147,1,139,2],[174,33,151,27],[214,53,154,38],[256,56,167,40],
    [295,50,172,33],[329,28,167,22],[338,1,163,1]],cream,24)
  for(const s of [-1,1]){
    for(const [x,y,z,dx,dy,dz] of [[42,287,165,67,259,177],[41,268,166,69,229,170],
      [37,247,161,61,203,168],[29,221,163,46,178,165],[11,225,175,17,169,181],
      [13,265,189,27,226,198],[23,284,191,40,253,203]]) {
      lock([s*x,y,z],[s*dx,dy,dz],16,12,cream,3)
    }
    for(const [x,y,z,dx,dy,dz] of [[49,301,116,76,279,89],[46,294,97,72,265,57],
      [37,298,78,53,281,24],[58,281,135,83,241,107],[55,255,132,78,219,124],
      [36,307,83,45,298,46]]) {
      lock([s*x,y,z],[s*dx,dy,dz],21,15,ginger,3)
    }
  }
  lock([0,238,187],[1,197,191],17,12,cream)
}

function face({surface,oval,loft,lock}) {
  // Interpolate the forehead, cheekbones, whisker pads and slim nasal bridge.
  // Eye rims and mouth are sampled on this same surface, not floating planes.
  const profile = [
    [283,2,193,193,0],[287,25,159,214,25],[294,46,137,220,45],
    [301,65,115,221,52],[311,75,102,224,54],[319,78,96,227,53],
    [323,77,94,228,50],[328,75,92,229,36],[335,73,92,230,15],
    [343,69,94,229,5],[354,62,98,225,2],[367,54,107,215,1],
    [380,40,120,200,0],[390,22,137,188,0],[394,1,160,161,0]]
  function section(y) {
    let i=1
    while(i<profile.length-1 && profile[i][0]<y)i++
    const a=profile[i-1], b=profile[i]
    return a.map((v,k)=>mix(v,b[k],limit((y-a[0])/(b[0]-a[0]))))
  }
  function depth(x,y) {
    const [,w,back,front,nose]=section(y), f=Math.sqrt(Math.max(0,1-(x/w)**2))
    return (back+front)/2+(front-back)*f/2+nose*Math.exp(-((x/27)**2))*f
  }
  surface(64,48,(u,v)=>{
    const y=mix(283,394,v), [,w,back,front]=section(y), a=2*PI*u, x=w*sin(a)
    const z=cos(a)>0 ? depth(x,y) : (back+front)/2+(front-back)*cos(a)/2
    const white = y<313+Math.min(10,Math.abs(x)*.23)+1.4*sin(17*a) && cos(a)>-.24
    return [x,y,z,white ? cream : ginger,.95+.07*v]
  })
  for (const s of [-1,1]) {
    for (const [x,y,z,dx,dy,dz,c] of [[44,353,149,78,336,139,ginger],[50,340,157,88,319,145,ginger],
      [51,329,171,90,310,164,ginger],[49,315,177,83,300,153,cream],
      [40,308,178,68,295,159,cream],[45,347,125,76,326,94,ginger],
      [42,335,120,70,302,87,ginger],[36,319,116,56,287,94,ginger]]) {
      lock([s*x,y,z],[s*dx,dy,dz],17,23,c,2)
    }
    // Raised outer canthus, brown iris and warm reflected skylight.
    function eye(u,v) {
      const x=s*mix(17,45,u), edge=Math.sin(PI*u)**.76
      const y=336+9*u+edge*mix(-7.2,9.2,v)
      return [x,y,depth(x,y)+1.3+edge*sin(PI*v)*2,coal]
    }
    surface(24,8,eye,false,s<0)
    function disk(cx,cy,w,h,offset,color) {
      surface(20,5,(u,v)=>{
        const a=u*2*PI, x=s*(cx+cos(a)*w*v), y=cy+sin(a)*h*v
        return [x,y,depth(x,y)+offset+.45*(1-v*v),color]
      },true,s>0)
    }
    disk(30.3,341,7.6,7.4,3.6,0x9c612a)
    disk(30,341.7,5.6,6.8,4.2,coal)
    disk(27.4,344.5,2,2.16,4.85,0xfff7da)
    disk(33.1,338.5,.91,.91,4.85,0xffdb95)
    surface(12,3,(u,v)=>{
      const x=s*(20+u*11),y=354+u*10+sin(u*PI)*mix(-4,4,v)
      return [x,y,depth(x,y)+.95,0xffbf72]
    },false,s<0)
    surface(26,2,(u,v)=>{
      const x=s*u*34, y=300+u*4+2.3*u**3-2.6*sin(PI*u)+(v-.5)*1.5*(1-.72*u)
      return [x,y,depth(x,y)+.84,0x714735]
    },false,s<0)
  }
  loft([[306,1,277,1],[310,6,279,6],[315,10,279,8],[321,11,278,8],
    [325,8,278,5],[326,1,277,1]],shadow,20)
  for(const s of [-1,1])oval(6*s,317,285,2.8,1.7,1.1,coal)
  oval(-2,323,284,3.5,1,1.2,0xb18b62)
  surface(2,10,(u,v)=>{
    const y=300+10*v
    return [(u-.5)*1.4,y,depth(0,y)+1,shadow]
  },false)
  lock([-8,380,162],[3,400,163],11,10,gold)
  lock([7,381,153],[18,396,142],12,10,ginger)
}

function earShape(s,{loft,lock}) {
  const x=46*s
  loft([[353,14,145,10,x],[365,32,145,20,x],[384,34,143,21,x],
    [399,30,143,18,x+3*s],[418,23,144,13,x+6*s],[440,13,146,8,x+10*s],
    [456,4,149,3,x+13*s],[458,1,149,1,x+14*s]],umber,24,
    (pt,a,i)=>{if(i<2 || (i===2 && cos(a)<.45))pt[3]=ginger})
  loft([[365,1,163,1,x],[371,19,160,8,x],[383,25,159,10,x],
    [400,20,157,9,x+4*s],[418,14,155,6,x+7*s],[441,1,152,1,x+12*s]],0xe7b984,20)
  for(const [a,b,c,d] of [[-12,368,2,410],[-3,373,13,398],[3,368,20,386],[-13,374,-8,424]])
    lock([x+s*a,b,164],[x+s*c,d,168],8,6,cream)
}

function brush({surface}) {
  // The feathered stripe and small tufts share the tail surface so the coat
  // stays continuous in rear views, even when the brush swings to one side.
  const rows=[[-91,239,5,6],[-122,221,40,49],[-149,201,53,63],[-177,175,67,80],
    [-205,151,77,86],[-232,134,80,85],[-251,125,79,82],[-254,123,78,81],
    [-284,107,70,73],[-315,92,56,60],[-342,72,38,43],[-356,54,20,24],[-364,31,1,1]]
  surface(64,rows.length-1,(u,v)=>{
    const i=Math.round(v*(rows.length-1)), [z,y,w,h]=rows[i], a=2*PI*u
    const fringe = i===6 || i===7 ? 13*sin(11*a)+5*sin(17*a)+8*cos(a) : 0
    const tuft = i>2 && i<11 ? 3.5*Math.max(0,sin(13*a+i*1.3))**5 : 0
    return [(w+tuft)*sin(a),y+(h+tuft)*cos(a)+fringe*.45,z+fringe-tuft,i>=7 ? cream : ginger,.86+.14*cos(a)]
  })
}

function paw(s,rear,{loft,oval}) {
  const x=s*(rear ? 46 : 41), z=rear ? -85 : 102
  const rows=rear ?
    [[18,14,-10,13],[32,15,-14,14],[71,14,-19,14],[89,16,-17,17],[100,18,-12,20],
      [103,19,-10,21],[125,28,1,32],[153,38,13,45],[189,44,11,56],[224,44,4,53],[252,32,1,38],[269,1,0,1]] :
    [[18,14,7,14],[40,15,1,14],[74,15,0,15],[91,17,-1,17],[104,18,0,18],
      [107,19,0,19],[133,25,1,26],[157,29,0,31],[192,35,1,40],[223,32,0,36],[247,1,0,1]]
  loft(rows.map(([y,w,d,h])=>[y,w,z+d,h,x]),ginger,24,(p,a,i)=>{
    if(i<5)p[3]=umber
    if(i===4||i===5)p[1]+=6*sin(7*a)+3*cos(10*a)
    p[4]=.87+.13*cos(a)
  })
  const foot=z+(rear ? -4 : 14)
  oval(x,14,foot,18,15,24,umber)
  for(const toe of [-1,0,1])oval(x+toe*11,10,foot+15-Math.abs(toe)*3,8.1,10.6,14,shadow)
}

export function createFox(root,body,head,tail,ears,legs,joint) {
  head.position.set(0,.67,.33)
  tail.position.set(0,.454,-.208)
  sculpt('몸',body,[0,0,0],torso)
  sculpt('얼굴',head,[0,335,165],face)
  sculpt('꼬리',tail,[0,227,-104],brush)
  for(const s of [-1,1]) {
    const ear=joint(head,s*.092,.068,-.04)
    ears.push(ear)
    sculpt('귀'+s,ear,[46*s,369,145],g=>earShape(s,g))
    for(const rear of [false,true]) {
      const origin=[s*(rear ? 46 : 41),202,rear ? -85 : 102]
      const leg=joint(body,origin[0]*.002,.404,origin[2]*.002)
      legs.push(leg)
      sculpt((rear ? '뒷발' : '앞발')+s,leg,origin,g=>paw(s,rear,g))
    }
  }
  root.name='붉은여우'
}
