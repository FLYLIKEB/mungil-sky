import * as T from 'three'

// Tailored to the supplied Oribe turnaround, in the same local +Z frame as
// the other residents. All panels are baked into the resident's single mesh.
export function sculptOribe({ add, oval, lathe, cord }, h) {
  const ink = 0x393638,
    dark = 0x29272a,
    hair = 0x383337,
    light = 0x4a4245
  const olive = 0x757244,
    straw = 0xd9c7a1,
    trim = 0x837351,
    skin = 0xffc792,
    shade = 0xd69766
  const pi = Math.PI
  function panel(color, n, m, fn) {
    const v = [],
      idx = []
    for (let j = 0; j <= m; j++)
      for (let i = 0; i <= n; i++) {
        v.push(...fn(i / n, j / m))
        const k = j * (n + 1) + i
        if (i && j) idx.push(k - n - 2, k - n - 1, k, k - n - 2, k, k - 1)
      }
    const g = new T.BufferGeometry()
    g.setAttribute('position', new T.Float32BufferAttribute(v, 3))
    g.setIndex(idx)
    g.computeVertexNormals()
    add(g, color, [0, 0, 0])
  }
  // Pointed tufts, eyebrows and cheek lines taper to the brush tip.
  function brush(color, pts, radii, thickness = 0.002) {
    const path = new T.CatmullRomCurve3(pts.map((p) => new T.Vector3(...p)))
    panel(color, pts.length * 4, 2, (u, v) => {
      const p = path.getPoint(u),
        d = path.getTangent(u)
      const a = u * (radii.length - 1),
        k = Math.min(Math.floor(a), radii.length - 2)
      const r = T.MathUtils.lerp(radii[k], radii[k + 1], a - k) * (2 * v - 1)
      return [p.x - d.y * r, p.y + d.x * r, p.z + thickness * Math.sin(pi * v)]
    })
  }
  for (const s of [-1, 1]) {
    const x = s * 0.106
    oval(0xae7541, [x, 0.035, 0.015], [0.089, 0.03, 0.141])
    oval(straw, [x, 0.053, 0.015], [0.087, 0.025, 0.139])
    oval(0xf6ebd8, [x, 0.099, 0.028], [0.078, 0.067, 0.123])
    cord(olive, 0.011, [
      [x - 0.072, 0.088, 0.049],
      [x, 0.122, 0.118],
      [x + 0.072, 0.088, 0.049],
    ])
  }
  // Deep, continuous hakama folds; the flowered overcoat stops at the knee.
  panel(ink, 128, 6, (u, v) => {
    const a = u * 2 * pi,
      r = 0.308 - 0.119 * v - 0.016 * Math.pow(Math.cos(a * 6), 12)
    return [r * Math.sin(a), 0.124 + 0.768 * v + 0.01 * Math.cos(a * 12), r * 0.772 * Math.cos(a)]
  })
  lathe(
    dark,
    [0, 0, 0],
    [
      [0.19, 0.766],
      [0.225, 0.998],
      [0.241, 1.12],
      [0.206, 1.193],
      [0.098, 1.222],
    ],
    0.72,
  )
  lathe(
    trim,
    [0, 0, 0],
    [
      [0.216, 0.821],
      [0.212, 0.892],
    ],
    0.79,
  )
  lathe(
    0x564a3c,
    [0, 0, 0],
    [
      [0.218, 0.841],
      [0.218, 0.852],
    ],
    0.79,
  )
  for (const s of [-1, 1]) {
    oval(trim, [s * 0.021, 0.852, 0.176], [0.041, 0.017, 0.021], [0, 0, -s * 0.58])
    brush(
      trim,
      [
        [0.02 * s, 0.839, 0.17],
        [s * 0.027, 0.785, 0.172],
        [s * 0.044, 0.68 + (s > 0 ? 0.025 : 0), 0.208],
      ],
      [0.012, 0.018, 0.016],
    )
  }
  const peach = 0xd66d36,
    gold = 0xe4a648,
    lapel = 0xf3d69e
  // Draw the plum branches in pattern coordinates, then wrap each petal
  // around the sleeve or back. No flat decals or floating flowers.
  function blossom(at, x, y, r, turn) {
    for (const [scale, color, lift] of [
      [1, gold, 0.003],
      [0.923, peach, 0.0045],
    ]) {
      panel(color, 50, 4, (u, v) => {
        const a = u * pi * 2,
          rad = r * scale * v * (0.86 + 0.14 * Math.cos(a * 5))
        return at(x + Math.sin(a + turn) * rad, y + Math.cos(a + turn) * rad, lift)
      })
    }
    for (let k = 0; k < 8; k++) {
      const a = k * pi * 0.25 + turn
      panel(gold, 2, 2, (u, v) =>
        at(
          x + r * (Math.sin(a) * u * 0.45 + Math.cos(a) * (v - 0.5) * 0.064),
          y + r * (Math.cos(a) * u * 0.45 - Math.sin(a) * (v - 0.5) * 0.064),
          0.006,
        ),
      )
    }
    panel(gold, 10, 1, (u, v) =>
      at(x + 0.17 * r * v * Math.sin(u * 2 * pi), y + 0.17 * r * v * Math.cos(u * 2 * pi), 0.0068),
    )
  }
  function branch(at, path) {
    const line = new T.CatmullRomCurve3(path.map(([x, y]) => new T.Vector3(x, y, 0)))
    panel(0xd79747, 22, 1, (u, v) => {
      const p = line.getPoint(u),
        d = line.getTangent(u),
        r = (v - 0.5) * (0.018 - 0.012 * u)
      return at(p.x + d.y * r, p.y - d.x * r, 0.002)
    })
  }
  function coat(a, k, lift = 0) {
    const r = 0.324 - 0.143 * k + 0.082 * k * k - 0.126 * Math.pow(k, 18) + lift
    return [r * Math.sin(a), 0.415 + 0.801 * k - 0.01 * Math.cos(a * 3), r * 0.833 * Math.cos(a)]
  }
  panel(0x41393a, 80, 32, (u, v) => coat(0.41 + (2 * pi - 0.82) * u, v))
  const back = (x, y, lift) => coat(pi + x / 0.285, (y - 0.415) / 0.801, lift)
  branch(back, [
    [0.127, 0.482],
    [0.034, 0.634],
    [-0.083, 0.797],
    [-0.044, 0.96],
    [0.12, 1.117],
  ])
  branch(back, [
    [0.04, 0.606],
    [0.088, 0.765],
    [0.2, 0.814],
  ])
  branch(back, [
    [-0.078, 0.791],
    [-0.179, 0.69],
    [-0.34, 0.694],
  ])
  for (const [x, y, r] of [
    [0.128, 0.521, 0.097],
    [-0.08, 0.795, 0.12],
    [0.1, 1.105, 0.087],
    [0.18, 0.805, 0.042],
    [-0.288, 0.704, 0.048],
  ])
    blossom(back, x, y, r, x * 6)
  for (const s of [-1, 1]) {
    const front = (x, y, lift) => coat(s * (0.41 + x / 0.286), (y - 0.415) / 0.801, lift)
    branch(front, [
      [0.132, 0.446],
      [0.148, 0.588],
      [0.25, 0.675],
      [0.22, 0.81],
    ])
    blossom(front, 0.145, 0.548, 0.102, s * 0.5)
    blossom(front, 0.219, 0.687, 0.038, -s * 0.5)
  }
  oval(skin, [0, h - 0.17, 0], [0.083, 0.146, 0.078])
  for (const s of [-1, 1]) {
    const sash = [
      [s * 0.087, 1.231, 0.033],
      [s * 0.068, 1.187, 0.127],
      [0, 1.112, 0.176],
      [-s * 0.079, 0.999, 0.118],
    ]
    brush(
      0xede0c6,
      sash.map(([x, y, z]) => [x, y, z + 0.015]),
      [0.008, 0.013, 0.011, 0],
    )
    brush(
      ink,
      sash.map(([x, y, z]) => [x + s * 0.016, y - 0.009, z + 0.011]),
      [0.011, 0.017, 0.016, 0],
    )
    const trimPath = [
      [s * 0.107, 1.236, 0.028],
      [s * 0.126, 1.18, 0.127],
      [s * 0.121, 1.04, 0.185],
      [s * 0.098, 0.816, 0.19],
      [s * 0.126, 0.421, 0.226],
    ]
    brush(
      lapel,
      trimPath.map(([x, y, z]) => [x, y, z + 0.027]),
      [0.026, 0.038, 0.034, 0.031, 0.034],
      0.009,
    )
    // A hanging sleeve is a tapered tube with a dipped underside and open cuff.
    const sleeve = (x, y, lift = 0) => {
      const k = (y - 0.61) / 0.57,
        a = x / 0.11
      const w = (0.102 + 0.037 * (1 - k) + lift) * Math.min(1, Math.sqrt(Math.max(0, 1 - k * k * k * k)))
      return [s * (0.315 - 0.12 * k + w * Math.sin(a)), y, 0.096 * k + 0.038 + 1.11 * w * Math.cos(a)]
    }
    panel(0x41393a, 40, 24, (u, v) => sleeve((u - 0.5) * 0.22 * pi, 0.61 + 0.57 * v))
    panel(dark, 40, 1, (u, v) => {
      const [x, y, z] = sleeve((u - 0.5) * 0.22 * pi, 0.61)
      return [x * (1 - v) + v * s * 0.315, y, z * (1 - v) + v * 0.038]
    })
    branch(sleeve, [
      [-0.068, 0.638],
      [0.025, 0.814],
      [0.129, 0.918],
      [0.075, 1.056],
      [0.153, 1.134],
    ])
    branch(sleeve, [
      [0.072, 0.865],
      [0.19, 0.795],
      [0.241, 0.698],
    ])
    blossom(sleeve, 0.051, s > 0 ? 0.829 : 0.773, 0.096, s * 0.46)
    blossom(sleeve, 0.119, 1.052, 0.086, -s * 0.5)
    blossom(sleeve, 0.21, 0.742, 0.044, -s * 0.44)
    blossom(sleeve, 0.042, 0.977, 0.032, s * 0.32)
    cord(ink, 0.076, [
      [s * 0.27, 0.951, 0.096],
      [s * 0.217, 0.947, 0.167],
      [s * 0.155, 0.959, 0.227],
    ])
    cord(lapel, 0.077, [
      [s * 0.184, 0.953, 0.194],
      [s * 0.155, 0.96, 0.219],
    ])
    oval(skin, [s * 0.114, 0.963, 0.239], [0.057, 0.043, 0.063])
    for (let k = 0; k < 4; k++) {
      const x = s * (0.084 - 0.01 * k)
      cord(skin, 0.011, [
        [s * 0.129, 0.95 - 0.008 * k, 0.255],
        [x, 0.939 + 0.004 * k, 0.304 + 0.016 * k],
        [x * 0.32, 0.954 + 0.002 * k, 0.33 + 0.015 * k],
      ])
    }
    cord(skin, 0.016, [
      [s * 0.112, 0.968, 0.276],
      [s * 0.105, 0.982, 0.316],
      [s * 0.076, 0.988, 0.347],
    ])
  }
  lathe(
    0x556135,
    [0, 0.948, 0.282],
    [
      [0, 0],
      [0.062, 0],
      [0.062, 0.013],
      [0.087, 0.031],
      [0.104, 0.07],
      [0.112, 0.113],
      [0.104, 0.116],
      [0.093, 0.067],
      [0, 0.024],
    ],
  )
  lathe(
    0xac9b61,
    [0, 0.948, 0.282],
    [
      [0.111, 0.099],
      [0.114, 0.113],
      [0.11, 0.118],
      [0.103, 0.118],
      [0.101, 0.113],
    ],
  )
  oval(0x6b773b, [0, 1.054, 0.282], [0.104, 0.003, 0.104])
  // Mottled Oribe glaze descending from the thick lip.
  panel(0x7a8146, 84, 4, (u, v) => {
    const a = u * 2 * pi,
      y = 0.106 - (0.006 + 0.019 * (1 + Math.sin(7 * a) + 0.53 * Math.cos(13 * a))) * v
    const r = 0.114 + 0.19 * (y - 0.11)
    return [r * Math.sin(a), 0.948 + y, 0.282 + r * Math.cos(a)]
  })
  // A narrow jaw, high temples and long nose form the profile.
  const profile = [
    [0.004, -0.158],
    [0.043, -0.15],
    [0.082, -0.123],
    [0.115, -0.091],
    [0.137, -0.038],
    [0.144, 0.025],
    [0.148, 0.099],
    [0.128, 0.145],
    [0.074, 0.181],
    [0, 0.189],
  ]
  function radius(y) {
    let i = 1
    while (i < profile.length - 1 && profile[i][1] < y) i++
    const [a, b] = profile[i - 1],
      [c, d] = profile[i]
    return T.MathUtils.lerp(a, c, T.MathUtils.clamp((y - b) / (d - b), 0, 1))
  }
  const advance = (y) => 0.087 * Math.pow(Math.max(0, 0.017 - y) / 0.175, 1.68)
  function z(x, y) {
    return Math.sqrt(Math.max(0, radius(y) ** 2 - x * x)) * 1.02 + advance(y)
  }
  panel(skin, 48, 48, (u, v) => {
    const y = -0.158 + 0.347 * v,
      r = radius(y)
    return [r * Math.sin(2 * pi * u), h + y, r * 1.02 * Math.cos(2 * pi * u) + advance(y)]
  })
  oval(hair, [0, h + 0.079, -0.051], [0.174, 0.151, 0.167])
  oval(hair, [0, h + 0.155, 0.043], [0.139, 0.066, 0.068])
  lathe(
    hair,
    [0, h + 0.203, -0.15],
    [
      [0.036, 0],
      [0.047, 0.05],
      [0.061, 0.145],
      [0.058, 0.17],
      [0.047, 0.181],
      [0, 0.182],
    ],
    0.79,
    [-0.45, 0, -0.044],
  )
  oval(trim, [0, h + 0.201, -0.146], [0.054, 0.021, 0.05], [-0.43, 0, 0])
  for (const s of [-1, 1]) {
    brush(
      trim,
      [
        [0, h + 0.198, -0.177],
        [s * 0.028, h + 0.118, -0.229],
        [s * 0.057, h + 0.032, -0.249],
      ],
      [0.009, 0.014, 0.018],
    )
    oval(skin, [s * 0.146, h - 0.029, 0.001], [0.033, 0.05, 0.03])
    oval(shade, [s * 0.155, h - 0.026, 0.017], [0.012, 0.027, 0.009])
    oval(skin, [s * 0.147, h - 0.035, 0.024], [0.016, 0.019, 0.012])
    oval(hair, [s * 0.127, h + 0.079, 0.035], [0.043, 0.086, 0.065], [0, 0, -s * 0.18])
    brush(
      hair,
      [
        [0.014, h + 0.149, 0.085],
        [s * 0.093, h + 0.143, 0.098],
        [s * 0.128, h + 0.093, 0.085],
        [s * 0.14, h - 0.01, 0.048],
      ],
      [0.027, 0.046, 0.037, 0.009],
      0.013,
    )
    brush(
      hair,
      [
        [0.021, h + 0.149, 0.092],
        [s * 0.051, h + 0.153, 0.106],
        [s * 0.108, h + 0.142, 0.104],
        [s * 0.119, h + 0.088, 0.096],
      ],
      [0.012, 0.026, 0.021, 0],
      0.006,
    )
    brush(
      light,
      [
        [0.014, h + 0.154, 0.106],
        [s * 0.086, h + 0.154, 0.104],
        [s * 0.141, h + 0.111, 0.093],
      ],
      [0, 0.002, 0],
    )
    const line = (color, points, w, front = 0.004) =>
      brush(
        color,
        points.map(([x, y]) => [s * x, h + y, z(x, y) + front]),
        w,
      )
    line(
      hair,
      [
        [0.026, 0.046],
        [0.044, 0.053],
        [0.086, 0.06],
        [0.119, 0.05],
      ],
      [0, 0.006, 0.009, 0],
    )
    line(
      0xf7e4cb,
      [
        [0.026, 0.003],
        [0.05, 0.002],
        [0.07, 0.003],
        [0.094, 0.005],
        [0.108, 0.009],
      ],
      [0, 0.007, 0.008, 0.005, 0],
    )
    oval(
      0x50372a,
      [s * 0.066, h + 0.003, z(0.066, 0.003) + 0.006],
      [0.012, 0.009, 0.004],
      [0, 0.45 * s, 0],
    )
    oval(ink, [s * 0.066, h + 0.004, z(0.066, 0.004) + 0.009], [0.007, 0.007, 0.003], [0, 0.45 * s, 0])
    line(
      ink,
      [
        [0.024, 0.005],
        [0.046, 0.01],
        [0.074, 0.011],
        [0.097, 0.013],
        [0.115, 0.017],
      ],
      [0, 0.003, 0.004, 0.003, 0],
      0.01,
    )
    line(
      shade,
      [
        [0.044, -0.017],
        [0.073, -0.019],
        [0.094, -0.013],
      ],
      [0, 0.0018, 0],
    )
    line(
      hair,
      [
        [0.003, -0.069],
        [0.017, -0.071],
        [0.041, -0.078],
        [0.058, -0.079],
      ],
      [0, 0.006, 0.005, 0],
      0.008,
    )
    line(
      0xb36c4f,
      [
        [0, -0.094],
        [0.021, -0.093],
        [0.04, -0.091],
      ],
      [0.0017, 0.0015, 0],
      0.004,
    )
    panel(skin, 8, 7, (u, v) => {
      const y = 0.041 - v * 0.092,
        x = s * u * (0.011 + 0.007 * v)
      return [x, h + y, z(x, y) + (1 - u) * 0.043 * Math.pow(v, 1.55)]
    })
    panel(skin, 7, 4, (u, v) => [
      s * u * 0.018 * (1 - v),
      h - 0.051 - 0.008 * v,
      z(0.018 * u, -0.051) + 0.043 * (1 - u) * (1 - v),
    ])
  }
  lathe(
    hair,
    [0, h - 0.154, 0.121],
    [
      [0, -0.053],
      [0.021, -0.023],
      [0.036, 0.015],
      [0.019, 0.028],
      [0, 0.034],
    ],
    0.68,
    [-0.52, 0, 0],
  )
}
