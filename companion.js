import * as T from 'three'
import { createHero } from './character.js'

// Jiwoo shares the pose rig and travel animations, but has her own dye and hair.
export function createCompanion() {
  const { root, update, affection, teaRig, express } = createHero('지우')
  root.name = '지우'
  root.scale.set(0.91, 0.955, 0.93)
  const torso = root.children[0].children[0]
  const head = torso.children[0]
  head.scale.set(0.99, 0.91, 1)
  const dyes = new Map([
    [0x172839, 0x315c4e],
    [0x101d30, 0x224136],
    [0x263749, 0x447262],
    [0x403830, 0x20392f],
    [0x163141, 0x203c33],
  ])
  const materials = new Set()
  torso.traverse((part) => {
    if (!(part instanceof T.Mesh) || materials.has(part.material)) return
    materials.add(part.material)
    const dye = dyes.get(part.material.color.getHex())
    if (dye !== undefined) part.material.color.setHex(dye)
  })

  // Replace the hero's individually swept locks, keeping the underlying hairline,
  // ears and animated eyes. The hair strips use the 16 by 24 grid in character.js.
  for (const m of head.children) {
    if (m instanceof T.Mesh && m.geometry.attributes.color && m.geometry.attributes.position.count === 17 * 25) {
      m.visible = false
    }
    if (m instanceof T.Mesh && m.material.color.getHex() === 0x32232a) {
      m.scale.y = 0.87
      m.position.y = 0.003
    }
  }
  const ink = 0x211d24, strand = 0x342933, bronze = 0xc79b5f, jade = 0x80b49c
  const ball = new T.SphereGeometry(1, 20, 14)
  const paint = new Map()
  function mesh(parent, geo, c) {
    if (!paint.has(c)) paint.set(c, new T.MeshLambertMaterial({ color: c, side: T.DoubleSide }))
    const obj = new T.Mesh(geo, paint.get(c))
    obj.castShadow = true
    parent.add(obj)
    return obj
  }
  function bead(parent, color, x, y, z, w, h, d) {
    const obj = mesh(parent, ball, color)
    obj.position.set(x, y, z)
    obj.scale.set(w, h, d)
    return obj
  }
  function lock(points, width, color) {
    const curve = new T.CatmullRomCurve3(points.map(([x,y,z]) => new T.Vector3(x,y,z)))
    const strip = new T.TubeGeometry(curve, 20, width, 8, false)
    const v = strip.attributes.position, at = new T.Vector3()
    for (let i = 0; i < v.count; i++) {
      const t = Math.floor(i / 9) / 20
      const center = curve.getPointAt(t)
      at.fromBufferAttribute(v, i).sub(center).multiplyScalar(Math.max(0.008, 1 - t ** 3)).add(center)
      v.setXYZ(i, at.x, at.y, at.z)
    }
    strip.computeVertexNormals()
    mesh(head, strip, color)
  }

  // Smooth swept-back crown, a side part, narrow wisps framing the cheekbones.
  bead(head, ink, 0, 0.084, -0.058, 0.197, 0.195, 0.176)
  for (const s of [-1, 1]) {
    for (let i = 0; i < 4; i++) {
      const u = i * 0.013
      lock([[-0.061, 0.184 + u, 0.124 - u], [s * 0.036, 0.148 + u, 0.154 - u * 0.46],
        [s * 0.122, 0.114 + u, 0.121 - u * 0.6], [s * 0.16, 0.075 + u, 0.044 - u],
        [s * 0.124, 0.136 + u, -0.128], [s * 0.024, 0.226, -0.18]],
        0.026, i % 2 ? ink : 0x2a252d)
    }
    lock([[0.15*s,0.12,0.103],[0.165*s,0.062,0.073],[0.168*s,-0.037,0.057],
      [0.155*s,-0.125,0.065],[0.13*s,-0.178,0.092]],0.015, strand)
    lock([[0.156*s,0.08,0.069],[0.175*s,-0.05,0.024],[0.177*s,-0.127,0.009],
      [0.16*s,-0.201,-0.037]],0.009,ink)
    bead(head, jade, s*0.174,-0.093,0.01,0.008,0.017,0.008)
  }
  lock([[-0.061,0.186,0.133],[-0.052,0.143,0.167],[0.013,0.105,0.17],
    [0.092,0.088,0.148],[0.14,0.05,0.099]],0.011,strand)

  // A wrapped chignon with a gilt pin and a small jade drop.
  bead(head, ink, 0, 0.226, -0.173, 0.126, 0.123, 0.123)
  for (let i = -2; i <= 2; i++) {
    const cord = mesh(head, new T.TorusGeometry(0.105 - Math.abs(i)*0.009, 0.021, 7, 26), i%2 ? ink : strand)
    cord.position.set(i*0.036,0.23,-0.181)
    cord.rotation.set(0.05, 1.41, i*0.13)
  }
  const pin = new T.Group()
  head.add(pin)
  pin.position.set(0,0.217,-0.208)
  pin.rotation.z = 0.23
  mesh(pin, new T.CylinderGeometry(0.008,0.003,0.505,10), bronze).rotation.z=-Math.PI/2
  bead(pin, bronze,0.231,0,0,0.025,0.028,0.028)
  bead(pin, jade,0.247,0,0,0.028,0.021,0.021)
  const pendant = new T.Group()
  pin.add(pendant)
  pendant.position.x=0.233
  mesh(pendant,new T.CylinderGeometry(0.002,0.002,0.066,6),bronze).position.y=-0.034
  bead(pendant,jade,0,-0.084,0,0.011,0.024,0.011)

  return {
    root, affection, teaRig, express,
    update(t,dt,state,j) {
      update(t,dt,state,j)
      pendant.rotation.z = -0.23 + Math.sin(t*4.1)*0.07
      pendant.rotation.x = state === 'run' ? 0.35 + Math.sin(t*12)*0.22 : state === 'glide' ? 0.55 : 0.06
    },
  }
}
