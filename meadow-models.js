import { contour } from './contour.js'
import * as T from 'three'

// Metres, +Z toward the nose. Share a vertex-painted mesh between all copies
// of one joint, so the fur, whiskers and flight feathers add no draw calls.
const cache = new Map()
const material = contour(new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide }))
const cream = 0xffe7bd,
  sand = 0xe0a364,
  honey = 0xc3844a,
  brown = 0x6d442f
const coal = 0x352e2c,
  soot = 0x282628,
  bark = 0x493e38,
  black = 0x171416

function piece(parent, key, draw) {
  if (!cache.has(key)) {
    const xyz = [],
      colors = [],
      indices = [],
      paint = new T.Color()
    // Elliptical rings running from bottom to top, with an independently
    // curved centre line and optional colour changes across the surface.
    function loft(rows, shade, n = 16) {
      const base = xyz.length / 3
      for (let j = 0; j < rows.length; j++) {
        const [y, rx, z, rz, x = 0] = rows[j]
        for (let i = 0; i < n; i++) {
          const a = (i * Math.PI * 2) / n,
            sx = Math.sin(a),
            sz = Math.cos(a)
          xyz.push(x + sx * rx, y, z + rz * sz)
          paint.setHex(typeof shade === 'function' ? shade(sz, j, sx) : shade)
          colors.push(paint.r, paint.g, paint.b)
          if (j) {
            const k = base + (j - 1) * n + i,
              l = base + (j - 1) * n + ((i + 1) % n)
            indices.push(k, l, k + n, l, l + n, k + n)
          }
        }
      }
    }
    function oval(c, x, y, z, w, h, d, angle = 0, turn = 0, n = 12) {
      const g = new T.SphereGeometry(1, n, Math.max(5, (n * 0.625) | 0)),
        base = xyz.length / 3
      g.scale(w, h, d).rotateX(angle).rotateY(turn).translate(x, y, z)
      xyz.push(...g.attributes.position.array)
      paint.setHex(c)
      for (let i = 0; i < g.attributes.position.count; i++) colors.push(paint.r, paint.g, paint.b)
      for (const ix of g.index.array) indices.push(base + ix)
      g.dispose()
    }
    function line(c, r, points) {
      const curve = new T.CatmullRomCurve3(points.map((a) => new T.Vector3(...a)))
      const g = new T.TubeGeometry(curve, points.length * 2, r, 5),
        offset = xyz.length / 3
      xyz.push(...g.attributes.position.array)
      paint.setHex(c)
      for (let i = 0; i < g.attributes.position.count; i++) colors.push(paint.r, paint.g, paint.b)
      for (const ix of g.index.array) indices.push(offset + ix)
      g.dispose()
    }
    function eye(s, x, y, z, r, turn) {
      const dx = Math.sin(turn),
        dz = Math.cos(turn)
      const layer = (color, depth, size, height = 1, offset = 0) => {
        oval(
          color,
          s * (x + dx * r * depth),
          y + offset * r,
          z + dz * r * depth,
          r * size,
          r * size * height,
          r * 0.29,
          0,
          s * turn,
        )
      }
      layer(0x67462e, 0, 1.19, 1.06)
      layer(black, 0.15, 1.03, 1.08)
      layer(0x785332, 0.21, 0.87, 0.97, -0.085)
      layer(0x211b18, 0.32, 0.72, 1.04, 0.075)
      layer(0xfff3d1, 0.53, 0.185, 1, 0.43)
      oval(
        0xc28844,
        s * (x + dx * r * 0.41),
        y - r * 0.61,
        z + dz * r * 0.41,
        r * 0.115,
        r * 0.06,
        r * 0.112,
      )
    }
    draw({ loft, oval, line, eye })
    const g = new T.BufferGeometry()
    g.setAttribute('position', new T.Float32BufferAttribute(xyz, 3))
    g.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
    g.setIndex(indices)
    g.computeVertexNormals()
    cache.set(key, g)
  }
  const mesh = new T.Mesh(cache.get(key), material)
  mesh.name = key
  mesh.castShadow = mesh.receiveShadow = true
  parent.add(mesh)
}

