import * as T from 'three'

// CHR-4, at the last snowy pass. The garment and the staff share the village mesh.
export function sculptMonk(s, h = 1.42) {
  const { oval, cord, lathe, add } = s
  const { PI, cos, sin, exp, abs, sqrt } = Math,
    tau = PI * 2
  const skin = 0xcb8d65,
    shade = 0x995d43,
    wood = 0x513b32,
    wrap = 0xc4ac90
  const wool = 0x433839,
    edge = 0x514345,
    inner = 0x342e30,
    ochre = 0xad7133,
    brass = 0x8b6039
  const white = 0xf6ece0,
    grey = 0xd9c6b6,
    snow = 0xe1e3ef
  const y = h - 1.42
  function sheet(c, n, m, f) {
    const pos = [],
      idx = []
    for (let i = 0; i <= n; i++)
      for (let k = 0; k <= m; k++) {
        const a = pos.length / 3,
          b = a + m + 1
        pos.push(...f(i / n, k / m))
        if (i < n && k < m) idx.push(a, b, a + 1, a + 1, b, b + 1)
      }
    const g = new T.BufferGeometry()
    g.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
    g.setIndex(idx)
    g.computeVertexNormals()
    add(g, c, [0, 0, 0])
  }
  function lock(c, a, b, d, width) {
    const curve = new T.QuadraticBezierCurve3(...[a, b, d].map((p) => new T.Vector3(...p)))
    const frames = curve.computeFrenetFrames(10, false)
    sheet(c, 10, 10, (u, t) => {
      const k = Math.round(t * 10),
        r = width * (0.025 + 0.975 * sin(PI * (0.23 + 0.77 * t)) ** 0.78)
      return curve
        .getPoint(t)
        .addScaledVector(frames.normals[k], cos(u * tau) * r)
        .addScaledVector(frames.binormals[k], sin(u * tau) * r * 0.76)
        .toArray()
    })
  }
  // A single rounded scalp and a sculpted bridge with deeply shaded brows.
  function profile(t) {
    const r = Math.max(0, 1 - ((t - 0.017) / 0.165) ** 2)
    return [0.148 * r ** 0.405, 0.154 * r ** 0.43, 0.027 - t * 0.13]
  }
  function relief(x, t) {
    const a = abs(x),
      hill = (u, v, w, d) => exp(-((u / w) ** 2 + (v / d) ** 2))
    return (
      0.022 * hill(x, t + 0.015, 0.025, 0.057) +
      0.036 * hill(x, t + 0.049, 0.023, 0.018) +
      0.019 * hill(a - 0.021, t + 0.052, 0.015, 0.012) +
      0.013 * hill(a - 0.053, t - 0.022, 0.047, 0.023) -
      0.014 * hill(a - 0.056, t, 0.037, 0.015) +
      0.01 * hill(a - 0.081, t + 0.028, 0.041, 0.02) -
      0.008 * hill(a - 0.078, t + 0.057, 0.024, 0.022)
    )
  }
  function front(x, t) {
    const [w, d, z] = profile(t)
    return z + d * sqrt(Math.max(0, 1 - (x / w) ** 2)) + relief(x, t)
  }
  sheet(skin, 84, 72, (u, v) => {
    const t = v * 0.329 - 0.1475,
      [w, d, z] = profile(t),
      x = w * sin(tau * u)
    return [x, h + t, z + d * cos(tau * u) + (cos(tau * u) > 0 ? relief(x, t) : 0)]
  })
  function line(c, side, x0, t0, w, dy, bow, thick, lift = 0.002) {
    sheet(c, 18, 3, (u, v) => {
      const x = side * (x0 + w * u),
        t = t0 + u * dy + sin(PI * u) * bow + (v - 0.5) * thick * (0.03 + sin(PI * u) ** 0.6)
      return [x, h + t, front(x, t) + lift]
    })
  }
  for (let i = 0; i < 2; i++) line(0xb87855, 1, -0.065, 0.069 + i * 0.022, 0.13, 0, -0.009, 0.003)
  for (const side of [-1, 1]) {
    oval(skin, [side * 0.142, h - 0.031, 0.018], [0.031, 0.047, 0.024], [0, 0, -side * 0.33])
    oval(shade, [side * 0.15, h - 0.03, 0.038], [0.015, 0.026, 0.006])
    cord(0xd59570, 0.004, [
      [side * 0.145, h - 0.048, 0.044],
      [side * 0.16, h - 0.018, 0.044],
      [side * 0.146, h - 0.012, 0.042],
    ])
    line(0xe6d7c5, side, 0.023, -0.006, 0.061, 0.01, 0.0007, 0.014)
    const x = side * 0.05
    oval(0x493629, [x, h, front(x, 0) + 0.002], [0.009, 0.009, 0.004], [0, side * 0.34, 0])
    oval(0x231d1c, [x, h + 0.001, front(x, 0) + 0.005], [0.005, 0.007, 0.002])
    oval(0xffead5, [x - 0.002, h + 0.003, front(x, 0) + 0.007], [0.0015, 0.0016, 0.001])
    line(0x49312a, side, 0.021, 0.001, 0.071, 0.008, 0.001, 0.005, 0.007)
    line(shade, side, 0.028, -0.012, 0.061, 0.004, -0.005, 0.0033)
    line(0xb77750, side, 0.075, -0.011, 0.035, 0.005, 0.002, 0.002)
    line(0xb77750, side, 0.016, 0.018, -0.005, 0.036, 0.004, 0.004)
    line(0x764832, side, 0.009, -0.054, 0.021, -0.002, 0.004, 0.005)
    line(shade, side, 0.014, 0.011, 0.101, 0.031, -0.004, 0.023)
    for (let i = 0; i < 4; i++) {
      lock(
        i === 0 ? grey : white,
        [side * 0.015, h + 0.018 + 0.003 * i, 0.194],
        [side * 0.077, h + 0.016 + i * 0.006, 0.178],
        [side * (0.136 - 0.005 * i), h + 0.04 + 0.009 * i, 0.115],
        0.013,
      )
    }
    for (let i = 0; i < 5; i++) {
      lock(
        i % 2 ? grey : white,
        [side * 0.008, h - 0.062 + i * 0.001, 0.207],
        [side * 0.05, h - 0.059 - i * 0.006, 0.211],
        [side * (0.077 + i * 0.005), h - 0.101 - i * 0.008, 0.182],
        0.011,
      )
    }
    lock(
      grey,
      [side * 0.132, h - 0.023, 0.09],
      [side * 0.119, h - 0.071, 0.105],
      [side * 0.144, h - 0.148, 0.11],
      0.019,
    )
  }
  line(0x784638, 1, -0.028, -0.087, 0.056, 0, 0.002, 0.005, 0.016)
  oval(grey, [0, h - 0.145, 0.13], [0.113, 0.085, 0.061])
  for (let i = -9; i <= 9; i++) {
    const u = i / 9,
      x = 0.119 * u,
      t = h - 0.108 + 0.046 * abs(u) + 0.009 * sin(i * 11),
      z = 0.175 - 0.085 * u * u
    const end = h - 0.267 + 0.119 * abs(u) + 0.016 * sin(11 * i)
    lock(
      i % 3 ? 0xe8dacc : grey,
      [x, t, z],
      [x * 1.05, t - 0.073, z + 0.034],
      [x * 0.91, end, z + 0.022],
      0.021,
    )
    lock(
      i % 2 ? white : 0xede0d2,
      [x + 0.004, t, z + 0.004],
      [x * 0.98, t - 0.082, z + 0.046],
      [x * 0.92 + 0.008, end + 0.004, z + 0.024],
      0.009,
    )
  }
  // Felt shoes, bound puttees, umber lining and a saffron strip worn over it.
  for (const side of [-1, 1]) {
    const x = 0.153 * side
    oval(inner, [x, 0.075, 0.039], [0.094, 0.073, 0.148])
    oval(0x786052, [x, 0.026, 0.034], [0.098, 0.023, 0.155])
    oval(wood, [x, 0.084, 0.071], [0.096, 0.062, 0.036], [0.18, 0, side * 0.05])
    lathe(
      wrap,
      [x, 0, 0],
      [
        [0.072, 0.082],
        [0.083, 0.27],
        [0.096, 0.32],
      ],
    )
    for (let k = 0; k < 6; k++)
      lathe(
        k % 2 ? 0xac957b : wrap,
        [x, 0.107 + 0.025 * k, 0],
        [
          [0.081 + k * 0.002, 0],
          [0.082 + k * 0.002, 0.027],
        ],
        1,
        [0.08, 0, side * (k % 2 ? 0.16 : -0.16)],
      )
    oval(inner, [x, 0.377, 0], [0.153, 0.153, 0.159])
  }
  lathe(
    inner,
    [0, y, 0],
    [
      [0.314, 0.269],
      [0.319, 0.376],
      [0.263, 0.808],
      [0.267, 0.9],
      [0.286, 1.088],
      [0.175, 1.223],
      [0, 1.325],
    ],
    0.72,
  )
  sheet(ochre, 22, 15, (u, t) => {
    const a = (u - 0.44) * 1.4
    return [
      (0.313 - 0.056 * t) * sin(a),
      y + 0.283 + 0.526 * t + 0.045 * u,
      0.04 + (0.204 - 0.028 * t) * cos(a) + 0.006 * cos(12 * u),
    ]
  })
  for (const side of [-1, 1]) {
    sheet(wool, 44, 24, (u, t) => {
      const a = 0.63 + 0.22 * t + u * (PI - 0.63 - 0.22 * t)
      return [
        side * (0.37 - 0.102 * t) * sin(a),
        y + 0.392 + 0.696 * t + 0.026 * sin(5 * a),
        (0.282 - 0.061 * t) * cos(a),
      ]
    })
    cord(edge, 0.031, [
      [side * 0.152, y + 1.297, 0.021],
      [side * 0.178, y + 1.197, 0.145],
      [side * 0.086, y + 0.986, 0.212],
      [-side * 0.117, y + 0.817, 0.211],
    ])
    // A thick, sloping shoulder mantle with a pointed corner down the back.
    sheet(edge, 48, 22, (u, t) => {
      const a = 0.65 + u * (PI - 0.65),
        r = 0.181 + 0.267 * t
      return [
        side * r * sin(a),
        y + 1.264 - 0.08 * t - 0.248 * t * t - 0.201 * (1 - cos(a)) * t * t,
        0.757 * r * cos(a),
      ]
    })
    oval(wool, [side * 0.297, y + 1.028, 0.014], [0.132, 0.208, 0.171], [0.15, 0, side * 0.35])
    const grip = side < 0
    const hand = [side * (grip ? 0.377 : 0.386), y + (grip ? 1.021 : 0.756), grip ? 0.294 : 0.275]
    oval(
      wool,
      [side * 0.352, y + 0.839, 0.12],
      [0.129, 0.256, 0.159],
      [grip ? 0.26 : -0.35, 0, side * 0.13],
    )
    oval(
      inner,
      [side * 0.356, y + (grip ? 0.861 : 0.774), grip ? 0.223 : 0.192],
      [0.103, 0.201, 0.068],
      [grip ? 0.35 : -0.29, 0, side * 0.1],
    )
    oval(wrap, [side * 0.354, hand[1], hand[2] - 0.044], [0.077, 0.078, 0.045])
    oval(skin, hand, [0.065, 0.062, 0.053])
    for (let k = 0; k < 4; k++)
      oval(
        skin,
        [hand[0] + 0.012 * side, hand[1] + 0.03 - 0.02 * k, hand[2] + 0.034],
        [0.048, 0.012, 0.021],
        [0, -side * 0.16, 0],
      )
    oval(
      skin,
      [hand[0] - side * 0.04, hand[1] + 0.026, hand[2] + 0.012],
      [0.021, 0.028, 0.036],
      [0, -side * 0.6, 0],
    )
  }
  lathe(
    wood,
    [0, y, 0],
    [
      [0.277, 0.804],
      [0.274, 0.857],
    ],
    0.81,
  )
  cord(0x85572f, 0.018, [
    [-0.241, y + 0.847, 0.141],
    [0, y + 0.834, 0.232],
    [0.234, y + 0.818, 0.145],
  ])
  oval(brass, [-0.138, y + 0.81, 0.227], [0.044, 0.041, 0.027])
  cord(brass, 0.008, [
    [-0.137, y + 0.796, 0.246],
    [-0.141, y + 0.725, 0.249],
    [-0.144, y + 0.632, 0.255],
  ])
  lathe(
    ochre,
    [-0.144, y + 0.548, 0.255],
    [
      [0.036, 0],
      [0.016, 0.101],
      [0.021, 0.113],
      [0, 0.128],
    ],
  )
  sheet(0xbe8442, 10, 10, (u, t) => [
    0.028 + 0.104 * u + 0.014 * t,
    y + 0.529 + 0.314 * t + 0.015 * u,
    0.255 - 0.017 * t + 0.004 * sin(tau * u),
  ])
  cord(wood, 0.012, [
    [0, y + 1.274, -0.185],
    [0.023, y + 1.234, -0.202],
    [0.046, y + 1.145, -0.244],
  ])
  for (const side of [-1, 1]) {
    cord(edge, 0.011, [
      [side * 0.161, y + 1.223, 0.108],
      [side * 0.211, y + 1.128, 0.176],
      [side * 0.19, y + 0.923, 0.226],
      [side * 0.243, y + 0.425, 0.233],
    ])
  }
  // Strings of large, worn wooden beads. The clasp rests clear of the beard.
  const bead = (u) => [
    0.215 * sin(u),
    y + 1.243 - 0.277 * Math.max(0, cos(u)) ** 2 - 0.042 * cos(u),
    0.244 * cos(u) + 0.026,
  ]
  for (let k = 0; k < 24; k++) {
    const a = (k * tau) / 24,
      [x, Y, z] = bead(a)
    oval(k % 3 ? 0x68432e : 0x5a372b, [x, Y, z], [0.035, 0.035, 0.035])
    oval(0xad7651, [x - 0.009, Y + 0.016, z + 0.029], [0.004, 0.004, 0.002])
    cord(0x734629, 0.009, [bead(a), bead(a + tau / 48), bead(a + tau / 24)])
  }
  oval(brass, [0, y + 0.864, 0.269], [0.032, 0.045, 0.035])
  // A dark wooden shakujō with a bronze crown and a single hanging bell.
  const X = -0.377,
    Z = 0.293
  lathe(
    wood,
    [X, 0, Z],
    [
      [0.023, 0.002],
      [0.021, 0.161],
      [0.018, 1.122 + y],
      [0.024, 1.334 + y],
      [0.019, 1.375 + y],
    ],
  )
  for (const Y of [1.206, 1.298, 1.351, 1.556])
    lathe(
      0x69503e,
      [X, Y + y, Z],
      [
        [0.023, 0],
        [0.031, 0.009],
        [0.031, 0.024],
        [0.023, 0.034],
      ],
    )
  add(new T.TorusGeometry(0.103, 0.015, 10, 36), wood, [X, y + 1.456, Z])
  cord(wood, 0.015, [
    [X, y + 1.355, Z],
    [X, y + 1.452, Z],
    [X, y + 1.607, Z],
  ])
  cord(wood, 0.009, [
    [X - 0.096, y + 1.456, Z],
    [X, y + 1.456, Z],
    [X + 0.096, y + 1.456, Z],
  ])
  oval(0x74543d, [X, y + 1.456, Z], [0.043, 0.049, 0.034])
  oval(wood, [X, y + 1.612, Z], [0.027, 0.029, 0.026])
  cord(brass, 0.004, [
    [X - 0.09, y + 1.402, Z],
    [X - 0.102, y + 1.369, Z],
    [X - 0.111, y + 1.339, Z],
  ])
  lathe(
    0x886039,
    [X - 0.111, y + 1.306, Z],
    [
      [0.032, 0],
      [0.021, 0.022],
      [0.017, 0.045],
      [0, 0.05],
    ],
  )
  oval(wood, [X - 0.111, y + 1.305, Z], [0.009, 0.009, 0.009])
  // Settled snow follows the sloping mantle rather than floating around him.
  for (const side of [-1, 1]) {
    for (const [a, t, w] of [
      [0.89, 0.32, 0.23],
      [1.31, 0.54, 0.2],
      [1.65, 0.77, 0.17],
      [2.11, 0.43, 0.32],
      [2.63, 0.49, 0.40],
      [2.99, 0.25, 0.25],
    ]) {
      sheet(snow, 14, 9, (u, v) => {
        const b = a + (u - 0.5) * w * 2
        const k =
          t + (0.155 + 0.029 * cos(27 * u) + 0.021 * sin(11 * u)) * Math.sin(PI * u) ** 0.6 * (v - 0.5)
        const r = 0.184 + 0.267 * k
        const Y =
          y +
          1.268 -
          0.08 * k -
          0.248 * k * k -
          0.201 * (1 - cos(b)) * k * k +
          0.014 * sin(PI * u) * sin(PI * v)
        return [side * r * sin(b), Y, 0.757 * r * cos(b)]
      })
      for (let i = 0; i < 6; i++) {
        const b = a + w * sin(1.92 * i),
          k = t + 0.064 * cos(i * 2.18),
          r = 0.181 + 0.267 * k
        const Y = y + 1.267 - 0.08 * k - 0.248 * k * k - 0.201 * (1 - cos(b)) * k * k
        oval(snow, [side * r * sin(b), Y, 0.757 * r * cos(b)], [0.012, 0.008, 0.013])
      }
    }
    oval(snow, [side * 0.304, y + 1.196, 0.047], [0.073, 0.049, 0.065], [0, 0, -side * 0.37])
    oval(snow, [side * 0.268, y + 1.211, 0.091], [0.044, 0.037, 0.063], [0, 0, -side * 0.37])
    oval(snow, [side * 0.365, y + 1.146, 0.07], [0.043, 0.031, 0.046], [0, 0, -side * 0.68])
  }
}
