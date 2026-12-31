import * as T from 'three'

// CHR-6, following the forest traveller portrait in TeaMaster.png.
// Front is local +Z. All panels are merged into the encounter's single mesh.
export function sculptTeaMaster(s, h = 1.42) {
  const { add, oval, cord, lathe } = s
  const { PI, sin, cos, pow, abs } = Math,
    tau = 2 * PI
  const cloth = 0x514239,
    trim = 0x79563f,
    raw = 0xa06b42,
    bark = 0x634937,
    skin = 0xc88e65
  const beard = 0xebd5b6,
    ash = 0xbfa487,
    hair = 0x695549,
    deep = 0x342822,
    shade = 0x43342d
  const sides = [-1, 1]
  function sheet(c, n, m, at, reverse = false) {
    const xyz = [],
      idx = []
    for (let j = 0; j <= m; j++)
      for (let k = 0; k <= n; k++) {
        const a = xyz.length / 3,
          b = a + n + 1
        xyz.push(...at(k / n, j / m))
        if (k < n && j < m)
          idx.push(...(reverse ? [a, b, a + 1, b, b + 1, a + 1] : [a, a + 1, b, b, a + 1, b + 1]))
      }
    const geo = new T.BufferGeometry()
    geo.setAttribute('position', new T.Float32BufferAttribute(xyz, 3))
    geo.setIndex(idx)
    geo.computeVertexNormals()
    add(geo, c, [0, 0, 0])
  }
  function section(c, rows, n = 26, fold = 0) {
    sheet(c, n, rows.length - 1, (u, t) => {
      const [x, y, z, w, d] = rows[Math.round(t * (rows.length - 1))]
      const a = tau * u,
        r = 1 + fold * sin(9 * a)
      return [x + w * r * sin(a), y, z + d * r * cos(a)]
    })
  }
  function lock(c, a, b, bow, w, depth) {
    sheet(c, 10, 10, (u, t) => {
      const r = pow(Math.max(0, sin(PI * t)), 0.78) * (0.72 + 0.69 * t),
        q = tau * u
      return [0, 1, 2].map(
        (i) =>
          b[i] +
          (a[i] - b[i]) * t +
          bow[i] * sin(t * PI) +
          (i === 0 ? w * sin(q) : i === 2 ? depth * cos(q) : 0) * r,
      )
    })
  }
  // Sandals, wrapped ankles and heavy gathered trouser hems.
  for (const d of sides) {
    const x = d * 0.146
    oval(deep, [x, 0.021, 0.033], [0.105, 0.022, 0.137])
    oval(0x956a4d, [x, 0.055, 0.034], [0.092, 0.044, 0.122])
    for (const side of sides)
      cord(0x5b4031, 0.012, [
        [x, 0.065, 0.144],
        [x + side * 0.05, 0.099, 0.06],
        [x + side * 0.091, 0.04, 0.015],
      ])
    lathe(
      0x96745a,
      [x, 0, 0],
      [
        [0.061, 0.057],
        [0.068, 0.181],
        [0.073, 0.22],
      ],
      0.94,
    )
    for (let i = 0; i < 3; i++)
      lathe(
        0x775943,
        [x, 0.079 + i * 0.029, 0],
        [
          [0.07, 0],
          [0.072, 0.009],
        ],
        0.97,
        [0.08, 0, d * 0.08],
      )
    lathe(
      shade,
      [x, 0, 0],
      [
        [0.098, 0.155],
        [0.121, 0.179],
        [0.124, 0.33],
        [0.132, 0.6],
      ],
      1.1,
    )
  }
  section(
    cloth,
    [
      [0, 0.268, 0, 0.297, 0.202],
      [0, 0.4, 0, 0.303, 0.21],
      [0, 0.81, 0, 0.249, 0.174],
      [0, 1.07, 0, 0.283, 0.176],
      [0, 1.18, 0, 0.301, 0.158],
      [0, 1.25, 0, 0.181, 0.113],
      [0, 1.29, 0, 0.127, 0.103],
    ],
    52,
    0.052,
  )
  lathe(
    deep,
    [0, 0.738, 0],
    [
      [0.271, 0],
      [0.272, 0.098],
    ],
    0.74,
  )
  // The irregular overlapping cape is made from individually torn panels.
  for (let row = 0; row < 3; row++) {
    const count = [14, 16, 17][row]
    for (let i = 0; i < count; i++) {
      const angle = ((i + 0.42 + 0.17 * row) * tau) / count
      if (cos(angle) > 0.78) continue
      const edge = 0.82 - row * 0.264 + 0.072 * sin(i * 7.1 + row) + 0.025 * cos(i * 3.4)
      const start = 1.272 - row * 0.206
      const c = [0x4a3a33, 0x5c4437, 0x674c3a, 0x513d31][(i + 2 * row) % 4]
      const point = (u, t, off = 0) => {
        const a = angle + ((u - 0.5) * 7.48) / count + 0.045 * sin(t * PI + i)
        const r =
          0.169 +
          0.103 * row +
          0.171 * pow(1 - t, 0.48) -
          0.074 * row * (1 - t) +
          off +
          0.012 * sin(u * PI)
        const y =
          edge + (start - edge) * t + (0.124 * abs(2 * u - 1) + 0.021 * sin(19 * u + i)) * (1 - t) ** 3
        return [r * sin(a), y, 0.816 * r * cos(a) - 0.045]
      }
      sheet(c, 13, 10, point)
      if ((i + row) % 3 !== 1)
        sheet(row ? trim : raw, 13, 5, (u, t) =>
          point(u, t * (0.18 + 0.048 * sin(21 * u) + 0.074 * sin(i + 6 * u)), 0.003),
        )
    }
  }
  for (const d of sides) {
    cord(shade, 0.046, [
      [d * 0.126, 1.261, 0.051],
      [d * 0.173, 1.218, 0.097],
      [d * 0.054, 1.076, 0.19],
      [-d * 0.143, 0.838, 0.163],
    ])
    section(
      cloth,
      [
        [d * 0.244, 0.595, 0.167, 0.027, 0.044],
        [d * 0.255, 0.657, 0.147, 0.103, 0.145],
        [d * 0.279, 0.872, 0.145, 0.135, 0.172],
        [d * 0.258, 1.031, 0.133, 0.135, 0.178],
        [d * 0.225, 1.18, 0.034, 0.117, 0.116],
        [d * 0.158, 1.221, 0.012, 0.066, 0.069],
      ],
      30,
      0.032,
    )
    oval(trim, [d * 0.21, 0.993, 0.289], [0.086, 0.064, 0.084], [0, d * 0.24, -d * 0.18])
    oval(skin, [d * 0.16, 0.995, 0.314], [0.064, 0.039, 0.046], [0, d * 0.48, -d * 0.11])
    oval(deep, [d * 0.229, 0.866, 0.282], [0.084, 0.195, 0.056], [0.07, 0, -d * 0.23])
    cord(0x705241, 0.022, [
      [d * 0.174, 0.685, 0.28],
      [d * 0.158, 0.811, 0.312],
      [d * 0.137, 0.982, 0.314],
      [d * 0.216, 1.036, 0.257],
      [d * 0.322, 0.979, 0.252],
    ])
    for (let k = 0; k < 3; k++)
      sheet(
        k === 1 ? trim : 0x634736,
        9,
        7,
        (u, t) => {
          const x = 0.184 + 0.055 * k + 0.1 * u + 0.045 * (1 - t)
          const y =
            0.754 - 0.043 * k + 0.093 * abs(u - 0.5) + 0.013 * cos(u * 18 + k) + t * (0.26 + 0.024 * k)
          return [d * x, y, 0.351 - 0.036 * k - 0.028 * u - 0.024 * cos(t * PI * 2)]
        },
        d < 0,
      )
    for (let i = 0; i < 3; i++)
      lock(
        i === 1 ? 0x96603a : 0x604836,
        [d * 0.174, 1.207, 0.031],
        [d * (0.357 + 0.024 * i), 0.969 - 0.098 * i, 0.29 - 0.026 * i],
        [d * 0.078, 0.036, 0.063],
        0.072,
        0.044,
      )
  }
  // Side kettle, rope handle, wrapped tea pouch.
  cord(bark, 0.009, [
    [0.287, 0.592, 0.21],
    [0.258, 0.821, 0.171],
    [0.214, 0.948, 0.201],
  ])
  cord(0x513b2d, 0.014, [
    [0.176, 0.594, 0.205],
    [0.213, 0.685, 0.205],
    [0.293, 0.695, 0.205],
    [0.352, 0.611, 0.205],
  ])
  lathe(
    0x4f3830,
    [0.268, 0.41, 0.223],
    [
      [0, 0.009],
      [0.058, 0.012],
      [0.091, 0.044],
      [0.101, 0.103],
      [0.083, 0.154],
      [0.061, 0.169],
      [0.068, 0.18],
      [0, 0.193],
    ],
  )
  oval(0x9a714f, [0.268, 0.614, 0.223], [0.019, 0.017, 0.019])
  cord(0x654836, 0.018, [
    [0.342, 0.5, 0.223],
    [0.37, 0.524, 0.223],
    [0.396, 0.584, 0.229],
  ])
  cord(0x906a47, 0.008, [
    [-0.271, 0.61, 0.18],
    [-0.213, 0.724, 0.191],
    [-0.209, 0.853, 0.201],
  ])
  oval(0xb99a74, [-0.283, 0.54, 0.193], [0.069, 0.088, 0.061])
  oval(trim, [-0.283, 0.61, 0.194], [0.041, 0.012, 0.044])
  // Crooked cane and hands resting one over the other.
  cord(0x876044, 0.021, [
    [0, 0.01, 0.396],
    [0.006, 0.33, 0.395],
    [-0.007, 0.646, 0.39],
    [0.004, 0.816, 0.38],
    [-0.009, 0.931, 0.383],
    [0, 0.991, 0.383],
  ])
  cord(0xae7e50, 0.006, [
    [0.007, 0.015, 0.414],
    [0.015, 0.355, 0.41],
    [0.009, 0.664, 0.405],
    [0.019, 0.701, 0.393],
  ])
  cord(bark, 0.011, [
    [0, 0.649, 0.397],
    [-0.031, 0.683, 0.408],
    [-0.037, 0.733, 0.406],
  ])
  oval(trim, [0, 0.956, 0.388], [0.035, 0.047, 0.036])
  for (const d of sides) {
    const y = d === 1 ? 1.03 : 0.99
    oval(skin, [d * 0.113, y - 0.018, 0.327], [0.075, 0.042, 0.045], [0, d * 0.49, d * -0.22])
    oval(skin, [d * 0.041, y, 0.376], [0.066, 0.041, 0.044], [0, 0, -d * 0.12])
    for (let i = 0; i < 4; i++) {
      const x = d * (0.057 - 0.022 * i)
      cord(i % 2 ? 0xd7a47b : 0xd19b70, 0.0114, [
        [x, y + 0.026, 0.388],
        [x - d * 0.021, y + 0.016, 0.412],
        [x - d * 0.024, y - 0.022, 0.422],
      ])
    }
  }
  const y = h
  section(0x85583b, [
    [0, y - 0.149, 0.023, 0.048, 0.07],
    [0, y - 0.106, 0.012, 0.101, 0.096],
    [0, y - 0.043, 0.009, 0.129, 0.119],
    [0, y + 0.041, 0, 0.134, 0.132],
    [0, y + 0.127, 0, 0.114, 0.108],
    [0, y + 0.17, 0, 0.025, 0.033],
  ])
  oval(shade, [0, y + 0.002, -0.055], [0.161, 0.176, 0.137])
  for (const d of sides) {
    for (let i = 0; i < 6; i++) {
      const a = 0.97 + i * 0.391
      const x = d * sin(a),
        z = cos(a)
      lock(
        i % 2 ? hair : 0x59483e,
        [0.107 * x, y + 0.118, 0.108 * z],
        [x * (0.195 + 0.045 * sin(i * 2.72)), y - 0.247 - 0.058 * cos(i * 3.3), z * 0.187],
        [x * 0.019, 0, z * 0.017],
        0.038,
        0.039,
      )
    }
    oval(0x613e31, [d * 0.05, y, 0.124], [0.035, 0.019, 0.01], [0, d * 0.32, 0.14 * d])
    oval(0xf7e4b6, [d * 0.05, y, 0.135], [0.017, 0.011, 0.006], [0, d * 0.32, 0.073 * d])
    lock(
      0x8a7766,
      [d * 0.01, y + 0.033, 0.135],
      [d * 0.098, y + 0.018, 0.099],
      [0, 0.008, 0.01],
      0.012,
      0.009,
    )
    oval(0xb67d54, [d * 0.016, y - 0.041, 0.144], [0.016, 0.012, 0.017])
    cord(0x775039, 0.002, [
      [d * 0.042, y - 0.025, 0.128],
      [d * 0.068, y - 0.021, 0.116],
      [d * 0.088, y - 0.009, 0.105],
    ])
  }
  oval(0xbb815b, [0, y - 0.023, 0.139], [0.022, 0.039, 0.023])
  oval(0xffcea2, [0, y - 0.039, 0.157], [0.013, 0.007, 0.006])
  oval(ash, [0, y - 0.074, 0.135], [0.055, 0.022, 0.022])
  oval(0x583524, [0, y - 0.091, 0.129], [0.038, 0.006, 0.009])
  for (let i = -3; i <= 3; i++) {
    const x = i / 3
    lock(
      i % 2 ? 0xddc5a6 : beard,
      [x * 0.046, y - 0.072, 0.128],
      [x * 0.041, y - 0.31 + 0.088 * abs(x) + 0.013 * sin(i * 5), 0.194 - 0.038 * abs(x)],
      [x * 0.011, 0, 0.026],
      0.032,
      0.031,
    )
  }
  for (const d of sides)
    for (let i = 0; i < 3; i++) {
      lock(
        i === 0 ? beard : ash,
        [d * 0.004, y - 0.049, 0.157],
        [d * (0.072 + i * 0.01), y - 0.198 + 0.041 * i, 0.178 - 0.012 * i],
        [d * 0.023, 0.021, 0.021],
        0.018,
        0.015,
      )
    }
  // Broad patched hat. The front edge rises to reveal the eyes.
  const rim = (a, t, lift = 0) => {
    const r = 0.044 + 0.405 * t
    return [
      r * sin(a),
      y + 0.232 - 0.233 * t + 0.069 * t * cos(a) + 0.015 * t * sin(3 * a) + lift,
      r * cos(a) - 0.029,
    ]
  }
  sheet(0x493529, 72, 16, (u, t) => rim(u * tau, t), true)
  for (let i = 0; i < 32; i++) {
    const at = (u, t, offset = 0) => {
      const a = ((i + u * 1.013) * tau) / 32
      return rim(
        a,
        t * (0.978 + 0.021 * sin(4 * i) + 0.008 * sin(12 * u + i)),
        0.012 + offset + 0.002 * sin(7 * u),
      )
    }
    sheet([0x965d35, 0x805538, 0xaa754b, 0x9b6a42][i % 4], 7, 11, at, true)
    sheet(
      i % 2 ? bark : trim,
      7,
      7,
      (u, t) => at(u, t * (0.56 + 0.068 * sin(i + 5 * u) + 0.045 * cos(13 * u)), 0.004),
      true,
    )
    if (i % 4 === 0)
      cord(bark, 0.0027, [at(0.01, 0.1, 0.004), at(0.01, 0.42, 0.005), at(0.01, 0.91, 0.006)])
  }
  oval(bark, [0, y + 0.239, -0.03], [0.086, 0.042, 0.063], [0, 0, 0.12])
  cord(
    0xb88855,
    0.009,
    Array.from({ length: 37 }, (_, i) => rim((i * tau) / 36, 0.117, 0.017)),
  )
  add(
    new T.TorusGeometry(0.043, 0.015, 8, 24),
    trim,
    [0.178, y + 0.193, 0.044],
    [1, 1, 0.94],
    [0.02, -0.52, -0.41],
  )
}
