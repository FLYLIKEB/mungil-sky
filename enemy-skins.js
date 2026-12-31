import { contour } from './contour.js'
import {forestModel} from './forest-models.js'
import {predatorModel} from './predator-models.js'
import * as T from 'three'

// Profiles run from rump to throat. Dimensions are in metres, facing +Z.
// Each row is [z, height of spine axis, half width, half depth].
const coats = {
  호랑이: [0xe59848, 0xffefcd, 0x70432e, 1, 1, 1],
  표범: [0xe7ba6f, 0xffedc6, 0x845437, .87, .94, .92],
  반달가슴곰: [0x47424a, 0xffe9c1, 0x322e37, 1.34, 1.1, 1.03],
  멧돼지: [0x996d52, 0xe7bc8c, 0x704932, 1.12, .84, .9],
  늑대: [0x8b9ba1, 0xfff1d8, 0x566675, .78, 1, .89],
}
const templates = new Map()
const sides = [-1, 1]
const pi = Math.PI
const clamp = T.MathUtils.clamp
const material = contour(new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide }))
const up = new T.Vector3(0, 1, 0)
function group(parent, name, x = 0, y = 0, z = 0) {
  const g = new T.Group()
  g.name = name
  g.position.set(x, y, z)
  parent.add(g)
  return g
}

// Join all markings, fur tufts and anatomy attached to one bone into one draw.
function sculpt(parent, draw) {
  const positions = [], normals = [], colors = [], indices = []
  const point = new T.Vector3(), normal = new T.Vector3(), tint = new T.Color()
  function append(geo, color) {
    const offset = positions.length / 3
    const { position, normal: n } = geo.attributes
    tint.set(color)
    for (let i = 0; i < position.count; i++) {
      point.fromBufferAttribute(position, i)
      normal.fromBufferAttribute(n, i)
      const shade = .92 + .08 * normal.y
      positions.push(point.x, point.y, point.z)
      normals.push(normal.x, normal.y, normal.z)
      colors.push(tint.r * shade, tint.g * shade, tint.b * shade)
    }
    for (let i = 0; i < (geo.index?.count ?? position.count); i++)
      indices.push(offset + (geo.index ? geo.index.getX(i) : i))
    geo.dispose()
  }
  function oval(c, x, y, z, w, h, d, roll = 0, pitch = 0) {
    const segments = Math.max(w,h,d) > .17 ? 20 : Math.max(w,h,d) > .046 ? 14 : 10
    append(new T.SphereGeometry(1, segments, Math.ceil(segments*.65)).scale(w, h, d).rotateZ(roll).rotateX(pitch).translate(x, y, z), c)
  }
  function taper(c, a, b, r, end = .002) {
    const start = new T.Vector3(...a), v = new T.Vector3(...b).sub(start)
    const middle = start.clone().addScaledVector(v, .5)
    const geo = new T.CylinderGeometry(end, r, v.length(), 8)
    geo.applyQuaternion(new T.Quaternion().setFromUnitVectors(up, v.normalize()))
    append(geo.translate(middle.x, middle.y, middle.z), c)
  }
  // The same continuous surface is used for spines, curved brush marks and limbs.
  function surface(c, rows, cols, fn) {
    const pos = [], idx = []
    for (let i = 0; i <= rows; i++) for (let k = 0; k <= cols; k++) {
      pos.push(...fn(i / rows, k / cols))
      const a = i * (cols + 1) + k, b = a + cols + 1
      if (i < rows && k < cols) idx.push(a, a + 1, b, b, a + 1, b + 1)
    }
    const geo = new T.BufferGeometry()
    geo.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
    geo.setIndex(idx)
    geo.computeVertexNormals()
    append(geo, c)
  }
  draw(oval, taper, surface)
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(positions, 3))
  geo.setAttribute('normal', new T.Float32BufferAttribute(normals, 3))
  geo.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
  geo.setIndex(indices)
  const mesh = new T.Mesh(geo, material)
  mesh.castShadow = mesh.receiveShadow = true
  parent.add(mesh)
}

