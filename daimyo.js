import * as T from 'three'

// Daimyo.png. Lamellar armour, crossed vambraces, a fur mantle and a
// back-mounted standard. Coordinates are in metres, facing local +Z.
export function sculptDaimyo(s, h = 1.42) {
  const { oval, lathe, cord, add } = s
  const { PI, sin, cos, abs, sqrt, exp } = Math,
    tau = 2 * PI,
    both = [-1, 1]
  const ink = 0x302624,
    beard = 0x392d29,
    fur = 0x453732,
    jacket = 0x372c29
  const bronze = 0xae7341,
    gold = 0xdba251,
    red = 0x754331,
    rust = 0x824732
  const skin = 0xe9a870,
    shade = 0xc18151,
    ivory = 0xf1d5a1
  function surface(c, n, m, fn) {
    const points = [],
      idx = []
    for (let i = 0; i <= n; i++)
      for (let j = 0; j <= m; j++) {
        const a = points.length / 3,
          b = a + m + 1
        points.push(...fn(i / n, j / m))
        if (i < n && j < m) idx.push(a, b, a + 1, a + 1, b, b + 1)
      }
    const g = new T.BufferGeometry()
    g.setAttribute('position', new T.Float32BufferAttribute(points, 3))
    g.setIndex(idx)
    g.computeVertexNormals()
    add(g, c, [0, 0, 0])
  }
  const point = (c, path, w, d = 1, end = 0.01) => {
    const curve = new T.CatmullRomCurve3(path.map((p) => new T.Vector3(...p)))
    surface(c, 10, 10, (u, t) => {
      const at = curve.getPoint(t),
        dir = curve.getTangent(t)
      const side = new T.Vector3()
        .crossVectors(dir, new T.Vector3(abs(dir.z) > 0.91 ? 1 : 0, 0, 1))
        .normalize()
      const front = new T.Vector3().crossVectors(side, dir)
      const width = w * ((1 - t) * 0.67 + 0.64 * sin(PI * t) ** 0.86 + end)
      return at
        .addScaledVector(side, width * cos(tau * u))
        .addScaledVector(front, d * width * sin(tau * u))
        .toArray()
    })
  }
  function tube(c, path, r) {
    cord(c, r, path)
  }
  function ring(c, x, y, rx, ry, depth = 1) {
    lathe(
      c,
      [x, y, 0],
      [
        [rx * 0.92, -ry],
        [rx, -ry * 0.75],
        [rx, ry * 0.75],
        [rx * 0.92, ry],
      ],
      depth,
    )
  }
  // One continuous cheek/jaw surface. Paint the eyelids against the same profile.
  const sections = [
    [-0.125, 0.048, 0.06, 0.042],
    [-0.106, 0.089, 0.096, 0.024],
    [-0.072, 0.108, 0.117, 0.012],
    [-0.025, 0.115, 0.127, 0.004],
    [0.034, 0.117, 0.125, 0.005],
    [0.083, 0.109, 0.119, -0.001],
    [0.117, 0.084, 0.102, -0.01],
    [0.138, 0.027, 0.031, -0.017],
  ]
  function section(y) {
    let n = 1
    while (n < sections.length - 1 && sections[n][0] < y) n++
    const a = sections[n - 1],
      b = sections[n]
    return [1, 2, 3].map((k) => T.MathUtils.lerp(a[k], b[k], (y - a[0]) / (b[0] - a[0])))
  }
  function relief(x, y) {
    const b = (x, y, w, d) => exp(-((x / w) ** 2 + (y / d) ** 2))
    return (
      0.043 * b(x, y + 0.048, 0.017, 0.021) +
      0.021 * b(x, y + 0.02, 0.015, 0.046) +
      0.009 * b(abs(x) - 0.017, y + 0.052, 0.009, 0.011) -
      0.008 * b(abs(x) - 0.046, y, 0.032, 0.017) +
      0.01 * b(abs(x) - 0.062, y + 0.036, 0.035, 0.024)
    )
  }
  function face(x, y) {
    const [w, d, z] = section(y)
    return z + d * sqrt(Math.max(0, 1 - (x / w) ** 2)) + relief(x, y)
  }
  surface(skin, 64, 54, (u, t) => {
    const a = tau * u,
      y = -0.125 + t * 0.263,
      [w, d, z] = section(y),
      x = w * sin(a)
    return [x, h + y, z + d * cos(a) + (cos(a) > 0 ? relief(x, y) : 0)]
  })
  // Crown follows the hairline, including a low central widow's peak.
  surface(beard, 56, 18, (u, t) => {
    const a = tau * u,
      side = Math.min(1, Math.max(0, (abs(sin(a)) - 0.76) * 6))
    const edge = cos(a) > 0 ? 0.049 + 0.057 * abs(sin(a)) - 0.127 * side : -0.094 + 0.055 * abs(sin(a))
    const y = edge + (0.137 - edge) * t,
      r = sqrt(Math.max(0, 1 - ((y - 0.014) / 0.129) ** 2))
    return [0.142 * r * sin(a), h + y, -0.016 + 0.175 * r * cos(a)]
  })
  oval(ink, [0, h + 0.041, -0.065], [0.132, 0.104, 0.103])
  oval(gold, [0, h + 0.134, -0.057], [0.056, 0.029, 0.051])
  for (let n = -2; n <= 2; n++)
    point(
      n % 2 ? beard : ink,
      [
        [0, h + 0.143, -0.055],
        [n * 0.022, h + 0.193, -0.105],
        [n * 0.05, h + 0.24 - 0.018 * abs(n), -0.147 - 0.012 * n],
      ],
      0.041,
      0.86,
    )
  oval(ink, [0, h - 0.112, 0.02], [0.112, 0.059, 0.098])
  function mark(c, x1, x2, y1, y2, w, bow = 0, offset = 0.003) {
    surface(c, 14, 4, (t, u) => {
      const x = x1 + (x2 - x1) * t,
        y = y1 + (y2 - y1) * t + bow * sin(PI * t) + w * (u - 0.5)
      return [x, h + y, face(x, y) + offset]
    })
  }
  for (const d of both) {
    oval(skin, [d * 0.116, h - 0.034, 0.011], [0.029, 0.037, 0.018], [0, 0, -0.28 * d])
    oval(shade, [d * 0.124, h - 0.034, 0.026], [0.013, 0.023, 0.005])
    oval(skin, [d * 0.119, h - 0.042, 0.03], [0.008, 0.012, 0.004])
    mark(ink, d * 0.014, d * 0.091, 0.014, 0.044, 0.019, -0.002, 0.006)
    mark(0x6e432b, d * 0.009, d * 0.013, 0.011, 0.027, 0.0017)
    mark(0xffdbac, d * 0.026, d * 0.082, -0.002, 0.005, 0.009, -0.001)
    oval(0x3f261d, [d * 0.048, h, face(0.048, 0) + 0.004], [0.009, 0.01, 0.004], [0, 0.34 * d, 0])
    mark(ink, d * 0.023, d * 0.086, 0.003, 0.011, 0.004, 0, 0.007)
    mark(shade, d * 0.032, d * 0.069, -0.016, -0.009, 0.002, -0.002)
    mark(0x9e5937, d * 0.008, d * 0.021, -0.056, -0.054, 0.002, -0.001)
    point(
      beard,
      [
        [d * 0.114, h + 0.014, 0.053],
        [d * 0.101, h - 0.066, 0.079],
        [d * 0.07, h - 0.136, 0.109],
      ],
      0.03,
      0.54,
    )
    point(
      beard,
      [
        [d * 0.093, h - 0.086, 0.08],
        [d * 0.063, h - 0.109, 0.122],
        [d * 0.018, h - 0.153, 0.128],
      ],
      0.034,
      0.58,
    )
    point(
      ink,
      [
        [0, h - 0.064, 0.153],
        [d * 0.054, h - 0.073, 0.133],
        [d * 0.091, h - 0.112, 0.091],
      ],
      0.015,
      0.9,
    )
    point(
      beard,
      [
        [d * 0.032, h - 0.112, 0.122],
        [d * 0.024, h - 0.146, 0.136],
        [d * 0.009, h - 0.171, 0.129],
      ],
      0.029,
      0.68,
    )
    oval(ink, [d * 0.116, h + 0.012, -0.028], [0.024, 0.058, 0.074])
  }
  mark(0x743d25, -0.034, 0.034, -0.086, -0.086, 0.003, 0.003)
  point(
    beard,
    [
      [0, h - 0.102, 0.132],
      [0, h - 0.141, 0.147],
      [0, h - 0.181, 0.131],
    ],
    0.035,
    0.55,
  )
  lathe(
    shade,
    [0, 0, 0],
    [
      [0.109, 1.16],
      [0.088, h - 0.018],
    ],
    0.91,
  )
  lathe(
    jacket,
    [0, 0, 0],
    [
      [0.26, 0.464],
      [0.212, 0.917],
      [0.275, 1.151],
      [0.247, 1.207],
      [0.11, 1.259],
    ],
    0.77,
  )
  for (const d of both) {
    tube(
      ink,
      [
        [d * 0.102, 1.249, 0.058],
        [d * 0.078, 1.206, 0.157],
        [-d * 0.045, 1.115, 0.196],
      ],
      0.029,
    )
    oval(jacket, [d * 0.136, 0.466, 0], [0.147, 0.205, 0.155])
    lathe(
      ink,
      [d * 0.14, 0, 0],
      [
        [0.047, 0.078],
        [0.061, 0.183],
        [0.079, 0.332],
      ],
      1.05,
    )
    for (let n = 0; n < 4; n++) {
      const a = (n - 1.5) * 0.73
      surface(n % 2 ? 0x52372d : 0x483028, 4, 3, (u, t) => {
        const angle = a + 0.68 * (u - 0.5),
          r = 0.052 + 0.029 * t
        return [d * 0.14 + r * sin(angle), 0.117 + 0.18 * t, r * 1.1 * cos(angle)]
      })
    }
    ring(gold, d * 0.14, 0.12, 0.064, 0.014)
    ring(gold, d * 0.14, 0.307, 0.085, 0.017)
    oval(ink, [d * 0.147, 0.06, 0.036], [0.072, 0.056, 0.121])
    oval(bronze, [d * 0.147, 0.019, 0.042], [0.08, 0.017, 0.133])
    tube(
      gold,
      [
        [d * 0.088, 0.039, 0.13],
        [d * 0.143, 0.092, 0.102],
        [d * 0.208, 0.039, 0.112],
      ],
      0.01,
    )
  }
  // Flared, laced overlapping plates around the hips.
  lathe(
    red,
    [0, 0, 0],
    [
      [0.316, 0.468],
      [0.305, 0.561],
      [0.228, 0.811],
    ],
    0.755,
  )
  for (let n = 0; n < 8; n++) {
    const centre = (n * PI) / 4,
      short = n % 2 === 1
    const scale = short ? 0.78 : 1
    const plate = (u, t, extra = 0) => {
      const a = centre + (u - 0.5) * 0.744,
        r = 0.244 + 0.109 * t * scale + extra + (short ? 0.022 : 0)
      return [r * sin(a), 0.857 - 0.319 * t * scale, 0.76 * r * cos(a)]
    }
    surface(ink, 12, 6, (u, t) => plate(u, t))
    for (let i = 0; i < 3; i++)
      for (let k = 0; k < 3; k++)
        surface((i + k) % 2 ? red : rust, 4, 2, (u, t) =>
          plate((i + 0.05 + 0.9 * u) / 3, (k + 0.06 + 0.86 * t) / 3, 0.006),
        )
    surface(gold, 12, 1, (u, t) => plate(u, 0.924 + t * 0.032, 0.009))
    for (const u of [0.17, 0.83]) oval(gold, plate(u, 0.837, 0.009), [0.008, 0.008, 0.008])
  }
  ring(jacket, 0, 0.899, 0.242, 0.064, 0.81)
  ring(gold, 0, 0.919, 0.248, 0.016, 0.81)
  for (const d of both) {
    tube(
      0xb67d3d,
      [
        [0, 0.916, 0.207],
        [d * 0.153, 0.873, 0.16],
        [d * 0.235, 0.902, 0.042],
      ],
      0.013,
    )
    if (d > 0)
      tube(
        gold,
        [
          [d * 0.159, 0.899, 0.162],
          [d * 0.169, 0.864, 0.18],
          [d * 0.181, 0.795, 0.215],
        ],
        0.009,
      )
    if (d > 0)
      lathe(
        gold,
        [0.18, 0.799, 0.215],
        [
          [0.024, -0.092],
          [0.016, -0.014],
          [0.012, 0],
        ],
      )
    oval(0x51332b, [d * 0.28, 1.042, 0], [0.114, 0.172, 0.121], [0, 0, d * 0.29])
    const rise = d === -1 ? 0.065 : -0.015
    tube(
      jacket,
      [
        [d * 0.292, 1.085, 0.007],
        [d * 0.291, 1.012, 0.118],
        [d * 0.204, 1.003 + rise, 0.181],
      ],
      0.079,
    )
    tube(
      red,
      [
        [d * 0.212, 1.002 + rise, 0.178],
        [d * 0.099, 1.023 + rise, 0.227],
        [-d * 0.074, 1.042 + rise, 0.219],
      ],
      0.067,
    )
    tube(
      gold,
      [
        [d * 0.211, 1.001 + rise, 0.178],
        [d * 0.192, 1.006 + rise, 0.19],
      ],
      0.072,
    )
    oval(ink, [-d * 0.101, 1.045 + rise, 0.21], [0.093, 0.056, 0.056], [0, 0.45 * d, 0])
  }
  oval(gold, [0, 0.915, 0.207], [0.04, 0.037, 0.024])
  lathe(
    gold,
    [0, 0.888, 0.213],
    [
      [0.032, -0.103],
      [0.015, -0.021],
      [0.011, 0],
    ],
  )
  tube(
    gold,
    [
      [-0.155, 1.174, 0.191],
      [0, 1.153, 0.218],
      [0.155, 1.174, 0.191],
    ],
    0.009,
  )
  // The mantle broadens above the upper arm, then breaks into tapered locks.
  for (const d of both) {
    oval(fur, [d * 0.265, 1.208, -0.006], [0.181, 0.101, 0.159], [0, 0, -d * 0.25])
    for (let i = 0; i < 6; i++) {
      const a = i * 0.57
      point(
        i % 2 ? fur : 0x4b3c36,
        [
          [d * 0.172, 1.255, -0.034],
          [d * (0.26 + 0.053 * sin(a)), 1.224, 0.146 * cos(a)],
          [d * (0.24 + 0.246 * sin(a)), 1.084 + 0.033 * cos(3 * a), 0.192 * cos(a)],
        ],
        0.073,
        0.64,
      )
    }
    oval(bronze, [d * 0.139, 1.175, 0.202], [0.039, 0.041, 0.017])
    oval(gold, [d * 0.139, 1.175, 0.213], [0.031, 0.033, 0.012])
  }
  for (let k = -5; k <= 5; k++) {
    const x = k / 5
    point(
      k % 2 ? 0x3a2f2c : 0x403330,
      [
        [x * 0.25, 1.215, -0.099],
        [x * 0.335, 0.954, -0.174 - 0.094 * (1 - abs(x))],
        [x * 0.396, 0.571 + 0.19 * abs(x) + 0.053 * (k % 2), -0.289 + 0.239 * x * x],
      ],
      0.109,
      0.41,
    )
  }
  // Pale bovine crest and swept horns on the right shoulder.
  oval(ivory, [-0.269, 1.305, 0.095], [0.088, 0.061, 0.074], [0.23, -0.51, 0.02])
  oval(ivory, [-0.222, 1.28, 0.163], [0.045, 0.032, 0.062], [0.4, 0.54, 0])
  oval(ink, [-0.271, 1.29, 0.165], [0.025, 0.019, 0.01])
  for (const d of both)
    point(
      ink,
      [
        [-0.291, 1.305, 0.052 + d * 0.048],
        [-0.378, 1.323, 0.077 + d * 0.07],
        [-0.414, 1.399 + 0.041 * d, 0.062 + d * 0.068],
      ],
      0.031,
      0.82,
    )
  // Scabbard and hilt, angled behind the standing silhouette.
  const along = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t)
  const rod = (c, r, a, b) => tube(c, [a, b], r)
  const tip = [0.482, 0.238, -0.348],
    guard = [0.292, 0.883, 0.102],
    pommel = [0.235, 1.086, 0.247]
  rod(ink, 0.025, tip, guard)
  rod(bronze, 0.027, tip, along(tip, guard, 0.037))
  rod(jacket, 0.022, guard, pommel)
  rod(gold, 0.026, pommel, along(pommel, guard, 0.084))
  oval(gold, guard, [0.063, 0.013, 0.059], [0.52, 0, 0.24])
  for (let i = 1; i < 5; i++) oval(bronze, along(guard, pommel, 0.16 * i), [0.015, 0.011, 0.024])
  const pole = [-0.31, 0.411, -0.321],
    top = [0.291, 1.817, -0.307]
  rod(ink, 0.018, pole, top)
  const flag = (u, t, z = 0) => [
    0.258 - 0.121 * t + 0.189 * u,
    1.743 - 0.068 * u - 0.325 * t,
    -0.306 + 0.014 * sin(t * 7 + u * 4) + z,
  ]
  rod(ink, 0.015, flag(-0.22, -0.058), flag(1.1, -0.058))
  surface(ivory, 24, 24, flag)
  for (const u of [0.07, 0.92]) rod(gold, 0.008, flag(u, -0.078), flag(u, 0.028))
  for (const d of both) {
    surface(0xc5743a, 26, 6, (u, t) =>
      flag(0.52 + 0.247 * t * cos(u * tau), 0.32 + 0.149 * t * sin(u * tau), d * 0.004),
    )
    for (const v of [0.68, 0.78])
      surface(0x553f30, 18, 2, (u, t) =>
        flag(0.129 + 0.74 * u, v + 0.019 * sin(u * PI * 3) + 0.039 * t, d * 0.004),
      )
  }
}
