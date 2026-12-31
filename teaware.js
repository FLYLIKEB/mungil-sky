import { contour } from './contour.js'
import * as T from 'three'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'

const tau = Math.PI * 2
const infusion = {
  green: 0xb6b94b,
  white: 0xe8c87c,
  yellow: 0xdba33f,
  oolong: 0xb96823,
  red: 0x9c3b17,
  dark: 0x502215,
  matcha: 0x799a29,
}
const porcelain = 0xfff8e8,
  brass = 0xbd9352,
  cane = 0xd3aa69
const v = (x, y, z) => new T.Vector3(x, y, z)
const ease = (x) => T.MathUtils.smoothstep(x, 0, 1)

function group(parent, x = 0, y = 0, z = 0) {
  const g = new T.Group()
  parent.add(g)
  g.position.set(x, y, z)
  return g
}
function mesh(parent, geo, color, x = 0, y = 0, z = 0) {
  const m = new T.Mesh(geo, contour(new T.MeshStandardMaterial({ color, side: T.DoubleSide, roughness: 0.53 })))
  m.position.set(x, y, z)
  m.castShadow = m.receiveShadow = true
  parent.add(m)
  return m
}
function lentil(g, c, x, y, z, w, h, d) {
  const m = mesh(g, new T.SphereGeometry(1, 14, 8), c, x, y, z)
  m.scale.set(w, h, d)
  return m
}
function tube(g, c, r, pts) {
  return mesh(g, new T.TubeGeometry(new T.CatmullRomCurve3(pts), 14, r, 5, false), c)
}
function wheel(g, c, profile) {
  const geo = new T.LatheGeometry(
    profile.map(([r, y]) => new T.Vector2(r, y)),
    48,
  )
  const m = mesh(g, geo, c)
  if (c === porcelain) m.material.roughness = 0.26
  return m
}
// Fixed details and bamboo tines share one draw per moving piece.
function combine(g) {
  const parts = []
  for (const m of [...g.children]) {
    if (!(m instanceof T.Mesh)) continue
    m.updateMatrix()
    const geom = m.geometry.index ? m.geometry.toNonIndexed() : m.geometry.clone()
    geom.applyMatrix4(m.matrix)
    geom.deleteAttribute('uv')
    const rgb = new Float32Array(geom.attributes.position.count * 3)
    for (let i = 0; i < rgb.length; i += 3) m.material.color.toArray(rgb, i)
    geom.setAttribute('color', new T.BufferAttribute(rgb, 3))
    parts.push(geom)
    g.remove(m)
    m.geometry.dispose()
    m.material.dispose()
  }
  const baked = mesh(g, mergeGeometries(parts), 0xffffff)
  baked.material.vertexColors = true
  return baked
}
function makeGaiwan(root) {
  const base = group(root, 0.542, 0, -0.064),
    saucer = group(base)
  wheel(saucer, porcelain, [
    [0, 0.009],
    [0.104, 0.008],
    [0.205, 0.033],
    [0.252, 0.068],
    [0.249, 0.076],
    [0.184, 0.05],
    [0.105, 0.029],
    [0, 0.028],
  ])
  const bowl = group(base, 0, 0.029, 0)
  root.userData.bowl=bowl
  wheel(bowl, porcelain, [
    [0, 0],
    [0.091, 0],
    [0.091, 0.023],
    [0.11, 0.03],
    [0.148, 0.064],
    [0.173, 0.124],
    [0.19, 0.197],
    [0.218, 0.235],
    [0.223, 0.247],
    [0.216, 0.251],
    [0.193, 0.229],
    [0.178, 0.201],
    [0.155, 0.121],
    [0.127, 0.077],
    [0.08, 0.048],
    [0, 0.047],
  ])
  const lid = group(bowl, 0, 0.222, 0)
  root.userData.lid=lid
  wheel(lid, porcelain, [
    [0, 0.046],
    [0.14, 0.018],
    [0.188, -0.013],
    [0.198, -0.007],
    [0.186, 0.01],
    [0.145, 0.034],
    [0.091, 0.052],
    [0.038, 0.059],
    [0.035, 0.074],
    [0.058, 0.103],
    [0.063, 0.115],
    [0.055, 0.118],
    [0.029, 0.099],
    [0, 0.094],
  ])
  const tea = lentil(bowl, infusion.green, 0, 0.19, 0, 0.173, 0.006, 0.173)
  const leaves = group(bowl)
  for (let i = 0; i < 11; i++) {
    const a = i * 2.4,
      r = 0.035 + (i % 4) * 0.028
    lentil(
      leaves,
      i % 2 ? 0x55642e : 0x474221,
      Math.cos(a) * r,
      0.194,
      Math.sin(a) * r,
      0.012,
      0.004,
      0.034,
    ).rotation.y = a
  }
  combine(leaves)
  const cup = group(root, 0.982, 0.004, 0.202)
  root.userData.cup=cup
  wheel(cup, porcelain, [
    [0, 0],
    [0.058, 0],
    [0.058, 0.015],
    [0.088, 0.034],
    [0.11, 0.072],
    [0.124, 0.137],
    [0.12, 0.145],
    [0.113, 0.142],
    [0.099, 0.077],
    [0.07, 0.044],
    [0, 0.03],
  ])
  const serving = lentil(cup, infusion.green, 0, 0.109, 0, 0.108, 0.006, 0.108)
  // A tapered jet leaves the low lip, then accelerates downward. Reuse its
  // ring buffer so pouring and the last trickle don't allocate meshes per frame.
  const rows = 18, sides = 12
  const jet = new T.BufferGeometry()
  const vertices = new T.BufferAttribute(new Float32Array((rows+1)*sides*3),3)
  const indices = []
  for(let i=0;i<rows;i++)for(let k=0;k<sides;k++){
    const a=i*sides+k,b=i*sides+(k+1)%sides
    indices.push(a,a+sides,b,b,a+sides,b+sides)
  }
  jet.setAttribute('position',vertices)
  jet.setIndex(indices)
  const stream = mesh(root,jet,infusion.green)
  stream.frustumCulled=stream.castShadow=false
  stream.material.roughness=.21
  const start = v(0,0,0), end = v(0,0,0)
  const glint=new T.Color(0xffdfa2)
  const ripples=[0,1].map(()=>{
    const ring=mesh(cup,new T.TorusGeometry(1,.031,5,30),0xffe1a5)
    ring.rotation.x=Math.PI/2
    ring.material.transparent=true
    ring.material.depthWrite=false
    ring.castShadow=false
    return ring
  })
  function runStream(t,clock){
    const a=ease((clock-.435)/.135),b=ease((clock-1.37)/.145)
    stream.visible=a>0&&b<1
    if(stream.visible){
      start.set(.219,.245,0).applyQuaternion(bowl.quaternion).add(bowl.position).add(base.position)
      end.copy(cup.position)
      end.y+=serving.position.y-.001
      for(let i=0;i<=rows;i++){
        const f=b+(1-b)*a*i/rows
        const radius=(.017-.006*f)*(.18+.82*ease((clock-.435)/.10)*(1-ease((clock-1.32)/.24)))*
          (1+.035*Math.sin(39*t-13*f))
        const x=start.x+(end.x-start.x)*f
        const y=start.y+(end.y-start.y)*(.19*f+.81*f*f)
        const z=start.z+(end.z-start.z)*f
        for(let k=0;k<sides;k++){
          const angle=k*tau/sides
          vertices.setXYZ(i*sides+k,x+radius*Math.cos(angle),y,z+radius*Math.sin(angle))
        }
      }
      vertices.needsUpdate=true
      jet.computeVertexNormals()
    }
    ripples.forEach((ring,i)=>{
      ring.visible=clock>.56&&clock<1.71
      if(!ring.visible)return
      const f=((clock-.56)*3.08+i*.5)%1
      ring.position.y=serving.position.y+.006-.003*f
      ring.scale.setScalar(.012+.8*serving.scale.x*f)
      ring.material.opacity=.8*(1-f)*(1-ease((clock-1.47)/.24))
    })
  }
  return (t, j) => {
    const { phase, clock } = j,
      steep = phase === 'steep',
      pour = phase === 'pour',
      sip = phase === 'sip'
    const raise = pour ? ease((clock-.08)/.38) * (1 - ease((clock - 1.48) / .42)) : 0
    const tip = pour ? ease((clock-.21)/.36) * (1 - ease((clock - 1.38) / .33)) : 0
    const fill = pour ? ease((clock-.555)/.96) : sip || j.drink > 0 ? 1 : 0
    bowl.position.set(.004*raise,.029+.487*raise,.247*raise)
    bowl.rotation.z = -(.91+.26*fill)*tip
    const off=steep?1-ease((clock-.8)/.38):0
    lid.rotation.z = steep ? .19*off : .052 * tip
    lid.position.set(
      steep ? .39*off : -.021 * tip,
      0.224 + (steep ? off*(.135+.01*Math.sin(t*2)) : .004*tip),
      0,
    )
    tea.visible = leaves.visible = steep || pour
    leaves.rotation.y = t * 0.36
    tea.scale.y = 0.006
    tea.position.y = 0.19 - 0.105 * fill
    tea.scale.x = tea.scale.z = 0.173 - 0.043 * fill
    leaves.position.y = -0.105 * fill
    const tint = infusion[j.tea] || infusion.green
    for (const m of [tea, serving, stream]) m.material.color.setHex(tint)
    stream.material.color.lerp(glint,.29)
    stream.material.emissive.copy(stream.material.color).multiplyScalar(.22)
    serving.visible=fill>0
    serving.position.y=.035+.087*fill
    serving.scale.x=serving.scale.z=.062+.048*Math.sqrt(fill)
    cup.position.set(.982,.004,.202)
    runStream(t,pour?clock:0)
    cup.rotation.x = 0
  }
}
// The clay and glaze are shared by all hearths. The mesh carries the wheel grooves,
// while a tileable kiln map adds dry slip, glaze fissures and coarse clay by the foot.
let ido
function glazeMap() {
  const width = 512,
    height = 192,
    data = new Uint8Array(width * height * 4)
  let seed = 1254
  const rand = () => (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296
  const cells = 40,
    seeds = Array.from({ length: cells * 19 }, () => [rand() * 0.86 + 0.07, rand() * 0.86 + 0.07])
  const clay = new T.Color(),
    buff = new T.Color(0xc18a5e),
    rice = new T.Color(0xf0d5a6),
    pit = new T.Color(0x704734)
  for (let j = 0; j < height; j++)
    for (let i = 0; i < width; i++) {
      const u = i / width,
        vv = j / height,
        a = u * tau
      const x =
        u * cells + 0.22 * Math.sin(67 * vv + 3 * Math.cos(a * 6)) + 0.05 * Math.cos(114 * vv + a * 16)
      const y = 1 + vv * 15 + 0.27 * Math.sin(a * 9 + vv * 14) + 0.08 * Math.sin(a * 19 + vv * 47)
      let nearest = 4,
        next = 4
      for (let q = -1; q <= 1; q++)
        for (let p = -1; p <= 1; p++) {
          const cx = Math.floor(x) + p,
            cy = Math.floor(y) + q
          const point = seeds[((cx + cells) % cells) + cy * cells]
          if (!point) continue
          const d = (cx + point[0] - x) ** 2 + (cy + point[1] - y) ** 2
          if (d < nearest) {
            next = nearest
            nearest = d
          } else if (d < next) next = d
        }
      const haze =
        Math.sin(a * 4 + vv * 11) + 0.85 * Math.sin(a * 9 - vv * 14) + 0.46 * Math.cos(a * 14 + vv * 31)
      const grit = rand()
      const foot = 1 - ease((vv - 0.16 + 0.03 * haze) / 0.16)
      const line = 1 - ease((Math.sqrt(next) - Math.sqrt(nearest)) / 0.094)
      const bare = ease((haze + 0.18 + grit * 0.24) / 1.8)
      clay.copy(buff).lerp(rice, 0.22 + 0.62 * bare)
      if (foot > 0) clay.lerp(pit, 0.5 * foot).lerp(rice, foot * ease((grit + 0.4 * haze - 0.41) * 1.35))
      clay.multiplyScalar(
        (0.91 + 0.17 * grit + 0.05 * Math.sin(vv * 153)) * (1 - line * (0.24 + foot * 0.52)),
      )
      if (grit > 0.986) clay.multiplyScalar(0.49)
      const k = (j * width + i) * 4
      data[k] = Math.min(255, clay.r * 255)
      data[k + 1] = Math.min(255, clay.g * 255)
      data[k + 2] = Math.min(255, clay.b * 255)
      data[k + 3] = 255
    }
  const tex = new T.DataTexture(data, width, height)
  tex.wrapS = T.RepeatWrapping
  tex.magFilter = T.LinearFilter
  tex.minFilter = T.LinearMipMapLinearFilter
  tex.generateMipmaps = true
  tex.needsUpdate = true
  return tex
}
function idoBowl() {
  if (ido) return ido.clone()
  const section = [
    [0, 0.036],
    [0.057, 0.036],
    [0.063, 0.026],
    [0.065, 0.003],
    [0.087, 0.002],
    [0.093, 0.009],
    [0.09, 0.04],
    [0.097, 0.057],
    [0.115, 0.067],
  ]
  for (let i = 1; i <= 52; i++) {
    const u = i / 52
    section.push([0.115 + 0.177 * u + 0.012 * Math.sin(u * Math.PI), 0.067 + 0.251 * u])
  }
  section.push([0.294, 0.323], [0.292, 0.329], [0.284, 0.331], [0.278, 0.326])
  for (let i = 0; i <= 44; i++) {
    const u = 1 - i / 44
    section.push([0.101 + 0.176 * u + 0.009 * Math.sin(u * Math.PI), 0.117 + 0.201 * u])
  }
  section.push([0.077, 0.108], [0.048, 0.103], [0.033, 0.1], [0, 0.099])
  const geo = new T.LatheGeometry(
    section.map(([r, h]) => new T.Vector2(r, h)),
    112,
  )
  const a = geo.attributes.position,
    uv = geo.attributes.uv
  for (let i = 0; i < a.count; i++) {
    const x = a.getX(i),
      y = a.getY(i),
      z = a.getZ(i),
      u = uv.getX(i),
      angle = u * tau
    const foot = 1 - ease((y - 0.042) / 0.073)
    const ridge = 0.005 * Math.sin(y * 152 + 0.27 * Math.sin(3 * angle)) + 0.003 * Math.cos(y * 246)
    const grain = 0.023 * foot * Math.sin(angle * 31 + y * 156) * Math.cos(angle * 17 - y * 208)
    const f = 1 + ridge + grain + 0.014 * Math.cos(angle * 3) + 0.009 * Math.sin(angle * 5 + y * 12)
    const lip = y * (0.018 * Math.sin(2 * angle) + 0.012 * Math.cos(5 * angle) + 0.017 * Math.sin(angle))
    a.setXYZ(i, x * f + y * 0.042, y + lip, z * f * 0.975)
    uv.setXY(i, u, y / 0.34)
  }
  geo.computeVertexNormals()
  const map = glazeMap()
  ido = new T.Mesh(
    geo,
    new T.MeshStandardMaterial({
      map,
      bumpMap: map,
      bumpScale: 0.0016,
      roughness: 0.73,
      side: T.DoubleSide,
    }),
  )
  contour(ido.material)
  ido.castShadow = ido.receiveShadow = true
  return ido
}
// Match the rise of the tea to the stream, including the lesson's pickup.
function fillLevel(clock, lesson) {
  return lesson ? ease((clock - .65) / .46) : ease((clock - .18) / .6)
}
function makeMatcha(root) {
  const bowl = group(root, 0.602, 0.006, 0.046)
  const ceramic = idoBowl()
  bowl.add(ceramic)
  const powder = group(bowl, .005, .107, 0)
  lentil(powder,0x668226,0,.012,0,.085,.03,.082)
  for(let i=0;i<30;i++){
    const a=i*2.4,r=.082*Math.sqrt(i/30)
    lentil(powder,i%3?0x719524:0x91a839,r*Math.sin(a),.04-.021*i/30,r*Math.cos(a),.012,.005,.009)
  }
  combine(powder)
  // Each spoke intersects the flared interior. As the bowl tips, the liquid
  // stays horizontal and its shallow edge recedes towards the foot.
  const disc=new T.CircleGeometry(1,72)
  const liquid=mesh(bowl,disc,infusion.matcha)
  liquid.material.roughness=.31
  liquid.castShadow=false
  const bubbles=new T.InstancedMesh(new T.SphereGeometry(1,7,4),new T.MeshStandardMaterial({roughness:.48}),240)
  bubbles.frustumCulled=false
  bowl.add(bubbles)
  const bead=new T.Object3D()
  const specks=Array.from({length:bubbles.count},(_,i)=>{
    bubbles.setColorAt(i,new T.Color([0xe2e99b,0xacc854,0xc5d866,0x92b43b][i%4]))
    return {angle:i*2.39996,r:Math.sqrt(((i*157)%241)/241),size:.0026+.0057*Math.sin(i*3.746)**4}
  })
  const top=disc.attributes.position
  function surface(height,angle,strength,wave,motion){
    const slope=-Math.tan(angle)
    const reach=(z)=>Math.min(.276,Math.max(.02,(.101+.9*(height-.117))/(1+.90*slope*z)))
    for(let i=0;i<=72;i++){
      const a=tau*i/72,x=Math.cos(a),z=Math.sin(a),r=reach(z)
      top.setXYZ(i+1,.009+x*r,height-slope*r*z*.973,.973*r*z)
    }
    top.setXYZ(0,.009,height+.004*motion*Math.sin(wave),0)
    top.needsUpdate=true
    disc.computeVertexNormals()
    bubbles.count=Math.round(specks.length*strength)
    for(let i=0;i<bubbles.count;i++){
      const q=specks[i],a=q.angle+.53*strength+.08*motion*Math.sin(wave+q.r*4)
      const z=Math.sin(a),r=reach(z)*q.r*.94
      bead.position.set(.009+Math.cos(a)*r,height-slope*r*z*.973+.001+.004*motion*(1-q.r)*Math.sin(wave),.973*r*z)
      bead.scale.set(q.size,.5*q.size,q.size)
      bead.updateMatrix()
      bubbles.setMatrixAt(i,bead.matrix)
    }
    bubbles.instanceMatrix.needsUpdate=true
  }
  const whisk = group(root)
  Object.assign(root.userData,{whisk,bowl,ceramic})
  wheel(whisk, cane, [
    [0, 0.167],
    [0.031, 0.167],
    [0.034, 0.239],
    [0.03, 0.27],
    [0.033, 0.49],
    [0.029, 0.503],
    [0, 0.503],
  ])
  wheel(whisk, 0x362d28, [
    [0.033, 0.203],
    [0.037, 0.204],
    [0.037, 0.233],
    [0.033, 0.235],
  ])
  for (let i = 0; i < 34; i++) {
    const a = (tau * i) / 34
    const point = (r, y) => v(r * Math.sin(a), y, r * Math.cos(a))
    tube(whisk, i % 2 ? 0xdabc78 : 0xf6d793, 0.0034, [
      point(0.033, 0.202),
      point(0.05, 0.146),
      point(0.091, 0.075),
      point(0.095, 0.02),
      point(0.08, 0.004),
    ])
  }
  for(let i=0;i<24;i++){
    const a=tau*i/24
    const point=(r,y)=>v(r*Math.sin(a),y,r*Math.cos(a))
    tube(whisk,cane,.0022,[point(.031,.186),point(.047,.102),point(.037,.037),point(.012,.012)])
  }
  combine(whisk)
  const scoop = group(root, 0.77, 0.025, 0.375)
  tube(scoop, 0xe2bd7d, 0.009, [v(-0.34, 0, 0), v(0.11, 0, 0), v(0.18, 0.016, 0), v(0.219, 0.055, 0)])
  lentil(scoop, cane, 0.177, 0.028, 0, 0.063, 0.008, 0.02).rotation.z = 0.48
  combine(scoop)
  root.userData.scoop=scoop
  const dose=lentil(scoop,0x799327,.176,.048,0,.044,.017,.021)
  const dust=group(root)
  for(let i=0;i<21;i++)lentil(dust,i%2?0x6a8a28:0x92ab3d,.023*Math.sin(i*4),-i*.008,.018*Math.cos(i*5),.007,.009,.007)
  combine(dust)
  const tin = group(root, 1.148, 0.008, .028)
  wheel(tin, 0x58322a, [
    [0, 0],
    [0.093, 0],
    [0.107, 0.03],
    [0.107, 0.167],
    [0.101, 0.177],
    [0.088, 0.163],
    [0, 0.141],
  ])
  wheel(tin, brass, [
    [0.107, 0.122],
    [0.109, 0.13],
    [0.107, 0.134],
  ])
  lentil(tin, 0x89a138, 0, 0.169, 0, 0.093, 0.015, 0.093)
  combine(tin)
  let previous = 0,
    lastStroke = -2
  const foamTint = new T.Color(0xb5cd60)
  return (t, j, lesson = false) => {
    if (j.strokes !== previous) {
      previous = j.strokes
      lastStroke = t
    }
    const whisking=j.phase==='whisk', sipping=j.phase==='sip', heating=j.phase==='heat'
    const clock=j.clock
    const load=heating?ease(clock/.38):1
    const put=heating?ease((clock-.72)/.52):1
    const deposit=heating?ease((clock-.48)/.26):1
    scoop.position.set(.972-.534*load+.332*put,.17+.30*load-.445*put+.095*Math.sin(Math.PI*put),.028+.017*load+.33*put)
    scoop.rotation.x=2.23*ease((clock-.36)/.19)*(1-put)
    scoop.rotation.z=heating?.12*Math.sin(Math.PI*load):0
    dose.visible=heating&&clock<.52
    dust.visible=heating&&clock>=.49&&clock<.74
    dust.position.set(.615,.395-.245*deposit,.064)
    dust.scale.y=.35+.65*Math.sin(Math.PI*deposit)
    const fill=whisking?fillLevel(clock, lesson):heating?0:1
    const strength=whisking?Math.min(1,(j.strokes||0)/7):fill
    const motion=whisking?1-ease((t-lastStroke)/.48):0
    const wave=t*25
    const wet=fill>.001
    const swallowed=sipping?ease((clock-1.36)/.56):j.drink>0?1:0
    const height=.117+.103*fill-.086*swallowed
    powder.visible=deposit>0&&fill<.81
    powder.scale.setScalar(deposit*(1-.91*fill))
    liquid.visible=bubbles.visible=wet
    liquid.material.color.setHex(0x527118).lerp(foamTint,strength*.82)
    const tilt=sipping?ease((clock-1.13)/.45)*(1-ease((clock-1.84)/.31)):0
    const lift=sipping?ease((clock-.31)/.85)*(1-ease((clock-2.04)/.50)):0
    bowl.position.set(.602,.006,.046)
    bowl.rotation.set(lesson ? -.025*lift-.075*tilt : -.07*lift-.46*tilt,0,0)
    // Two small clockwise turns keep the front of the bowl off the lips.
    ceramic.rotation.y=sipping?-.77*(ease((clock-.49)/.27)+ease((clock-.82)/.28))*(1-ease((clock-1.98)/.48)):0
    if(wet)surface(Math.min(height,.319-.275*Math.abs(Math.tan(bowl.rotation.x))),bowl.rotation.x,strength*(1-.71*swallowed),wave,motion)
    const whiskClock = lesson ? clock - .45 : clock
    const reach=whisking?ease((whiskClock-.52)/.53):sipping?1-ease(clock/.31):0
    const deep=whisking?ease((whiskClock-.86)/.23):sipping?1-ease(clock/.14):0
    const swish=motion*deep
    whisk.position.set(
      .177+.431*reach+.05*swish*Math.sin(wave),
      .004+.393*reach-.246*deep+.005*swish*Math.cos(wave*2),
      .078-.031*reach+.024*swish*Math.sin(2*wave+.46))
    whisk.rotation.set(-.06*deep,0,.08+.029*reach+.095*swish*Math.sin(wave))

  }
}
export function createTeaware(parent) {
  const root = group(parent, .15, 0.247, -.06)
  root.scale.setScalar(.76)
  const china = group(root),
    japan = group(root)
  // Keep the bowl centred over the mat as the Japanese set changes scale.
  japan.scale.setScalar(.72)
  japan.position.set(.602*.28,0,.046*.28)
  const gaiwan = makeGaiwan(china),
    chawan = makeMatcha(japan)
  const dipper = group(root)
  wheel(dipper, cane, [
    [0, 0],
    [0.084, 0.002],
    [0.085, 0.114],
    [0.075, 0.114],
    [0.074, 0.015],
    [0, 0.015],
  ])
  tube(dipper, brass, 0.012, [v(0.08, 0.052, 0), v(0.35, 0.057, 0), v(0.58, 0.068, 0)])
  combine(dipper)
  const water = mesh(root, new T.CylinderGeometry(0.011, 0.006, 1, 9), 0xe1edcf)
  water.material.transparent = true
  water.material.opacity = 0.82
  const resting = { phase: '', clock: 0, tea: 'green', drink: 0 }
  return (t, j, active) => {
    const matcha = active && j.tea === 'matcha'
    china.visible = !matcha
    japan.visible = matcha
    const lesson = matcha && parent.userData.teaching
    // Keep the ladle on the tray until the hand closes, and set it back
    // before release. Both the stream and the hand follow this transform.
    const time = lesson && j.phase === 'whisk' ? j.clock : 0
    const ladleGrip = ease(time / .27) * (1 - ease((time - 1.59) / .29))
    const tip = ease((time - .51) / .21) * (1 - ease((time - 1.05) / .22))
    const filling = active && (j.phase === 'whisk' || j.phase === 'steep') && j.clock < 0.94
    dipper.visible = lesson || filling
    water.visible = lesson ? time > .65 && time < 1.11 : filling && j.clock > 0.18 && j.clock < 0.78
    if (lesson || filling) {
      const x = matcha ? 0.583 : 0.482,
        z = matcha ? 0.06 : -0.032
      if (lesson) {
        const raised = ease((time - .3) / .32) * (1 - ease((time - 1.17) / .39))
        const over = ease((time - .39) / .27) * (1 - ease((time - 1.13) / .28))
        dipper.position.set(.90 - .18 * over, -.0026 + .458 * raised, .48 * (1 - over))
        dipper.rotation.set(0, Math.PI / 2 - 1.07 * over, .77 * tip)
      } else {
        const lift = ease(j.clock / 0.23) * (1 - ease((j.clock - 0.74) / 0.2))
        dipper.position.set(x+.12 - 0.51 * (1 - lift), 0.68 + 0.04 * lift, z-.07)
        if(matcha) {
          dipper.position.y=.447+.034*lift
          dipper.position.x+=.06
        }
        dipper.rotation.z = (matcha?.83:1.1) * lift
        dipper.rotation.y = .76
      }
      const lip=v(-.08,.112,0).applyQuaternion(dipper.quaternion).add(dipper.position)
      const basin=v(x,matcha?.72*(.123+.103*fillLevel(j.clock, lesson)):.18,z), flow=lip.clone().sub(basin)
      water.position.lerpVectors(lip,basin,.5)
      water.scale.y=flow.length()
      water.quaternion.setFromUnitVectors(v(0,1,0),flow.normalize())
    }
    if (matcha) chawan(t, j, lesson)
    else gaiwan(t, active ? j : resting)
    return {root,dipper,ladleGrip,...(matcha?japan:china).userData}
  }
}
