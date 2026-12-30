import { height } from './terrain.js'
import {createYeoni} from './yeoni.js'
import {createRikyu} from './rikyu.js'
import { createTeaware } from './teaware.js'
import * as T from 'three'
import { places, canParry } from './journey.js'
import { distance, islands } from './flight.js'

const tau = Math.PI * 2
function group(parent, x = 0, y = 0, z = 0) {
  const g = new T.Group()
  parent.add(g)
  g.position.set(x, y, z)
  return g
}
function part(parent, geo, color, x, y, z) {
  const m = new T.Mesh(geo, new T.MeshLambertMaterial({ color, side: T.DoubleSide }))
  m.position.set(x, y, z)
  m.castShadow = m.receiveShadow = true
  parent.add(m)
  return m
}
function oval(parent, c, x, y, z, w, h, d) {
  const m = part(parent, new T.IcosahedronGeometry(1, 1), c, x, y, z)
  m.scale.set(w, h, d)
  return m
}
function box(parent, c, x, y, z, w, h, d) {
  return part(parent, new T.BoxGeometry(w, h, d), c, x, y, z)
}
function vessel(parent, c, x, y, z, profile) {
  const geo = new T.LatheGeometry(
    profile.map(([r, h]) => new T.Vector2(r, h)),
    32,
  )
  const a = geo.attributes.position
  for (let i = 0; i < a.count; i++) {
    const u = Math.atan2(a.getZ(i), a.getX(i))
    a.setY(i, a.getY(i) + 0.008 * Math.sin(3 * u) + 0.003 * Math.cos(7 * u))
  }
  geo.computeVertexNormals()
  return part(parent, geo, c, x, y, z)
}
import { createAnimal } from './enemy-skins.js'
function encounter(parent) {
  const g = group(parent),
    animal = createAnimal(parent)
  function glow(geo, color, opacity) {
    const m = new T.Mesh(
      geo,
      new T.MeshBasicMaterial({
        color,
        opacity,
        transparent: true,
        side: T.DoubleSide,
        depthWrite: false,
      }),
    )
    g.add(m)
    return m
  }
  const wedge = glow(new T.RingGeometry(0.966, 1, 54, 1, 0.29, Math.PI - 0.58), 0xff6735, 0.92)
  const ring = glow(new T.RingGeometry(0.97, 1, 64), 0xff6735, 0.92)
  const lane = glow(new T.PlaneGeometry(1.35, 1), 0xff6735, 0.24)
  const edge = glow(new T.RingGeometry(0.914, 1, 36, 1, 0.14, 2.51), 0xffe7ab, 0.85)
  const shock = glow(new T.RingGeometry(0.941, 1, 45), 0xf7d290, 0.65)
  const ward = glow(new T.RingGeometry(0.28, 0.346, 8), 0x99ecff, 0.83)
  for (const m of [wedge, ring, lane, shock]) {
    m.rotation.x = Math.PI / 2
    m.position.y = 0.115
  }
  const sparkMat = new T.MeshBasicMaterial({ color: 0xffce70 })
  const sparks = new T.InstancedMesh(new T.OctahedronGeometry(1), sparkMat, 15)
  const dust = new T.InstancedMesh(
    new T.IcosahedronGeometry(1, 0),
    new T.MeshBasicMaterial({ color: 0xc9b892, transparent: true, opacity: 0.54, depthWrite: false }),
    10,
  )
  g.add(sparks, dust)
  dust.frustumCulled = sparks.frustumCulled = false
  const dummy = new T.Object3D()
  let prevX = 0,
    prevZ = 0,
    lastT = -1,
    wasBlock = false,
    wasBroken = false,
    flashAt = -1
  return (t, p, j, f, y) => {
    animal(t, p, j, f, y)
    g.visible = f.hp > 0 || f.hit > 0
    if (!g.visible) return

    const slam = f.style === 'slam',
      rush = f.style === 'rush',
      winding = f.wind > 0
    const ready = canParry(p, j, f),
      block = f.block > 0,
      broken = f.broken > 0
    const strike = f.swing > 0,
      progress = T.MathUtils.clamp(1 - f.swing / 0.35, 0, 1)
    const swing = strike ? Math.sin(Math.PI * progress) : 0
    const recoil = Math.min(1, f.hit / 0.24)
    const reach = f.reach || (rush ? 3.9 : slam ? 2.4 : 2.6)
    const facing =
      (winding || strike) && Number.isFinite(f.angle) ? f.angle : Math.atan2(p.x - f.x, p.z - f.z)
    const dx = f.x - prevX,
      dz = f.z - prevZ,
      dt = t - lastT
    const speed = dt > 0 && dt < 0.2 ? Math.min(1, (Math.hypot(dx, dz) / dt) * 0.44) : 0
    prevX = f.x
    prevZ = f.z
    lastT = t
    g.position.set(f.x, y, f.z)
    g.rotation.y = facing
    const color = ready ? 0xffe076 : 0xfa5734
    wedge.visible = winding && !rush && !slam
    ring.visible = winding && slam
    lane.visible = winding && rush
    lane.position.z = reach * 0.5
    lane.scale.y = reach
    for (const m of [ring, wedge, lane]) {
      m.material.color.setHex(color)
      if (m !== lane) m.scale.setScalar(reach)
    }
    edge.visible = strike && !rush
    edge.material.opacity = 0.83 * swing
    edge.position.set(slam ? -0.22 : 0, slam ? 1.01 : 0.88, slam ? 0.42 : 0.14)
    edge.rotation.set(
      slam ? 0 : Math.PI / 2,
      slam ? -Math.PI / 2 : 0,
      slam ? -1.55 * progress : 0.54 - 1.2 * progress,
    )
    edge.scale.setScalar(1.36 + 0.61 * swing)
    shock.visible = strike && (slam || rush)
    shock.position.z = rush ? 0.71 : 0
    shock.scale.setScalar(0.42 + progress * (slam ? reach : 1.22))
    shock.material.opacity = 0.76 * (1 - progress)
    ward.visible = block && !broken
    ward.position.set(0.08, 1.01, 0.79)
    ward.scale.setScalar(1.1 + 0.07 * Math.sin(t * 13))
    if ((block && !wasBlock) || (broken && !wasBroken)) flashAt = t
    wasBlock = block
    wasBroken = broken
    const clash=rush&&f.contact>0
    const pulse = clash ? (f.contact>.155 ? 0 : f.contact/.155) : Math.max(recoil,1-(t-flashAt)/.31)
    sparks.visible = pulse > 0
    if (sparks.visible) {
      sparkMat.color.setHex(block && !broken ? 0xc3f8ff : 0xffc66b)
      for (let n = 0; n < sparks.count; n++) {
        const a = n * 2.4,
          r = (1 - pulse) * (0.65 + (n % 4) * 0.22)
        dummy.position.set(
          Math.cos(a) * r,
          1.01 + Math.sin(a) * r - 0.22 * r * r,
          (clash?1.07:.69) + 0.13 * Math.sin(n * 7) * r,
        )
        dummy.rotation.set(0, 0, a)
        dummy.scale.set(0.162 * pulse, 0.027 * pulse, 0.024 * pulse)
        dummy.updateMatrix()
        sparks.setMatrixAt(n, dummy.matrix)
      }
      sparks.instanceMatrix.needsUpdate = true
    }
    dust.visible = strike || speed > 0.28 || broken
    if (dust.visible) {
      for (let n = 0; n < dust.count; n++) {
        const u = strike ? progress : (t * 2.3 + n * 0.237) % 1,
          a = n * 2.4,
          r = 0.28 + u * (strike && slam ? 1.86 : 0.52)
        dummy.position.set(Math.cos(a) * r, 0.065 + u * 0.29, Math.sin(a) * r - (rush ? 0.71 : 0) * u)
        dummy.rotation.set(a, 0, u)
        dummy.scale.setScalar((1 - u) * (0.14 + 0.045 * (n % 3)))
        dummy.updateMatrix()
        dust.setMatrixAt(n, dummy.matrix)
      }
      dust.instanceMatrix.needsUpdate = true
    }
  }
}

