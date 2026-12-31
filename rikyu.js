import * as T from 'three'

// Adapted from the supplied Muchau-SenRikyu-approved character sheet.
// Every rigid part is one vertex-painted mesh. Arm pivots remain independent.
const { sin, cos, PI, abs, sqrt, exp } = Math
const skin = 0xf1bb88,
  shade = 0xd29065,
  linen = 0xe0d0b9,
  robe = 0x323139,
  hair = 0xf6e4cb
const material = new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide })
function pivot(parent, x = 0, y = 0, z = 0) {
  const g = new T.Group()
  g.position.set(x, y, z)
  parent.add(g)
  return g
}
function paint(parent) {
  const xyz = [],
    rgb = [],
    normals = [],
    index = [],
    tint = new T.Color()
  function add(geo, color) {
    const offset = xyz.length / 3
    const { position: p, normal: n } = geo.attributes
    for (let i = 0; i < p.count; i++) {
      const x = p.getX(i),
        y = p.getY(i),
        z = p.getZ(i)
      xyz.push(x, y, z)
      normals.push(n.getX(i), n.getY(i), n.getZ(i))
      tint.set(typeof color === 'function' ? color(x, y, z) : color)
      rgb.push(tint.r, tint.g, tint.b)
    }
    for (let i = 0; i < (geo.index?.count ?? p.count); i++)
      index.push(offset + (geo.index ? geo.index.getX(i) : i))
    geo.dispose()
  }
  function oval(c, x, y, z, w, h, d, roll = 0, yaw = 0) {
    add(new T.SphereGeometry(1, 20, 14).scale(w, h, d).rotateZ(roll).rotateY(yaw).translate(x, y, z), c)
  }
  function sheet(c, m, n, f) {
    const g = new T.BufferGeometry(),
      points = [],
      tri = []
    for (let i = 0; i <= m; i++)
      for (let j = 0; j <= n; j++) {
        const a = points.length / 3,
          b = a + n + 1
        points.push(...f(i / m, j / n))
        if (i < m && j < n) tri.push(a, b, a + 1, a + 1, b, b + 1)
      }
    g.setAttribute('position', new T.Float32BufferAttribute(points, 3))
    g.setIndex(tri)
    g.computeVertexNormals()
    add(g, c)
  }
  function cord(c, r, points) {
    add(new T.TubeGeometry(new T.CatmullRomCurve3(points.map((a) => new T.Vector3(...a))), 14, r, 6), c)
  }
  function finish() {
    const g = new T.BufferGeometry()
    for (const [name, arr] of Object.entries({ position: xyz, normal: normals, color: rgb }))
      g.setAttribute(name, new T.Float32BufferAttribute(arr, 3))
    g.setIndex(index)
    const mesh = new T.Mesh(g, material)
    mesh.castShadow = true
    parent.add(mesh)
  }
  return { oval, sheet, cord, finish, add }
}

