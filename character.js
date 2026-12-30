import * as THREE from 'three'

export function createHero() {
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
  const skin = 0xf2b085,
    ink = 0x211c26,
    teal = 0x126169,
    navy = 0x163141,
    gold = 0xffc567,
    cream = 0xfff2d4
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
      0.012 * gauss(a - 0.09, y + 0.05, 0.046, 0.038) -
      0.005 * gauss(a - 0.068, y, 0.045, 0.02) +
      0.016 * gauss(x, y + 0.034, 0.022, 0.068) +
      0.028 * gauss(x, y + 0.084, 0.025, 0.021) +
      0.013 * gauss(a - 0.027, y + 0.089, 0.013, 0.014) +
      0.008 * gauss(x, y + 0.14, 0.065, 0.032)
    )
  }
  surface(head, 0xffffff, 100, 88, (u, t) => {
    const y = -0.228 + 0.468 * t,
      [w, d, z] = profile(y),
      angle = (u - 0.5) * 2 * pi,
      x = w * sin(angle)
    const blush =
      gauss(Math.abs(x) - 0.105, y + 0.056, 0.045, 0.029) * 0.4 +
      0.25 * gauss(x, y + 0.087, 0.038, 0.018)
    const tint = C(skin)
      .lerp(C(0xe47764), blush)
      .lerp(C(0xb46152), 0.18 * gauss(Math.abs(x) - 0.072, y - 0.009, 0.055, 0.023))
    return [x, y, cos(angle) > 0 ? depth(x, y) : z + d * cos(angle), tint]
  })
  const eyes = []
  for (const s of [-1, 1]) {
    oval(head, skin, s * 0.167, -0.045, -0.005, 0.026, 0.049, 0.023)
    oval(head, 0xd98169, s * 0.176, -0.046, 0.011, 0.013, 0.03, 0.008)
    const eye = group(head)
    eyes.push(eye)
    function eyePoint(u, f) {
      const x = s * (0.039 + u * 0.071),
        arch = Math.pow(sin(pi * u), 0.78)
      const y = -0.005 + 0.008 * u + arch * (-0.008 + f * 0.019)
      return [x, y, depth(x, y) + 0.002 + arch * 0.003]
    }
    surface(eye, 0xffffff, 64, 18, (u, f) => {
      const [x, y, z] = eyePoint(u, f),
        a = Math.abs(x) - 0.071
      const r = Math.hypot(a, y - 0.003)
      const tint =
        r < 0.008
          ? C(0x211623)
          : r < 0.015
            ? C(0x543231).lerp(C(0x190f1b), Math.min(1, f + 0.2))
            : C(0xf3d5c7)
      return [x, y, z, tint]
    })
    oval(eye, 0xfffcf2, 0.067 * s, 0.006, eyePoint(0.395, 0.8)[2] + 0.001, 0.0028, 0.0027, 0.0017)
    surface(eye, ink, 32, 2, (u, f) => {
      const [x, y, z] = eyePoint(u, 1)
      return [x, y + (0.001 + 0.0029 * sin(pi * u)) * f, z + 0.0007]
    })
    surface(head, 0x32232a, 40, 3, (u, f) => {
      const x = s * (0.03 + 0.101 * u),
        y =
          0.043 +
          0.012 * sin(pi * u) -
          0.002 * u +
          (0.014 * sin(pi * Math.pow(u, 0.68)) + 0.002) * (f - 0.5)
      return [x, y, depth(x, y) + 0.0025]
    })
    oval(head, 0x9f5344, s * 0.02, -0.094, depth(0.02, -0.094), 0.0068, 0.0028, 0.0018).rotation.z =
      s * 0.16
  }
  surface(head, 0xffffff, 54, 12, (u, f) => {
    const x = (u - 0.5) * 0.096,
      a = Math.abs(x) / 0.048
    const curve = -0.145 + 0.003 * a * a,
      y =
        curve +
        (f - 0.5) * (0.023 + 0.005 * sin(a * pi * 2) * (f > 0.5 ? 1 : 0)) * Math.pow(sin(pi * u), 0.78)
    return [
      x,
      y,
      depth(x, y) + 0.002 + 0.005 * sin(pi * u) * sin(pi * f),
      C(f > 0.56 ? 0xb85d58 : f > 0.35 ? 0x64323b : 0xdf7970),
    ]
  })
  // A raised, asymmetric part and curved, tapered locks framing both temples.
  oval(head, 0x191824, 0, 0.066, -0.06, 0.196, 0.2, 0.166)
  oval(head, 0x191824, 0, 0.179, -0.014, 0.172, 0.079, 0.16)
  function lock(points, width, thick, c) {
    const path = new THREE.CatmullRomCurve3(points.map((a) => v(...a)))
    surface(head, c, 16, 24, (u, t) => {
      const at = path.getPoint(t),
        dir = path.getTangent(t)
      const side = v(-dir.y, dir.x, 0).normalize(),
        normal = dir.clone().cross(side)
      const taper = Math.pow(sin(pi * (0.06 + 0.94 * t)), 0.58)
      at.addScaledVector(side, width * cos(u * 2 * pi) * taper).addScaledVector(
        normal,
        thick * sin(u * 2 * pi) * taper,
      )
      return at.toArray()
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
      0x39323b,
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
  oval(torso, navy, 0, 0.23, 0, 0.232, 0.31, 0.146)
  oval(torso, cream, 0, 0.285, -0.015, 0.256, 0.257, 0.15)
  oval(torso, teal, 0, 0.412, -0.025, 0.211, 0.108, 0.168)
  const limbs = []
  for (const s of [-1, 1]) {
    const arm = group(torso, 0.218 * s, 0.406, 0),
      leg = group(pivot, 0.099 * s, 0, 0),
      knee = group(leg, 0, -0.417, 0)
    limbs.push({ s, arm, leg, knee })
    oval(arm, cream, 0, -0.145, 0, 0.097, 0.212, 0.102)
    oval(arm, 0xeee1c3, 0, -0.292, 0, 0.088, 0.116, 0.087)
    oval(arm, teal, 0, -0.382, 0, 0.071, 0.077, 0.075)
    oval(arm, gold, 0, -0.414, 0, 0.069, 0.022, 0.071)
    oval(arm, skin, 0, -0.476, 0, 0.058, 0.076, 0.056)
    oval(arm, skin, -s * 0.04, -0.472, 0.039, 0.025, 0.043, 0.024)
    oval(leg, navy, 0, -0.241, 0, 0.107, 0.307, 0.118)
    oval(knee, 0x392e33, 0, -0.176, 0, 0.078, 0.222, 0.085)
    oval(knee, 0x7a4937, 0, -0.078, 0, 0.09, 0.094, 0.097)
    oval(knee, gold, 0, -0.071, 0, 0.092, 0.021, 0.098)
    oval(knee, 0x392e33, 0, -0.331, 0.044, 0.091, 0.082, 0.148)
    oval(knee, 0x231f2c, 0, -0.38, 0.045, 0.095, 0.033, 0.151)
    line(torso, teal, 0.035, [
      [s * 0.132, 0.48, 0.067],
      [s * 0.095, 0.39, 0.129],
      [-s * 0.09, 0.135, 0.133],
    ])
    line(torso, gold, 0.008, [
      [s * 0.132, 0.48, 0.103],
      [s * 0.095, 0.39, 0.164],
      [-s * 0.09, 0.135, 0.166],
    ])
  }
  oval(torso, teal, 0, 0.02, 0, 0.253, 0.153, 0.166)
  oval(torso, 0x993e35, 0, 0.095, 0, 0.252, 0.069, 0.164)
  oval(torso, gold, 0, 0.092, 0.163, 0.049, 0.048, 0.013)
  oval(torso, teal, 0, 0.092, 0.174, 0.031, 0.031, 0.009)
  const tail = group(torso, -0.1, 0.456, -0.142)
  surface(tail, 0xd85838, 5, 16, (u, t) => [
    (u - 0.5) * 0.099 - 0.094 * t,
    -0.6 * t + 0.04 * u * t,
    -0.26 * t + 0.034 * sin(t * 7),
  ])
  line(tail, gold, 0.006, [
    [0.05, 0, 0],
    [0.024, -0.14, -0.03],
    [0.003, -0.28, -0.143],
    [-0.02, -0.42, -0.224],
    [-0.044, -0.56, -0.238],
  ])
  // Brass lily clasp on the folded collar.
  for (let i = -2; i < 3; i++) {
    const angle = i * 0.63
    oval(
      torso,
      cream,
      0.044 * sin(angle),
      0.352 + 0.044 * cos(angle),
      -0.193,
      0.014,
      0.043,
      0.009,
    ).rotation.z = -angle
  }
  oval(torso, gold, 0, 0.353, -0.202, 0.024, 0.024, 0.012)
  for (const s of [-1, 1]) {
    line(torso, gold, 0.005, [
      [s * 0.04, 0.346, -0.178],
      [s * 0.101, 0.32, -0.15],
      [s * 0.164, 0.34, -0.114],
      [s * 0.192, 0.38, -0.086],
    ])
    line(torso, 0x964331, 0.012, [
      [s * 0.212, 0.086, -0.08],
      [s * 0.12, 0.067, -0.144],
      [0, 0.08, -0.168],
    ])
  }
  const flower = group(root, 0, 2.14, 0)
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
    surface(petal, 0xffffff, 20, 26, (u, t) => {
      const tint = C(0xfff9df)
        .lerp(C(0xf9a7a9), Math.pow(Math.abs(u * 2 - 1), 3) * 0.68 + 0.3 * (1 - t))
        .lerp(C(0xf9c24b), Math.max(0, 1 - t * 4))
      return [...point(u, t), tint]
    })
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
  function update(t, dt, state) {
    const run = state === 'run',
      glide = state === 'glide',
      dive = state === 'dive',
      win = state === 'win'
    const swing = sin(t * 12),
      breeze = sin(t * 3)
    flower.visible = glide
    flower.rotation.z = 0.045 * breeze
    pivot.position.y = 0.83 + (run ? 0.056 * Math.abs(swing) : 0.004 * breeze)
    pivot.rotation.x = dive ? 1.28 : glide ? 0.145 : run ? 0.12 : 0
    head.rotation.x = dive ? -0.73 : glide ? -0.17 : -0.03 + 0.025 * breeze
    head.rotation.y = run || dive || glide ? 0 : 0.085 * sin(t * 1.52)
    for (const eye of eyes) eye.scale.y = 1 - 0.96 * Math.max(0, 1 - Math.abs((t % 4.7) - 3.4) * 12)
    tail.rotation.x = dive ? -0.6 : glide || run ? 0.88 + 0.13 * breeze : 0.1 * breeze
    torso.rotation.y = run ? 0.12 * swing : 0.025 * breeze
    torso.rotation.z = glide ? 0.07 * sin(t * 2) : run ? 0.04 * cos(t * 12) : 0
    for (const { s, arm, leg, knee } of limbs) {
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
    }
  }
  update(0, 0, 'idle')
  return { root, update }
}
