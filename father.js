import * as T from 'three'

// Father.png, CHR-1. Model in local metres. The pool and its reflection
// treatment belong to the encounter, so the portrait can share its material.
export function sculptFather(s, h = 1.15) {
  const { add, oval, lathe, cord } = s
  const { PI, sin, cos, sqrt, abs, pow } = Math
  const orange = 0xc9692f,
    cream = 0xffe7c2,
    buff = 0xebbc89,
    ink = 0x361e18
  const robe = 0x443631,
    silk = 0xe9c49e,
    leather = 0xb57946
  const sides = [-1, 1],
    origin = [0, 0, 0]
  // Closed contours wind outwards. Narrow open panels can face either side.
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
    const g = new T.BufferGeometry()
    g.setAttribute('position', new T.Float32BufferAttribute(xyz, 3))
    g.setIndex(idx)
    g.computeVertexNormals()
    add(g, c, origin)
  }
  function contour(c, rows, fold = 0) {
    sheet(c, 48, rows.length - 1, (u, t) => {
      const [y, x, w, z, d] = rows[Math.round(t * (rows.length - 1))]
      const a = 2 * PI * u,
        r = 1 + fold * cos(12 * a)
      return [x + w * sin(a) * r, y, z + d * cos(a) * r]
    })
  }

  // Triangular head with a narrow chin, swept cheeks and projecting bridge.
  const skull = [
    [-0.155, 0.006, 0.016, 0.069],
    [-0.135, 0.089, 0.081, 0.029],
    [-0.099, 0.17, 0.131, 0.011],
    [-0.057, 0.221, 0.163, 0.002],
    [-0.018, 0.19, 0.166, 0],
    [0.028, 0.172, 0.153, -0.004],
    [0.074, 0.153, 0.136, -0.007],
    [0.112, 0.129, 0.11, -0.01],
    [0.145, 0.083, 0.076, -0.012],
    [0.163, 0.036, 0.036, -0.012],
    [0.167, 0.001, 0.001, -0.012],
  ]
  function section(y) {
    let i = 1
    while (i < skull.length - 1 && y > skull[i][0]) i++
    const a = skull[i - 1],
      b = skull[i]
    return [1, 2, 3].map((k) => T.MathUtils.lerp(a[k], b[k], (y - a[0]) / (b[0] - a[0])))
  }
  function ridge(x, y) {
    return 0.053 * Math.exp(-((x / 0.049) ** 2) - ((y + 0.047) / 0.055) ** 2)
  }
  function front(x, y) {
    const [w, d, z] = section(y)
    return z + d * sqrt(Math.max(0, 1 - (x / w) ** 2)) + ridge(x, y)
  }
  sheet(orange, 64, 42, (u, t) => {
    const y = -0.155 + 0.322 * t,
      a = u * 2 * PI,
      [w, d, z] = section(y),
      x = w * sin(a)
    return [x, h + y, z + d * cos(a) + (cos(a) > 0 ? ridge(x, y) : 0)]
  })
  for (const sign of sides) {
    // The inner ear has its own recessed rim and lit wisps.
    const ear = [
      [0.067, 0.103, 0.069, -0.026, 0.058],
      [0.12, 0.118, 0.073, -0.023, 0.05],
      [0.19, 0.151, 0.056, -0.03, 0.04],
      [0.245, 0.178, 0.03, -0.038, 0.022],
      [0.296, 0.196, 0.005, -0.042, 0.005],
      [0.299, 0.196, 0.001, -0.042, 0.001],
    ]
    contour(
      0xb25828,
      ear.map(([y, x, w, z, d]) => [h + y, x * sign, w, z, d]),
    )
    for (const inset of [0, 1]) {
      sheet(
        inset ? 0xe8ad7d : 0x874121,
        14,
        16,
        (u, t) => {
          const q = (u - 0.5) * 2,
            y = 0.111 + 0.169 * t + inset * 0.009 * (1 - 2 * t)
          const width = (0.048 - inset * 0.009) * pow(1 - t, 0.68)
          return [
            sign * (0.124 + 0.069 * t + q * width),
            h + y,
            0.041 - 0.07 * t - 0.009 * q * q + inset * 0.004,
          ]
        },
        sign < 0,
      )
    }
    for (let n = 0; n < 3; n++) {
      sheet(
        cream,
        6,
        6,
        (u, t) => [
          sign * (0.117 + 0.009 * n + 0.032 * t + 0.019 * u * (1 - t)),
          h + 0.125 + 0.018 * n + 0.03 * t - 0.007 * u * (1 - t),
          0.046 - 0.006 * n - 0.011 * t + 0.003 * sin(PI * u),
        ],
        sign < 0,
      )
    }
    // Stacked white ruff, with tapered tips breaking up the cheek silhouette.
    for (let n = 0; n < 3; n++) {
      const high = -0.054 - 0.023 * n
      const reach = 0.239 - 0.019 * n
      sheet(
        n === 0 ? 0xffdfb8 : n === 1 ? cream : 0xf4cfa1,
        26,
        9,
        (u, t) => {
          const x = reach * u,
            v = sin(PI * t)
          const y =
            high +
            0.021 * sin(PI * u) +
            (0.029 - 0.018 * n) * u * u -
            (0.077 - 0.006 * n) * (1 - t) * (1 - u ** 3) +
            0.018 * Math.sin(u * PI * 1.7)
          const z = 0.194 - 0.156 * u ** 2 + 0.016 * v * (1 - u) + 0.009 * sin(PI * u) - n * 0.003
          return [sign * x, h + y, z]
        },
        sign < 0,
      )
    }
    // Arched, closed eyes and white eyebrows follow the forehead.
    for (const brow of [false, true]) {
      sheet(
        brow ? cream : ink,
        24,
        5,
        (u, t) => {
          const x = 0.034 + 0.097 * u
          const y =
            (brow ? 0.064 : 0.008) +
            0.023 * sin(PI * u) +
            0.006 * u +
            (t - 0.5) * (brow ? 0.029 : 0.013) * pow(Math.max(0, sin(PI * u)), 0.58)
          return [sign * x, h + y, front(x, y) + 0.003 + (brow ? 0.007 : 0.002) * sin(t * PI)]
        },
        sign < 0,
      )
    }

    cord(ink, 0.0028, [
      [0, h - 0.089, 0.22],
      [sign * 0.038, h - 0.097, 0.219],
      [sign * 0.072, h - 0.087, 0.214],
      [sign * 0.096, h - 0.066, 0.201],
    ])
    oval(ink, [sign * 0.096, h - 0.066, 0.202], [0.006, 0.003, 0.003], [0, 0, sign * 0.27])
    oval(buff, [sign * 0.023, h - 0.128, 0.171], [0.029, 0.047, 0.021], [0, 0, -sign * 0.3])
  }
  oval(cream, [0, h - 0.081, 0.166], [0.103, 0.054, 0.051])
  oval(cream, [0, h - 0.113, 0.138], [0.099, 0.041, 0.046])
  contour(0x473027, [
    [h - 0.067, 0, 0.005, 0.222, 0.005],
    [h - 0.049, 0, 0.028, 0.226, 0.015],
    [h - 0.034, 0, 0.031, 0.222, 0.016],
    [h - 0.028, 0, 0.016, 0.22, 0.009],
  ])
  oval(0x9b7157, [-0.012, h - 0.035, 0.235], [0.009, 0.003, 0.002])
  cord(ink, 0.003, [
    [0, h - 0.065, 0.225],
    [0, h - 0.089, 0.22],
  ])
  contour(cream, [
    [0.819, 0, 0.055, 0.055, 0.048],
    [0.937, 0, 0.093, 0.03, 0.081],
    [1.045, 0, 0.128, 0.006, 0.117],
  ])

  // Crossed travelling robe, shoulder straps and indigo-brown sword wrap.
  contour(
    0x8f715a,
    [
      [0.033, 0, 0.277, 0, 0.156],
      [0.39, 0, 0.224, 0, 0.144],
      [0.62, 0, 0.193, 0, 0.121],
    ],
    0.046,
  )
  contour(robe, [
    [0.134, 0, 0.299, 0, 0.199],
    [0.54, 0, 0.211, 0, 0.148],
    [0.785, 0, 0.215, 0, 0.147],
    [0.903, 0, 0.247, 0, 0.124],
    [0.94, 0, 0.17, 0, 0.098],
    [0.972, 0, 0.106, 0, 0.086],
  ])
  lathe(
    0x785237,
    [0, 0.539, 0],
    [
      [0.222, 0],
      [0.221, 0.086],
    ],
    0.708,
  )
  for (const sign of sides) {
    sheet(
      silk,
      6,
      15,
      (u, t) => {
        t *= sign > 0 ? 1 : 0.74
        const x = sign * (0.078 - 0.143 * t + 0.048 * u)
        return [x, 0.958 - 0.216 * t + 0.019 * u, 0.137 + 0.041 * t + 0.004 * sign - 0.006 * u]
      },
      sign > 0,
    )
    sheet(
      leather,
      4,
      15,
      (u, t) => [
        sign * (0.098 + 0.071 * t + 0.043 * u),
        0.727 + 0.21 * t,
        0.236 - 0.137 * t - 0.008 * u + 0.013 * sin(t * PI),
      ],
      sign < 0,
    )
    cord(leather, 0.021, [
      [0.201 * sign, 0.91, 0.083],
      [0.163 * sign, 0.939, -0.073],
      [-0.128 * sign, 0.562, -0.15],
    ])
    contour(robe, [
      [0.348, 0.257 * sign, 0.04, 0.188, 0.052],
      [0.423, 0.264 * sign, 0.091, 0.169, 0.153],
      [0.57, 0.269 * sign, 0.107, 0.157, 0.186],
      [0.718, 0.247 * sign, 0.12, 0.138, 0.187],
      [0.832, 0.218 * sign, 0.105, 0.067, 0.122],
      [0.913, 0.185 * sign, 0.055, 0.011, 0.077],
    ])
    cord(silk, 0.014, [
      [sign * 0.205, 0.413, 0.281],
      [sign * 0.177, 0.533, 0.317],
      [sign * 0.153, 0.693, 0.333],
      [sign * 0.14, 0.742, 0.266],
    ])
    oval(cream, [sign * 0.119, 0.684, 0.305], [0.071, 0.051, 0.075], [0, 0, -sign * 0.45])
    for (let n = 0; n < 3; n++)
      oval(
        cream,
        [sign * (0.069 + n * 0.012), 0.657 + n * 0.014, 0.383 - n * 0.002],
        [0.066, 0.013, 0.016],
        [0, -sign * 0.36, -sign * 0.12],
      )
    oval(cream, [sign * 0.113, 0.722, 0.373], [0.047, 0.016, 0.021], [0, -sign * 0.46, -sign * 0.22])
  }
  const sword = [-0.305, 1.085, -0.173],
    angle = [0, 0, 0.357]
  lathe(
    0x543327,
    sword,
    [
      [0.034, -0.75],
      [0.034, 0.123],
    ],
    0.79,
    angle,
  )
  lathe(
    leather,
    sword,
    [
      [0.067, -0.125],
      [0.067, -0.11],
      [0.034, -0.11],
      [0.034, 0.122],
      [0.037, 0.125],
      [0.037, 0.146],
      [0, 0.146],
    ],
    0.82,
    angle,
  )
  for (let i = 0; i < 5; i++) {
    const r = i * 0.045 - 0.088
    s.box(
      0x623925,
      [sword[0] - sin(0.357) * r, sword[1] + cos(0.357) * r, -0.145],
      [0.026, 0.027, 0.006],
      [0, 0, 1.12],
    )
  }
  lathe(
    0x87502f,
    [0, 0.633, 0.329],
    [
      [0, 0],
      [0.066, 0],
      [0.067, 0.018],
      [0.105, 0.047],
      [0.122, 0.094],
      [0.126, 0.151],
      [0.13, 0.163],
      [0.119, 0.163],
      [0.112, 0.135],
      [0, 0.035],
    ],
  )
  lathe(
    0xb37945,
    [0, 0.633, 0.329],
    [
      [0.127, 0.152],
      [0.131, 0.16],
      [0.126, 0.166],
      [0.118, 0.164],
    ],
  )
  oval(0x633718, [0, 0.779, 0.329], [0.114, 0.003, 0.114])

  // One low brush in front, with the other eight unfurling in the reflection.
  for (let k = -4; k <= 4; k++) {
    const a = k * 0.302,
      wide = sin(a),
      rise = cos(a),
      x = wide * 0.8
    for (const cap of [false, true]) {
      sheet(
        cap ? cream : k % 2 ? 0xb25428 : 0xcb6930,
        16,
        16,
        (u, t) => {
          const theta = 2 * PI * u,
            edge = 0.718 + 0.03 * sin(theta * 5 + k) + 0.02 * cos(theta * 3)
          const f = cap ? edge + t * (1 - edge) : t * edge
          const radius = 0.119 * pow(Math.max(0, sin(f * PI)), 0.66)
          const lateral = radius * sin(theta)
          const y = k === 0 ? 0.61 - 0.51 * f : 0.21 + rise * 0.835 * f
          const xx = k === 0 ? 0.36 * sin(f * 2.35) : x * (0.47 * f + 0.53 * sin(f * 1.44))
          return [
            xx + rise * lateral,
            y - wide * lateral,
            -0.27 - 0.039 * abs(k) - 0.14 * sin(f * 2.3) + radius * cos(theta),
          ]
        },
        k === 0,
      )
    }
  }
}
