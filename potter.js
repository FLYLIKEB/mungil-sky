import * as T from 'three'

// Potter.png, adapted to the existing CHR-7 stall and hand-thrown earthenware.
export function sculptPotter(s) {
  const { add, oval, lathe, cord } = s
  const { sin, cos, PI, abs, exp, sqrt } = Math
  const tau = PI * 2
  const skin = 0xd58f5e,
    light = 0xe19e6d,
    clay = 0xb5754e,
    linen = 0xd1ab84
  const hair = 0x332627,
    ink = 0x271e21,
    lock = 0x483433,
    robe = 0x60473e,
    hem = 0x98735a
  function sheet(color, rows, cols, at) {
    const g = new T.BufferGeometry(),
      points = [],
      indices = []
    for (let i = 0; i <= rows; i++)
      for (let k = 0; k <= cols; k++) {
        const a = points.length / 3,
          b = a + cols + 1
        points.push(...at(i / rows, k / cols))
        if (i < rows && k < cols) indices.push(a, b, a + 1, a + 1, b, b + 1)
      }
    g.setAttribute('position', new T.Float32BufferAttribute(points, 3))
    g.setIndex(indices)
    g.computeVertexNormals()
    add(g, color, [0, 0, 0])
  }
  function tuft(c, a, b, d, width, thickness = width * 0.6) {
    const curve = new T.QuadraticBezierCurve3(...[a, b, d].map((v) => new T.Vector3(...v)))
    const axes = curve.computeFrenetFrames(10, false)
    sheet(c, 9, 10, (u, t) => {
      const k = Math.round(t * 10),
        r = Math.sin(PI * (0.19 + 0.81 * t)) ** 0.78
      return curve
        .getPoint(t)
        .addScaledVector(axes.normals[k], width * r * cos(tau * u))
        .addScaledVector(axes.binormals[k], thickness * r * sin(tau * u))
        .toArray()
    })
  }
  // A continuous face with a broad nose, shallow eye sockets and high cheeks.
  const height = 1.42
  function type(x, y) {
    const bell = (d, w) => exp(-((d / w) ** 2)),
      a = abs(x)
    return (
      0.019 * bell(x, 0.021) * bell(y + 0.013, 0.06) +
      0.033 * bell(x, 0.022) * bell(y + 0.043, 0.02) +
      0.019 * bell(a - 0.021, 0.015) * bell(y + 0.05, 0.012) -
      0.007 * bell(a - 0.056, 0.035) * bell(y, 0.019) +
      0.008 * bell(a - 0.078, 0.049) * bell(y + 0.036, 0.028) +
      0.014 * bell(a - 0.055, 0.053) * bell(y - 0.029, 0.024) +
      0.009 * bell(x, 0.06) * bell(y + 0.081, 0.026)
    )
  }
  function dims(y) {
    const w = Math.max(0, 1 - ((y + 0.004) / 0.166) ** 2)
    return [0.149 * w ** 0.36, 0.153 * w ** 0.42, -0.007 + Math.max(0, -y) * 0.21]
  }
  function surface(x, y) {
    const [w, d, z] = dims(y)
    return z + d * sqrt(Math.max(0, 1 - (x / w) ** 2)) + type(x, y)
  }
  sheet(skin, 80, 65, (u, t) => {
    const y = -0.169 + 0.33 * t,
      a = tau * u
    const [w, d, z] = dims(y),
      x = w * sin(a)
    return [x, height + y, z + d * cos(a) + (cos(a) > 0 ? type(x, y) : 0)]
  })
  const stroke = (c, side, x0, y0, len, dy, arc, h, raise = 0.002) => {
    sheet(c, 20, 4, (u, t) => {
      const x = side * (x0 + u * len)
      const y = y0 + dy * u + arc * sin(PI * u) + (t - 0.5) * h * (0.12 + 0.88 * sin(PI * u) ** 0.48)
      return [x, height + y, surface(x, y) + raise + 0.001 * sin(t * PI)]
    })
  }
  for (const side of [-1, 1]) {
    oval(skin, [side * 0.145, 1.39, 0.006], [0.034, 0.044, 0.024], [0, 0, -side * 0.22])
    oval(clay, [side * 0.151, 1.391, 0.025], [0.018, 0.026, 0.006])
    cord(light, 0.004, [
      [side * 0.15, 1.371, 0.031],
      [side * 0.16, 1.405, 0.03],
      [side * 0.145, 1.406, 0.03],
    ])
    stroke(0xf5dfc3, side, 0.026, -0.003, 0.059, 0.005, 0.003, 0.016)
    const x = side * 0.052,
      z = surface(x, 0)
    oval(0x543322, [x, 1.42, z + 0.003], [0.009, 0.009, 0.003], [0, side * 0.35, 0])
    oval(0x211919, [x, 1.421, z + 0.005], [0.005, 0.007, 0.002], [0, side * 0.35, 0])
    oval(0xffedc9, [x - 0.002, 1.424, z + 0.007], [0.0018, 0.0018, 0.001])
    stroke(ink, side, 0.023, 0.002, 0.065, 0.003, 0.005, 0.005, 0.008)
    stroke(0xb66f49, side, 0.036, -0.013, 0.042, 0.003, -0.0016, 0.0026)
    stroke(0xb77650, side, 0.017, 0.017, 0.084, 0.013, 0.003, 0.016)
    stroke(hair, side, 0.012, 0.024, 0.093, 0.013, 0.005, 0.024, 0.006)
    for (let n = 0; n < 4; n++)
      stroke(lock, side, 0.061 + n * 0.006, 0.037, 0.031, 0.011 - n * 0.002, 0.002, 0.004, 0.008)
    stroke(0x734332, side, 0.009, -0.053, 0.021, -0.001, 0.001, 0.006, 0.004)
    for (let i = 0; i < 11; i++) {
      const x = 0.056 + (i % 5) * 0.009 + sin(7 * i) * 0.006,
        y = -0.023 - (0.042 * ((i * 13) % 17)) / 17
      oval(0xb97854, [x * side, height + y, surface(x, y) + 0.001], [0.0016, 0.001, 0.0015])
    }
  }
  stroke(0x723d32, 1, -0.035, -0.08, 0.07, 0, 0.002, 0.004)
  stroke(0xcb7951, 1, -0.025, -0.086, 0.05, 0, 0.002, 0.004)
  // Swept-back crown and temple locks. The rear knot is held by undyed cloth.
  oval(hair, [0, 1.446, -0.059], [0.162, 0.156, 0.147])
  oval(ink, [0, 1.388, -0.082], [0.14, 0.107, 0.118])
  for (const side of [-1, 1]) {
    tuft(
      ink,
      [side * 0.004, 1.356, 0.158],
      [side * 0.059, 1.342, 0.173],
      [side * 0.086, 1.352, 0.137],
      0.012,
      0.012,
    )
    tuft(
      hair,
      [side * 0.006, 1.357, 0.156],
      [side * 0.035, 1.36, 0.174],
      [side * 0.097, 1.345, 0.138],
      0.014,
      0.009,
    )
    sheet(hair, 22, 9, (u, t) => {
      const x = side * 0.115 * u,
        y = 0.078 + 0.02 * sin(2 * u) + 0.003 * sin(22 * u) + 0.039 * t
      return [x, height + y, surface(x, y) + 0.002 + 0.005 * t]
    })
    for (let n = 0; n < 12; n++) {
      const u = n / 11,
        a = u * 1.39
      const x = side * (0.004 + 0.141 * sin(a)),
        y = 1.497 + 0.028 * sin(PI * u) - 0.083 * u ** 4
      const z = surface(x, y - height)
      tuft(
        [hair, lock, 0x382b2d][n % 3],
        [x, y, z - 0.008 - 0.011 * u],
        [side * 0.19 * u, 1.66 - 0.118 * u ** 2, -0.027],
        [side * 0.028 * u, 1.58, -0.165],
        0.025,
        0.022,
      )
    }
    tuft(
      hair,
      [side * 0.122, 1.502, 0.081],
      [side * 0.184, 1.476, 0.076],
      [side * 0.184, 1.38, 0.068],
      0.013,
    )
    tuft(
      lock,
      [side * 0.124, 1.495, 0.072],
      [side * 0.169, 1.465, 0.099],
      [side * 0.177, 1.415, 0.082],
      0.006,
    )
    tuft(
      hair,
      [side * 0.136, 1.431, 0.049],
      [side * 0.124, 1.366, 0.061],
      [side * 0.157, 1.336, 0.062],
      0.015,
    )
    for (let i = 0; i < 5; i++)
      tuft(
        hair,
        [side * (0.06 + i * 0.016), 1.43, -0.13],
        [side * (0.11 + i * 0.012), 1.36, -0.105],
        [side * (0.091 + i * 0.016), 1.3 + 0.01 * i, -0.067],
        0.024,
      )
    for (let n = 0; n < 4; n++) {
      tuft(
        n === 2 ? lock : hair,
        [side * 0.004, 1.359 + n * 0.002, 0.159],
        [side * 0.042, 1.366, 0.174 - n * 0.004],
        [side * (0.065 + 0.005 * n), 1.333 + 0.006 * n, 0.14 - n * 0.005],
        0.013,
        0.01,
      )
    }
  }
  oval(hair, [0, 1.306, 0.075], [0.142, 0.072, 0.079])
  for (let i = -9; i <= 9; i++) {
    const a = i / 9,
      x = 0.126 * a,
      y = 1.315 + 0.057 * abs(a),
      z = 0.147 - 0.072 * a * a
    const length = 0.091 - 0.041 * abs(a) + 0.01 * sin(i * 5)
    tuft(
      i % 3 === 0 ? lock : hair,
      [x, y, z - 0.008],
      [x * 1.09, y - length * 0.6, z + 0.027],
      [x * 1.11 + 0.006 * cos(i * 5), y - length, z + 0.009],
      0.022,
      0.019,
    )
    tuft(
      i % 2 ? 0x432e2a : 0x302326,
      [x, y - 0.003, z + 0.002],
      [x * 1.06, y - length * 0.54, z + 0.031],
      [x * 1.08 + 0.008, y - length * 0.94, z + 0.014],
      0.01,
      0.007,
    )
  }
  oval(hem, [0, 1.564, -0.144], [0.073, 0.048, 0.054], [0.7, 0, 0])
  oval(hair, [0, 1.603, -0.185], [0.087, 0.076, 0.089])
  for (let i = 0; i < 10; i++) {
    const a = (i * tau) / 10
    oval(
      i % 3 === 0 ? lock : hair,
      [0.062 * cos(a), 1.61 + 0.042 * sin(a), -0.183 - 0.034 * sin(a)],
      [0.027, 0.064, 0.039],
      [0.87, 0, 0.24 * cos(a)],
    )
  }
  for (const side of [-1, 1])
    sheet(linen, 16, 5, (u, t) => [
      side * (0.016 + u * 0.048 + (t - 0.5) * 0.042),
      1.561 - 0.171 * u,
      -0.171 - 0.063 * u - 0.011 * sin(PI * u) - 0.006 * sin(t * PI),
    ])
  // Woven coat, broad V wrap, crossed shoulder straps and rolled linen cuffs.
  lathe(
    robe,
    [0, 0, 0],
    [
      [0.267, 0.542],
      [0.29, 0.676],
      [0.259, 0.75],
      [0.242, 0.84],
      [0.275, 0.94],
      [0.303, 1.059],
      [0.307, 1.115],
      [0.263, 1.166],
      [0.133, 1.209],
      [0, 1.209],
    ],
    0.657,
  )
  lathe(
    clay,
    [0, 0, 0.029],
    [
      [0.022, 1.093],
      [0.096, 1.166],
      [0.117, 1.325],
    ],
    0.98,
  )
  for (const side of [-1, 1]) {
    for (const [width, color, d] of [
      [0.028, linen, 0.004],
      [0.084, 0x705246, 0],
    ]) {
      sheet(color, 20, 5, (t, u) => {
        const x = side * (0.111 - 0.113 * t + width * u)
        return [
          x,
          1.223 - 0.159 * t - 0.045 * u * (1 - t),
          0.106 + 0.117 * (1 - (1 - t) ** 2) - 0.016 * u + d,
        ]
      })
    }
    cord(hem, 0.016, [
      [side * 0.182, 1.156, -0.142],
      [side * 0.107, 1.107, -0.194],
      [0, 1.033, -0.218],
      [-side * 0.184, 0.886, -0.146],
      [-side * 0.209, 0.834, -0.096],
    ])
    oval(robe, [side * 0.284, 1.083, 0.013], [0.123, 0.15, 0.134], [0, 0, side * 0.53])
    oval(0x6c4e40, [side * 0.324, 1.052, 0.032], [0.123, 0.128, 0.146], [0.41, 0, side * 0.48])
    oval(linen, [side * 0.344, 1.016, 0.077], [0.127, 0.075, 0.139], [-0.6, 0, side * 0.5])
    oval(hem, [side * 0.35, 1, 0.092], [0.122, 0.057, 0.137], [-0.61, 0, side * 0.52])
    oval(skin, [side * 0.338, 0.953, 0.131], [0.096, 0.122, 0.104], [0.28, 0, -side * 0.3])
    cord(skin, 0.076, [
      [side * 0.346, 0.952, 0.122],
      [side * 0.292, 0.906, 0.207],
      [side * 0.183, 0.939, 0.26],
      [side * 0.14, 0.966, 0.27],
    ])
    oval(light, [side * 0.135, 0.976, 0.273], [0.066, 0.064, 0.078], [0, side * 0.34, 0])
    oval(light, [side * 0.116, 1.025, 0.316], [0.022, 0.023, 0.046], [0, -side * 0.86, 0])
    for (let n = 0; n < 4; n++) {
      oval(
        skin,
        [side * (0.095 + n * 0.002), 0.993 - n * 0.018, 0.343],
        [0.047, 0.012, 0.022],
        [0, side * 0.58, -side * 0.07],
      )
    }
  }
  oval(0xb38c68, [0, 1.033, -0.218], [0.03, 0.032, 0.021])
  // The outer fold passes underneath the hand-held jar.
  sheet(0x705246, 18, 5, (t, u) => [
    0.057 - 0.237 * t + 0.065 * u,
    1.067 - 0.219 * t,
    0.211 - 0.048 * t * t + 0.006 * u,
  ])
  // Knotted cord at the right shoulder, stained towel over the left.
  cord(0xba9570, 0.023, [
    [-0.179, 1.151, -0.102],
    [-0.197, 1.211, 0.026],
    [-0.201, 1.153, 0.147],
    [-0.192, 1.085, 0.173],
  ])
  for (let k = 0; k < 3; k++)
    oval(0xb6916f, [-0.195, 1.102 + 0.019 * k, 0.163], [0.037, 0.016, 0.024], [0, 0, 0.22 - 0.21 * k])
  for (const side of [-1, 1])
    cord(hem, 0.013, [
      [-0.196, 1.108, 0.166],
      [-0.196 + side * 0.008, 1.067, 0.176],
      [-0.197 + side * 0.017, 1.022, 0.179],
    ])
  sheet(linen, 24, 15, (t, u) => [
    0.158 + 0.099 * u + 0.028 * t,
    1.145 + 0.086 * sin(PI * t) - 0.158 * t * t - 0.017 * u,
    0.17 - 0.282 * (1 - t) ** 3 + 0.007 * sin(4 * PI * u) + 0.011 * t,
  ])
  for (let i = 0; i < 3; i++)
    cord(0xb48f74, 0.004, [
      [0.166 + 0.038 * i, 1.185, 0.104],
      [0.176 + 0.038 * i, 1.147, 0.174],
      [0.191 + 0.038 * i, 1.013, 0.187],
    ])
  lathe(
    hem,
    [0, 0, 0],
    [
      [0.261, 0.773],
      [0.27, 0.827],
      [0.252, 0.856],
    ],
    0.711,
  )
  cord(0xb78c69, 0.015, [
    [-0.237, 0.821, 0.087],
    [-0.016, 0.814, 0.196],
    [0.241, 0.838, 0.089],
  ])
  oval(hem, [0.035, 0.816, 0.195], [0.039, 0.035, 0.026])
  for (const side of [-1, 1]) {
    oval(0x4a3832, [side * 0.151, 0.466, 0], [0.164, 0.279, 0.169], [0, 0, side * 0.031])
    lathe(
      0x594339,
      [side * 0.149, 0, 0],
      [
        [0.088, 0.213],
        [0.123, 0.237],
        [0.162, 0.326],
        [0.16, 0.517],
        [0.143, 0.67],
        [0.094, 0.757],
      ],
      1.14,
    )
    lathe(
      hem,
      [side * 0.151, 0, 0],
      [
        [0.069, 0.09],
        [0.073, 0.209],
        [0.097, 0.267],
      ],
      1,
    )
    for (let k = 0; k < 5; k++)
      lathe(
        0xb49370,
        [side * 0.15, 0.106 + k * 0.026, 0],
        [
          [0.072 + 0.004 * k, 0],
          [0.074 + 0.004 * k, 0.02],
          [0.069 + 0.004 * k, 0.031],
        ],
        1,
        [0, 0, side * (k % 2 ? 0.11 : -0.13)],
      )
    oval(0x5f4438, [side * 0.15, 0.035, 0.037], [0.101, 0.032, 0.159])
    oval(skin, [side * 0.15, 0.073, 0.047], [0.084, 0.048, 0.138])
    oval(0x463430, [side * 0.15, 0.083, 0.057], [0.092, 0.052, 0.056], [0.14, 0, -side * 0.05])
    for (let i = 0; i < 5; i++)
      oval(light, [side * (0.092 + 0.027 * i), 0.052, 0.169 - 0.004 * i], [0.016, 0.019, 0.026])
  }
  sheet(0xa17a5d, 24, 25, (u, t) => {
    const a = (u - 0.5) * 2.32
    return [
      (0.332 - 0.067 * t) * sin(a),
      0.327 + 0.463 * t + 0.027 * a * a,
      0.041 + (0.188 - 0.029 * t) * cos(a) + 0.006 * sin(16 * u),
    ]
  })
  sheet(0x866045, 8, 10, (u, t) => [
    -0.226 + 0.14 * u,
    0.588 + 0.157 * t + 0.024 * u,
    0.179 + 0.04 * u + 0.005 * sin(t * PI),
  ])
  for (let i = 0; i < 28; i++) {
    const u = (sin(12.7 * i) + 1) * 0.34 + 0.39,
      t = 0.086 + 0.36 * (cos(i * 3.5) + 1),
      a = (u - 0.5) * 2.32
    if (u > 0.94) continue
    const r = 0.003 + 0.009 * (1 + sin(i * 4.47))
    oval(
      i % 3 ? 0x916849 : 0xb68a67,
      [
        (0.332 - 0.067 * t) * sin(a),
        0.327 + 0.463 * t + 0.027 * a * a,
        0.042 + (0.188 - 0.029 * t) * cos(a) + 0.006 * sin(16 * u),
      ],
      [r * 0.63, r, 0.002],
      [0, a * 0.64, 0.38],
    )
  }
}