function model(type) {
  if(type==='늑대'||type==='표범')return predatorModel(type,group,sculpt)
  if(type==='반달가슴곰'||type==='멧돼지')return forestModel(type,group,sculpt)
  const [fur, pale, ink, width, height, length] = coats[type]
  const bear = type === '반달가슴곰', boar = type === '멧돼지', wolf = type === '늑대'
  const cat = !bear && !boar && !wolf, tiger = type === '호랑이'
  const root = new T.Group(), trunk = group(root, 'trunk')
  const back = .811 * height, broad = .32 * width
  const profile = [
    [-.86,.02,.03,.04],[-.78,.02,.69,.23],[-.6,.02,1,.33],[-.39,.01,.95,.32],
    [-.16,.025,bear ? 1.06 : .88, bear || boar ? .39 : .29],
    [.12,.02,1.02,.375],[.4,.04,1.08,.425],[.61,.075,.95,.4],[.76,.1,.78,.31],[.83,.13,.15,.07],
  ]
  const curve = new T.CatmullRomCurve3(profile.map(([z,y,w]) => new T.Vector3(z * length,y,w * broad)))
  const depth = new T.CatmullRomCurve3(profile.map(([z,, ,d]) => new T.Vector3(z * length,d * height,0)))
  function skin(u, angle, rise = 0) {
    const q = curve.getPoint(clamp(u, 0, 1))
    const r = depth.getPoint(clamp(u, 0, 1)).y
    return [(q.z + rise) * Math.sin(angle), q.y + (r + rise) * Math.cos(angle), q.x]
  }
  sculpt(trunk, (oval, taper, surface) => {
    surface(fur, 54, 36, (u,v) => skin(u, (v - .5) * 2 * pi))
    if (cat || wolf) surface(pale, 35, 10, (u,v) => skin(.12 + .73*u, pi + (v-.5)*1.65, .006))
    if (tiger) for (const s of sides) for (let i = 0; i < 7; i++) {
      const z = .13 + i * .113
      const span = 1.05 + .66 * (.5 + .5*Math.sin(8*i+s))
      surface(ink, 20, 3, (u,v) => skin(z + .021*Math.sin(u*6+i) + .047*(v-.5)*(1-u**2), s*span*u, .009))
      if (i%4 === 1) surface(ink, 12, 2, (u,v) => skin(z + .04*u + .024*(v-.5)*(1-u),s*(.45+u),.01))
    }
    if (type === '표범') for (const s of sides) for (let i = 0; i < 7; i++) for (let k = 0; k < 3; k++) {
      const z = .135 + .105*i + .046*(k%2), a = .27 + k*.55 + .19*Math.sin(i*7+k)
      surface(ink, 13, 2, (u,v) => {
        const phi = 2*pi*u + i + 2*k, r = v*(.95 + .14*Math.sin(3*phi))
        return skin(z+.027*r*Math.cos(phi),s*(a+.142*r*Math.sin(phi)),.009)
      })
    }
    if (wolf || boar) {
      surface(ink, 40, 12, (u,v) => skin(.04+.87*u,(v-.5)*(.8+.42*Math.sin(12*u)),.008))
      // Rounded crest following the animal's spine, with a broken watercolour edge.
      for (let i=0;i<7;i++) {
        const u=.46+.055*i
        const [x,y,z]=skin(u,0)
        oval(ink,x,y-.039,z,.076,.05+.024*Math.sin(i*.53),.123,0,.21)
      }
    }
    oval(fur,0,.115,.66*length,.91*broad,.346*height,.34,0,-.47)
    if (bear) for (const s of sides) {
      // A cream crescent wraps around the throat beneath the muzzle.
      surface(pale, 18, 4, (u,v) => {
        const x=.323*u, y=-.124+.232*u*u+.098*(1-u**3)*v
        const z=.66*length+.34*Math.sqrt(Math.max(.01,1-(x/(.91*broad))**2-((y-.115)/(.346*height))**2))
        return [s*x,y,z+.026]
      })
    }
    if (wolf) surface(pale, 22, 18, (u,v)=>{
      const b=.97+1.04*u, a=(v-.5)*1.92*Math.sin(pi*u)**.42
      const x=.91*broad*Math.sin(a), y=.346*height*Math.cos(a)*Math.cos(b+.67)
      const z=.34*Math.cos(a)*Math.sin(b+.67)
      return [x,.115+y*Math.cos(.47)+z*Math.sin(.47),.66*length+z*Math.cos(.47)-y*Math.sin(.47)+.012]
    })
  })
  const head = group(trunk, 'head', 0, boar ? .093 : bear ? .29 : .244, .878*length)
  const jaw = group(head, 'jaw', 0,-.111,.12)
  const eyes = group(head, 'eyes', 0,.037,0)
  const snout = boar ? .443 : wolf ? .379 : bear ? .345 : .313
  const cheek = bear ? .345 : boar ? .28 : wolf ? .255 : .304
  const noseY = boar ? -.068 : -.036
  const muzzle = bear ? 0xd4b38d : boar ? 0xddab7d : pale
  const eyeZ = .241, eyeX = cheek*.49
  sculpt(head, (oval,taper,surface) => {
    oval(fur,0,.021,0,cheek,.279,.286)
    oval(fur,0,.018,.079,.953*cheek,.22,.209)
    oval(muzzle,0,-.078,snout*.685,cat?.153:.145,.109,snout*.422)
    if (wolf || boar) oval(fur,0,-.003,snout*.55,.114,.083,snout*.423,0,.24)
    // Paint the markings on the skull rather than mounting separate solids.
    function brush(x,y,w,h,lean) {
      surface(ink,14,5,(u,v)=>{
        const px=x+lean*u+w*(v-.5)*Math.sin(pi*u)**.62, py=y+h*u
        const z=.286*Math.sqrt(Math.max(0,1-(px/cheek)**2-((py-.021)/.279)**2))
        return [px,py,z+.004]
      })
    }
    if (tiger) brush(0,.166,.037,.122,0)
    for (const s of sides) {
      const ex = s*cheek
      if (wolf || boar) {
        // Broad leaves with soft tips instead of conical ears.
        for (const inner of [false,true]) surface(inner?0xc88f7d:fur,16,16,(u,v)=>{
          const r=(inner?.071:.112)*Math.sqrt(1-u**1.55)*(1-.53*u)
          const a=v*2*pi
          return [ex*(.635+.34*u)+r*Math.sin(a),
            .159+(boar?.164:.257)*u+(inner?.021:0),
            -.031-.048*u+(inner?.049:0)+r*.605*Math.cos(a)]
        })
      } else {
        oval(ink,ex*.749,.22,-.042,.107,.115,.066,-s*.27)
        oval(bear?0xa3766a:0xf2b597,ex*.749,.221,.006,.071,.079,.035,-s*.27)
      }
      // A pale cheek sweeps up to the temple, leaving room for the eyes.
      if (cat || wolf) {
        oval(pale,ex*.603,-.077,.132,.126,.093,.094,s*.32)
        oval(pale,s*.078,-.087,.275,.094,.072,.075)
      }
      oval(bear?0xb79577:boar?0xefca97:pale,s*eyeX,.121,.222,.041,.015,.018,-s*.15)
      if (cat) {
        for(let k=0;k<2;k++) {
          brush(ex*(.71+.058*k),.021+.036*k,.025,.026,ex*.143)
          taper(pale,[s*.111,-.077-.026*k,.321],[s*(.27+.024*k),-.06-.045*k,.344-.021*k],.0024)
          if (tiger && k===0) brush(s*.061,.193,.033,.081,s*.029)
          if (!tiger) brush(s*(.052+.066*k),.196-.025*k,.034,.039,s*.01)
          oval(0x95664b,s*(.085+.026*k),-.078-.014*k,.346-.003*k,.005,.005,.004)
        }
      }
      if (boar) oval(0xffebc4,s*.137,-.108,.319,.028,.044,.033,-s*.54)
    }
    oval(boar ? 0xe39984 : cat ? 0x70443c : 0x382e2d,0,noseY,snout+.026,boar?.106:.061,boar?.07:.041,.036)
    if (boar) for (const s of sides) oval(0x77443b,s*.039,noseY,snout+.058,.014,.024,.008)
    else oval(0xc8a389,-.016,noseY+.018,snout+.058,.013,.005,.003)
  })
  // The eyelids close together, including both reflected points of light.
  sculpt(eyes, oval=>{
    for (const s of sides) {
      const x=s*eyeX
      oval(0x382c2a,x,0,eyeZ,.045,.054,.024)
      oval(0x9a6232,x,-.01,eyeZ+.009,.036,.04,.017)
      oval(0x241f22,x,.003,eyeZ+.018,.032,.039,.014)
      oval(0xfffbe9,x-.012,.019,eyeZ+.031,.012,.013,.005)
      oval(0xffdf9c,x+.013,-.021,eyeZ+.029,.005,.005,.003)
    }
  })
  sculpt(jaw,oval=>{
    oval(0x643d38,0,-.012,.088,.093,.026,snout*.338)
    oval(muzzle,0,-.043,.081,.108,.043,snout*.342)
  })
  for(const s of sides) for(const front of [true,false]) {
    const name = (front?'fore':'hind') + s
    const hip = group(root,name,s*broad*.691,back,(front?.494:-.536)*length)
    const knee = group(hip,'knee',0,-.413*height,0)
    const paw = group(knee,'paw',0,-.445*height,0)
    const girth = (front?.133:.162)*width
    // A tapered muscle and a curved hock tuck into each other as the leg flexes.
    sculpt(hip,(oval,taper,surface)=>{
      surface(fur,18,16,(u,v)=>{
        const a=v*2*pi, r=girth*(.667+.341*Math.sin(pi*u)+.087*Math.sin(2*pi*u))
        return [r*Math.sin(a),(.133-.551*u)*height,1.076*r*Math.cos(a)]
      })
      if (cat) for(let n=0;n<2;n++)
        oval(ink,s*girth*(.98-.089*n),-.125-n*.069,0,.012,.017,tiger?.062:.022,0,.22*s)
    })
    sculpt(knee,(oval,taper,surface)=>{
      oval(fur,0,0,0,girth*.682,.101,girth*.705)
      surface(fur,14,16,(u,v)=>{
        const a=v*2*pi,r=girth*(.673-.18*Math.sin(pi*.81*u))
        return [r*Math.sin(a),-.429*u*height,r*Math.cos(a)-.019*Math.sin(pi*u)]
      })
    })
    sculpt(paw,(oval)=>{
      const c = boar || bear ? ink : pale
      oval(c,0,.062,.041,girth*.744,.077,.132)
      for(const toe of [-1,0,1]) oval(c,toe*girth*.352,.048,.121-Math.abs(toe)*.022,girth*.32,.047,.062)
    })
  }
  let tail = trunk
  const count = bear ? 1 : boar ? 6 : 9
  const step = bear ? .093 : boar ? .069 : .132
  for(let n=0;n<count;n++){
    tail=group(tail,'tail'+n,0,n?0:.091,n?-step:(boar?-.812:-.731)*length)
    const r=wolf?.047+.065*Math.sin(pi*n/count):boar?.016:bear?.068:.054-.0028*n
    sculpt(tail,(oval,taper)=>{
      const c=cat && n%2 || wolf && n>6 ? ink : fur
      taper(c,[0,0,0],[0,0,-step],r,r*.94)
      oval(c,0,0,-step,r*.96,r*.96,r*.96)
    })
  }
  return root
}