// Compress the immobile timber, flagstones and tiles into a single draw per rebuild stage.
function bakeStage(root) {
  const xyz = [],
    rgb = [],
    normals = []
  const normal = new T.Vector3(),
    normalMatrix = new T.Matrix3()
  root.updateMatrixWorld(true)
  const inverse = root.matrixWorld.clone().invert(),
    vertex = new T.Vector3(),
    transform = new T.Matrix4()
  root.traverse((m) => {
    if (!(m instanceof T.Mesh)) return
    const {
      index,
      attributes: { position },
    } = m.geometry
    const c = m.material.color
    transform.multiplyMatrices(inverse, m.matrixWorld)
    normalMatrix.getNormalMatrix(transform)
    for (let n = 0; n < (index?.count ?? position.count); n++) {
      const i = index ? index.getX(n) : n
      vertex.fromBufferAttribute(position, i).applyMatrix4(transform)
      normal.fromBufferAttribute(m.geometry.attributes.normal, i).applyNormalMatrix(normalMatrix)
      normals.push(normal.x, normal.y, normal.z)
      xyz.push(vertex.x, vertex.y, vertex.z)
      const tint = m.geometry.attributes.color
      if (tint) rgb.push(tint.getX(i), tint.getY(i), tint.getZ(i))
      else rgb.push(c.r, c.g, c.b)
    }
    m.geometry.dispose()
    m.material.dispose()
  })
  root.clear()
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(xyz, 3))
  geo.setAttribute('color', new T.Float32BufferAttribute(rgb, 3))
  geo.setAttribute('normal', new T.Float32BufferAttribute(normals, 3))
  const mesh = new T.Mesh(geo, new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide }))
  mesh.castShadow = mesh.receiveShadow = true
  root.add(mesh)
}
// Resolve individual contacts, leaving the front bay open. A substep is shorter
// than the player's radius, so projecting to the nearest face prevents tunnelling.
const hallWalls = [
  // local x, z, x radius, z radius, height
  [0, -4.88, 2.71, 0.095, 2.8],
  ...[-1, 1].flatMap((s) => [
    [s * 2.63, -2.82, 0.15, 1.98, 1.24],
    [s * 2.63, -4.84, 0.15, 0.15, 2.82],
    [s * 2.63, -0.88, 0.15, 0.15, 2.82],
  ]),
]
// Keep 90 cm between the shortened benches and rails for a walking lane.
// The slots between bench and table are too narrow to stand in.
const seating = {
  open: [
    [0, -2.51, 1.53, 0.965, 0.64],
    [0, -2.51, 1.5, 0.42, 0.9],
  ],
  quiet: [[0, -2.26, 0.31, 0.68, 0.5], ...[-1, 1].map((s) => [s * 1.08, -2.18, 0.47, 0.46, 0.44])],
}
const hallLayouts = {}
for (const style of ['open', 'quiet']) {
  const guest = [-1.08, style === 'open' ? -1.76 : -2.18, 0.39, 0.43, style === 'open' ? 1.88 : 1.71]
  const furniture = [...hallWalls, ...seating[style]]
  hallLayouts[style] = [furniture, [...furniture, guest]]
}
export function constrainHall(p, j) {
  const a = places[3].fire
  if (
    j.build < 2 ||
    p.y < a.y - 0.25 ||
    p.y > a.y + 2.85 ||
    Math.abs(p.x - a.x) > 3.2 ||
    Math.abs(p.z - a.z) > 5.4
  )
    return
  const layout =
    j.build >= 3 ? hallLayouts[j.style === 'open' ? 'open' : 'quiet'][Number(!!j.finished)] : hallWalls
  for (const [x, z, rx, rz, h] of layout) {
    if (p.y >= a.y + h) continue
    const dx = p.x - a.x - x,
      dz = p.z - a.z - z
    const ax = rx + 0.29 - Math.abs(dx),
      az = rz + 0.29 - Math.abs(dz)
    if (ax <= 0 || az <= 0) continue
    if (ax < az) {
      const side = dx < 0 ? -1 : 1
      p.x += side * ax
      if (p.vx * side < 0) p.vx = 0
    } else {
      const side = dz < 0 ? -1 : 1
      p.z += side * az
      if (p.vz * side < 0) p.vz = 0
    }
  }
}
function teaHouse(tea) {
  const broken = group(tea),
    frame = group(tea),
    deck = group(tea),
    roof = group(tea),
    back = group(tea)
  const pineSteps = group(tea)
  for (const side of [-1, 1])
    for (let i = 0; i < 3; i++)
      box(
        pineSteps,
        i % 2 ? 0xb98b5d : 0xa57a51,
        side * 1.76,
        0.07 + i * 0.042,
        -0.15 - i * 0.21,
        1.44,
        0.125,
        0.2,
      )
  bakeStage(pineSteps)
  const structure = [roof, back],
    curtains = [],
    lanterns = []
  const scroll = group(tea)
  const open = group(tea),
    quiet = group(tea),
    guest = group(tea)
  const grain = [0x755239, 0x805b3f, 0x6a4c37, 0x71523d]
  const fired = [0x353532, 0x493932, 0x332a25, 0x585049]
  for (const side of [-1, 1]) {
    const rail = group(tea)
    structure.push(rail)
    for (const z of [-4.84, -0.88]) {
      const pillar = group(tea)
      structure.push(pillar)
      const h = side === -1 && z < -3 ? 2.6 : side === 1 && z > -2 ? 1.72 : 0.8
      box(frame, 0x392d27, side * 2.63, h / 2, z, 0.25, h, 0.24).rotation.z = side * 0.056
      for (let n = 0; n < 3; n++)
        box(
          frame,
          0x222321,
          side * 2.63 - side * h * 0.022 + n * 0.045,
          h,
          z,
          0.042,
          0.28 + 0.16 * Math.cos(n * 3),
          0.14,
        ).rotation.z = 0.22 - 0.19 * n
      oval(frame, 0x645f51, side * 2.63, 0.16, z, 0.35, 0.26, 0.32)
      box(pillar, 0x574030, side * 2.63, 1.49, z, 0.21, 2.73, 0.21)
      box(pillar, 0x968067, side * 2.63, 0.25, z, 0.34, 0.32, 0.34)
      box(pillar, 0x352f29, side * 2.63, 2.6, z, 0.43, 0.19, 0.39)
    }
    box(frame, 0x45332b, side * 2.62, 1.13, -2.72, 0.22, 0.2, 4.1).rotation.x = side * 0.28
    for (let i = 0; i < 6; i++)
      oval(
        broken,
        0x585d54,
        side * (1.5 + 0.43 * Math.sin(i)),
        0.18 + i * 0.027,
        -2.5 + 1.75 * Math.cos(9 * i),
        0.32,
        0.24,
        0.36,
      )
    for (let i = 0; i < 7; i++)
      box(
        broken,
        fired[i % 4],
        side * (1.61 - i * 0.21),
        0.16,
        -2.6,
        0.235,
        0.16,
        2 + Math.cos(i) * 1.6,
      ).rotation.y = side * (i * 0.074 + 0.18)
    box(broken, 0x41352f, side * 0.51, 0.48, -1.96 + side * 0.37, 4.6, 0.23, 0.29).rotation.set(
      0,
      side * 0.41,
      side * 0.15,
    )
    for (let i = 0; i < 13; i++)
      box(
        broken,
        i % 2 ? 0x475253 : 0x30383c,
        side * (1 + 0.81 * Math.sin(i * 9)),
        0.35 + 0.08 * Math.cos(i),
        -3.1 + Math.sin(i) * 1.1,
        0.31,
        0.09,
        0.41,
      ).rotation.set(i * 0.12, side * i * 0.87, 0.31)
    box(roof, 0x523927, side * 2.68, 2.78, -2.85, 0.2, 0.23, 4.94)
    for (let n = 0; n < 4; n++)
      box(rail, 0x94744d, side * 2.66, 0.51 + n * 0.21, -2.77, 0.11, 0.155, 3.89)
  }
  for (let n = 0; n < 21; n++) {
    const x = (n - 10) * 0.286
    box(deck, grain[n % 4], x, 0.113, -2.83, 0.278, 0.207, 4.55)
    box(deck, 0x372e25, x, 0.221, -0.71, 0.023, 0.004, 0.024)
  }
  box(deck, 0x553e2e, 0, 0.105, -0.55, 6, 0.2, 0.09)
  for (let n = 0; n < 7; n++)
    box(deck, 0x73664e, -2 + n * 0.65, 0.214, -2.6, 0.16, 0.015, 1.03).rotation.y = 0.16
  // Aged shoji, narrow wooden battens and projecting rafters.
  for (let n = -3; n <= 3; n++) {
    box(back, n % 2 ? 0xd4c59b : 0xbeb48e, n * 0.76, 1.46, -4.92, 0.76, 2.51, 0.09)
    for (let k = 0; k < 3; k++)
      box(back, 0x6d5139, n * 0.76 + 0.243 * k - 0.25, 1.47, -4.847, 0.023, 2.46, 0.036)
  }
  for (let n = 0; n < 8; n++) box(back, 0x63452d, 0, 0.33 + n * 0.33, -4.8, 5.37, 0.035, 0.035)
  for (const z of [-4.9, -0.88]) box(roof, 0x553c27, 0, 2.78, z, 6.08, 0.26, 0.29)
  for (let i = -10; i <= 10; i++)
    box(roof, 0x875f40, i * 0.314, 2.93 + 0.22 * (i / 10) ** 4, -2.81, 0.153, 0.143, 5.38)
  // A shallow concave roof. Individual clay seams follow the lifted ends of the ridge.
  for (const side of [-1, 1]) {
    for (let i = -14; i <= 14; i++) {
      const x = i * 0.238,
        rise = 0.31 * (i / 14) ** 4
      for (let n = 0; n < 3; n++) {
        const slope = 0.54 - 0.149 * n
        const y = [3.946, 3.47, 3.164][n] + rise
        const z = -2.81 + side * (0.476 + 0.949 * n)
        box(roof, i % 2 ? 0x3b4949 : 0x435354, x, y, z, 0.25, 0.15, 1.15).rotation.x = side * slope
        box(roof, 0x2e3a3c, x + 0.11, y + 0.078, z, 0.048, 0.067, 1.17).rotation.x = side * slope
      }
      box(roof, 0x52605e, x, 4.293 + rise, -2.81, 0.26, 0.193, 0.25)
    }
  }
  for (const s of [-1, 1]) {
    // Warm rice-paper lamps and copper caps.
    const x = s * 2.15,
      lamps = group(tea),
      curtain = group(tea)
    lanterns.push(lamps)
    curtains.push(curtain)
    box(lamps, 0x332c21, x, 2.5, -0.57, 0.027, 0.56, 0.027)
    const paper = part(lamps, new T.CylinderGeometry(0.145, 0.17, 0.46, 10), 0xffdb94, x, 2.08, -0.57)
    paper.material.emissive.setHex(0xe79337)
    for (const h of [1.84, 2.31]) box(lamps, 0x4d3927, x, h, -0.57, 0.33, 0.055, 0.32)
    for (let n = 0; n < 3; n++) box(lamps, 0xc78846, x, 1.96 + 0.12 * n, -0.405, 0.27, 0.009, 0.016)
    box(open, 0x8f653f, 0, 0.58, -2.51 + s * 0.75, 3.06, 0.116, 0.43)
    for (const x of [-1.29, 1.29]) box(open, 0x533c28, x, 0.4, -2.51 + s * 0.75, 0.17, 0.42, 0.34)
    box(curtain, 0x2d5557, s * 1.95, 2.24, -0.78, 0.87, 0.93, 0.045)
    oval(curtain, 0xe6cf95, s * 1.95, 2.27, -0.744, 0.15, 0.15, 0.018)
    // Two low woven floor cushions face the slender tea board.
    box(quiet, 0xb7a177, s * 1.08, 0.256, -2.18, 1.45, 0.054, 1.63)
    box(quiet, 0x40585a, s * 1.08, 0.35, -2.18, 0.86, 0.146, 0.85).rotation.y = 0.07 * s
    box(quiet, 0x84765f, s * 1.08, 0.425, -2.18, 0.82, 0.014, 0.81).rotation.y = 0.07 * s
  }
  box(open, 0x694831, 0, 0.81, -2.51, 3, 0.16, 0.84)
  for (const x of [-1.29, 1.29]) box(open, 0x4c3729, x, 0.49, -2.51, 0.22, 0.6, 0.55)
  for (let n = 0; n < 6; n++) oval(open, 0xb68861, -1.23 + n * 0.495, 0.95, -2.54, 0.102, 0.087, 0.102)
  box(quiet, 0x514332, 0, 0.441, -2.26, 0.62, 0.113, 1.36)
  box(scroll, 0xcbb88d, 0, 1.85, -4.69, 0.72, 1.55, 0.045)
  oval(scroll, 0x744b34, 0, 2.2, -4.65, 0.162, 0.162, 0.02)
  for (let n = 0; n < 7; n++)
    box(scroll, 0x394334, 0.1 * Math.sin(n), 1.29 + 0.083 * n, -4.65, 0.057, 0.137, 0.032).rotation.z =
      0.33 * n
  oval(quiet, 0xaa9d81, 3.6, 0.079, -2.1, 1.42, 0.116, 2.33)
  for (let n = 0; n < 4; n++) {
    const x = 3.5 + 0.49 * Math.cos(n * 7),
      z = -2.3 + Math.sin(n * 2) * 1.12
    oval(quiet, 0x555d56, x, 0.36, z, 0.43, 0.44 + 0.24 * Math.sin(n), 0.53)
    oval(quiet, 0x788544, x, 0.64 + 0.2 * Math.sin(n), z, 0.38, 0.12, 0.36)
  }
  const elder = createRikyu(guest)
  const sister = createYeoni(guest)
  const gold = 0xf6c361
  for (const [x, y, z, a] of [
    [0.616, 0.452, 0.354, 0.42],
    [0.641, 0.399, 0.337, -0.39],
    [0.603, 0.357, 0.303, 0.79],
    [0.676, 0.398, 0.351, 1.02],
  ]) {
    const seam = box(guest, gold, x, y, z, 0.012, 0.075, 0.012)
    seam.rotation.z = a
    seam.rotation.x = 0.35
    seam.material.emissive.setHex(0x775016)
  }
  for (const stage of [broken, frame, deck, ...structure, ...curtains, scroll, open, quiet])
    bakeStage(stage)
  // Static world bounds let the camera cut away only the blocking section.
  tea.updateWorldMatrix(true, true)
  const bounds = new Map(
    [...structure, ...curtains, ...lanterns, scroll].map((section) => [
      section,
      new T.Box3().setFromObject(section).expandByScalar(0.16),
    ]),
  )
  const axis = new T.Ray(),
    hit = new T.Vector3()
  function clearView(section, p, eye) {
    if (!eye) return true
    const box = bounds.get(section)
    if (box.containsPoint(eye)) return false
    for (const h of [0.62, 1.58]) {
      axis.origin.set(p.x, p.y + h, p.z)
      axis.direction.subVectors(eye, axis.origin)
      const length = axis.direction.lengthSq()
      axis.direction.normalize()
      if (axis.intersectBox(box, hit) && hit.distanceToSquared(axis.origin) <= length) return false
    }
    return true
  }
  return (j, p, eye) => {
    const level = j.build || 0
    broken.visible = level === 0
    frame.visible = level < 2
    deck.visible = level >= 1
    pineSteps.visible = level >= 1 && j.pineUsed > 0
    for (const section of structure)
      section.visible = level >= 2 && (!!j.phase || clearView(section, p, eye))
    for (const lamp of lanterns) lamp.visible = level >= 3 && (!!j.phase || clearView(lamp, p, eye))
    for (const curtain of curtains)
      curtain.visible = level >= 3 && j.style === 'open' && (!!j.phase || clearView(curtain, p, eye))
    scroll.visible = level >= 3 && j.style !== 'open' && back.visible
    open.visible = level >= 3 && j.style === 'open'
    quiet.visible = level >= 3 && j.style !== 'open'
    guest.visible = !!j.finished
    elder.visible = open.visible && !tea.userData.teaching
    sister.visible = quiet.visible
  }
}

