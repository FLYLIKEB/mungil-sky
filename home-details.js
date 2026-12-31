import { contour } from './contour.js'

// One indexed, vertex-coloured batch per room. Bright paper and coals use
// unlit colours so they don't introduce lights into the island's shaders.
let kit
function makeKit(T) {
  return {
    block: new T.BoxGeometry(),
    round: new T.SphereGeometry(1, 10, 6),
    disk: new T.CylinderGeometry(1, 1, 1, 16),
    hoop: new T.TorusGeometry(1, 0.07, 6, 20),
    pot: new T.LatheGeometry(
      [
        [0.49, 0],
        [0.54, 0.11],
        [0.95, 0.46],
        [1, 0.68],
        [0.57, 0.9],
        [0.61, 1],
        [0.44, 1],
        [0.4, 0.82],
        [0, 0.6],
      ].map(([r, y]) => new T.Vector2(r, y)),
      16,
    ),
    wood: contour(new T.MeshLambertMaterial({ vertexColors: true })),
    glow: new T.MeshBasicMaterial({ vertexColors: true }),
  }
}

export function addHomeDetails(T, group, { kind, width, depth, height, entryWidth }) {
  kit ??= makeKit(T)
  const bounds = [],
    batches = new Map()
  const p = new T.Vector3(),
    matrix = new T.Matrix4(),
    normals = new T.Matrix3(),
    tint = new T.Color()
  function part(shape, c, x, y, z, w, h, d, rz = 0, lit = false) {
    const material = lit ? kit.glow : kit.wood
    if (!batches.has(material)) batches.set(material, { xyz: [], rgb: [], normal: [], index: [] })
    const { xyz, rgb, normal, index } = batches.get(material),
      base = xyz.length / 3
    matrix
      .makeRotationZ(rz)
      .scale(p.set(w, h, d))
      .setPosition(x, y, z)
    normals.getNormalMatrix(matrix)
    tint.setHex(c)
    for (let i = 0; i < shape.attributes.position.count; i++) {
      p.fromBufferAttribute(shape.attributes.position, i).applyMatrix4(matrix)
      xyz.push(p.x, p.y, p.z)
      p.fromBufferAttribute(shape.attributes.normal, i).applyMatrix3(normals).normalize()
      normal.push(p.x, p.y, p.z)
      rgb.push(tint.r, tint.g, tint.b)
    }
    for (const n of shape.index.array) index.push(base + n)
  }
  const box = (...a) => part(kit.block, ...a)
  const oval = (...a) => part(kit.round, ...a)
  const disk = (...a) => part(kit.disk, ...a)
  const pot = (c, x, y, z, r, h) => part(kit.pot, c, x, y, z, r, h, r)
  const obstacle = (x, z, w, d) => bounds.push({ x, z, w, d })
  const ink = 0x392621,
    cedar = 0x875032,
    gold = 0xe5ad58,
    paper = 0xffe5ae,
    jade = 0x43877a
  const side = width / 2 - 0.47,
    rear = -depth / 2 + 0.23,
    door = depth / 2 + 0.16,
    top = height - 0.16,
    post = entryWidth / 2 + 0.62
  function lamp(x, y, z, drop) {
    disk(ink, x, y + 0.22 + drop / 2, z, 0.013, drop, 0.013)
    oval(0xffbb58, x, y, z, 0.166, 0.241, 0.166, 0, true)
    for (const s of [-1, 1]) {
      disk(ink, x, y + s * 0.21, z, 0.115, 0.061, 0.115)
      disk(0xae4d2c, x, y + s * 0.14, z, 0.142, 0.016, 0.142)
    }
    disk(0xb54227, x, y - 0.32, z, 0.027, 0.16, 0.027)
  }
  // Wall finishes sit in front of the existing timber rails. Floor inlays
  // are flush underfoot and use the same batch as the furniture.
  const back = -depth / 2 + 0.045
  if (kind === 'merchant') {
    // Indigo fabric over the packing alcove, gathered higher on the right.
    box(0x673729, -0.94, 1.38, back, 2.82, 2.69, 0.03)
    box(ink, -0.91, 2.8, back + 0.21, 2.92, 0.063, 0.067)
    for (let i = 0; i < 9; i++) {
      const u = -2.17 + i * 0.303,
        h = 0.89 - 0.058 * i + 0.05 * Math.sin(i * 0.86)
      box(i % 2 ? 0x20555c : 0x286770, u, 2.79 - h / 2, back + 0.215, 0.307, h, 0.045)
      box(0xe1b662, u, 2.86 - h, back + 0.242, 0.304, 0.024, 0.013)
      box(0x174850, u - 0.133, 2.79 - h / 2, back + 0.25, 0.029, h, 0.02)
    }
    box(ink, 0.478, 1.38, back + 0.053, 0.056, 2.69, 0.05)
    // Paper tea parcels bound crosswise and a rail of drying sprigs.
    box(ink, -0.98, 1.02, back + 0.176, 1.08, 0.068, 0.34)
    for (const [u, y, c] of [
      [-1.22, 1.18, 0xd39854],
      [-0.76, 1.18, 0xdaaf75],
      [-1.06, 1.43, 0xe4c99b],
    ]) {
      box(c, u, y, back + 0.173, 0.424, 0.246, 0.275)
      box(0x953c2a, u, y, back + 0.174, 0.035, 0.252, 0.28)
      box(0x953c2a, u, y, back + 0.175, 0.429, 0.029, 0.283)
    }
    box(cedar, 1.51, 2.62, back + 0.115, 1.64, 0.064, 0.07)
    for (let i = 0; i < 4; i++) {
      const u = 0.925 + i * 0.39,
        y = 2.33 - 0.1 * (i % 2)
      box(ink, u, (2.62 + y) / 2, back + 0.12, 0.018, 2.62 - y, 0.018)
      for (const j of [-1, 0, 1])
        oval(
          [0x788638, 0x50682e, 0xa8a64d][j + 1],
          u + j * 0.071,
          y - 0.128,
          back + 0.132 + j * 0.016,
          0.064,
          0.196,
          0.042,
          j * 0.44,
        )
      box(gold, u, y - 0.004, back + 0.155, 0.129, 0.046, 0.092)
    }
    for (let i = 0; i < 12; i++) box(i % 2 ? 0xc39456 : 0xd9af69, 2.32, 2.17 - i * 0.08, 0, 0.039, 0.073, 1.63)
    for (const v of [-0.58, 0.58]) box(ink, 2.293, 1.74, v, 0.018, 0.947, 0.023)

    box(ink, 0, top, door, 2 * post, 0.053, 0.065)
    for (let i = -2; i <= 2; i++) {
      const x = i * 0.55
      box(i % 2 ? 0x225960 : 0x28686b, x, top - 0.224, door, 0.535, 0.43, 0.044)
      box(gold, x, top - 0.4, door + 0.026, 0.53, 0.015, 0.012)
      for (const s of [-1, 1])
        oval(paper, x + s * 0.059, top - 0.216, door + 0.03, 0.046, 0.113, 0.012, -s * 0.73)
    }
    // A partly opened drawer breaks the grid of brass pulls.
    const x = -side
    box(ink, x, 0.82, -1.3, 0.85, 1.64, 0.64)
    for (let i = -1; i <= 1; i++)
      for (let j = 0; j < 6; j++) {
        const z = i === 1 && j === 3 ? -0.8 : -0.965
        box((i + j) % 2 ? 0x9e5430 : 0xb66e40, x + i * 0.27, 0.17 + j * 0.26, z - 0.105, 0.25, 0.233, 0.25)
        oval(gold, x + i * 0.27, 0.17 + j * 0.26, z + 0.049, 0.041, 0.031, 0.028)
      }
    box(cedar, x, 1.665, -1.3, 0.9, 0.07, 0.7)
    for (let i = -1; i <= 1; i++)
      pot([jade, paper, 0xa9633d][i + 1], x + i * 0.26, 1.7, -1.3, 0.111, 0.22 + 0.07 * (1 - i * i))
    obstacle(x, -1.19, 0.45, 0.49)
    box(ink, side, 0.36, -0.92, 0.72, 0.72, 0.6)
    box(cedar, side, 0.75, -0.92, 0.88, 0.08, 0.7)
    disk(gold, side, 1.18, -0.92, 0.027, 0.78, 0.027)
    disk(ink, side, 0.82, -0.92, 0.143, 0.06, 0.143)
    box(gold, side, 1.49, -0.92, 0.76, 0.036, 0.043, 0.12)
    for (const s of [-1, 1]) {
      const u = side + s * 0.302,
        y = 1.12 + s * 0.036
      for (const t of [-1, 1]) box(ink, u + t * 0.06, y + 0.18, -0.92, 0.013, 0.38, 0.013, t * 0.32)
      oval(gold, u, y, -0.92, 0.145, 0.043, 0.145)
      if (s === -1) oval(0x799347, u, y + 0.063, -0.92, 0.097, 0.059, 0.085)
    }
    obstacle(side, -0.92, 0.45, 0.35)
  } else if (kind === 'potter') {
    // A clay floor and worn slip rings below the throwing wheel.
    box(0x9b6049, 0, 0.003, 0, width - 0.07, 0.006, depth - 0.07)
    for (const [u, v, r] of [
      [-1.72, -0.5, 0.61],
      [-1.34, 0.08, 0.23],
      [-1.12, 0.33, 0.074],
      [-1.53, 0.4, 0.12],
    ]) {
      disk(0xc8916b, u, 0.008, v, r, 0.003, r * 0.8)
      disk(0xb07152, u, 0.011, v, r * 0.8, 0.003, r * 0.67)
    }
    // The warm plaster and batten wall carries ribs, paddles and trimming loops.
    box(0xca8353, 0, 1.45, back, 4.72, 2.87, 0.035)
    for (let j = 0; j < 8; j++)
      box(j % 2 ? 0x78442d : 0x885238, -1.455, 0.94 + j * 0.195, back + 0.049, 1.73, 0.185, 0.05)
    box(ink, -1.46, 2.12, back + 0.108, 1.8, 0.077, 0.071)
    for (let i = 0; i < 5; i++) {
      const u = -2.13 + i * 0.326,
        h = 0.27 + 0.082 * (i % 3)
      disk(gold, u, 2.086, back + 0.164, 0.042, 0.088, 0.042)
      box(0xd7a565, u, 2.06 - h / 2, back + 0.155, 0.044, h, 0.047)
      if (i % 2) part(kit.hoop, 0xc9c4ae, u, 1.96 - h, back + 0.158, 0.086, 0.139, 0.15)
      else oval(i === 2 ? 0xf1cf95 : 0xd38953, u, 1.94 - h, back + 0.155, 0.09, 0.167, 0.034)
    }
    box(ink, 1.604, 1.82, back + 0.185, 1.425, 0.076, 0.34)
    for (const [u, r, h, c] of [
      [1.091, 0.147, 0.38, 0xf3bc8c],
      [1.43, 0.155, 0.5, 0xbe5738],
      [1.77, 0.137, 0.31, 0xebab79],
      [2.09, 0.125, 0.39, 0xffcf9f],
    ])
      pot(c, u, 1.858, back + 0.18, r, h)
    for (const sign of [-1, 1]) {
      box(0x744630, sign * 2.318, 1.135, 0, 0.04, 0.585, 1.64)
      for (let i = 0; i < 3; i++) box(0xa96840, sign * 2.285, 0.935 + i * 0.194, 0, 0.027, 0.153, 1.64)
    }
    // The outdoor kiln already faces this workshop across the road.
    box(ink, -post, 1.13, door + 0.17, 0.75, 0.083, 0.55)
    box(cedar, -post, 1.05, door, 0.48, 0.09, 0.27)
    pot(0x438d89, -post, 1.172, door + 0.23, 0.285, 0.57)
    disk(paper, -post, 1.52, door + 0.23, 0.289, 0.037, 0.289)
    const x = -side
    disk(ink, x, 0.12, -0.81, 0.405, 0.12, 0.405)
    disk(cedar, x, 0.34, -0.81, 0.09, 0.68, 0.09)
    disk(ink, x, 0.678, -0.81, 0.39, 0.065, 0.39)
    disk(0xcf9564, x, 0.723, -0.81, 0.373, 0.028, 0.373)
    disk(0xe2b686, x, 0.741, -0.81, 0.28, 0.01, 0.28)
    pot(0xb86943, x, 0.746, -0.81, 0.186, 0.31)
    obstacle(x, -0.81, 0.41, 0.41)
    for (const s of [-1, 1]) box(ink, side + s * 0.374, 0.79, -1.29, 0.062, 1.58, 0.55)
    for (let j = 0; j < 3; j++) {
      const y = 0.13 + j * 0.555
      box(cedar, side, y, -1.29, 0.86, 0.062, 0.628)
      for (let i = -1; i <= 1; i++) {
        if (i === 1 && j === 2) continue
        pot(
          [0xd28459, 0xf1c294, 0xc46c43][(i + j + 1) % 3],
          side + i * 0.225,
          y + 0.031,
          -1.27,
          0.106,
          0.214 + 0.095 * ((i + 1 + j) % 3),
        )
      }
    }
    obstacle(side, -1.29, 0.43, 0.32)
  } else if (kind === 'monk') {
    for (const s of [-1, 1]) box(ink, s * post, top, door, 0.08, 0.07, 0.39)
    lamp(-post, 2.13, door + 0.13, top - 2.35)
    lamp(post, 2.13, door + 0.13, top - 2.35)
    // Snow peaks and a drift framed in a luminous round window.
    const x = 1.47,
      y = 1.89,
      z = rear - 0.13
    oval(0xb1d8eb, x, y, z, 0.675, 0.675, 0.018, 0, true)
    for (const [u, v, r] of [
      [-0.255, -0.12, 0.244],
      [0.15, -0.05, 0.32],
      [0.36, -0.22, 0.139],
    ]) {
      box(0x688697, x + u, y + v, z + 0.027, r * 1.41, r * 1.41, 0.015, 0.785)
      box(0xf1fbff, x + u, y + v + r * 0.61, z + 0.04, r * 0.55, r * 0.55, 0.013, 0.785, true)
    }
    oval(0xe5f7ff, x, y - 0.35, z + 0.055, 0.53, 0.257, 0.012, 0, true)
    for (const s of [-1, 1]) box(ink, x + s * 0.42, y, z + 0.08, 0.029, 1.04, 0.04)
    part(kit.hoop, ink, x, y, z + 0.086, 0.665, 0.665, 0.64)
    box(0x853727, -side, 0.279, -1.42, 0.88, 0.558, 0.73)
    box(ink, -side, 0.59, -1.42, 0.91, 0.07, 0.79)
    lamp(-side, 0.87, -1.53, 0.01)
    for (let i = 0; i < 24; i++) {
      const a = (i * Math.PI) / 12
      oval(
        i % 6 ? 0x753621 : gold,
        -side + 0.28 * Math.cos(a),
        0.67,
        -1.42 + 0.287 * Math.sin(a),
        0.04,
        0.04,
        0.04,
      )
    }
    box(gold, -side, 0.5, -1.014, 0.05, 0.265, 0.035)
    obstacle(-side, -1.42, 0.455, 0.4)
    box(0x524565, side, 0.064, -0.99, 0.78, 0.128, 0.78)
    box(0x9881a1, side, 0.135, -0.99, 0.69, 0.03, 0.69)
    obstacle(side, -0.99, 0.39, 0.39)
  } else if (kind === 'master') {
    // A two-mat tea space with dark woven borders and a low reed blind.
    box(0x384c3c, 0, 0.004, -0.17, 3.04, 0.008, 3.47)
    for (const sign of [-1, 1]) {
      box(sign === 1 ? 0xc4b97b : 0xd3c58c, sign * 0.755, 0.01, -0.17, 1.452, 0.006, 3.33)
      for (let i = 0; i < 19; i++) box(0xb7a66c, sign * 0.755, 0.014, -1.73 + i * 0.173, 1.447, 0.002, 0.008)
    }
    box(0x748474, 0, 1.45, back, 4.72, 2.87, 0.037)
    box(0x42544b, -1.37, 1.56, back + 0.04, 0.924, 1.9, 0.035)
    box(0xf6e7bc, -1.37, 1.565, back + 0.068, 0.796, 1.585, 0.024)
    for (const y of [0.609, 2.51]) box(ink, -1.37, y, back + 0.075, 1.045, 0.052, 0.058)
    // A red sun and ink bamboo on the hanging scroll.
    oval(0xbd553b, -1.23, 2.04, back + 0.098, 0.149, 0.149, 0.01)
    box(0x405044, -1.5, 1.4, back + 0.1, 0.029, 1.14, 0.012, -0.156)
    for (const [u, y, a] of [
      [-1.59, 1.72, 0.8],
      [-1.34, 1.66, -1.06],
      [-1.32, 1.42, -0.7],
      [-1.6, 1.27, 0.68],
      [-1.42, 1.15, -1.28],
    ])
      oval(0x435641, u, y, back + 0.12, 0.041, 0.164, 0.009, a)
    box(ink, 1.565, 1.8, back + 0.05, 1.45, 1.27, 0.05)
    box(0xffe6a4, 1.565, 1.8, back + 0.085, 1.35, 1.16, 0.029, 0, true)
    for (let i = -2; i <= 2; i++) box(0x6d5336, 1.565 + i * 0.225, 1.8, back + 0.113, 0.028, 1.165, 0.026)
    for (const y of [1.605, 1.995]) box(0x6d5336, 1.565, y, back + 0.112, 1.36, 0.027, 0.024)
    for (let i = 0; i < 16; i++)
      box(i % 2 ? 0xb89a62 : 0xccae74, -2.314, 2.14 - i * 0.081, 0, 0.034, 0.076, 1.616)
    // Patches of sun falling across the right mat through the paper lattice.
    for (let i = 0; i < 5; i++)
      for (let j = 0; j < 3; j++)
        box(0xf4db91, 0.454 + i * 0.198 + j * 0.072, 0.018, -0.48 + j * 0.39 - i * 0.062, 0.174, 0.003, 0.341)

    box(ink, post, top, door, 0.12, 0.075, 0.47)
    disk(cedar, post, top - 0.29, door, 0.018, 0.58, 0.018)
    for (let i = -2; i <= 2; i++)
      oval(
        i % 2 ? jade : 0x809549,
        post + i * 0.096,
        top - 0.59 + 0.038 * Math.abs(i),
        door,
        0.082,
        0.245,
        0.063,
        i * 0.4,
      )
    disk(gold, post, top - 0.426, door, 0.093, 0.074, 0.092)
    const x = -side,
      z = -0.89
    box(ink, x, 0.14, z, 0.848, 0.28, 0.848)
    box(0xa46c42, x, 0.29, z, 0.86, 0.054, 0.86)
    disk(ink, x, 0.324, z, 0.36, 0.021, 0.36)
    for (let i = 0; i < 8; i++)
      oval(
        0xff7531,
        x + 0.23 * Math.cos(i * 0.785),
        0.346,
        z + 0.23 * Math.sin(i * 0.785),
        0.074,
        0.038,
        0.062,
        0,
        true,
      )
    oval(0x333637, x, 0.537, z, 0.261, 0.2, 0.261)
    disk(ink, x, 0.717, z, 0.174, 0.048, 0.174)
    oval(0xa78a54, x, 0.761, z, 0.049, 0.041, 0.049)
    part(kit.hoop, ink, x, 0.677, z, 0.209, 0.28, 0.24)
    obstacle(x, z, 0.43, 0.43)
    for (const s of [-1, 1]) box(ink, side + s * 0.335, 0.473, -1.61, 0.048, 0.946, 0.44)
    for (const y of [0.15, 0.844]) box(0x895e3f, side, y, -1.61, 0.825, 0.055, 0.45)
    pot(jade, side - 0.13, 0.872, -1.61, 0.137, 0.29)
    for (const s of [-1, 1])
      disk(s === 1 ? 0x674334 : 0x344d44, side + s * 0.145, 0.293, -1.61, 0.102, 0.23, 0.102)
    obstacle(side, -1.61, 0.42, 0.235)
  }
  for (const [mat, { xyz, rgb, normal, index }] of batches) {
    const geo = new T.BufferGeometry()
    for (const [name, data] of [
      ['position', xyz],
      ['normal', normal],
      ['color', rgb],
    ])
      geo.setAttribute(name, new T.Float32BufferAttribute(data, 3))
    geo.setIndex(index)
    const mesh = new T.Mesh(geo, mat)
    mesh.name = 'home-details-' + kind
    group.add(mesh)
  }
  return bounds
}