// Horizontal cross sections from the narrow jaw to the shaven crown.
function face(head) {
  const { oval, sheet, finish } = paint(head)
  const sections = [
    [-0.166, 0.006, 0.006, 0.09],
    [-0.157, 0.052, 0.05, 0.065],
    [-0.138, 0.077, 0.083, 0.035],
    [-0.097, 0.108, 0.108, 0.016],
    [-0.068, 0.118, 0.125, 0.003],
    [-0.033, 0.135, 0.139, -0.001],
    [0.008, 0.136, 0.145, -0.004],
    [0.049, 0.14, 0.151, -0.007],
    [0.089, 0.133, 0.144, -0.01],
    [0.121, 0.114, 0.124, -0.012],
    [0.147, 0.086, 0.096, -0.012],
    [0.166, 0.052, 0.061, -0.011],
    [0.175, 0.002, 0.002, -0.01],
  ]
  function section(y) {
    let k = 1
    while (k < sections.length - 1 && sections[k][0] < y) k++
    const a = sections[k - 1],
      b = sections[k]
    const t = (y - a[0]) / (b[0] - a[0]),
      lo = sections[Math.max(0, k - 2)],
      hi = sections[Math.min(sections.length - 1, k + 1)]
    return [1, 2, 3].map((i) => {
      const m = (b[i] - lo[i]) / (b[0] - lo[0]),
        n = (hi[i] - a[i]) / (hi[0] - a[0])
      return (
        T.MathUtils.lerp(a[i], b[i], t * t * (3 - 2 * t)) +
        (b[0] - a[0]) * t * (1 - t) * ((1 - t) * m - t * n)
      )
    })
  }
  const bell = (x, y, w, h) => exp(-((x * x) / (w * w) + (y * y) / (h * h)))
  function shape(x, y) {
    const a = abs(x)
    return (
      0.032 * bell(x, y + 0.055, 0.018, 0.021) +
      0.018 * bell(x, y + 0.024, 0.016, 0.065) +
      0.009 * bell(a - 0.016, y + 0.061, 0.01, 0.012) -
      0.009 * bell(a - 0.056, y - 0.004, 0.031, 0.022) +
      0.009 * bell(a - 0.063, y + 0.031, 0.04, 0.023) -
      0.009 * bell(a - 0.077, y + 0.071, 0.025, 0.035) +
      0.007 * bell(x, y + 0.098, 0.039, 0.026)
    )
  }
  function front(x, y) {
    const [w, d, z] = section(y)
    return z + d * sqrt(Math.max(0, 1 - (x / w) ** 2)) + shape(x, y)
  }
  sheet(skin, 96, 90, (u, t) => {
    const a = u * 2 * PI,
      y = -0.166 + 0.341 * t
    const [w, d, z] = section(y),
      x = w * sin(a)
    return [x, y, z + d * cos(a) + (cos(a) > 0 ? shape(x, y) : 0)]
  })
  // Short warm grey stubble around the temples, leaving a wide clear forehead.
  sheet(0xd7af8c, 50, 28, (u, t) => {
    const a = PI + (0.5 - u) * (3.98 + 0.41 * sin(PI * t) - 0.2 * cos(PI * t))
    const y = -0.112 + 0.219 * t + 0.018 * sin(PI * t) * cos(2 * a) + 0.013 * (1 - t) * abs(sin(a))
    const [w, d, z] = section(y)
    return [(w + 0.0012) * sin(a), y, z + (d + 0.0012) * cos(a)]
  })
  // Tapered brush shapes sit on the curved plane of each cheek.
  function stroke(c, s, x, y, dx, dy, bow, h, raise = 0.0015, full = 0) {
    sheet(c, 20, 5, (u, t) => {
      const X = s * (x + dx * u),
        Y = y + dy * u + bow * sin(u * PI) + (t - 0.5) * h * (0.03 + 0.97 * Math.pow(sin(u * PI), 0.57))
      return [X, Y, front(X, Y) + raise + full * sin(t * PI) * sin(PI * u)]
    })
  }
  for (const s of [-1, 1]) {
    oval(skin, s * 0.135, -0.043, 0.008, 0.034, 0.048, 0.024, -s * 0.39)
    oval(0xe6a878, s * 0.142, -0.043, 0.028, 0.017, 0.028, 0.005, -s * 0.4)
    oval(skin, s * 0.135, -0.056, 0.031, 0.012, 0.014, 0.004)
    stroke(0xc3865e, s, 0.013, 0.044, 0.091, -0.019, 0.012, 0.018)
    stroke(hair, s, 0.011, 0.05, 0.095, -0.015, 0.013, 0.024, 0.005, 0.009)
    stroke(0xd59869, s, 0.023, 0.021, 0.071, -0.009, 0.008, 0.004)
    stroke(0x784d36, s, 0.036, 0.003, 0.034, -0.001, -0.004, 0.011, 0.002)
    stroke(0x402f2b, s, 0.023, 0.006, 0.065, -0.003, 0.003, 0.0065, 0.003)
    stroke(0x47322a, s, 0.041, 0.003, 0.022, -0.001, -0.003, 0.008, 0.003)
    stroke(0xe0a275, s, 0.031, -0.017, 0.038, -0.004, -0.003, 0.007)
    stroke(0xd49468, s, 0.076, -0.011, 0.029, 0.001, 0.001, 0.003)
    stroke(0xd09269, s, 0.083, -0.018, 0.026, -0.002, 0.001, 0.0034)
    stroke(0xd49669, s, 0.047, -0.06, 0.056, 0.026, 0.004, 0.006)
    stroke(0xc78761, s, 0.024, -0.071, 0.024, -0.037, 0.005, 0.004)
    stroke(0xb67654, s, 0.006, -0.067, 0.017, 0.003, -0.001, 0.0024)
    // A pair of tapered, slightly asymmetric ivory locks under the chin.
    sheet(s === 1 ? hair : 0xe3cfb5, 22, 16, (u, t) => {
      const a = u * 2 * PI,
        r = (0.001 + 0.016 * (1 - t) ** 0.62) * (0.74 + 0.38 * sin(PI * t))
      return [
        s * (0.014 - 0.011 * t) + sin(a) * r,
        -0.122 - (s === 1 ? 0.081 : 0.062) * t,
        0.123 + 0.015 * sin(t * PI) + cos(a) * r * 0.72,
      ]
    })
  }
  stroke(0x935e47, 1, -0.036, -0.098, 0.072, 0, -0.0025, 0.0034)
  stroke(0xe6ac7d, 1, -0.025, -0.105, 0.05, 0, -0.001, 0.0026)
  finish()
}
function cloak(body) {
  const { oval, sheet, cord, finish } = paint(body)
  const ring = (c, rows, flutes = 0) =>
    sheet(c, 64, rows.length - 1, (u, t) => {
      const [y, w, d, z] = rows[Math.round(t * (rows.length - 1))]
      const a = u * PI * 2,
        r = 1 + flutes * cos(a * 14)
      return [w * sin(a) * r, y, z + d * cos(a) * r]
    })
  ring(
    0x424048,
    [
      [0.015, 0.344, 0.327, 0.079],
      [0.06, 0.362, 0.334, 0.07],
      [0.15, 0.341, 0.305, 0.059],
      [0.26, 0.252, 0.185, 0.02],
    ],
    0.039,
  )
  ring(robe, [
    [0.102, 0.306, 0.255, 0.03],
    [0.291, 0.255, 0.175, 0],
    [0.462, 0.283, 0.191, 0],
    [0.561, 0.301, 0.172, 0],
    [0.622, 0.277, 0.151, 0],
    [0.677, 0.186, 0.128, 0],
    [0.699, 0.115, 0.098, 0.01],
  ])
  ring(shade, [
    [0.622, 0.112, 0.109, 0.052],
    [0.678, 0.098, 0.094, 0.038],
    [0.729, 0.088, 0.087, 0.033],
    [0.796, 0.084, 0.078, 0.032],
  ])
  ring(0x695949, [
    [0.246, 0.278, 0.206, 0.01],
    [0.302, 0.267, 0.188, 0.007],
  ])
  for (const s of [-1, 1]) {
    oval(0x393842, s * 0.145, 0.127, 0.193, 0.173, 0.12, 0.206, -0.1 * s)
    const lapel = (color, width, offset) =>
      sheet(color, 16, 4, (t, u) => {
        const x = s * (0.09 + 0.009 * sin(PI * t) - 0.097 * t + width * u * (1 - 0.2 * t))
        return [
          x,
          0.714 - 0.092 * t - 0.05 * u * (1 - t),
          0.087 + 0.092 * Math.pow(t, 0.65) - 0.018 * u + offset + 0.002 * s,
        ]
      })
    lapel(linen, 0.027, 0.004)
    lapel(0x414049, 0.107, -0.004)
    cord(0x695d53, 0.009, [
      [s * 0.133, 0.398, 0.18],
      [s * 0.061, 0.366, 0.205],
      [0, 0.356, 0.21],
    ])
    oval(0x76675b, s * 0.028, 0.333, 0.217, 0.014, 0.036, 0.009, -s * 0.24)
  }
  oval(0x847164, 0, 0.358, 0.217, 0.021, 0.018, 0.014)
  finish()
}
function sleeve(body, s) {
  const arm = pivot(body, s * 0.224, 0.545, 0.022)
  const { sheet, oval, finish } = paint(arm)
  oval(robe, s * 0.025, -0.114, 0.044, 0.106, 0.173, 0.134, -s * 0.23)
  // Broad hanging sleeves taper from the elbow to the wrist.
  sheet(0x393841, 38, 20, (u, t) => {
    const a = 2 * PI * u
    return [
      s * (0.043 - 0.138 * t) + sin(a) * (0.1 - 0.028 * t),
      -0.245 + 0.023 * t + cos(a) * (0.153 + 0.042 * t),
      0.085 + 0.247 * t + 0.022 * sin(a) * s,
    ]
  })
  oval(0x24242d, -s * 0.095, -0.221, 0.335, 0.081, 0.192, 0.026, 0, s * 0.28)
  finish()
  const hand = pivot(arm, -s * 0.12, -0.159 - 0.017 * s, 0.377)
  const h = paint(hand)
  h.oval(skin, 0, 0, 0, 0.043, 0.052, 0.061, -s * 0.23)
  h.oval(skin, -s * 0.021, 0.036, 0.031, 0.019, 0.017, 0.047, -s * 0.23, -s * 0.65)
  for (let i = 0; i < 4; i++) {
    const len = 0.043 - 0.004 * abs(1 - i)
    h.oval(skin, -s * 0.026, 0.012 - i * 0.017, 0.059, len, 0.01, 0.014, s * 0.12, s * 0.61)
  }
  h.finish()
  return { arm, hand }
}
export function createRikyu(parent) {
  const root = pivot(parent, -1.08, 0.64, -1.76),
    body = pivot(root),
    head = pivot(body, 0, 0.862, 0.069)
  head.rotation.set(0.045, 0.105, 0)
  cloak(body)
  face(head)
  const left = sleeve(body, 1),
    right = sleeve(body, -1)
  const bowl = pivot(body, 0, 0.319, 0.394),
    clay = paint(bowl)
  const rim = [
    [0, 0],
    [0.052, 0],
    [0.054, 0.014],
    [0.084, 0.032],
    [0.103, 0.075],
    [0.113, 0.131],
    [0.11, 0.136],
    [0.102, 0.132],
    [0.095, 0.074],
    [0.068, 0.033],
    [0, 0.026],
  ]
  clay.add(
    new T.LatheGeometry(
      rim.map(([x, y]) => new T.Vector2(x, y)),
      48,
    ),
    0x594735,
  )
  clay.oval(0x899445, 0, 0.104, 0, 0.098, 0.003, 0.098)
  clay.finish()
  root.userData = {
    body,
    head,
    leftArm: left.arm,
    rightArm: right.arm,
    leftHand: left.hand,
    rightHand: right.hand,
    bowl,
    arms: [left.arm, right.arm],
  }
  return root
}