export function createAnimal(parent) {
  let root, trunk, head, jaw, eyes, legs, tail, current, lastT = -1, x = 0, z = 0, phase = 0
  // Templates and field-guide animals share their opaque coat. Only this
  // encounter owns the material used during the last steps into the mist.
  const departing = material.clone()
  departing.transparent = true
  let fading = false
  function equip(type) {
    fading = false
    if (root) parent.remove(root)
    if (!templates.has(type)) templates.set(type, model(type))
    root = templates.get(type).clone()
    parent.add(root)
    current = type
    trunk = root.getObjectByName('trunk')
    head = trunk.getObjectByName('head')
    jaw = head.getObjectByName('jaw')
    eyes = head.getObjectByName('eyes')
    legs = root.children.slice(1).map(hip => {
      const knee = hip.getObjectByName('knee')
      return { hip, knee, paw:knee.getObjectByName('paw'), side:Math.sign(hip.position.x), front:hip.position.z>0 }
    })
    tail = []
    for(let i=0, bone; (bone=trunk.getObjectByName('tail'+i)); i++) tail.push(bone)
    lastT = -1
  }
  return (t,p,j,f,y) => {
    if (!(f.hp>0 || f.hit>0 || f.exit>0)) {
      if (root) root.visible=false
      return
    }
    const type=Object.hasOwn(coats,f.type)?f.type:'늑대'
    if (current!==type) equip(type)
    root.visible=true
    const h=coats[type][4], dt=t-lastT
    const facing=f.exit>0 && Number.isFinite(f.exitYaw) ? f.exitYaw : (f.wind>0||f.swing>0)&&Number.isFinite(f.angle)?f.angle:Math.atan2(p.x-f.x,p.z-f.z)
    const dx=f.x-x, dz=f.z-z
    const speed=dt>0&&dt<.2?clamp(Math.hypot(dx,dz)/dt*.49,0,1):0
    const side=dx*Math.cos(facing)-dz*Math.sin(facing), forward=dx*Math.sin(facing)+dz*Math.cos(facing)
    const travel=Math.max(.00001,Math.hypot(side,forward))
    if(dt>0&&dt<.2) phase+=dt*speed*9
    x=f.x; z=f.z; lastT=t
    const recoil=f.style==='rush'&&f.contact>0?(f.contact>.155?0:f.contact/.155):clamp((f.hit||0)/.24,0,1), stun=clamp((f.broken||0)*4,0,1)
    const guard=clamp((f.block||0)*5,0,1)
    const wind=f.wind>0 ? clamp(1.47-f.wind,0,1) : 0
    // The wolf holds its guard for several seconds. Load the planted forepaws
    // just before the bite, keeping the muzzle aimed up at the traveller.
    const brace=type==='늑대' && f.wind>0
      ? T.MathUtils.smoothstep(f.wind,0,.022)*(1-T.MathUtils.smoothstep(f.wind,.032,.11))
      : 0
    const rockBack=.14*brace
    const leap=Math.sin(pi*clamp((f.swing||0)/.35,0,1))
    const slam=f.style==='slam', rush=f.style==='rush'
    const rear=slam?wind*.39:0
    const bob=.012*Math.sin(3*t)+.031*speed*Math.abs(Math.sin(phase))
    const crouch=.09*guard+.192*stun+.125*wind+.086*recoil
    root.position.set(x,y,z)
    root.rotation.y=facing
    const fade = f.exit > 0 && f.exit < .65
    if (fading !== fade) {
      fading = fade
      root.traverse(node => {
        if (node.isMesh) node.material = fade ? departing : material
      })
    }
    if (fade) departing.opacity = T.MathUtils.smoothstep(f.exit,0,.65)
    const surge=leap*(rush?.62:.31)-recoil*.21-wind*.081-rockBack
    trunk.position.set(.025*speed*Math.sin(phase), .811*h+bob-crouch+rear*.51+leap*.12-.086*brace,surge)
    trunk.rotation.set(-rear+.14*wind+.18*stun-.16*recoil+.095*leap+.125*brace,leap*(rush?0:.29),.18*recoil+.065*guard)
    head.rotation.set(.2*wind-.51*brace-.28*leap+.26*stun-.29*recoil+.021*Math.sin(t*2.5),-.38*leap+.066*Math.sin(t*1.65),.23*recoil)
    jaw.rotation.x=.015+wind*.12+leap*.29+.015*Math.sin(t*3)
    const blink = Math.max(0,1-Math.abs((t+coats[type][3])%4.71-2.54)*10)
    eyes.scale.y=Math.max(.08,1-Math.max(blink,.87*recoil,.38*stun))
    head.rotation.z+=.072*Math.sin(t*1.63)*(1-speed)*(1-wind)
    head.position.y=(type==='멧돼지'?.093:type==='반달가슴곰'?.29:.244)+.011*Math.sin(t*2.3)+.014*speed*Math.sin(phase)
    for(const [i,bone] of tail.entries()){
      bone.rotation.y=Math.sin(t*1.85-.41*i)*.122+.069*wind
      bone.rotation.x=type==='멧돼지'?(i===0?-.23:.81):i===0?-.69+wind*.45:i>4?.162:.039
    }
    // Solve a two-link leg to each paw target; fore elbows and rear knees bend opposite ways.
    for(const {hip,knee,paw,side:s,front} of legs){
      const a=phase+(front?0:pi)+(s<0?pi:0)
      const step=Math.sin(a)*speed
      const lift=Math.max(0,Math.cos(a))*speed*.097+(front?rear+.22*leap:0)
      const az=rockBack+step*.169*forward/travel+(front?.19*leap:-.13*leap)
      const ax=step*.108*side/travel+s*.028*guard
      hip.position.y=trunk.position.y+(front?1:-1)*(.51*rear-.072*wind-.065*stun-.056*brace)
      hip.position.z=(front?.494:-.536)*coats[type][5]+surge
      const aLen=.413*h,bLen=.445*h
      const dy=Math.min(aLen+bLen-.01,hip.position.y-lift)
      const d=clamp(Math.hypot(dy,az),.1,aLen+bLen-.001)
      const angle=Math.acos(clamp((d*d-aLen*aLen-bLen*bLen)/(2*aLen*bLen),-1,1))*(front?-1:1)
      hip.rotation.x=Math.atan2(-az,dy)-Math.atan2(bLen*Math.sin(angle),aLen+bLen*Math.cos(angle))
      hip.rotation.z=Math.atan2(ax,dy)
      knee.rotation.x=angle
      paw.rotation.x=-hip.rotation.x-angle
      paw.rotation.z=-hip.rotation.z
    }
  }
}