function hare(body, head, tail, ears, legs, joint) {
  head.position.set(0, 0.354, 0.181)
  tail.position.set(0, 0.092, -0.244)
  piece(body, '산토끼 · 등과 앞가슴', ({ loft, oval }) => {
    loft(
      [
        [0.044, 0.005, -0.099, 0.006],
        [0.055, 0.08, -0.097, 0.114],
        [0.089, 0.124, -0.069, 0.169],
        [0.138, 0.147, -0.048, 0.21],
        [0.187, 0.151, -0.027, 0.22],
        [0.232, 0.144, -0.02, 0.22],
        [0.271, 0.123, -0.013, 0.211],
        [0.301, 0.104, 0.004, 0.184],
        [0.323, 0.078, 0.045, 0.145],
        [0.34, 0.052, 0.118, 0.076],
        [0.353, 0.002, 0.133, 0.002],
      ],
      (z, j, x) =>
        j < 3 || (z > 0.69 + 0.09 * Math.sin(21 * x) && j < 9) ? cream : j > 7 ? sand : honey,
      24,
    )
    oval(cream, 0, 0.236, 0.137, 0.1, 0.104, 0.09, -0.21, 0, 18)
    for (const s of [-1, 1])
      for (let k = 0; k < 3; k++)
        oval(
          k === 2 ? 0xf6d39e : cream,
          s * (0.056 + 0.011 * k),
          0.27 - 0.028 * k,
          0.18 - 0.011 * k,
          0.022,
          0.045,
          0.019,
          0.37,
          s * 0.47,
        )
  })
  piece(head, '山兎 · 杏色', ({ loft, oval, line, eye }) => {
    loft(
      [
        [-0.092, 0.002, 0.032, 0.002],
        [-0.086, 0.053, 0.031, 0.073],
        [-0.071, 0.084, 0.025, 0.098],
        [-0.045, 0.104, 0.02, 0.108],
        [-0.018, 0.108, 0.013, 0.105],
        [0.013, 0.1, 0.005, 0.096],
        [0.04, 0.092, -0.005, 0.089],
        [0.064, 0.079, -0.008, 0.073],
        [0.083, 0.053, -0.008, 0.05],
        [0.094, 0.003, -0.014, 0.003],
      ],
      (z, j, x) =>
        j < 3 || (j === 3 && z > 0.6 + 0.15 * Math.cos(22 * x)) ? cream : j === 8 ? sand : 0xd69b5d,
      28,
    )
    for (const s of [-1, 1]) {
      oval(cream, s * 0.029, -0.048, 0.107, 0.045, 0.034, 0.038)
      oval(0xf1c58b, s * 0.069, 0.013, 0.071, 0.032, 0.026, 0.009, 0, s * 0.78)
      eye(s, 0.07, 0.014, 0.073, 0.0155, 0.82)
      line(brown, 0.0014, [
        [0, -0.058, 0.144],
        [s * 0.018, -0.065, 0.142],
        [s * 0.042, -0.061, 0.139],
      ])
      for (let k = -1; k <= 1; k++)
        line(0xf9ddb0, 0.00068, [
          [s * 0.043, -0.044 + k * 0.007, 0.139],
          [s * 0.099, -0.042 + k * 0.018, 0.155],
          [s * 0.17, -0.057 + k * 0.039, 0.147],
        ])
      for (let k = 0; k < 3; k++)
        oval(
          0xc79572,
          s * (0.032 + k * 0.006),
          -0.042 - (k % 2) * 0.006,
          0.144 - k * 0.001,
          0.0019,
          0.0017,
          0.0015,
        )
    }
    loft(
      [
        [-0.043, 0.002, 0.146, 0.001],
        [-0.032, 0.016, 0.144, 0.006],
        [-0.028, 0.017, 0.143, 0.006],
        [-0.026, 0.006, 0.141, 0.002],
      ],
      0x985d48,
      12,
    )
    line(brown, 0.0013, [
      [0, -0.039, 0.146],
      [0, -0.049, 0.147],
      [0, -0.059, 0.144],
    ])
  })
  piece(tail, '산토끼 · 솜꼬리', ({ oval }) => {
    oval(cream, 0, 0, -0.022, 0.061, 0.061, 0.073, 0.45)
    oval(0xffefcc, 0, 0.023, -0.049, 0.047, 0.05, 0.048, 0.5)
  })
  for (const s of [-1, 1]) {
    const ear = joint(head, s * 0.046, 0.057, -0.015)
    ears.push(ear)
    piece(ear, '산토끼 · 귀' + s, ({ loft }) => {
      loft(
        [
          [-0.016, 0.016, 0.004, 0.014],
          [0.027, 0.026, -0.004, 0.023],
          [0.074, 0.044, -0.012, 0.024],
          [0.124, 0.043, -0.026, 0.022],
          [0.16, 0.03, -0.035, 0.017],
          [0.185, 0.017, -0.04, 0.01],
          [0.194, 0.001, -0.041, 0.001],
        ],
        (z, j) => (j > 4 ? 0x8f5a35 : z > 0.22 ? 0xf5bd79 : 0xc38950),
      )
      loft(
        [
          [0.018, 0.002, 0.018, 0.001],
          [0.071, 0.031, 0.009, 0.006],
          [0.119, 0.032, -0.006, 0.006],
          [0.158, 0.021, -0.021, 0.006],
          [0.179, 0.002, -0.028, 0.002],
        ],
        (z, j, x) => (x * s < -0.4 ? 0xc67750 : 0xf19e72),
      )
    })
    for (const rear of [false, true]) {
      const leg = joint(body, s * (rear ? 0.112 : 0.073), 0.17, rear ? -0.117 : 0.105)
      legs.push(leg)
      piece(leg, '산토끼 · 발' + s + rear, ({ oval, loft, line }) => {
        if (rear) {
          oval(0xd59858, 0, -0.018, -0.004, 0.085, 0.12, 0.118, -0.32, 0, 18)
          oval(0xf1c98e, 0, -0.086, 0.028, 0.066, 0.062, 0.083, -0.46)
        } else {
          loft(
            [
              [-0.15, 0.03, 0.028, 0.03],
              [-0.12, 0.033, 0.02, 0.033],
              [-0.062, 0.039, 0.01, 0.046],
              [0.009, 0.05, 0.01, 0.063],
              [0.055, 0.045, 0.018, 0.047],
              [0.087, 0.001, 0.013, 0.001],
            ],
            (z, j) => (j < 2 ? 0xf4ce97 : sand),
          )
        }
        const toe = rear ? 0.113 : 0.073
        oval(cream, 0, -0.146, rear ? 0.024 : 0.044, rear ? 0.052 : 0.04, 0.027, rear ? 0.105 : 0.056)
        for (const k of [-1, 1])
          line(0xb6895d, 0.0012, [
            [k * 0.011, -0.161, toe + 0.015],
            [k * 0.012, -0.139, toe + 0.013],
            [k * 0.014, -0.127, toe - 0.005],
          ])
      })
    }
  }
}

