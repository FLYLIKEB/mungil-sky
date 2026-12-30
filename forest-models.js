import * as T from 'three'

// Curves run from the rump towards the nose, with +Z forward. A cross-section
// stores its axial position, centre height, half width and half height.
const sides = [-1, 1]
const { sin, cos, PI, sqrt } = Math
const tau = 2 * PI
function profile(rows) {
  const axis = new T.CatmullRomCurve3(rows.map(([z, y, w]) => new T.Vector3(z, y, w)))
  const depth = new T.CatmullRomCurve3(rows.map(([z, , , h]) => new T.Vector3(z, h, 0)))
  return (u, angle, raise = 0) => {
    const p = axis.getPoint(u)
    return [sin(angle) * (p.z + raise), p.y + cos(angle) * (depth.getPoint(u).y + raise), p.x]
  }
}

// Tapered curved locks, claws and tusks. The two cross radii can differ so
// the swept coat sits against the body without looking like a row of spikes.
function lock(surface, color, a, b, c, width, thickness = width) {
  const path = new T.QuadraticBezierCurve3(new T.Vector3(...a), new T.Vector3(...b), new T.Vector3(...c))
  const along = path.getTangent(0.5)
  const across = new T.Vector3(1, 0, 0)
  if (Math.abs(along.x) > 0.88) across.set(0, 0, 1)
  across.cross(along).normalize()
  const flat = along.clone().cross(across)
  surface(color, 6, 7, (u, v) => {
    const r = (1 - u * u) * (0.79 + 0.24 * sin(PI * u))
    return path
      .getPoint(u)
      .addScaledVector(flat, width * r * cos(tau * v))
      .addScaledVector(across, thickness * r * sin(tau * v))
      .toArray()
  })
}

