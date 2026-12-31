import { bindFace } from './expression.js'
import * as THREE from 'three'

export function createHero(name = '문길') {
  const v = (x, y, z) => new THREE.Vector3(x, y, z)
  function group(parent, x = 0, y = 0, z = 0) {
    const g = new THREE.Group()
    g.position.set(x, y, z)
    parent?.add(g)
    return g
  }
  const root = group(),
    pivot = group(root, 0, 0.83),
    torso = group(pivot),
    head = group(torso, 0, 0.735, 0.012)
  const cache = new Map(),
    ball = new THREE.SphereGeometry(1, 24, 16)
  function mesh(parent, geo, color) {
    if (!cache.has(color))
      cache.set(
        color,
        new THREE.MeshLambertMaterial({
          color,
          side: THREE.DoubleSide,
          vertexColors: color === 0xffffff,
        }),
      )
    const m = new THREE.Mesh(geo, cache.get(color))
    m.castShadow = true
    parent.add(m)
    return m
  }
  function oval(parent, c, x, y, z, w, h, d) {
    const m = mesh(parent, ball, c)
    m.position.set(x, y, z)
    m.scale.set(w, h, d)
    return m
  }
  function surface(parent, c, n, k, fn) {
    const p = [],
      idx = [],
      colors = []
    for (let j = 0; j <= k; j++)
      for (let i = 0; i <= n; i++) {
        const [x, y, z, tint] = fn(i / n, j / k)
        p.push(x, y, z)
        if (tint) colors.push(tint.r, tint.g, tint.b)
        if (i && j) {
          const b = j * (n + 1) + i
          idx.push(b - n - 2, b - n - 1, b, b - n - 2, b, b - 1)
        }
      }
    const geo = new THREE.BufferGeometry()
    geo.setAttribute('position', new THREE.Float32BufferAttribute(p, 3))
    if (colors.length) geo.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3))
    geo.setIndex(idx)
    geo.computeVertexNormals()
    return mesh(parent, geo, c)
  }
  function line(parent, c, r, points) {
    return mesh(
      parent,
      new THREE.TubeGeometry(
        new THREE.CatmullRomCurve3(points.map((a) => v(...a))),
        Math.max(6, points.length * 4),
        r,
        7,
        false,
      ),
      c,
    )
  }
  const pi = Math.PI,
    sin = Math.sin,
    cos = Math.cos,
    C = (hex) => new THREE.Color(hex)
  const skin = 0xffc49c,
    ink = 0x211c26,
    navy = 0x163141,
    gold = 0x857457
  // Cross-sections from chin to crown, sculpted in metres relative to the eyes.
  const face = [
    [-0.228, 0.004, 0.016, 0.081],
    [-0.22, 0.05, 0.067, 0.052],
    [-0.195, 0.087, 0.109, 0.023],
    [-0.16, 0.119, 0.137, 0.008],
    [-0.105, 0.146, 0.155, 0.001],
    [-0.045, 0.166, 0.162, 0],
    [0.01, 0.171, 0.161, 0],
    [0.076, 0.174, 0.161, 0],
    [0.136, 0.165, 0.15, -0.005],
    [0.19, 0.136, 0.123, -0.01],
    [0.223, 0.076, 0.075, -0.012],
    [0.24, 0.002, 0.002, -0.012],
  ]
  function profile(y) {
    const i =
      y >= 0.24
        ? face.length - 1
        : Math.max(
            1,
            face.findIndex((a) => a[0] >= y),
          )
    const a = face[i - 1],
      b = face[i],
      f = (y - a[0]) / (b[0] - a[0])
    const before = face[Math.max(0, i - 2)],
      after = face[Math.min(face.length - 1, i + 1)]
    return [1, 2, 3].map((j) => {
      const m = (b[j] - before[j]) / (b[0] - before[0]),
        n = (after[j] - a[j]) / (after[0] - a[0])
      return (
        a[j] + f * f * (3 - 2 * f) * (b[j] - a[j]) + f * (1 - f) * ((1 - f) * m - f * n) * (b[0] - a[0])
      )
    })
  }
  const gauss = (x, y, w, h) => Math.exp(-((x * x) / (w * w) + (y * y) / (h * h)))
  function depth(x, y) {
    const [w, d, z] = profile(y),
      a = Math.abs(x)
    return (
      z +
      d * Math.sqrt(Math.max(0, 1 - (x / w) ** 2)) +
      0.008 * gauss(a - 0.09, y + 0.05, 0.046, 0.038) -
      0.005 * gauss(a - 0.068, y, 0.045, 0.02) +
      0.009 * gauss(x, y + 0.033, 0.016, 0.055) +
      0.014 * gauss(x, y + 0.074, 0.018, 0.015) +
      0.006 * gauss(a - 0.018, y + 0.079, 0.01, 0.009) +
      0.001 * gauss(x, y + 0.14, 0.065, 0.032)
    )
  }
  const skinMesh = surface(head, 0xffffff, 100, 88, (u, t) => {
    const y = -0.228 + 0.468 * t,
      [w, d, z] = profile(y),
      angle = (u - 0.5) * 2 * pi,
      x = w * sin(angle)
    const blush =
      gauss(Math.abs(x) - 0.105, y + 0.056, 0.045, 0.029) * 0.4 +
      0.13 * gauss(x, y + 0.076, 0.024, 0.013)
    const tint = C(skin)
      .lerp(C(0xe47764), blush)
      .lerp(C(0xb46152), 0.18 * gauss(Math.abs(x) - 0.072, y - 0.009, 0.055, 0.023))
    return [x, y, cos(angle) > 0 ? depth(x, y) : z + d * cos(angle), tint]
  })
  // Compact jaw and rounded cheeks, preserving the centre part and almond eye line.
  head.scale.set(1.025, 0.895, 1)
  head.position.y -= 0.018
  const eyes = [], features = [skinMesh]
  for (const s of [-1, 1]) {
    oval(head, skin, s * 0.167, -0.045, -0.005, 0.026, 0.049, 0.023)
    oval(head, 0xd98169, s * 0.176, -0.046, 0.011, 0.013, 0.03, 0.008)
    const eye = group(head)
    eyes.push(eye)
    function eyePoint(u, f) {
      const x = s * (0.033 + u * 0.086),
        arch = Math.pow(sin(pi * u), 0.78)
      const y = -0.009 + 0.023 * u ** 1.38 + arch * (-0.0105 + f * 0.026)
      return [x, y, depth(x, y) + 0.002 + arch * 0.003]
    }
    surface(eye, 0xffffff, 64, 18, (u, f) => {
      const [x, y, z] = eyePoint(u, f),
        a = Math.abs(x) - 0.071
      const r = Math.hypot(a, y - 0.0045)
      const tint =
        r < 0.0093
          ? C(0x211623)
          : r < 0.0186
            ? C(0xb0763e).lerp(C(0x211624), Math.min(1, f * 1.24 + 0.11 + 0.32 * (r / 0.0186) ** 6))
            : C(0xffefe1)
      return [x, y, z, tint]
    })
    oval(eye, 0xfffcf2, 0.067 * s, 0.006, eyePoint(0.395, 0.8)[2] + 0.001, 0.0038, 0.0038, 0.0022)
    const glint = eyePoint(0.502, 0.29)
    oval(eye, 0xffda99, glint[0], glint[1], glint[2] + 0.0006, 0.00175, 0.00135, 0.0009)
    surface(eye, ink, 32, 2, (u, f) => {
      const [x, y, z] = eyePoint(u, 1)
      return [
        x,
        y - 0.0016 * sin(pi * u) + (0.0008 + 0.0046 * sin(pi * u) + 0.003 * u ** 3) * f,
        z + 0.0009,
      ]
    })
    surface(eye, ink, 12, 2, (u, f) => {
      const x = s * (0.116 + u * 0.012),
        y = 0.013 + u * 0.011 + f * 0.004 * (1 - u)
      return [x, y, depth(x, y) + 0.002]
    })
    // Small tapered outer lashes follow the rising lid and blink with the eye.
    for (const q of [0.76, 0.85, 0.93]) {
      const [x, y, z] = eyePoint(q, 1)
      surface(eye, ink, 8, 1, (u, f) => {
        const dx = s * (0.0055 + 0.003 * q) * u
        const dy = 0.001 + 0.005 * u + 0.0023 * u * u + 0.00155 * (1 - u) * (f - 0.5)
        return [x + dx, y + dy, z + 0.0013 - 0.004 * u]
      })
    }
    features.push(surface(head, 0x32232a, 40, 3, (u, f) => {
      const x = s * (0.03 + 0.101 * u),
        y =
          0.04 +
          0.012 * sin(pi * u) +
          0.006 * u +
          (0.011 * sin(pi * Math.pow(u, 0.68)) + 0.002) * (f - 0.5)
      return [x, y, depth(x, y) + 0.0025]
    }))
    oval(head, 0xb56a56, s * 0.0135, -0.082, depth(0.0135, -0.082), 0.0042, 0.0017, 0.0012).rotation.z =
      s * 0.16
  }
  // Paired peaks at the philtrum and a round lower lip, with a soft rose centre.
  features.push(surface(head, 0xffffff, 66, 20, (u, f) => {
    const x = (u - 0.5) * 0.098,
      a = Math.abs(2 * u - 1)
    const edge = Math.pow(Math.max(0, sin(pi * u)), 0.72)
    const seam = -0.132 + 0.006 * a * a - 0.0009 * cos(a * pi * 2)
    const upper =
      0.012 + 0.004 * Math.exp(-(((a - 0.29) / 0.17) ** 2)) - 0.0013 * Math.exp(-((a / 0.12) ** 2))
    const y = seam + (f - 0.5) * 2 * edge * (f > 0.5 ? upper : 0.016)
    const fullness = (0.0021 + (f < 0.5 ? 0.0007 : 0)) * Math.pow(Math.abs(sin(2 * pi * f)), 0.86)
    const tint = C(f > 0.5 ? 0xb65758 : 0xde7e76)
      .lerp(C(0x743842), 0.83 * Math.exp(-(((f - 0.5) / 0.073) ** 2)))
      .lerp(C(0xf4a090), 0.38 * edge * Math.exp(-(((f - 0.24) / 0.12) ** 2)))
      .lerp(C(skin), 0.25 * Math.abs(2 * f - 1) ** 3)
    return [x, y, depth(x, y) + 0.0009 + edge * (0.0007 + fullness), tint]
  }))
  const poseFace = bindFace(name, features, undefined, eyes)
  function express(mood, mouth, dt) {
    // Hidden companions skip update(), which normally resets their blink scale.
    poseFace(root.visible ? mood : null, root.visible ? mouth : 0, dt)
  }
  // A raised, asymmetric part and curved, tapered locks framing both temples.
  oval(head, 0x191824, 0, 0.066, -0.06, 0.196, 0.2, 0.166)
  oval(head, 0x191824, 0, 0.179, -0.014, 0.172, 0.079, 0.16)
  function lock(points, width, thick, c) {
    const path = new THREE.CatmullRomCurve3(points.map((a) => v(...a)))
    const base = C(c),
      sheen = C(0x646276)
    surface(head, 0xffffff, 16, 24, (u, t) => {
      const at = path.getPoint(t),
        dir = path.getTangent(t)
      const side = v(-dir.y, dir.x, 0).normalize(),
        normal = dir.clone().cross(side)
      const taper = Math.pow(sin(pi * (0.06 + 0.94 * t)), 0.58)
      at.addScaledVector(side, width * cos(u * 2 * pi) * taper).addScaledVector(
        normal,
        thick * sin(u * 2 * pi) * taper,
      )
      // Blue-black bands follow each lock instead of a single cap highlight.
      const band = Math.exp(-(((t - 0.38 - 0.04 * cos(2 * pi * u) - at.x * 0.23) / 0.083) ** 2))
      const silk = 0.5 + 0.5 * cos(2 * pi * u + t * 0.7)
      const tint = base.clone().lerp(sheen, band * (0.045 + 0.16 * silk) + 0.045 * silk ** 5)
      return [at.x, at.y, at.z, tint]
    })
  }
  for (const s of [-1, 1]) {
    const h = s === 1 ? 0.02 : 0
    lock(
      [
        [-0.014, 0.186, 0.122],
        [s * 0.035, 0.17 + h * 0.25, 0.142],
        [s * 0.076, 0.15, 0.142],
        [s * 0.096, 0.111, 0.142],
        [s * 0.105, 0.055, 0.138],
      ],
      0.017,
      0.013,
      0x201d27,
    )
    lock(
      [
        [-0.011, 0.178, 0.132],
        [s * 0.048, 0.162, 0.145],
        [s * 0.074, 0.134, 0.145],
        [s * 0.092, 0.08, 0.141],
        [s * 0.113, 0.027, 0.129],
      ],
      0.0035,
      0.003,
      0x312a34,
    )
    lock(
      [
        [-0.014, 0.204, 0.066],
        [s * 0.079, 0.22 + h, 0.083],
        [s * 0.166, 0.13, 0.068],
        [s * 0.182, 0.023, 0.049],
        [s * 0.155, -0.106, 0.032],
      ],
      0.047,
      0.063,
      0x1d1a24,
    )
    for (let i = 0; i < 6; i++) {
      const k = i / 5
      lock(
        [
          [-0.014, 0.203, 0.111],
          [s * (0.052 + 0.054 * k), 0.216 + h - 0.026 * k, 0.146 - 0.046 * k],
          [s * (0.117 + 0.056 * k), 0.117 + 0.02 * k, 0.145 - 0.059 * k],
          [s * (0.133 + 0.055 * k), 0.042, 0.109 - 0.062 * k],
          [s * (0.119 + 0.055 * k), -0.015 - 0.069 * k, 0.115 - 0.082 * k],
        ],
        0.026,
        0.026,
        [0x221f2a, 0x2b2630, 0x1b1924, 0x24212e, 0x1e1b27, 0x241f2a][i],
      )
    }
    lock(
      [
        [-0.014, 0.206, 0.125],
        [s * 0.058, 0.207 + h, 0.166],
        [s * 0.099, 0.134, 0.163],
        [s * 0.122, 0.068, 0.128],
        [s * 0.135, -0.011, 0.122],
      ],
      0.009,
      0.008,
      0x292331,
    )
    lock(
      [
        [s * 0.015, 0.226, 0.1],
        [s * 0.065, 0.25 + h, 0.12],
        [s * 0.127, 0.196, 0.117],
        [s * 0.163, 0.13, 0.082],
      ],
      0.004,
      0.004,
      0x484451,
    )
  }
  // Windswept, tapered ink locks, with a narrow blue sheen along the outer curve.
  for (const s of [-1, 1]) {
    const high = s > 0 ? 0.019 : 0
    for (let i = 0; i < 4; i++) {
      const a = i * 0.009
      lock(
        [
          [-0.02, 0.188, 0.145],
          [s * (0.052 + a), 0.214 + high - a, 0.171 - a],
          [s * (0.086 + a), 0.149 + high, 0.176 - a],
          [s * (0.101 + a), 0.084, 0.149 - a],
          [s * (0.085 + a * 1.72), 0.028 - a, 0.142 - a],
        ],
        0.012 - i * 0.001,
        0.008,
        [0x252431, 0x343440, 0x282736, 0x191b28][i],
      )
    }
    lock(
      [
        [-0.012, 0.205, 0.139],
        [s * 0.057, 0.249 + high, 0.115],
        [s * 0.159, 0.196, 0.075],
        [s * 0.193, 0.105, 0.038],
        [s * 0.217, 0.076, 0.013],
      ],
      0.016,
      0.012,
      0x242431,
    )
    lock(
      [
        [s * 0.145, 0.135, 0.114],
        [s * 0.178, 0.084, 0.086],
        [s * 0.187, 0.004, 0.06],
        [s * 0.171, -0.068, 0.054],
        [s * 0.193, -0.115, 0.02],
      ],
      0.017,
      0.017,
      0x262433,
    )
    lock(
      [
        [s * 0.116, 0.175, 0.149],
        [s * 0.142, 0.133, 0.141],
        [s * 0.158, 0.053, 0.119],
        [s * 0.145, 0.013, 0.117],
      ],
      0.003,
      0.002,
      0x52505b,
    )
    lock(
      [
        [s * 0.08, 0.24, 0.04],
        [s * 0.164, 0.206, -0.053],
        [s * 0.197, 0.102, -0.088],
        [s * 0.224, 0.087, -0.118],
      ],
      0.013,
      0.008,
      0x2d2b39,
    )
  }
  lock(
    [
      [-0.014, 0.172, 0.154],
      [-0.043, 0.151, 0.178],
      [-0.054, 0.11, 0.18],
      [-0.039, 0.07, 0.171],
    ],
    0.007,
    0.005,
    0x272633,
  )
  // A few whisper-thin strands break the outline and soften the swept part.
  lock(
    [
      [-0.015, 0.184, 0.152],
      [-0.053, 0.177, 0.172],
      [-0.077, 0.121, 0.174],
      [-0.071, 0.076, 0.16],
      [-0.058, 0.053, 0.155],
    ],
    0.0032,
    0.003,
    0x302b38,
  )
  lock(
    [
      [-0.016, 0.19, 0.145],
      [0.012, 0.168, 0.174],
      [0.057, 0.138, 0.181],
      [0.076, 0.092, 0.174],
      [0.073, 0.063, 0.16],
    ],
    0.0038,
    0.003,
    0x2e2a37,
  )
  for (const s of [-1, 1]) {
    lock(
      [
        [s * 0.136, 0.13, 0.096],
        [s * 0.17, 0.094, 0.099],
        [s * 0.184, 0.017, 0.079],
        [s * 0.176, -0.074, 0.071],
        [s * 0.164, -0.112, 0.056],
      ],
      0.006,
      0.005,
      0x2c2835,
    )
    lock(
      [
        [s * 0.09, 0.22, 0.094],
        [s * 0.148, 0.195, 0.111],
        [s * 0.184, 0.147, 0.072],
        [s * 0.204, 0.113, 0.035],
      ],
      0.0035,
      0.002,
      0x363343,
    )
  }
  // Layered curls around the nape keep the rear silhouette readable in flight.
  for (let i = -4; i <= 4; i++) {
    const x = i * 0.038,
      edge = Math.abs(i) / 4
    lock(
      [
        [x * 0.34, 0.251, -0.085],
        [x * 0.88, 0.155, -0.221 + 0.083 * edge * edge],
        [x, 0.015, -0.217 + 0.08 * edge * edge],
        [x * 0.94, -0.092, -0.15 + 0.061 * edge * edge],
        [x * 0.85, -0.16 + 0.05 * edge - 0.009 * (i % 2), -0.106 + 0.04 * edge],
      ],
      0.037,
      0.028,
      i % 2 ? 0x201e2a : 0x25232e,
    )
  }
  oval(torso, skin, 0, 0.51, 0, 0.09, 0.14, 0.086)
  // All garments share the same skeleton and facial meshes.
  const wardrobe = { ink: [], rust: [], river: [], ember: [] }
  // Four cuts, eight dyes. These colours are used only by the clothing materials.
  const dyes = {
    ink: { cut: 'ink', coat: 0x172839, pants: 0x101d30, inner: 0x263749 },
    rust: { cut: 'rust', coat: 0xb4452c, pants: 0x333037, inner: 0xe4d7bd },
    moss: { cut: 'rust', coat: 0x516438, pants: 0x2b342a, inner: 0xe1d6b6 },
    snow: { cut: 'ink', coat: 0xe7e4d6, pants: 0xbabdb8, inner: 0xd5d6cb },
    plum: { cut: 'rust', coat: 0x78364f, pants: 0x342735, inner: 0xe4d2c7 },
    river: { cut: 'river', coat: 0x203752, pants: 0x162537, inner: 0xe0ddcc },
    ember: { cut: 'ember', coat: 0x9d3b29, pants: 0x211f21, inner: 0xdcd3b9 },
    ash: { cut: 'ink', coat: 0x37383a, pants: 0x202124, inner: 0x494948 },
  }
  let isRust = false
  function fabric(parent, id) {
    const layer = group(parent)
    wardrobe[id].push(layer)
    return layer
  }
  function setOutfit(id) {
    const dye = Object.hasOwn(dyes, id) ? dyes[id] : dyes.ink
    const original = dyes[dye.cut]
    isRust = dye.cut === 'rust' || dye.cut === 'ember'
    for (const key of ['coat', 'pants', 'inner']) cache.get(original[key]).color.setHex(dye[key])
    for (const [cut, parts] of Object.entries(wardrobe)) {
      for (const part of parts) part.visible = cut === dye.cut
    }
    obi.visible = dye.cut === 'ink' || dye.cut === 'rust'
  }
  for (const id of ['ink', 'rust']) {
    const red = id === 'rust'
    const wrap = fabric(torso, id)
    const coat = red ? 0xb4452c : 0x172839
    oval(wrap, coat, 0, 0.27, -0.015, 0.245, 0.26, 0.15)
    oval(wrap, red ? 0xe4d7bd : 0x263749, 0, 0.297, 0.052, 0.208, 0.214, 0.119)
    oval(wrap, coat, 0, 0.411, -0.025, 0.218, 0.11, 0.165)
    // Open shoulders leave a wide off-white V under the sun-faded travelling coat.
    for (const side of [-1, 1]) {
      surface(wrap, coat, 24, 22, (u, t) => {
        const a = u * (red ? 2.32 : 2.77)
        const w = 0.173 + 0.102 * Math.sin(Math.pow(t, 0.65) * 2.06)
        const f = 0.009 * sin(a * 6 + t) * t
        const x = side * (w + f) * sin(a)
        const y = 0.505 - 0.42 * t - 0.036 * sin(a) ** 2 * (1 - t)
        const z = -(0.135 + 0.05 * sin(pi * t) + f) * cos(a)
        return [x, y, z]
      })
      surface(wrap, red ? 0xe4d7bd : coat, 10, 20, (u, t) => {
        const x = side * (0.123 - 0.264 * t + (u - 0.5) * (red ? 0.087 : 0.1))
        const z = 0.135 - .05*(1-t)**8 + 0.051 * sin(pi * t) + 0.022 * t + (side > 0 ? 0.008 : 0)
        return [x, 0.512 - 0.398 * t, z]
      })
      if (red) {
        surface(wrap, coat, 8, 20, (u, t) => {
          const x = side * (0.128 + 0.055 * sin(t * pi * 0.8) + 0.04 * t + (u - 0.5) * 0.095)
          const y = 0.495 - 0.426 * t
          const z = 0.114 + 0.05 * sin(t * pi) + 0.01 * t + 0.006 * cos(u * pi)
          return [x, y, z]
        })
      }
    }
  }
  // Flat-cut jackets: unbroken shoulder line, overlapping front panels,
  // and a small opening at the throat instead of padded shoulder pieces.
  for (const id of ['river', 'ember']) {
    const open = id === 'ember'
    const layer = fabric(torso, id)
    const { coat, inner } = dyes[id]
    surface(layer, inner, 48, 22, (u, t) => {
      const a = 2 * pi * u,
        h = Math.min(1, t * 4)
      return [(0.097 + 0.13 * h) * sin(a), 0.534 - 0.492 * t, (0.079 + 0.071 * h) * cos(a)]
    })
    for (const side of [-1, 1]) {
      surface(layer, coat, 48, 28, (u, t) => {
        const shoulder = Math.min(1, t * 5)
        const edge = open ? 2.34 - 0.18 * t : 2.86 + 0.89 * t
        const a = u * edge
        const r = 0.129 + 0.165 * shoulder - 0.037 * t + 0.009 * cos(7 * a + 0.45 * t) * t
        const y = 0.513 - 0.454 * t - 0.038 * sin(a) ** 2 * (1 - t)
        const z = -(0.111 + 0.089 * shoulder - 0.027 * t) * cos(a) + (side > 0 ? 0.007 : 0)
        return [side * r * sin(a), y, z]
      })
      // The narrow light inner collar is tucked under the outer lapel.
      surface(layer, inner, 6, 18, (u, t) => {
        const x = side * (0.095 - 0.193 * t + 0.039 * (u - 0.5))
        return [x, 0.533 - 0.313 * t, 0.093 + 0.095 * Math.min(1, t * 3) + 0.004 * side]
      })
      surface(layer, coat, 8, 24, (u, t) => {
        const x = side * ((open ? 0.119 + 0.104 * t : 0.134 - 0.258 * t) + 0.058 * (u - 0.5))
        const z =
          (open ? 0.112 : 0.129) +
          (open ? 0.057 : 0.078) * Math.min(1, t * 3) -
          0.013 * t +
          0.005 * side -
          0.01 * u
        return [x, 0.514 - 0.429 * t, z]
      })
    }
    surface(layer, open ? 0x492e28 : 0x141b25, 48, 5, (u, t) => {
      const a = 2 * pi * u
      return [0.279 * sin(a), 0.119 - 0.071 * t + 0.006 * sin(a), 0.207 * cos(a)]
    })
  }
  const limbs = []
  for (const s of [-1, 1]) {
    const arm = group(torso, 0.218 * s, 0.406, 0),
      leg = group(pivot, 0.099 * s, 0, 0),
      knee = group(leg, 0, -0.417, 0)
    const pleats = group(leg),
      sleeve = group(arm)
    limbs.push({ s, arm, leg, knee, pleats, sleeve })
    for (const id of ['ink', 'rust']) {
      const red = id === 'rust'
      const cloth = fabric(sleeve, id),
        pants = fabric(pleats, id)
      // A wide hanging formal sleeve versus a short sleeve rolled at the elbow.
      surface(cloth, dyes[id].coat, 44, 24, (u, t) => {
        const a = 2 * pi * u,
          fold = 0.01 * cos(a * 5 + t) * t
        const w = 0.079 + 0.051 * sin(pi * t * 0.8) + (red ? 0.025 : 0.037) * t + fold
        const x = w * sin(a),
          z = (w + (red ? 0.018 : 0.074) * t) * cos(a)
        const y =
          0.023 -
          (red ? 0.263 : 0.417) * t -
          (red ? 0.016 : 0.046) * t * cos(a * 2) +
          0.024 * (1 - t) * cos(a)
        return [x, y, z]
      })
      oval(cloth, red ? 0xb4452c : 0x172839, 0, -0.07, 0, 0.112, 0.152, 0.121)
      oval(cloth, red ? skin : 0x263749, 0, -0.31, 0, 0.067, 0.146, 0.069)
      oval(cloth, red ? 0x563c30 : 0x172839, 0, -0.408, 0, 0.069, 0.032, 0.07)
      surface(pants, dyes[id].pants, 64, 26, (u, t) => {
        const a = 2 * pi * u,
          ridge = Math.sqrt(0.5 + 0.5 * cos(9 * a + 0.25 * t))
        const flare = red ? 0.071 * sin(t * pi * 0.9) : 0.112 * t
        const w = 0.123 + flare + (0.009 + (red ? 0.01 : 0.023) * t) * ridge
        const x = w * sin(a) + s * (red ? 0.025 : 0.046) * t
        const y = 0.006 - (red ? 0.448 : 0.694) * t + 0.012 * cos(a * 4) * t
        const z = (w + 0.022 * t) * cos(a)
        return [x, y, z]
      })
      if (red) {
        const wraps = fabric(knee, id)
        oval(wraps, 0xb9a589, 0, -0.158, 0, 0.084, 0.172, 0.089)
        for (let n = 0; n < 5; n++) {
          oval(wraps, 0xb9a589, 0, -0.064 - 0.048 * n, 0, 0.086, 0.014, 0.092).rotation.z =
            0.26 * s * (n % 2 ? 1 : -1)
        }
      }
    }
    for (const id of ['river', 'ember']) {
      const open = id === 'ember'
      const cloth = fabric(sleeve, id),
        pants = fabric(pleats, id)
      // The square sleeve drops directly from a sloping shoulder seam.
      const flat = (v) => Math.sign(v) * Math.abs(v) ** 0.62
      surface(cloth, dyes[id].coat, 40, 24, (u, t) => {
        const a = 2 * pi * u
        const shoulder = Math.min(1, t * 5.5)
        const w = 0.046 + 0.083 * shoulder + (open ? 0.03 : 0.016) * t + 0.006 * t * cos(a * 4)
        const x = w * flat(sin(a)) + s * (0.035 * t - 0.038 * (1 - shoulder))
        const z = (w + (open ? 0.024 : 0.09) * t) * flat(cos(a)) - 0.036 * t
        const y =
          0.071 - (open ? 0.317 : 0.495) * t - 0.029 * s * sin(a) * (1 - shoulder) - 0.016 * t * cos(a)
        return [x, y, z]
      })
      oval(cloth, open ? skin : dyes[id].coat, 0, -0.315, 0, 0.065, 0.159, 0.07)
      surface(pants, dyes[id].pants, 72, 26, (u, t) => {
        const a = 2 * pi * u
        const pleat = Math.cos(9 * a + 0.12 * t)
        const volume = open ? 0.089 * sin(t * pi * 0.91) : 0.132 * Math.pow(t, 0.78)
        const radius = 0.135 + volume + (0.014 + 0.012 * t) * pleat
        const x = radius * sin(a) + s * (open ? 0.017 : 0.052) * t
        const y = 0.066 - (open ? 0.517 : 0.805) * t + 0.008 * cos(a * 3) * t
        return [x, y, (radius + 0.026 * t) * cos(a)]
      })
      if (open) {
        const legging = fabric(knee, id)
        oval(legging, 0x554c41, 0, -0.155, 0, 0.083, 0.171, 0.09)
      }
    }
    oval(arm, skin, 0, -0.476, 0, 0.058, 0.076, 0.056)
    oval(arm, skin, -s * 0.04, -0.472, 0.039, 0.025, 0.043, 0.024)
    oval(leg, navy, 0, -0.241, 0, 0.107, 0.307, 0.118)
    oval(knee, 0x313d46, 0, -0.176, 0, 0.074, 0.2, 0.08)
    // Waraji with undyed split-toe socks and crossed rush laces.
    oval(knee, 0xd1cbb3, 0, -0.332, 0.034, 0.087, 0.063, 0.139)
    oval(knee, 0xb89053, 0, -0.381, 0.045, 0.094, 0.027, 0.16)
    oval(knee, 0x5f4d39, 0, -0.398, 0.045, 0.095, 0.016, 0.16)
    for (const lace of [-1, 1]) {
      line(knee, 0x725633, 0.012, [
        [lace * 0.081, -0.353, 0.013],
        [lace * 0.046, -0.279, 0.069],
        [0.009 * s, -0.308, 0.142],
      ])
      line(knee, 0xb09660, 0.008, [
        [lace * 0.076, -0.352, -0.051],
        [lace * 0.045, -0.282, -0.037],
        [0, -0.263, 0.047],
      ])
    }
  }
  // Plain cloth obi. No piping, appliqué, embroidery, or printed pattern.
  const obi = surface(torso, 0x403830, 48, 12, (u, t) => {
    const a = 2 * pi * u
    return [0.267 * sin(a), 0.155 - 0.137 * t + 0.012 * sin(a), 0.193 * cos(a)]
  })
  const flower = group(root, 0, 2.14, 0)
  let lilyMaterial
  for (let i = 0; i < 6; i++) {
    const petal = group(flower)
    petal.rotation.y = (pi * i) / 3 + pi / 2
    const length = i % 3 === 0 ? 2.18 : 1.66
    function point(u, t) {
      const a = u * 2 - 1,
        w = Math.pow(sin(pi * t), 0.65)
      return [
        a * w * 0.71,
        0.38 * sin(t * pi * 0.9) + 0.18 * t + 0.13 * a * a * w - 0.22 * t ** 6,
        t * length,
      ]
    }
    const blade = surface(petal, 0xffffff, 20, 26, (u, t) => {
      const tint = C(0xfff9df)
        .lerp(C(0xf9a7a9), Math.pow(Math.abs(u * 2 - 1), 3) * 0.68 + 0.3 * (1 - t))
        .lerp(C(0xf9c24b), Math.max(0, 1 - t * 4))
      return [...point(u, t), tint]
    })
    lilyMaterial ??= blade.material.clone()
    lilyMaterial.userData.lily = true
    blade.material = lilyMaterial
    line(
      petal,
      0xfab89d,
      0.011,
      Array.from({ length: 10 }, (_, i) => point(0.5, i / 9)),
    )
    line(petal, gold, 0.013, [
      [0, 0, 0],
      [0, 0.49, 0.32],
      [0, 0.61, 0.44],
    ])
    oval(petal, gold, 0, 0.61, 0.44, 0.037, 0.038, 0.073)
  }
  for (const s of [-1, 1])
    for (const z of [-1, 1]) {
      const end = [s * 1.308, 0.497, z * 0.36]
      line(flower, 0xf6d390, 0.009, [[s * 0.453, -0.49, 0.023], [s * 0.87, -0.061, z * 0.22], end])
      oval(flower, gold, ...end, 0.04, 0.039, 0.04)
    }
  oval(flower, gold, 0, 0, 0, 0.17, 0.086, 0.17)
  // Separate rear haori skirts lift from the waist rather than wrapping the knees.
  const skirts = []
  for (const s of [-1, 1]) {
    const panel = group(torso, 0, 0.047, 0)
    skirts.push(panel)
    // The short coat parts over both thighs. River's long trousers begin
    // directly at the obi, leaving the full length of each pleat visible.
    surface(fabric(panel, 'ember'), dyes.ember.coat, 30, 18, (u, t) => {
      const a = 0.01 + u * 2.23
      return [
        s * ((0.253 + 0.1 * t) * sin(a) + 0.02 * t),
        0.02 - 0.237 * t + 0.025 * t * sin(a * 2),
        -(0.195 + 0.082 * t) * cos(a),
      ]
    })
    for (const id of ['ink', 'rust']) {
      const red = id === 'rust'
      surface(fabric(panel, id), dyes[id].coat, 32, 24, (u, t) => {
        const a = 0.014 + u * (red ? 2.25 : 2.57),
          flare = 0.016 * sin(u * pi * 4) * t
        const x = s * ((0.252 + (red ? 0.108 : 0.075) * t + flare) * sin(a) + 0.023 * t)
        const hem = red ? 0.008 * sin(17 * a) + 0.004 * cos(33 * a) : 0
        const y = -t * ((red ? 0.276 : 0.331) + 0.027 * cos(a * 2) + 0.014 * sin(a * 5) + hem)
        const z = -(0.193 + 0.083 * t + flare) * cos(a)
        return [x, y, z]
      })
    }
  }
  // Daisho: the longer lacquered scabbard projects past the hip; its shorter
  // companion sits at a steeper angle and stays in place when the sword is drawn.
  const sheath = group(torso, -0.265, 0.085, 0)
  sheath.rotation.y = 0.36
  line(sheath, 0x22242c, 0.034, [
    [0, 0, 0.14],
    [0, -0.075, -0.29],
    [-0.065, -0.089, -1.03],
  ])
  oval(sheath, gold, 0, 0, 0.123, 0.039, 0.039, 0.024)
  oval(sheath, gold, -0.064, -0.089, -1.026, 0.037, 0.039, 0.026)
  const short = group(sheath, -0.038, -0.069, 0)
  short.rotation.y = 0.17
  line(short, 0x653629, 0.029, [
    [0, 0.005, 0.132],
    [0, -0.1, -0.19],
    [0, -0.163, -0.627],
  ])
  oval(short, gold, 0, -0.162, -0.627, 0.033, 0.033, 0.029)
  oval(short, gold, 0, 0.009, 0.136, 0.064, 0.061, 0.012)
  line(short, 0x202831, 0.024, [
    [0, 0.009, 0.136],
    [0, 0.037, 0.23],
    [0, 0.062, 0.33],
  ])
  for (let k = 0; k < 4; k++)
    oval(short, 0xab9067, 0, 0.02 + k * 0.013, 0.18 + k * 0.045, 0.025, 0.025, 0.006)
  const sword = group(limbs[1].arm, 0, -0.47, 0.02)
  line(sword, 0x382f26, 0.026, [
    [0, 0, -0.16],
    [0, 0, 0],
    [0, 0, 0.17],
  ])
  oval(sword, gold, 0, 0, 0.15, 0.09, 0.088, 0.018)
  // A forged bevel catches the light as the cutting edge sweeps through the air.
  surface(sword, 0xffffff, 4, 28, (u, t) => {
    const side = u * 2 * pi,
      tip = 1 - t ** 15
    const steel = [0xf3faf7, 0x94afbd, 0x4e6873, 0xb9ced5, 0xf3faf7][Math.round(4 * u)]
    return [0.012 * sin(side) * tip, 0.1 * t * t - 0.036 * cos(side) * tip, 0.16 + 1.24 * t, C(steel)]
  })
  for (let k = 0; k < 5; k++) oval(sword, 0x837253, 0, 0, -0.13 + k * 0.057, 0.027, 0.027, 0.008)
  const hilt = group(sheath, 0, 0.016, 0.14)
  line(hilt, 0x272c37, 0.025, [
    [0, 0, 0],
    [0, 0.023, 0.12],
    [0, 0.044, 0.26],
  ])
  oval(hilt, gold, 0, 0, 0.01, 0.074, 0.067, 0.014)
  oval(hilt, gold, 0, 0.044, 0.26, 0.028, 0.028, 0.016)
  for (let k = 1; k < 6; k++)
    oval(hilt, 0xa89973, 0, 0.007 * k, 0.041 * k, 0.026, 0.027, 0.006).rotation.x = 0.3
  // Sample the actual blade in root space. The wake narrows to the cutting edge
  // as each sample ages, so it cannot drift away from the hand during a turn.
  const trail = new THREE.BufferGeometry()
  const capacity = 22
  const points = new THREE.BufferAttribute(new Float32Array(capacity * 6),3)
  const tints = new THREE.BufferAttribute(new Float32Array(capacity * 8),4)
  const strip = []
  for(let i=0;i<capacity-1;i++){
    const k=2*i
    strip.push(k,k+1,k+2,k+1,k+3,k+2)
  }
  trail.setAttribute('position',points)
  trail.setAttribute('color',tints)
  trail.setIndex(strip)
  const arc = new THREE.Mesh(trail,new THREE.MeshLambertMaterial({
    side:THREE.DoubleSide,vertexColors:true,transparent:true,depthWrite:false,
    emissive:0x739eac,forceSinglePass:true,
  }))
  arc.frustumCulled=false
  root.add(arc)
  const history=Array.from({length:capacity},()=>({tip:v(0,0,0),inner:v(0,0,0),time:0}))
  const bladeMatrix=new THREE.Matrix4()
  const shoulderQ=new THREE.Quaternion(), gripQ=new THREE.Quaternion()
  const forward=v(0,0,1),down=v(0,-1,0),aim=v(0,0,0),edge=v(0,0,0)
  let samples=0,lastCut=1,attack=1
  function traceBlade(time,cut,heavy,counter) {
    sword.updateWorldMatrix(true,false)
    bladeMatrix.copy(root.matrixWorld).invert().multiply(sword.matrixWorld)
    const front=history.pop()
    front.tip.set(0,.1,1.4).applyMatrix4(bladeMatrix)
    front.inner.set(0,.02,heavy?.65:.87).applyMatrix4(bladeMatrix)
    front.time=time
    history.unshift(front)
    samples=Math.min(capacity,samples+1)
    const duration=heavy?.166:.118
    let n=0
    while(n<samples){
      const h=history[n],age=(time-h.time)/duration
      if(age>1)break
      const k=2*n,fade=(1-age)**1.4
      edge.lerpVectors(h.tip,h.inner,fade)
      points.setXYZ(k,h.tip.x,h.tip.y,h.tip.z)
      points.setXYZ(k+1,edge.x,edge.y,edge.z)
      tints.setXYZW(k,1,1,1,fade)
      tints.setXYZW(k+1,.32,.57,.61,.018*fade)
      n++
    }
    arc.visible=n>=2&&cut<.98
    arc.material.emissive.setHex(counter?0xffac31:heavy?0x92c7df:0x82aebb)
    arc.material.opacity=THREE.MathUtils.smoothstep(cut,.04,.2)*(1-THREE.MathUtils.smoothstep(cut,.67,.98))
    points.needsUpdate=tints.needsUpdate=true
    trail.setDrawRange(0,Math.max(0,n-1)*6)
    trail.computeVertexNormals()
  }
  const cup = group(torso, 0, 0.51, 0.25)
  oval(cup, 0x8d6340, 0, 0, 0, 0.11, 0.086, 0.11)
  oval(cup, 0x8d984d, 0, 0.056, 0, 0.092, 0.009, 0.092)
  let stroke = 0, reach = 0
  function update(t, dt, state, j = { swim: false, climb: false, speed: 0, diveDepth: 0, wallYaw: NaN, slash: 0, dodge: 0, hurt: 0, drink: 0, harvest: 0, combo: 1, counter: 0, bright: 0 }) {
    const climb = state === 'climb' || !!j.climb
    const swim = !climb && (state === 'swim' || !!j.swim)
    if (swim || climb) state = climb ? 'climb' : 'swim'
    const speed = Math.max(0, j.speed || 0)
    const moving = THREE.MathUtils.smoothstep(speed, .03, 3.2)
    const deep = THREE.MathUtils.smoothstep(j.diveDepth || 0, .06, 1.05)
    if (swim) stroke = (stroke + dt * (2.15 + moving * 3.32)) % (2*pi)
    if (climb) reach = (reach + dt * Math.min(8.5, speed * 4.55)) % (2*pi)
    pivot.rotation.y = climb && Number.isFinite(j.wallYaw) ? j.wallYaw - root.rotation.y : 0
    const run = state === 'run',
      glide = state === 'glide',
      dive = state === 'dive',
      win = state === 'win'
    const idle = state === 'idle'
    const companion = root.name === '지우'
    const clock = companion ? t * 1.107 + 2.13 : t
    // Short inhales, a slower release and an occasional glance to either side.
    const breath = sin(clock * 1.72 + .16 * sin(clock * 1.72))
    const shift = .73 * sin(clock * .79) + .27 * sin(clock * 1.21 + .8)
    const glance = Math.pow(Math.max(0, sin(clock * .91 - .65)), 3) * cos(clock * .48)
    const blink = Math.abs(((clock + .15 * sin(.72 * clock)) % 4.7) - 3.4)
    const swing = sin(t * 12),
      breeze = sin(t * 3)
    const strike = state === 'slash',
      drink = state === 'drink'
    sword.visible = arc.visible = strike
    cup.visible = drink
    sheath.visible=!swim
    hilt.visible = !strike
    const cut = strike ? THREE.MathUtils.clamp(1 - (j.slash || 0) / 0.38, 0, 1) : 1
    if(!strike||cut<lastCut){
      samples=0
      attack=j.counter>0?4:j.combo===3?3:j.combo===2?2:1
    }
    lastCut=cut
    const counter=attack===4,heavy=attack===3,diagonal=attack===2
    const swingTime=THREE.MathUtils.smoothstep(cut,counter?0:heavy?.21:.1,heavy?.73:.62)
    const follow=THREE.MathUtils.smoothstep(cut,.69,1)
    const phase=(swingTime*2-1)*(1-.26*follow)
    const sweep = Math.sin(cut * pi)
    const dodgeTime=1-THREE.MathUtils.clamp((j.dodge||0)/(j.bright?.79:.42),0,1)
    const evade=state==='dodge'?sin(pi*dodgeTime)**.74:0
    pivot.position.x = -.32*evade
    pivot.position.z = -.21*evade + (strike ? (heavy?.23:.13)*sweep : 0)
    pivot.rotation.z = .38*evade
    sheath.rotation.x = run ? 0.095 * swing : glide ? 0.28 + 0.08 * breeze : 0.025 * breeze
    flower.visible = glide
    flower.rotation.z = 0.045 * breeze
    // Shift only the upper body. The feet and planted leg transforms stay fixed.
    pivot.position.y = 0.83 + (idle ? 0 : run ? 0.056 * Math.abs(swing) : 0.004 * breeze)
    torso.position.set(idle ? .016 * shift : 0, idle ? .009 * breath : 0, 0)
    torso.rotation.x = idle ? -.022 * breath + .012 * shift : 0
    // The neck belongs to the torso. Blend both pitches together so the head
    // follows the dive while retaining a small lift toward the travel direction.
    const lean = swim ? .34 + .73*moving + deep*(.87 - .47*moving)
      : dive ? 1.28 : glide ? .145 : run ? .12 : 0
    const followLean = dive || glide || swim
    const blend = followLean ? 1 - Math.exp(-17 * dt) : 1
    pivot.rotation.x = THREE.MathUtils.lerp(pivot.rotation.x, lean, blend)
    if (glide) {
      // Carry the canopy through the same remaining rotation as the hands.
      const tilt = pivot.rotation.x - lean
      const radius = 2.14 - pivot.position.y
      flower.rotation.x = tilt
      flower.position.set(0, pivot.position.y + radius*cos(tilt), radius*sin(tilt))
    }
    head.rotation.z = idle ? .026 * shift - .045 * glance : 0
    const lift = swim ? .43 - .2*deep : .26
    head.rotation.x = followLean
      ? THREE.MathUtils.lerp(head.rotation.x, -lean * lift, blend)
      : -0.03 + 0.025 * breeze
    head.rotation.y = run || dive || glide ? 0 : 0.085 * sin(t * 1.52)
    if (idle) {
      head.rotation.x = -.032 + .027 * sin(clock * 1.19) + .048 * glance + .014 * breath
      head.rotation.y = .055 * sin(clock * .83) + .17 * glance
    }
    for (const eye of eyes) eye.scale.y = 1 - .96 * Math.max(0, 1 - blink * 11)
    torso.rotation.y = run ? 0.12 * swing : 0.025 * breeze
    torso.rotation.z = glide ? 0.07 * sin(t * 2) : run ? 0.04 * cos(t * 12) : 0
    if (idle) {
      torso.rotation.y = .038 * sin(clock * .81 - .32) + .026 * glance
      torso.rotation.z = -.035 * shift
      sheath.rotation.x = .018 * sin(clock * 1.54 - .4)
    }
    if (swim) {
      // Upright sculling blends into a prone alternating stroke. Keep the head
      // above the surface until the player intentionally dives.
      const roll = sin(stroke) * (.045 + .16*moving)
      pivot.position.y = .57 + .345*moving + .042*cos(2*stroke) - .045*deep
      torso.rotation.y = roll
      torso.rotation.z = .046*cos(stroke)
      head.rotation.y = -.16*sin(stroke+.28)
      head.rotation.z = -.095*moving*sin(stroke)
      sheath.rotation.x = .16 + .06*breeze
    }
    if (climb) {
      // The root faces into the wall. Pitch only the upper body so world
      // heading is stable even if the camera moves while a hand is planted.
      pivot.position.y = .70 + .049*cos(2*reach)
      torso.position.x = .048*sin(reach)
      torso.rotation.x = .16 + .013*breath
      torso.rotation.y = -.093*cos(reach)
      torso.rotation.z = .073*sin(reach)
      head.rotation.x = -.53 + .036*cos(reach)
      head.rotation.y = .12*sin(reach)
      sheath.rotation.x = -.26
    }
    if(strike) {
      const windup=sin(pi*THREE.MathUtils.clamp(cut/.3,0,1))
      const turn=counter?.67:heavy?.42:diagonal?.92:-.96
      torso.rotation.y=turn*phase
      torso.rotation.z=heavy?-.12*sweep:(diagonal?.22:-.1)*sweep
      pivot.rotation.x=heavy?.37*sweep-.21*windup:.15*sweep
      pivot.position.y-=(heavy?.13:.055)*sweep
      head.rotation.y=-torso.rotation.y*.75
      head.rotation.x=-pivot.rotation.x*.65
      shoulderQ.multiplyQuaternions(pivot.quaternion,torso.quaternion)
    }
    for (const { s, arm, leg, knee, pleats, sleeve } of limbs) {
      arm.rotation.y=0
      knee.rotation.x = run
        ? 0.85 * Math.max(0, s * cos(t * 12))
        : glide
          ? 0.47 + 0.19 * s + 0.1 * breeze
          : dive
            ? 0.14
            : 0
      arm.rotation.z =
        s * (glide ? 2.62 : dive ? 1.39 : win ? 2.37 + 0.15 * breeze : 0.183 + 0.028 * breeze)
      arm.rotation.x = run ? s * 0.68 * swing : dive ? 0.3 : glide ? -0.1 : -0.08
      leg.rotation.x = run
        ? -s * 0.68 * swing - 0.19
        : glide
          ? -0.09 + s * 0.085 + 0.05 * breeze
          : dive
            ? s * 0.12
            : 0
      leg.rotation.z = s * (dive ? 0.19 : 0.045)
      if (strike) {
        // The sword remains a child of the right hand. Aim the arm, then
        // compensate for shoulder and wrist rotation to keep the edge on plane.
        if(s===1) {
          const side=counter?.81*phase:heavy?.14:diagonal?.65*phase:-.78*phase
          const lift=counter?.62*phase:heavy?.28-.85*phase:diagonal?-.62*phase:-.16
          aim.set(side-.29,lift-.17,.78-.25*Math.abs(phase)).normalize()
          aim.applyQuaternion(gripQ.copy(shoulderQ).invert())
          arm.quaternion.setFromUnitVectors(down,aim)
          gripQ.multiplyQuaternions(shoulderQ,arm.quaternion).invert()
          const yaw=counter?.84*phase:heavy?.16:diagonal?1.07*phase:-1.42*phase
          const pitch=counter?.79*phase+.025:heavy?.42-.91*phase:diagonal?-.68*phase:.045-.1*phase
          aim.set(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
          sword.quaternion.setFromUnitVectors(forward,aim).premultiply(gripQ)
        } else {
          arm.rotation.x=heavy?-1.06-.63*(1-swingTime):-.25+.62*sweep
          arm.rotation.z=heavy?.53:-.32-.68*sweep
        }
        leg.rotation.x=(-.23+s*.31)*sweep
        leg.rotation.z+=s*.18*sweep
        knee.rotation.x=(heavy?.73:.36)*sweep
      }
      if (drink) {
        arm.rotation.x = -1.72
        arm.rotation.z = -s * 0.46
        head.rotation.x = 0.18
      }
      if (state === 'dodge') {
        pivot.rotation.x = (.61+.27*sin(pi*dodgeTime))*evade
        torso.rotation.y = .75*evade*cos(pi*dodgeTime)
        head.rotation.y = -.68*torso.rotation.y
        pivot.position.y = 0.83 - 0.23 * evade
        leg.rotation.x = -0.91 * evade
        leg.rotation.z += s * 0.39 * evade
        knee.rotation.x = 1.42 * evade
        arm.rotation.z = s * (0.18 + 0.94 * evade)
        arm.rotation.x = -.24*evade+s*.76*evade*cos(pi*dodgeTime)
        head.rotation.x = -0.55 * evade
      }
      if (state === 'hurt') pivot.rotation.x = -0.38
      if (state === 'pick') {
        pivot.rotation.x = 0.79
        arm.rotation.x = -0.5
      }
      if (idle) {
        arm.rotation.x = -.084 + .049 * sin(clock * 1.38 + s * .9) + .034 * s * shift
        arm.rotation.z = s * (.19 + .022 * breath) + .028 * shift
      }
      if (swim) {
        const cycle = stroke + (s < 0 ? pi : 0)
        const kick = sin(3*stroke + s*pi*.5)
        const scull = .62+.12*sin(cycle*2)
        // Local +Y points forwards when prone. Lift the returning arm above
        // the water while the opposite hand presses downward and aft.
        aim.set(s*(scull*(1-moving)+(.23+.32*Math.max(0,-sin(cycle)))*moving),
          -.38*(1-moving)+.92*moving*cos(cycle),
          .34*(1-moving)+sin(cycle)*(.36+.48*moving)).normalize()
        arm.quaternion.setFromUnitVectors(down,aim)
        leg.rotation.x = -.21 + kick*(.26+.12*moving)
        knee.rotation.x = .21 + .42*Math.max(0,-kick)
        leg.rotation.z = s*(.13-.075*moving)
      } else if (climb) {
        const hand = s*sin(reach), pull = Math.max(0,s*cos(reach))
        aim.set(s*(.16+.075*pull), .44+.43*hand, .61-.21*pull).normalize()
        arm.quaternion.setFromUnitVectors(down,aim)
        // A rising hand is supported by the opposite high knee.
        leg.rotation.x = -.82 + .38*hand
        leg.rotation.z = s*(.21+.085*pull)
        knee.rotation.x = .97 - .58*hand
      }
      const flutter = idle
        ? .56 * sin(clock * 2.22 + s * .85) + .34 * sin(clock * 3.76 + s * .42)
        : sin(t * 3.6 + s * .8)
      pleats.rotation.x = (isRust ? 0.08 : 0.27) * knee.rotation.x + 0.023 * flutter
      pleats.rotation.z = s * (0.018 * flutter + (run ? 0.043 * Math.abs(swing) : 0))
      sleeve.rotation.x = (isRust ? 0.045 : 0.105) * flutter + (run ? -0.1 * s * swing : 0)
      sleeve.rotation.z = s * (glide ? 0.09 : 0.03) * (idle ? flutter : breeze)
      const panel = skirts[s > 0 ? 1 : 0]
      panel.rotation.x =
        0.05 +
        0.045 * flutter +
        (run ? 0.22 + 0.2 * s * swing : glide ? 0.36 : dive ? 0.52 : 0.02) +
        (isRust ? 0.1 : 0)
      if (swim) {
        panel.rotation.x = .18+.09*sin(stroke*2+s)
        sleeve.rotation.x = .14*cos(stroke+s)
      }
      panel.rotation.z = s * (0.04 + 0.08 * evade + 0.045 * sweep * (strike ? 1 : 0))
    }
    if(strike) traceBlade(t,cut,heavy,counter)
  }
  setOutfit('ink')
  update(0, 0, 'idle')
  function affection(w,kiss,sign,peck){
   torso.position.multiplyScalar(1-w)
   torso.rotation.x*=1-w;torso.rotation.y*=1-w;torso.rotation.z*=1-w
   pivot.rotation.x=w*(kiss?(sign===1?.18*peck:0):.018)
   pivot.position.y+=w*(kiss?(sign===1?.015*peck:0):(sign===1?-.025:.042))
   head.rotation.z=w*(kiss?.105:.245)
   head.rotation.x=w*(kiss?(sign===1?-.24:.04):-.06)
   head.rotation.y=w*(kiss?(sign===1?.12:1.02):.52)
   for(const eye of eyes)eye.scale.y=kiss?1-.95*w:1
   for(const {s,arm} of limbs){
    arm.rotation.x=THREE.MathUtils.lerp(arm.rotation.x,kiss?-.37:(sign===1?-1.22:-1.07),w)
    arm.rotation.z=THREE.MathUtils.lerp(arm.rotation.z,s*(kiss?.17:.04),w)
   }
  }
  return { root, update, express, setOutfit, affection, teaRig:{pivot,torso,head,limbs,sheath,cup,skin,dyes} }
}
