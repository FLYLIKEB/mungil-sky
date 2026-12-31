import * as T from 'three'

// Merchant.png, in the same +Z local frame as the other travellers.
// All surfaces are folded into the resident's single vertex-coloured mesh.
export function sculptMerchant(s) {
  const { oval, box, lathe, cord, add } = s
  const { sin, cos, PI, sqrt, exp, abs } = Math
  const tau = 2 * PI,
    sides = [-1, 1]
  const skin = 0xeeb385,
    shadow = 0xbe8058,
    hair = 0x302321,
    ink = 0x251c1b
  const coat = 0x483b3a,
    trim = 0x766050,
    linen = 0xead8bb,
    rope = 0xbd9465
  const straw = 0xbb8753,
    reed = 0xce9f69,
    wood = 0x8c5936
  function cloth(color, rows, cols, sample) {
    const vertices = [],
      faces = []
    for (let i = 0; i <= rows; i++)
      for (let k = 0; k <= cols; k++) {
        const a = vertices.length / 3,
          b = a + cols + 1
        vertices.push(...sample(i / rows, k / cols))
        if (i < rows && k < cols) faces.push(a, b, a + 1, a + 1, b, b + 1)
      }
    const g = new T.BufferGeometry()
    g.setAttribute('position', new T.Float32BufferAttribute(vertices, 3))
    g.setIndex(faces)
    g.computeVertexNormals()
    add(g, color, [0, 0, 0])
  }
  function form(c, rings, flute = 0) {
    cloth(c, 36, rings.length - 1, (u, t) => {
      const [x, y, z, w, d] = rings[Math.round(t * (rings.length - 1))]
      const a = tau * u,
        k = 1 + flute * cos(9 * a)
      return [x + w * k * sin(a), y, z + d * k * cos(a)]
    })
  }
  function blade(c, points, radius, depth = 1) {
    const curve = new T.CatmullRomCurve3(points.map((p) => new T.Vector3(...p)))
    cloth(c, 9, 9, (u, t) => {
      const p = curve.getPoint(t),
        v = curve.getTangent(t)
      const axis = new T.Vector3(abs(v.z) > 0.92 ? 1 : 0, 0, 1)
      const side = new T.Vector3().crossVectors(v, axis).normalize()
      const front = new T.Vector3().crossVectors(side, v)
      const w = radius * (0.015 + 0.985 * sin(PI * t) ** 0.66) * (1.24 - 0.56 * t)
      return p
        .addScaledVector(side, w * cos(tau * u))
        .addScaledVector(front, w * depth * sin(tau * u))
        .toArray()
    })
  }

  // Sculpt the nose, cheeks, brow and eye sockets in one surface. Eyelids
  // and smile use the very same depth function to hug the profile.
  const rings = [
    [-0.153, 0.014, 0.015, 0.087],
    [-0.143, 0.048, 0.052, 0.059],
    [-0.123, 0.082, 0.087, 0.037],
    [-0.093, 0.107, 0.112, 0.016],
    [-0.052, 0.123, 0.126, 0.008],
    [-0.009, 0.127, 0.134, 0.003],
    [0.052, 0.129, 0.132, -0.004],
    [0.106, 0.114, 0.119, -0.009],
    [0.139, 0.083, 0.094, -0.009],
    [0.157, 0.002, 0.002, 0],
  ]
  function section(y) {
    let i = 1
    while (i < rings.length - 1 && rings[i][0] < y) i++
    const l = rings[i - 1],
      r = rings[i]
    return [1, 2, 3].map((n) => T.MathUtils.lerp(l[n], r[n], (y - l[0]) / (r[0] - l[0])))
  }
  const bell = (x, y, w, h) => exp(-((x / w) ** 2 + (y / h) ** 2))
  function relief(x, y) {
    const a = abs(x)
    return (
      0.021 * bell(x, y + 0.042, 0.017, 0.017) +
      0.011 * bell(x, y + 0.02, 0.012, 0.048) +
      0.004 * bell(a - 0.015, y + 0.045, 0.01, 0.012) +
      0.007 * bell(a - 0.065, y + 0.036, 0.034, 0.029) -
      0.006 * bell(a - 0.051, y, 0.03, 0.015) +
      0.005 * bell(x, y + 0.084, 0.053, 0.017)
    )
  }
  const H = 1.42
  function front(x, y) {
    const [w, d, z] = section(y)
    return z + d * sqrt(Math.max(0, 1 - (x / w) ** 2)) + relief(x, y)
  }
  cloth(skin, 68, 68, (u, t) => {
    const a = tau * u,
      y = -0.153 + 0.31 * t,
      [w, d, z] = section(y),
      x = w * sin(a)
    return [x, H + y, z + d * cos(a) + (cos(a) > 0 ? relief(x, y) : 0)]
  })
  function mark(c, x0, x1, y0, y1, bow, width, z = 0.002) {
    cloth(c, 18, 3, (u, t) => {
      const x = x0 + (x1 - x0) * u,
        y = y0 + (y1 - y0) * u + bow * sin(PI * u) + width * (t - 0.5) * sin(PI * u) ** 0.45
      return [x, H + y, front(x, y) + z]
    })
  }
  for (const d of sides) {
    oval(skin, [d * 0.126, H - 0.032, 0.004], [0.032, 0.042, 0.022], [0, 0, -d * 0.23])
    oval(shadow, [d * 0.134, H - 0.032, 0.022], [0.017, 0.024, 0.006])
    oval(skin, [d * 0.127, H - 0.043, 0.028], [0.011, 0.015, 0.005])
    mark(0x603c32, d * 0.017, d * 0.094, 0.036, 0.032, 0.011, 0.015)
    mark(hair, d * 0.018, d * 0.093, 0.039, 0.034, 0.011, 0.014, 0.003)
    mark(0xffecd2, d * 0.022, d * 0.084, -0.002, -0.001, 0.002, 0.021)
    mark(0xba7654, d * 0.024, d * 0.083, 0.011, 0.007, 0.007, 0.002)
    const x = d * 0.051,
      z = front(x, 0)
    oval(0x563323, [x, H, z + 0.003], [0.012, 0.011, 0.004], [0, d * 0.34, 0])
    oval(ink, [x, H + 0.001, z + 0.006], [0.007, 0.009, 0.003], [0, d * 0.34, 0])
    oval(0xfff1d3, [x - 0.003, H + 0.005, z + 0.01], [0.0027, 0.0027, 0.0015])
    mark(ink, d * 0.021, d * 0.087, -0.002, -0.003, 0.013, 0.005, 0.005)
    mark(0xa46143, d * 0.006, d * 0.016, -0.049, -0.047, -0.001, 0.0021)
    mark(0xd18d65, d * 0.036, d * 0.071, -0.022, -0.02, -0.002, 0.0014)
    // Light beard shadow with a broken hairline rather than a painted mask.
    cloth(0x49322a, 30, 7, (u, t) => {
      const a = u * 1.42,
        y = -0.152 + 0.069 * u * u + t * (0.024 + 0.004 * sin(u * 74) + 0.004 * cos(u * 51))
      const [w, dz, zc] = section(y)
      return [d * (w + 0.002) * sin(a), H + y - 0.002, zc + (dz + 0.004) * cos(a)]
    })
  }
  mark(0x8c4d36, -0.045, 0.045, -0.077, -0.073, -0.007, 0.0036)
  mark(0xf7c097, -0.027, 0.028, -0.087, -0.086, -0.003, 0.003)
  oval(0x412e27, [0, H - 0.141, 0.085], [0.049, 0.012, 0.022])
  oval(hair, [0, H + 0.015, -0.047], [0.149, 0.16, 0.131])
  oval(hair, [0, H + 0.104, -0.015], [0.137, 0.071, 0.119])
  for (const d of sides) {
    for (let i = 0; i < 5; i++) {
      const z = 0.098 - i * 0.038
      blade(
        i % 2 ? hair : 0x392926,
        [
          [d * 0.017, H + 0.154, z * 0.66],
          [d * (0.104 + i * 0.007), H + 0.086, z],
          [d * 0.143, H + 0.018 - i * 0.011, z - 0.035],
          [d * (0.16 - 0.009 * i), H - 0.003 - i * 0.019, z - 0.068],
        ],
        0.04,
        0.62,
      )
    }
    blade(
      hair,
      [
        [d * 0.015, H + 0.151, 0.046],
        [d * 0.08, H + 0.109, 0.115],
        [d * 0.104, H + 0.026, 0.096],
        [d * 0.152, H + 0.002, 0.091],
      ],
      0.041,
      0.62,
    )
    blade(
      0x392925,
      [
        [d * 0.087, H + 0.091, 0.094],
        [d * 0.116, H + 0.016, 0.079],
        [d * 0.111, H - 0.066, 0.08],
      ],
      0.023,
      0.57,
    )
    blade(
      hair,
      [
        [d * 0.114, H - 0.004, 0.049],
        [d * 0.12, H - 0.069, 0.027],
        [d * 0.127, H - 0.115, 0.034],
      ],
      0.014,
      0.66,
    )
  }
  blade(
    0x352521,
    [
      [-0.056, H + 0.146, 0.065],
      [-0.028, H + 0.085, 0.13],
      [-0.004, H + 0.025, 0.147],
    ],
    0.019,
    0.66,
  )
  oval(0x8c6747, [0, 1.317, -0.145], [0.062, 0.045, 0.052])
  for (let n = -2; n <= 2; n++)
    blade(
      hair,
      [
        [0, 1.33, -0.145],
        [0.028 * n, 1.286, -0.202],
        [0.036 * n, 1.212 + 0.01 * n, -0.215],
      ],
      0.038,
    )
  // Shallow woven roof with its front lifted clear of the eyes.
  const hat = (a, r, dy = 0) => [
    r * sin(a),
    1.653 - 0.134 * (r / 0.362) ** 1.78 + ((0.077 * r) / 0.362) * cos(a) + dy,
    r * cos(a) - 0.019,
  ]
  cloth(straw, 72, 16, (u, t) => hat(tau * u, t * 0.362))
  cloth(0x97663d, 64, 8, (u, t) => hat(tau * u, t * 0.362, -0.008))
  for (let i = 0; i < 32; i++) {
    const a = (tau * i) / 32
    cord(
      i % 2 ? 0xd4a370 : reed,
      0.0027,
      [0.035, 0.12, 0.19, 0.26, 0.32, 0.363].map((r) => hat(a, r, 0.002)),
    )
  }
  for (let i = 1; i <= 9; i++) {
    const r = i * 0.04
    cloth(i === 9 ? 0x87512c : 0xa37245, 72, 2, (u, t) =>
      hat(tau * u, r + 0.003 * t, i === 9 ? 0.002 - 0.012 * t : 0.002),
    )
  }
  oval(0x9e704b, [0, 1.657, -0.019], [0.067, 0.015, 0.065])
  for (const d of sides)
    cord(wood, 0.0045, [
      [d * 0.154, 1.563, 0.039],
      [d * 0.118, 1.363, 0.045],
      [d * 0.066, 1.232, 0.078],
    ])
  lathe(
    shadow,
    [0, 0, 0],
    [
      [0.077, 1.136],
      [0.073, 1.343],
    ],
    0.89,
  )
  form(
    coat,
    [
      [0, 0.403, 0, 0.354, 0.243],
      [0, 0.61, 0, 0.29, 0.202],
      [0, 0.872, 0, 0.205, 0.159],
      [0, 1.101, 0, 0.244, 0.174],
      [0, 1.184, 0, 0.22, 0.133],
      [0, 1.241, 0, 0.081, 0.076],
    ],
    0.025,
  )
  // Olive wrap beneath the open travelling coat.
  cloth(0x6a5d41, 24, 12, (u, t) => {
    const a = (u - 0.5) * (1.38 - 0.78 * t + 0.36 * t * t),
      r = 0.357 - 0.24 * t + 0.112 * t * t
    return [sin(a) * r, 0.49 + t * 0.706, cos(a) * (0.251 - 0.223 * t + 0.134 * t * t)]
  })
  for (const d of sides) {
    cord(trim, 0.017, [
      [d * 0.078, 1.193, 0.139],
      [d * 0.111, 1.067, 0.166],
      [d * 0.077, 0.842, 0.168],
      [d * 0.151, 0.522, 0.218],
      [d * 0.18, 0.413, 0.21],
    ])
    form(
      0x514035,
      [
        [d * 0.135, 0.248, 0, 0.051, 0.052],
        [d * 0.135, 0.28, 0, 0.099, 0.093],
        [d * 0.135, 0.386, 0, 0.142, 0.13],
        [d * 0.12, 0.694, 0, 0.112, 0.132],
      ],
      0.055,
    )
    lathe(
      0x4f3f38,
      [d * 0.135, 0, 0],
      [
        [0.048, 0.061],
        [0.041, 0.164],
        [0.055, 0.279],
      ],
      1.14,
    )
    for (const y of [0.084, 0.105, 0.224, 0.246])
      lathe(
        rope,
        [d * 0.135, y, 0],
        [
          [0.057, 0],
          [0.059, 0.016],
        ],
        1.13,
      )
    oval(0x503d2c, [d * 0.135, 0.054, 0.043], [0.074, 0.053, 0.121])
    oval(wood, [d * 0.135, 0.019, 0.043], [0.079, 0.019, 0.126])
    cord(rope, 0.012, [
      [d * 0.203, 0.028, 0.061],
      [d * 0.135, 0.091, 0.093],
      [d * 0.067, 0.028, 0.06],
    ])
    const lifted = d === 1
    const end = lifted ? [0.223, 1.006, 0.214] : [-0.32, 0.745, 0.108]
    const elbow = [d * 0.31, 0.873, 0.048]
    cord(coat, 0.107, [[d * 0.194, 1.119, 0], [d * 0.246, 1.068, 0.014], elbow])
    oval(coat, elbow, [0.113, 0.123, 0.105])
    cord(coat, 0.105, [elbow, [d * 0.309, lifted ? 0.913 : 0.844, 0.094], end])
    cord(linen, 0.06, [end, [end[0], end[1] - 0.005, end[2] + 0.042]])
    const hand = lifted ? [0.186, 1.053, 0.265] : [-0.321, 0.668, 0.142]
    oval(skin, hand, [0.052, 0.064, 0.046])
    for (let i = 0; i < 4; i++) {
      const [x, y, z] = hand
      oval(
        skin,
        lifted
          ? [x - 0.025, y + 0.032 - 0.017 * i, z + 0.018]
          : [x + 0.024 - 0.016 * i, y - 0.05, z + 0.012],
        lifted ? [0.047, 0.012, 0.021] : [0.011, 0.042, 0.017],
        [0, 0, lifted ? -0.19 : -0.12],
      )
    }
    oval(skin, [hand[0] + 0.036, hand[1] + 0.018, hand[2] + 0.007], [0.022, 0.039, 0.022], [0, 0, 0.4])
    cord(rope, 0.023, [
      [d * 0.191, 0.831, -0.165],
      [d * 0.178, 0.915, 0.139],
      [d * 0.187, 1.07, 0.219],
      [d * 0.183, 1.203, 0.086],
      [d * 0.178, 1.218, -0.076],
      [d * 0.179, 1.124, -0.182],
    ])
  }
  cord(linen, 0.024, [
    [0.108, 1.181, 0.095],
    [0.041, 1.065, 0.174],
    [-0.054, 0.909, 0.171],
  ])
  cord(0x746551, 0.024, [
    [-0.088, 1.181, 0.113],
    [-0.054, 1.13, 0.162],
    [-0.003, 1.033, 0.158],
  ])
  for (const d of sides) {
    const hem = (u, t) => {
      const a = d * (0.56 + u * 0.75),
        y = 0.445 + 0.082 * t
      const width = 0.339 - 0.027 * t
      return [width * sin(a), y, (0.249 - 0.016 * t) * cos(a)]
    }
    for (const [u, t, du, dt] of [
      [0.42, 0.02, 0.19, 0.81],
      [0.4, 0.11, -0.24, 0.74],
      [0.46, 0.07, 0.35, 0.26],
    ]) {
      cloth(0x7e6652, 9, 3, (i, k) =>
        hem(u + du * i + 0.09 * (k - 0.5) * sin(i * PI), t + dt * i + 0.16 * (k - 0.5) * sin(i * PI)),
      )
    }
  }
  lathe(
    0x372823,
    [0, 0.835, 0],
    [
      [0.229, 0],
      [0.224, 0.068],
    ],
    0.836,
  )
  lathe(
    rope,
    [0, 0.816, 0],
    [
      [0.241, 0],
      [0.237, 0.024],
    ],
    0.817,
  )
  oval(rope, [0.028, 0.832, 0.185], [0.037, 0.029, 0.029])
  cord(rope, 0.01, [
    [0.03, 0.832, 0.193],
    [0.092, 0.808, 0.201],
    [0.109, 0.736, 0.225],
  ])
  lathe(
    linen,
    [0.109, 0.739, 0.226],
    [
      [0.035, -0.143],
      [0.019, -0.024],
      [0.011, 0],
    ],
  )
  oval(rope, [0.109, 0.731, 0.225], [0.023, 0.022, 0.022])
  lathe(
    0xa87341,
    [0.239, 0.574, 0.166],
    [
      [0, 0],
      [0.048, 0.008],
      [0.064, 0.046],
      [0.058, 0.081],
      [0.028, 0.114],
      [0.039, 0.147],
      [0.021, 0.181],
      [0.015, 0.195],
      [0, 0.195],
    ],
  )
  cord(wood, 0.007, [
    [0.209, 0.843, 0.138],
    [0.243, 0.803, 0.148],
    [0.239, 0.701, 0.166],
  ])
  // Soft asymmetrical scarf with a lower point and two overlapping folds.
  for (let k = 0; k < 3; k++)
    cloth([0xc7af90, 0xe3ceaf, linen][k], 48, 10, (u, t) => {
      const a = tau * u,
        r = 0.143 + 0.012 * k + 0.024 * sin(PI * t),
        f = cos(a)
      return [
        sin(a) * r,
        1.133 + 0.036 * k + 0.075 * t - 0.023 * f + 0.032 * sin(a + k * 0.42) * f,
        r * f - 0.014,
      ]
    })
  // Bamboo carrier: vertical staves, wrapped hoops, cloth pennant and rolled mat.
  box(wood, [0, 0.962, -0.257], [0.503, 0.37, 0.205])
  for (let i = 0; i < 15; i++)
    box(i % 2 ? straw : reed, [(i - 7) * 0.034, 0.96, -0.365], [0.032, 0.352, 0.017])
  for (const d of sides)
    for (let i = 0; i < 6; i++)
      box(i % 2 ? straw : reed, [d * 0.255, 0.96, -0.174 - 0.033 * i], [0.018, 0.347, 0.031])
  for (const y of [0.8, 0.871, 1.036, 1.122]) {
    box(wood, [0, y, -0.383], [0.543, 0.025, 0.023])
    for (const d of sides) box(wood, [d * 0.266, y, -0.268], [0.023, 0.025, 0.242])
  }
  box(linen, [0, 0.944, -0.403], [0.227, 0.43, 0.013])
  cord(0x66703b, 0.005, [
    [0, 0.903, -0.413],
    [0.008, 0.937, -0.415],
    [0.028, 0.972, -0.421],
  ])
  for (const d of sides)
    blade(
      0x68713c,
      [
        [0, 0.921, -0.417],
        [d * 0.038, 0.959, -0.421],
        [d * 0.075, 0.985 + 0.025 * d, -0.418],
      ],
      0.019,
      0.22,
    )
  lathe(
    0x6a613e,
    [0, 1.204, -0.274],
    [
      [0, -0.188],
      [0.061, -0.188],
      [0.063, 0.188],
      [0, 0.188],
    ],
    1,
    [0, 0, PI / 2],
  )
  for (const d of sides)
    lathe(
      rope,
      [d * 0.11, 1.204, -0.274],
      [
        [0.064, -0.011],
        [0.064, 0.011],
      ],
      1,
      [0, 0, PI / 2],
    )
  for (let n = 0; n < 6; n++) {
    const a = n * 2.39
    blade(
      n % 2 ? 0x798640 : 0x677132,
      [
        [0.204, 1.126, -0.25],
        [0.235 + 0.062 * sin(a), 1.248, -0.243 + 0.057 * cos(a)],
        [0.239 + 0.112 * sin(a), 1.294 + 0.041 * cos(a), -0.236 + 0.104 * cos(a)],
      ],
      0.029,
      0.32,
    )
  }
}