export function forestModel(type, group, sculpt) {
  const bear = type === '반달가슴곰'
  const root = new T.Group()
  const h = bear ? 1.1 : 0.84,
    length = bear ? 1.03 : 0.9
  const trunk = group(root, 'trunk', 0, 0.811 * h, 0)
  const coat = bear ? 0x4b403a : 0x9c734c
  const shade = bear ? 0x403633 : 0x79583c
  const ridge = bear ? 0x57473a : 0xb18758
  const light = bear ? 0x65503e : 0xc29660
  const deep = bear ? 0x302924 : 0x5f412a
  const skin = profile(
    bear
      ? [
          [-0.94, -0.008, 0, 0],
          [-0.88, -0.006, 0.252, 0.236],
          [-0.72, -0.014, 0.415, 0.376],
          [-0.51, -0.028, 0.468, 0.428],
          [-0.24, -0.037, 0.453, 0.434],
          [0.03, -0.015, 0.447, 0.426],
          [0.27, -0.002, 0.476, 0.466],
          [0.48, 0.047, 0.489, 0.491],
          [0.67, 0.096, 0.444, 0.462],
          [0.809, 0.106, 0.342, 0.375],
          [0.915, 0.11, 0.147, 0.244],
          [0.946, 0.114, 0.009, 0.016],
        ]
      : [
          [-0.86, -0.006, 0, 0],
          [-0.78, -0.017, 0.255, 0.258],
          [-0.58, -0.013, 0.361, 0.347],
          [-0.37, -0.019, 0.367, 0.37],
          [-0.08, 0.006, 0.382, 0.404],
          [0.159, 0.045, 0.402, 0.452],
          [0.35, 0.058, 0.413, 0.496],
          [0.52, 0.064, 0.4, 0.472],
          [0.695, 0.049, 0.321, 0.396],
          [0.833, 0.026, 0.243, 0.289],
          [0.956, 0.021, 0.026, 0.05],
        ],
  )
  sculpt(trunk, (oval, taper, surface) => {
    surface(coat, 48, 32, (u, v) => skin(u, (v - 0.5) * tau))
    // Shoulder cap and interlocking tufts are rooted in the same contour.
    for (const side of sides) {
      // Brush-shaped guard hairs lie flush with the curved flank.
      for (let i = 0; i < 47; i++) {
        const u = 0.205 + ((i * 0.618) % 1) * 0.63,
          a = 0.92 + 0.67 * sin(i * 91.327 + 0.72)
        const tint = bear ? [0x50443c, 0x483b35, 0x54453c] : [0xa4794e, 0x906945, 0xab8050]
        surface(tint[i % 3], 5, 2, (v, w) =>
          skin(u - v * 0.058, side * (a + v * 0.125 + (w - 0.5) * 0.127 * sin(PI * v)), 0.004),
        )
      }
      for (let i = 0; i < 11; i++) {
        const u = 0.31 + i * 0.047
        const angle = side * (0.49 + 0.145 * sin(i * 2.95))
        const [x, y, z] = skin(u, angle, -0.018)
        lock(
          surface,
          i % 3 ? coat : ridge,
          [x, y, z],
          [x + side * 0.048, y - 0.031, z - 0.09],
          [x + side * 0.062, y - 0.098, z - 0.176],
          0.048,
          0.031,
        )
      }
      for (let i = 0; i < 7; i++) {
        const [x, y, z] = skin(0.36 + i * 0.061, side * (2.63 + 0.2 * sin(i)), -0.014)
        lock(
          surface,
          shade,
          [x, y, z],
          [x, y - 0.043, z - 0.041],
          [x, y - 0.06, z - 0.092],
          0.035,
          0.021,
        )
      }
    }
    if (bear) {
      // Crescent follows the front of the breast and wraps towards the shoulders.
      oval(coat, 0, 0.072, 0.665, 0.416, 0.42, 0.359)
      for (const s of sides) {
        surface(0xffe4ac, 42, 7, (u, v) => {
          const x = 0.321 * u
          const fringe = 0.009 * sin(66 * u) + 0.006 * sin(115 * u)
          const y = -0.243 + 0.315 * u + 0.117 * (1 - u ** 2.7) * v + fringe * (2 * v - 1)
          const z =
            0.665 + 0.359 * sqrt(Math.max(0.001, 1 - (x / 0.416) ** 2 - ((y - 0.072) / 0.42) ** 2))
          return [s * x, y, z + 0.007]
        })
        for (let i = 0; i < 6; i++) {
          const k = i / 6,
            x = s * (0.186 + 0.12 * k),
            y = 0.23 - 0.34 * k
          lock(
            surface,
            shade,
            [x, y, 0.829],
            [x + 0.027 * s, y - 0.06, 0.903],
            [x - 0.04 * s, y - 0.123, 0.934],
            0.053,
            0.03,
          )
        }
      }
    } else {
      // Dark bristle ridge, with individual swept tips under the sunlit fringe.
      surface(0x745033, 38, 10, (u, v) =>
        skin(0.265 + 0.616 * u, (v - 0.5) * 0.78 * sin(PI * u) ** 0.54, 0.006),
      )
      for (let i = 0; i < 19; i++) {
        const u = 0.323 + i * 0.03
        const [x, y, z] = skin(u, 0.11 * sin(i * 2.5), -0.026)
        const crest = 0.053 + 0.088 * sin((PI * i) / 19) + 0.018 * sin(i * 3.8)
        lock(
          surface,
          i % 4 === 2 ? ridge : 0x855f3c,
          [x, y, z],
          [x, y + crest * 0.68, z - 0.076],
          [x + 0.056 * sin(i), y + crest * 0.91, z - 0.199],
          0.107,
          0.046,
        )
      }
    }
  })

  const head = group(trunk, 'head', 0, bear ? 0.29 : 0.093, 0.878 * length)
  const eyes = group(head, 'eyes', 0, bear ? 0.048 : 0.037, 0)
  const jaw = group(head, 'jaw', 0, bear ? -0.102 : -0.116, 0.118)
  const skull = profile(
    bear
      ? [
          [-0.305, 0.007, 0.02, 0.014],
          [-0.222, 0.012, 0.24, 0.237],
          [-0.049, 0.019, 0.319, 0.285],
          [0.092, 0.012, 0.293, 0.253],
          [0.187, 0.008, 0.231, 0.193],
          [0.254, -0.022, 0.147, 0.131],
          [0.283, -0.028, 0.05, 0.087],
        ]
      : [
          [-0.318, 0.011, 0.037, 0.044],
          [-0.201, 0.057, 0.246, 0.279],
          [-0.049, 0.037, 0.315, 0.276],
          [0.098, 0.018, 0.298, 0.25],
          [0.212, -0.005, 0.228, 0.196],
          [0.333, -0.048, 0.155, 0.129],
          [0.443, -0.085, 0.121, 0.092],
          [0.523, -0.094, 0.098, 0.076],
        ],
  )
  const cheek = bear ? 0.124 : 0.157
  const eyeZ = bear ? 0.246 : 0.282
  sculpt(head, (oval, taper, surface) => {
    surface(coat, 34, 28, (u, v) => skull(u, (v - 0.5) * tau))
    for (const s of sides) {
      if (bear) {
        // Rounded cups with a thick upper rim and recessed dark centres.
        oval(0x4b3b30, s * 0.223, 0.215, -0.045, 0.109, 0.119, 0.071, -s * 0.22)
        oval(0x2c2421, s * 0.227, 0.22, 0.002, 0.077, 0.089, 0.033, -s * 0.22)
        oval(0x211b1a, s * 0.223, 0.216, 0.019, 0.05, 0.06, 0.024, -s * 0.22)
        oval(coat, s * 0.195, 0.166, 0.042, 0.074, 0.044, 0.044, s * 0.36)
      } else {
        for (const inset of [false, true]) {
          surface(inset ? 0x513824 : 0x835d39, 13, 12, (u, v) => {
            const span = (inset ? 0.075 : 0.106) * (1 - u ** 1.48) * (0.73 + 0.32 * sin(u * PI))
            const a = tau * v
            return [
              s * (0.174 + 0.101 * u) + span * cos(a),
              0.167 + 0.271 * u + (inset ? 0.021 - 0.061 * u : 0),
              -0.017 - 0.05 * u + span * 0.56 * sin(a) + (inset ? 0.035 : 0),
            ]
          })
        }
        lock(
          surface,
          light,
          [s * 0.067, 0.2, 0.133],
          [s * 0.037, 0.296, 0.022],
          [s * 0.052, 0.325, -0.147],
          0.047,
          0.033,
        )
      }
      // Ruff radiates out from the cheekbone, below the eye line.
      for (let i = 0; i < 9; i++) {
        const k = i / 8
        const x = (bear ? 0.205 : 0.204) - 0.056 * k
        const y = 0.089 - k * 0.206
        const mx = x + (bear ? 0.103 : 0.143) - 0.042 * k
        lock(
          surface,
          [coat, ridge, coat, shade][i % 4],
          [s * x, y, 0.122],
          [s * mx, y - 0.031, 0.107],
          [s * (mx + 0.022), y - 0.078 - 0.084 * k, 0.035 - 0.057 * k],
          0.072,
          0.046,
        )
      }
      // Narrow brows, lighter inside corner. Keep the pupils clear during blinks.
      lock(
        surface,
        shade,
        [s * (cheek - 0.046), eyes.position.y + (bear ? 0.035 : 0.019), eyeZ + 0.002],
        [s * (cheek + 0.008), eyes.position.y + 0.052, eyeZ + 0.008],
        [s * (cheek + 0.088), eyes.position.y + (bear ? 0.014 : 0.048), eyeZ - 0.081],
        0.019,
        0.018,
      )
      lock(
        surface,
        ridge,
        [s * (cheek - 0.055), eyes.position.y + (bear ? 0.065 : 0.047), eyeZ - 0.015],
        [s * cheek, eyes.position.y + 0.078, eyeZ - 0.018],
        [s * (cheek + 0.091), eyes.position.y + (bear ? 0.051 : 0.097), eyeZ - 0.112],
        0.028,
        0.019,
      )
    }
    if (bear) {
      const bridge = profile([
        [0.175, -0.049, 0.097, 0.115],
        [0.238, -0.044, 0.128, 0.124],
        [0.314, -0.07, 0.119, 0.101],
        [0.378, -0.079, 0.096, 0.073],
        [0.401, -0.079, 0.049, 0.035],
      ])
      surface(0xc29c6a, 19, 20, (u, v) => bridge(u, tau * v))
      oval(0x312826, 0, -0.035, 0.383, 0.069, 0.049, 0.038)
      for (const s of sides) oval(0x191619, s * 0.029, -0.04, 0.412, 0.018, 0.014, 0.009, s * 0.29)
      oval(0x8a7766, -0.009, -0.005, 0.409, 0.025, 0.006, 0.004)
      taper(0x443129, [0, -0.059, 0.402], [0, -0.115, 0.394], 0.0045, 0.004)
    } else {
      // Upturned leathery disc and the two distinct sockets of the snout.
      oval(0x795439, 0, -0.091, 0.506, 0.121, 0.092, 0.055, 0, -0.21)
      oval(0x684b37, 0, -0.092, 0.536, 0.111, 0.078, 0.027, 0, -0.21)
      for (const s of sides) {
        oval(0x36271e, s * 0.049, -0.093, 0.559, 0.024, 0.031, 0.008, -s * 0.42, -0.21)
        lock(
          surface,
          0xffe4b0,
          [s * 0.126, -0.13, 0.321],
          [s * 0.233, -0.139, 0.389],
          [s * 0.179, 0.014, 0.411],
          0.044,
          0.038,
        )
        lock(
          surface,
          0xb49264,
          [s * 0.123, -0.145, 0.321],
          [s * 0.189, -0.153, 0.354],
          [s * 0.209, -0.074, 0.386],
          0.016,
          0.017,
        )
      }
    }
  })
  sculpt(eyes, (oval) => {
    for (const s of sides) {
      const x = s * cheek
      oval(0x30221d, x, 0, eyeZ, 0.039, 0.025, 0.021, s * 0.19)
      oval(0x9b6b38, x, -0.001, eyeZ + 0.012, 0.023, 0.021, 0.013)
      oval(0x22191a, x, -0.001, eyeZ + 0.021, 0.016, 0.017, 0.008)
      oval(0xffedca, x - 0.006, 0.007, eyeZ + 0.029, 0.006, 0.006, 0.003)
    }
  })
  sculpt(jaw, (oval, taper) => {
    const tint = bear ? 0xa98760 : 0x805838
    oval(tint, 0, -0.042, bear ? 0.166 : 0.224, 0.109, 0.053, bear ? 0.114 : 0.162)
    for (const s of sides) {
      const front = bear ? 0.274 : 0.379
      taper(0x37231d, [0, -0.014, front], [s * 0.092, -0.027, front - 0.052], 0.005, 0.008)
      taper(
        0x37231d,
        [s * 0.092, -0.027, front - 0.052],
        [s * (bear ? 0.128 : 0.149), -0.009, bear ? 0.13 : 0.175],
        0.008,
        0.004,
      )
    }
  })

  // Joint spacing and names match the existing two-link gait solver.
  for (const s of sides)
    for (const front of [true, false]) {
      const hip = group(
        root,
        (front ? 'fore' : 'hind') + s,
        s * (bear ? 0.295 : 0.233),
        0.811 * h,
        (front ? 0.494 : -0.536) * length,
      )
      const knee = group(hip, 'knee', 0, -0.413 * h, 0)
      const paw = group(knee, 'paw', 0, -0.445 * h, 0)
      const girth = bear ? (front ? 0.203 : 0.219) : front ? 0.142 : 0.184
      const ankle = bear ? 0.149 : 0.078
      sculpt(hip, (oval, taper, surface) => {
        oval(coat, 0, -0.057, 0, girth, 0.343 * h, girth * 1.22)
        surface(coat, 15, 16, (u, v) => {
          const r = girth * (0.955 - 0.27 * u + 0.103 * sin(PI * u))
          return [sin(tau * v) * r, -0.414 * u * h, cos(tau * v) * r * 1.08]
        })
        for (let i = 0; i < 5; i++) {
          const z = (i - 2) * girth * 0.32
          const x = s * girth * sqrt(1 - (z / (girth * 1.25)) ** 2)
          lock(
            surface,
            i % 2 ? coat : shade,
            [x * 0.84, -0.086, z],
            [x * 0.927, -0.174, z - 0.012],
            [x * 1.061, -0.265 - 0.024 * cos(i * 3), z - 0.031],
            0.028,
            0.032,
          )
        }
      })
      sculpt(knee, (oval, taper, surface) => {
        oval(shade, 0, 0, 0, girth * 0.71, 0.113 * h, girth * 0.77)
        oval(shade, 0, -0.358 * h, 0, ankle * .97, .092 * h, ankle)
        surface(shade, 18, 16, (u, v) => {
          const r = T.MathUtils.lerp(girth * 0.714, ankle, u) - 0.012 * sin(u * PI)
          return [r * sin(tau * v), -0.422 * h * u, r * cos(tau * v) - 0.022 * sin(u * PI)]
        })
      })
      sculpt(paw, (oval, taper, surface) => {
        oval(deep, 0, 0.077, 0.028, ankle * 1.1, 0.083, bear ? 0.166 : 0.095)
        if (bear) {
          for (let i = 0; i < 4; i++) {
            const x = (i - 1.5) * 0.068,
              z = 0.151 - 0.019 * Math.abs(i - 1.5)
            oval(0x3a302b, x, 0.057, z, 0.042, 0.051, 0.068)
            lock(
              surface,
              0xc3a37b,
              [x, 0.071, z + 0.038],
              [x, 0.076, z + 0.097],
              [x, 0.009, z + 0.108],
              0.018,
              0.015,
            )
          }
        } else
          for (const toe of sides)
            oval(0x48342a, toe * 0.038, 0.037, 0.097, 0.044, 0.051, 0.075, -toe * 0.08, 0.23)
      })
    }
  let tail = trunk
  for (let n = 0; n < (bear ? 1 : 6); n++) {
    // Rest angles counter the shared rig's domestic-pig curl. Keep every
    // animated bone and its yaw free for the existing attack and walk poses.
    if (n) {
      tail = group(tail, 'tailRest' + n, 0, 0, -0.069)
      tail.rotation.x = n === 1 ? -1.54 : -0.95
    }
    tail = group(tail, 'tail' + n, 0, n ? 0 : 0.081, n ? 0 : bear ? -0.877 : -0.789)
    sculpt(tail, (oval, taper) => {
      if (bear) oval(coat, 0, 0, -0.027, 0.067, 0.12, 0.046)
      else {
        const r = n < 3 ? 0.022 : n === 5 ? 0.032 : 0.045
        taper(shade, [0, 0, 0], [0, 0, -0.073], r, n === 5 ? 0.004 : r)
        oval(shade, 0, 0, 0, r, r, r)
      }
    })
  }
  return root
}