export function createCamps(scene) {
  const camps = places.map((a, i) => {
    const land = group(scene),
      { fire, spring } = a
    const tea = group(land, fire.x, fire.y, fire.z)
    const herb = group(land, spring.x, spring.y, spring.z)
    const foe = encounter(land)
    const leaves = group(herb)
    for (let n = 0; n < 11; n++) {
      const u = (tau * n) / 11
      oval(
        herb,
        n % 2 ? 0x6a725a : 0x929181,
        0.67 * Math.cos(u),
        0.13,
        0.54 * Math.sin(u),
        0.24,
        0.21,
        0.23,
      )
      const leaf = oval(
        leaves,
        n % 2 ? 0x6c983b : 0x376135,
        0.7 + 0.29 * Math.cos(u),
        0.44 + 0.08 * Math.sin(n * 2),
        0.36 * Math.sin(u),
        0.13,
        0.4,
        0.068,
      )
      leaf.rotation.order = 'YXZ'
      leaf.rotation.y = -u
      leaf.rotation.z = -0.76
    }
    oval(herb, 0x68b2b0, 0, 0.19, 0, 0.66, 0.06, 0.56)
    const reed = box(herb, 0x99975a, -0.55, 0.58, -0.36, 0.13, 0.98, 0.13)
    reed.rotation.z = -0.1
    box(herb, 0xa8a572, -0.32, 0.95, -0.36, 0.64, 0.13, 0.13).rotation.z = -0.18
    oval(herb, 0xa0e3d6, -0.06, 0.55, -0.36, 0.027, 0.39, 0.027)
    // An irregular stone hearth, split cedar deck, soot-black kettle and hand-thrown bowl.
    for (let n = 0; n < 9; n++) {
      const u = (n * tau) / 9
      oval(
        tea,
        n % 2 ? 0x646556 : 0x464945,
        -0.41 + 0.46 * Math.cos(u),
        0.13,
        0.46 * Math.sin(u),
        0.2,
        0.17,
        0.16,
      )
    }
    for (let n = 0; n < 6; n++)
      box(tea, n % 2 ? 0x775638 : 0x856343, 0.69, 0.175, n * 0.17 - 0.4, 1.04, 0.14, 0.165).rotation.y =
        0.012 * n
    const flames = []
    for (let n = 0; n < 7; n++) {
      const flame = part(
        tea,
        new T.ConeGeometry(0.106, 0.39, 6),
        0xf5a444,
        -0.41 + Math.cos(n) * 0.26,
        0.31,
        Math.sin(n) * 0.26,
      )
      flame.material.emissive.setHex(0xca4d11)
      flames.push(flame)
    }
    vessel(tea, 0x333433, -0.41, 0.38, 0, [
      [0.07, 0],
      [0.34, 0.05],
      [0.4, 0.24],
      [0.36, 0.46],
      [0.26, 0.51],
      [0.27, 0.57],
      [0.24, 0.57],
      [0.23, 0.5],
    ])
    oval(tea, 0x484542, -0.41, 0.95, 0, 0.28, 0.06, 0.28)
    const handle = part(tea, new T.TorusGeometry(0.39, 0.023, 8, 30, Math.PI), 0x282726, -0.41, 0.78, 0)
    handle.rotation.y = 0.45
    const tools = createTeaware(tea)
    const mist = []
    for (let k = 0; k < 8; k++) {
      const m = oval(tea, 0xfff6d6, 0, 0, 0, 0.04, 0.1, 0.04)
      m.castShadow = false
      m.material.transparent = true
      m.material.depthWrite = false
      mist.push(m)
    }
    const home = i === 3 ? teaHouse(tea) : null
    return { land, tea, home, foe, leaves, flames, mist, tools }
  })
  return (t, p, j, eye = undefined,teaching=false) => {
    let service
    camps.forEach(({ land, tea, home, foe, leaves, flames, mist, tools }, i) => {
      land.visible = distance(p, places[i].fire) < (home ? 110 : 54)
      if (!land.visible) return
      tea.userData.teaching=teaching
      home?.(j, p, eye)
      leaves.visible = j.regrow[i] <= 0
      leaves.rotation.z = 0.05 * Math.sin(t * 2)
      const f = j.foes[i],
        active = p.ground === i && !!j.phase
      foe(t, p, j, f, height(islands[i], f.x, f.z))
      flames.forEach((m, n) => (m.scale.y = (active ? 1.3 : 0.76) + 0.24 * Math.sin(t * 12 + n)))
      const props=tools(t, j, active || (p.ground === i && j.drink > 0))
      if(active)service=props
      mist.forEach((m, n) => {
        const u = (n / 8 + t * 0.63) % 1
        m.position.set(-0.41 + 0.12 * Math.sin(t * 2 + n) + u * 0.13, 1 + u * 0.76, 0.11 * Math.cos(n))
        m.material.opacity = (1 - u) * 0.32
        m.scale.x = 0.045 + u * 0.05
      })
      tea.visible = true
    })
    return service
  }
}