function songbird(body, head, tail, wings, joint) {
  head.position.set(0, 0.271, 0.104)
  tail.position.set(0, 0.155, -0.102)
  piece(body, '산새 · 가슴과 뒷발', ({ loft, line, oval }) => {
    loft(
      [
        [0.067, 0.002, 0.005, 0.003],
        [0.077, 0.052, 0.012, 0.08],
        [0.108, 0.085, -0.006, 0.126],
        [0.147, 0.101, -0.007, 0.166],
        [0.192, 0.11, 0.013, 0.159],
        [0.231, 0.102, 0.03, 0.137],
        [0.259, 0.083, 0.052, 0.106],
        [0.281, 0.065, 0.067, 0.074],
        [0.3, 0.008, 0.079, 0.009],
      ],
      (z, j) => (j < 3 ? soot : z < 0.3 ? bark : coal),
      22,
    )
    for (const s of [-1, 1]) {
      const x = 0.045 * s
      oval(coal, x, 0.093, 0.009, 0.026, 0.033, 0.027, -0.26)
      line(0x45352c, 0.006, [
        [x, 0.085, 0.008],
        [x, 0.054, 0.026],
        [x, 0.014, 0.052],
      ])
      for (const dx of [-0.026, 0, 0.026])
        line(0x4b382d, 0.004, [
          [x, 0.014, 0.052],
          [x + dx * 0.65, 0.012, 0.083],
          [x + dx, 0.009, 0.099 - Math.abs(dx) * 0.3],
          [x + dx, 0.002, 0.105 - Math.abs(dx) * 0.3],
        ])
      line(0x4b382d, 0.004, [
        [x, 0.014, 0.052],
        [x + s * 0.013, 0.014, 0.032],
        [x + s * 0.017, 0.003, 0.021],
      ])
    }
  })
  piece(head, '산새 · 얼굴과 부리', ({ loft, oval, eye, line }) => {
    loft(
      [
        [-0.074, 0.006, 0.001, 0.007],
        [-0.056, 0.066, -0.009, 0.07],
        [-0.028, 0.079, -0.005, 0.077],
        [0.007, 0.083, -0.004, 0.084],
        [0.029, 0.076, -0.004, 0.08],
        [0.048, 0.063, -0.003, 0.064],
        [0.063, 0.041, -0.004, 0.046],
        [0.071, 0.002, -0.007, 0.002],
      ],
      (z, j) => (j <= 2 && z > 0.4 ? soot : j > 5 ? 0x443a35 : coal),
      22,
    )
    for (const s of [-1, 1]) {
      oval(0x403530, s * 0.056, -0.018, 0.025, 0.025, 0.022, 0.045, -0.26, s * 0.17)
      eye(s, 0.055, 0.015, 0.056, 0.0108, 0.84)
      line(black, 0.0018, [
        [s * 0.061, 0.016, 0.055],
        [s * 0.041, 0.008, 0.074],
        [s * 0.02, 0.003, 0.079],
      ])
    }
    loft(
      [
        [-0.013, 0.002, 0.082, 0.003],
        [-0.006, 0.016, 0.09, 0.026],
        [-0.004, 0.021, 0.097, 0.038],
        [-0.001, 0.022, 0.096, 0.038],
        [0.005, 0.018, 0.085, 0.029],
        [0.014, 0.006, 0.076, 0.009],
      ],
      (z, j) => (j <= 1 ? 0x69472e : j === 2 ? 0x211a18 : 0x986b47),
      14,
    )
    for (const s of [-1, 1]) oval(black, s * 0.011, 0.007, 0.093, 0.0024, 0.0014, 0.004)
  })
  piece(tail, '산새 · 꽁지깃', ({ oval }) => {
    for (let k = -2; k <= 2; k++)
      oval(
        k % 2 ? coal : bark,
        k * 0.016,
        -0.042 + Math.abs(k) * 0.003,
        -0.081,
        0.022,
        0.011,
        0.108 - Math.abs(k) * 0.01,
        -0.42,
        -k * 0.064,
      )
  })
  for (const s of [-1, 1]) {
    const wing = joint(body, s * 0.084, 0.229, 0.035)
    wings.push(wing)
    piece(wing, '산새 · 날개' + s, ({ oval }) => {
      oval(coal, s * 0.01, -0.044, -0.046, 0.034, 0.062, 0.118, -0.36)
      for (let k = 0; k < 5; k++)
        oval(
          k % 2 ? 0x4b403b : 0x433831,
          s * (0.026 + 0.003 * k),
          -0.093 + 0.012 * k,
          -0.114 + 0.012 * k,
          0.014,
          0.016,
          0.099 - k * 0.006,
          -0.34,
          -s * 0.19,
        )
      for (let row = 0; row < 2; row++)
        for (let k = 0; k < 4; k++) {
          const z = -0.069 + k * 0.022 + row * 0.009,
            y = -0.055 + row * 0.025 + k * 0.007
          oval(0x2c2726, s * 0.042, y - 0.004, z - 0.004, 0.01, 0.021, 0.041, -0.52, -s * 0.08)
          oval(row ? 0x51453f : 0x473b35, s * 0.044, y, z, 0.011, 0.02, 0.042, -0.52, -s * 0.08)
        }
    })
  }
}

export function createMeadow(bird, root, body, head, tail, ears, legs, wings, joint) {
  root.name = bird ? '산새' : '산토끼'
  if (bird) songbird(body, head, tail, wings, joint)
  else hare(body, head, tail, ears, legs, joint)
}
