import { bindFace } from './expression.js'
import * as T from 'three'

// Yeoni sits on the west cushion. All coordinates are relative to its upper face.
// Her still figure is one vertex-coloured mesh, including the tea and hairpin.
export function createYeoni(parent, cast = undefined) {
  const { sin, cos, PI, exp, sqrt } = Math
  const root = new T.Group()
  root.name = '연이'
  root.position.set(-1.08, 0.435, -2.18)
  parent.add(root)
  const vertices = [],
    colors = [],
    indices = []
  const skin = 0xffcbac,
    hair = 0x342e38,
    ink = 0x39282a,
    gold = 0xcaa365
  const coat = 0x636372,
    shade = 0x4c4856,
    lining = 0xd9cabd
  const head = new T.Matrix4().makeRotationFromEuler(new T.Euler(0.038, 0.09, -0.04))
  head.setPosition(0, 0.91, 0.046)
  let transform = new T.Matrix4()
  const v = (x, y, z) => new T.Vector3(x, y, z)
  const C = (c) => new T.Color(c)
  function point(x, y, z, color) {
    const p = v(x, y, z).applyMatrix4(transform)
    vertices.push(p.x, p.y, p.z)
    const c = color instanceof T.Color ? color : C(color)
    colors.push(c.r, c.g, c.b)
  }
  function grid(n, m, fn, flip = false) {
    const offset = vertices.length / 3
    for (let j = 0; j <= m; j++)
      for (let i = 0; i <= n; i++) {
        fn(i / n, j / m)
        if (i < n && j < m) {
          const a = offset + j * (n + 1) + i,
            b = a + n + 1
          if (flip) indices.push(a, b, a + 1, b, b + 1, a + 1)
          else indices.push(a, a + 1, b, b, a + 1, b + 1)
        }
      }
  }
  function ell(c, x, y, z, w, h, d, rz = 0, rx = 0, ry = 0) {
    const rot = new T.Euler(rx, ry, rz)
    const n = Math.max(w, h, d) > 0.075 ? 24 : 12
    grid(n, n / 2, (u, t) => {
      const a = 2 * PI * u,
        b = PI * (t - 0.5)
      const p = v(w * sin(a) * cos(b), h * sin(b), d * cos(a) * cos(b)).applyEuler(rot)
      point(p.x + x, p.y + y, p.z + z, c)
    })
  }
  // Sweep flattened cloth, hair and small ceramic details around their own spines.
  function strand(c, path, w, d = w, taper = 0.1, axis = v(0, 0, 1)) {
    const line = new T.CatmullRomCurve3(path.map(([x, y, z]) => v(x, y, z)))
    grid(w > 0.024 ? 16 : 8, 18, (u, t) => {
      const f = line.getTangent(t),
        a = axis.clone().cross(f).normalize(),
        b = f.clone().cross(a)
      const k = taper + (1 - taper) * Math.pow(sin(PI * t), 0.56)
      const p = line
        .getPoint(t)
        .addScaledVector(a, w * cos(2 * PI * u) * k)
        .addScaledVector(b, d * sin(2 * PI * u) * k)
      point(p.x, p.y, p.z, c)
    })
  }
  function robe(c, rows, folds = 0) {
    grid(80, rows.length - 1, (u, t) => {
      const [y, w, d, z] = rows[Math.round(t * (rows.length - 1))]
      const a = PI * 2 * u,
        r = 1 + folds * 0.04 * cos(14 * a + 0.18 * sin(5 * a)) * (1 - t)
      point(w * sin(a) * r, y, z + d * cos(a) * r, c)
    })
  }
  robe(
    0xd0bfac,
    [
      [0.002, 0.39, 0.371, 0.016],
      [0.018, 0.398, 0.38, 0.017],
      [0.1, 0.37, 0.372, 0.019],
      [0.16, 0.329, 0.296, 0.02],
      [0.216, 0.266, 0.173, 0],
      [0.317, 0.197, 0.139, 0],
    ],
    1,
  )
  robe(coat, [
    [0.24, 0.215, 0.143, 0],
    [0.32, 0.194, 0.134, 0],
    [0.465, 0.214, 0.154, 0],
    [0.56, 0.244, 0.14, 0],
    [0.605, 0.226, 0.122, 0],
    [0.655, 0.097, 0.091, 0],
    [0.65, 0.002, 0.002, 0],
  ])
  robe(shade, [
    [0.25, 0.225, 0.151, 0],
    [0.288, 0.212, 0.148, 0],
    [0.328, 0.203, 0.144, 0],
  ])
  ell(skin, 0, 0.693, 0.008, 0.068, 0.113, 0.067)
  grid(20, 10, (u, t) => {
    const x = (u - 0.5) * 0.128 * t,
      y = 0.556 + 0.123 * t,
      z = 0.152 - 0.062 * t * t - 0.028 * t ** 6 - 0.145 * (u - 0.5) ** 2 * t ** 4
    point(x, y, z, skin)
  })
  for (const s of [-1, 1]) {
    const edge = s === 1 ? 0.012 : 0
    const collar = [
      [s * 0.075, 0.684, 0.032],
      [s * 0.071, 0.615, 0.122],
      [s * 0.011, 0.536, 0.167],
      [-s * 0.098, 0.405, 0.15],
      [-s * 0.153, 0.324, 0.104],
    ]
    strand(
      lining,
      collar.map(([x, y, z]) => [x, y, z + edge]),
      0.032,
      0.006,
      0.8,
    )
    strand(
      shade,
      collar.map(([x, y, z]) => [x + s * 0.041, y - 0.014, z + edge - 0.006]),
      0.028,
      0.008,
      0.9,
    )
    ell(coat, s * 0.222, 0.441, 0.066, 0.097, 0.19, 0.11, s * 0.19, -0.4)
    const sleeve = [
      [s * 0.251, 0.319, 0.129],
      [s * 0.234, 0.293, 0.214],
      [s * 0.185, 0.306, 0.287],
      [s * 0.151, 0.345, 0.322],
    ]
    strand(coat, sleeve, 0.097, 0.128, 0.86, v(0, 1, 0))
    ell(shade, s * 0.151, 0.351, 0.315, 0.077, 0.095, 0.069, 0, -0.51, -s * 0.75)
    ell(lining, s * 0.142, 0.366, 0.328, 0.059, 0.061, 0.052)
    ell(skin, s * 0.108, 0.394, 0.367, 0.045, 0.051, 0.063, 0, -0.34, -s * 0.51)
    ell(skin, s * 0.099, 0.429, 0.408, 0.016, 0.015, 0.042, 0, -0.2, -s * 0.48)
    for (let i = 0; i < 4; i++) {
      const y = 0.365 + 0.014 * i,
        r = 0.08 + 0.007 * i
      strand(
        skin,
        [
          [s * (r + 0.028), y, 0.39],
          [s * (r + 0.015), y, 0.427],
          [s * (r - 0.013), y + 0.002, 0.452],
          [s * (r - 0.025), y + 0.007, 0.455],
        ],
        0.008,
        0.008,
        0.7,
      )
    }
  }
  // Long lined sleeves hang from the forearms and fold back over the lap.
  for (const s of [-1, 1]) {
    const cuff = [
      [s * 0.239, 0.4, 0.248],
      [s * 0.231, 0.317, 0.271],
      [s * 0.257, 0.159, 0.257],
      [s * 0.296, 0.066, 0.204],
    ]
    strand(coat, cuff, 0.108, 0.122, 0.72)
    strand(
      lining,
      cuff.map(([x, y, z]) => [x - 0.086 * s, y, z + 0.05]),
      0.028,
      0.075,
      0.8,
    )
    const sprig = [
      [s * 0.31, 0.138, 0.364],
      [s * 0.282, 0.195, 0.382],
      [s * 0.261, 0.249, 0.391],
      [s * 0.235, 0.284, 0.394],
    ]
    strand(0xb8a799, sprig, 0.0027, 0.002, 0.38)
    for (const [x, y, z] of sprig.slice(1)) {
      for (let i = 0; i < 5; i++) {
        const a = (i * 2 * PI) / 5
        ell(0xd9c2ae, x + 0.009 * cos(a), y + 0.009 * sin(a), z, 0.008, 0.005, 0.003, a)
      }
      ell(gold, x, y, z + 0.003, 0.004, 0.004, 0.003)
    }
    for (const [x, y, z] of sprig.slice(0, 2))
      ell(0xc1ad97, x + s * 0.013, y + 0.013, z, 0.007, 0.018, 0.003, -s * 0.59)
  }
  // Stoneware with a worn foot and warm, pale crackle glaze.
  const bowl = [
    [0, 0],
    [0.049, 0],
    [0.052, 0.015],
    [0.078, 0.03],
    [0.1, 0.066],
    [0.112, 0.117],
    [0.11, 0.126],
    [0.104, 0.127],
    [0.096, 0.09],
    [0.052, 0.036],
    [0, 0.033],
  ]
  grid(48, bowl.length - 1, (u, t) => {
    const i = Math.round(t * (bowl.length - 1)),
      [r, h] = bowl[i],
      a = u * PI * 2
    point(
      r * sin(a),
      0.343 + h + 0.0016 * sin(3 * a) * t,
      0.383 + r * cos(a),
      i < 3 ? 0x8d7053 : i === 6 ? 0xf2ddbb : 0xc7ad90,
    )
  })
  ell(0x80874c, 0, 0.448, 0.383, 0.101, 0.002, 0.101)
  strand(
    0x9d836a,
    [
      [0.014, 0.375, 0.463],
      [0.022, 0.408, 0.481],
      [0.013, 0.427, 0.488],
      [0.032, 0.455, 0.492],
      [0.029, 0.468, 0.492],
    ],
    0.0019,
    0.0019,
    1,
  )

  transform = head
  const rows = [
    [-0.194, 0.003, 0.004, 0.069],
    [-0.184, 0.042, 0.054, 0.047],
    [-0.158, 0.082, 0.099, 0.026],
    [-0.112, 0.121, 0.134, 0.013],
    [-0.068, 0.147, 0.151, 0.002],
    [-0.025, 0.157, 0.153, 0],
    [0.045, 0.16, 0.154, 0],
    [0.115, 0.153, 0.145, -0.007],
    [0.174, 0.123, 0.119, -0.011],
    [0.205, 0.078, 0.081, -0.012],
    [0.223, 0.001, 0.001, -0.012],
  ]
  function profile(y) {
    const i = Math.max(
        1,
        rows.findIndex((r) => r[0] >= y),
      ),
      p = rows[i - 1],
      q = rows[i]
    const k = (y - p[0]) / (q[0] - p[0])
    return [1, 2, 3].map((c) => p[c] + (q[c] - p[c]) * k)
  }
  const g = (x, y, w, h) => exp(-((x * x) / (w * w) + (y * y) / (h * h)))
  function depth(x, y) {
    const [w, d, z] = profile(y)
    return (
      z +
      d * sqrt(Math.max(0, 1 - (x / w) ** 2)) +
      0.008 * g(x, y + 0.035, 0.016, 0.05) +
      0.013 * g(x, y + 0.066, 0.018, 0.014) +
      0.006 * g(Math.abs(x) - 0.084, y + 0.046, 0.05, 0.035) -
      0.004 * g(Math.abs(x) - 0.067, y, 0.04, 0.024)
    )
  }
  grid(80, 74, (u, t) => {
    const a = u * PI * 2,
      y = -0.194 + 0.41699 * t,
      [w, d, z] = profile(y),
      x = w * sin(a)
    const col = C(skin).lerp(
      C(0xe3786c),
      0.36 * g(Math.abs(x) - 0.09, y + 0.052, 0.041, 0.024) + 0.15 * g(x, y + 0.065, 0.022, 0.012),
    )
    point(x, y, cos(a) > 0 ? depth(x, y) : z + d * cos(a), col)
  })
  for (const s of [-1, 1]) {
    ell(skin, s * 0.154, -0.039, -0.014, 0.026, 0.044, 0.018)
    ell(0xdc886e, s * 0.164, -0.041, -0.001, 0.012, 0.026, 0.009)
    function eye(u, t) {
      const x = s * (0.028 + 0.081 * u),
        arc = sin(PI * u) ** 0.75
      const y = -0.012 + 0.006 * u + arc * (-0.023 + t * 0.048)
      return [x, y, depth(x, y) + 0.002 + 0.003 * arc]
    }
    grid(
      54,
      16,
      (u, t) => {
        const [x, y, z] = eye(u, t),
          r = Math.hypot(Math.abs(x) - 0.063, y + 0.003)
        const c =
          r < 0.012
            ? C(ink)
            : r < 0.024
              ? C(0x986c51).lerp(C(ink), Math.min(1, t * 0.94 + 0.15))
              : C(0xf3dfce)
        point(x, y, z, c)
      },
      s < 0,
    )
    grid(
      42,
      2,
      (u, t) => {
        const [x, y, z] = eye(u, 1)
        point(x, y + (0.002 + 0.0046 * sin(PI * u) + 0.003 * u ** 3) * t, z + 0.001, ink)
      },
      s < 0,
    )
    for (const k of [0.82, 0.91, 0.99]) {
      const [x, y, z] = eye(k, 1)
      strand(
        ink,
        [
          [x, y + 0.003, z + 0.001],
          [x + s * 0.004, y + 0.005, z - 0.001],
          [x + s * 0.009, y + 0.011, z - 0.005],
        ],
        0.0013,
        0.001,
        0.02,
      )
    }
    const [gx, gy, gz] = eye(0.37, 0.73)
    ell(0xfff4dc, gx, gy, gz + 0.0008, 0.0033, 0.0034, 0.0017)
    grid(
      30,
      2,
      (u, t) => {
        const x = s * (0.03 + 0.085 * u),
          y = 0.034 + 0.013 * sin(PI * u) + 0.004 * u + (0.003 + 0.006 * sin(PI * u)) * (t - 0.5)
        point(x, y, depth(x, y) + 0.002, 0x473038)
      },
      s < 0,
    )
    ell(0xb57060, s * 0.011, -0.073, depth(0.011, -0.073), 0.003, 0.0015, 0.001)
  }
  grid(44, 14, (u, t) => {
    const x = 0.066 * (u - 0.5),
      a = Math.abs(2 * u - 1)
    const y =
      -0.113 +
      0.002 * a * a +
      sin(u * PI) ** 0.72 *
        (t - 0.5) *
        (t > 0.5 ? 0.014 + 0.006 * exp(-((a - 0.25) ** 2) / 0.025) : 0.019)
    point(
      x,
      y,
      depth(x, y) + 0.001 + 0.002 * sin(t * PI),
      Math.abs(t - 0.5) < 0.06 ? 0x83493b : t < 0.5 ? 0xed9f88 : 0xd18070,
    )
  })
  // Soft side part, double knot and a single ivory blossom on a trailing pin.
  ell(hair, 0, 0.055, -0.066, 0.175, 0.186, 0.15)
  ell(hair, 0, 0.162, -0.017, 0.155, 0.085, 0.143)
  ell(hair, 0, 0.03, -0.195, 0.111, 0.098, 0.086)
  ell(hair, 0, 0.156, -0.171, 0.114, 0.11, 0.099)
  for (let k = 0; k < 5; k++) {
    const a = k * 0.024 - 0.046
    ell(k % 2 ? 0x3c343e : 0x362e37, a, 0.033, -0.203, 0.055, 0.096, 0.084, -0.34)
    ell(k % 2 ? 0x403741 : 0x382f37, a, 0.152, -0.186, 0.061, 0.111, 0.085, 0.37)
  }
  for (const s of [-1, 1]) {
    for (let k = 0; k < 4; k++) {
      const h = 0.014 * k
      const path = [
        [-0.027, 0.212, 0.08],
        [-0.021 + s * 0.056, 0.164 + h, 0.127 - h],
        [s * 0.112, 0.112 + h, 0.105 - h],
        [s * 0.159, 0.039 + h, 0.049 - h],
        [s * 0.149, -0.01 + h, -0.083],
        [s * 0.08, 0.008, -0.188],
      ]
      strand([hair, 0x413741, 0x3b333b, hair][k], path, 0.047, 0.033, 0.4)
    }
    strand(
      hair,
      [
        [s * 0.131, 0.116, 0.102],
        [s * 0.152, 0.047, 0.071],
        [s * 0.142, -0.066, 0.072],
        [s * 0.139, -0.147, 0.073],
        [s * 0.118, -0.237, 0.071],
      ],
      0.018,
      0.016,
      0.025,
    )
  }
  strand(
    hair,
    [
      [0, 0.206, 0.084],
      [-0.033, 0.156, 0.137],
      [-0.052, 0.096, 0.16],
      [-0.051, 0.037, 0.156],
    ],
    0.016,
    0.014,
    0.025,
  )
  strand(
    gold,
    [
      [-0.249, 0.115, -0.15],
      [0.003, 0.099, -0.18],
      [0.175, 0.083, -0.174],
    ],
    0.008,
    0.008,
    1,
  )
  for (let k = 0; k < 5; k++) {
    const a = (k * 2 * PI) / 5
    ell(0xf5e1c7, -0.206 + 0.021 * cos(a), 0.119 + 0.021 * sin(a), -0.141, 0.018, 0.013, 0.011, a)
  }
  ell(gold, -0.206, 0.119, -0.128, 0.011, 0.011, 0.011)
  strand(
    gold,
    [
      [-0.213, 0.117, -0.145],
      [-0.221, 0.048, -0.137],
      [-0.225, -0.042, -0.124],
    ],
    0.003,
    0.003,
    1,
  )
  for (let i = 0; i < 3; i++) ell(gold, -0.221, 0.073 - 0.05 * i, -0.135, 0.009, 0.014, 0.009)
  for (let k = 0; k < 7; k++) {
    const a = (k * 2 * PI) / 7
    strand(
      k % 2 ? 0x777889 : 0x636579,
      [
        [-0.225, -0.04, -0.124],
        [-0.224 + 0.01 * cos(a), -0.112, -0.12 + 0.01 * sin(a)],
        [-0.225 + 0.019 * cos(a), -0.196, -0.113 + 0.019 * sin(a)],
      ],
      0.008,
      0.008,
      0.86,
    )
  }
  const geo = new T.BufferGeometry()
  geo.setAttribute('position', new T.Float32BufferAttribute(vertices, 3))
  geo.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
  geo.setIndex(indices)
  geo.computeVertexNormals()
  const mesh = new T.Mesh(geo, new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide }))
  mesh.castShadow = mesh.receiveShadow = true
  cast?.set('연이', bindFace('연이', [mesh], head))
  root.add(mesh)
  return root
}
