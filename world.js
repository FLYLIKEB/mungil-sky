import * as THREE from 'three'

// All scenery is generated locally. A seeded stream keeps landmarks stable on retries.
export function createWorld(scene, islands) {
  let seed = 8220
  const rand = () => (seed = (Math.imul(1664525, seed) + 1013904223) >>> 0) / 4294967296
  const pick = (a) => a[Math.floor(rand() * a.length)]
  const { sin, cos, PI } = Math,
    tau = PI * 2
  const sky = new THREE.Mesh(
    new THREE.SphereGeometry(700, 40, 24),
    new THREE.ShaderMaterial({
      side: THREE.BackSide,
      depthWrite: false,
      fog: false,
      vertexShader: `varying vec3 ray;
      void main(){ray=position; gl_Position=projectionMatrix*viewMatrix*vec4(position+cameraPosition,1.);gl_Position.z=gl_Position.w;}`,
      fragmentShader: `varying vec3 ray;
      void main(){
        vec3 d=normalize(ray);
        vec3 c=mix(vec3(.92,.92,.73),vec3(.34,.78,.91),smoothstep(-.17,.14,d.y));
        c=mix(c,vec3(.039,.34,.71),smoothstep(.04,.65,d.y));
        c=mix(c,vec3(.42,.76,.85),smoothstep(.18,.76,-d.y));
        float s=distance(d,normalize(vec3(-.57,.37,-1.)));
        c+=vec3(.65,.43,.18)*exp(-s*6.);
        c=mix(c,vec3(1.,1.,.89),1.-smoothstep(.055,.058,s));
        gl_FragColor=vec4(c,1.);
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
      }`,
    }),
  )
  sky.frustumCulled = false
  sky.renderOrder = -100
  scene.add(sky)

  // Bake small details into a few vertex-coloured meshes, including the pine needles.
  const colors = new Map()
  let positions = [],
    rgb = []
  function tri(a, b, c, col) {
    if (!colors.has(col)) colors.set(col, new THREE.Color(col))
    const { r, g, b: blue } = colors.get(col)
    positions.push(...a, ...b, ...c)
    rgb.push(r, g, blue, r, g, blue, r, g, blue)
  }
  function bake(mat) {
    const geo = new THREE.BufferGeometry()
    geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3))
    geo.setAttribute('color', new THREE.Float32BufferAttribute(rgb, 3))
    geo.computeVertexNormals()
    const mesh = new THREE.Mesh(geo, mat)
    scene.add(mesh)
    positions = []
    rgb = []
    return mesh
  }
  const land = new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide })
  const cloudMat = new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.DoubleSide })
  function connect(a, b, palette) {
    for (let i = 0; i < a.length; i++) {
      const j = (i + 1) % a.length,
        col = pick(palette)
      tri(a[i], a[j], b[i], col)
      tri(b[i], a[j], b[j], col)
    }
  }
  function loop(x, y, z, rx, rz, n, rough = 0, phase = 0) {
    return Array.from({ length: n }, (_, i) => {
      const a = (i * tau) / n + phase,
        r = 1 + rough * (rand() - 0.5)
      return [x + cos(a) * rx * r, y, z + sin(a) * rz * r]
    })
  }
  function mound(x, y, z, w, h, d, col, n = 7, rough = 0.25, bottom = col) {
    const rim = loop(x, y, z, w, d, n, rough)
    const hat = loop(x, y + h * 0.65, z, w * 0.69, d * 0.69, n, rough)
    connect(hat, rim, [col])
    for (let i = 0; i < n; i++) {
      const j = (i + 1) % n
      tri(hat[j], hat[i], [x, y + h, z], col)
      tri(rim[i], rim[j], [x, y - h * 0.58, z], bottom)
    }
  }
  function pole(a, b, r, s, col, n = 6) {
    const dir = new THREE.Vector3(...b).sub(new THREE.Vector3(...a)).normalize()
    const u = new THREE.Vector3(0, 0, 1)
    if (Math.abs(dir.z) > 0.95) u.set(1, 0, 0)
    u.cross(dir).normalize()
    const v = dir.clone().cross(u)
    function ring(p, r) {
      return Array.from({ length: n }, (_, i) => {
        const a = (tau * i) / n + PI / 4
        return new THREE.Vector3(...p)
          .addScaledVector(u, r * cos(a))
          .addScaledVector(v, r * sin(a))
          .toArray()
      })
    }
    connect(ring(a, r), ring(b, s), [col])
  }
  function pine(x, y, z, s, dir) {
    const p = (a, b, c) => [x + dir * a * s, y + b * s, z + c * s]
    const trunk = [
      p(0, -0.12, 0),
      p(0.13, 0.91, 0),
      p(0.68, 1.62, 0.05),
      p(0.52, 2.22, 0),
      p(0.89, 2.86, 0.12),
    ]
    for (let i = 0; i < 4; i++)
      pole(trunk[i], trunk[i + 1], (0.17 - i * 0.033) * s, (0.14 - i * 0.033) * s, 0x563d34)
    for (const [i, a, b, c, w] of [
      [1, -0.73, 1.56, 0.11, 0.89],
      [2, 1.67, 1.97, 0.12, 1.08],
      [2, 0.09, 2.25, -0.52, 0.91],
      [3, 0.09, 2.57, 0.38, 0.65],
      [3, 0.94, 2.9, 0.1, 0.98],
    ]) {
      const tip = p(a, b, c)
      pole(trunk[i], tip, 0.088 * s, 0.035 * s, 0x543631)
      mound(...tip, w * s, 0.41 * s, w * 0.77 * s, 0x21635a, 8, 0.44, 0x174b4c)
      mound(
        ...p(a + 0.12, b + 0.19, c),
        w * s * 0.84,
        0.37 * s,
        w * 0.67 * s,
        pick([0x428650, 0x55964c, 0x6ea74b]),
        7,
        0.35,
      )
    }
  }
  function rock(x, y, z, r, near) {
    const n = near ? 34 : 13
    let prev = loop(x, y, z, r, r, n)
    for (let i = 0; i < n; i++) tri(prev[(i + 1) % n], prev[i], [x, y, z], near ? 0x98c452 : 0x74ab72)
    /** @type {[number,number,number,number[]][]} */
    const layers = [
      [0.045, 1.008, 0.04, [0x82ac49, 0x709b3f, 0xa3be54]],
      [0.117, 0.99, 0.08, [0x597d46, 0x5c823d, 0x4f7049]],
      [0.245, 0.96, 0.14, [0x9c8964, 0x766a55, 0x887958]],
      [0.62, 0.8, 0.25, [0x625b55, 0x696661, 0x746856, 0x877962]],
      [1, 0.51, 0.39, [0x475058, 0x53585b, 0x60605c]],
      [1.42, 0.18, 0.58, [0x364854, 0x495561, 0x515960]],
      [1.58, 0, 0, [0x3f515a]],
    ]
    for (const [level, width, rough, palette] of layers) {
      const next = loop(x + level * r * 0.08, y - r * level, z, width * r, width * r, n, rough)
      for (const p of next) p[1] += r * level * (rand() - 0.5) * 0.27
      connect(prev, next, palette)
      prev = next
    }
    for (let i = 0; i < (near ? 17 : 5); i++) {
      const a = rand() * tau,
        w = r * (0.045 + rand() * 0.12)
      mound(
        x + cos(a) * r * 0.81,
        y - r * (0.33 + rand() * 0.34),
        z + sin(a) * r * 0.81,
        w,
        w * (1.2 + rand() * 2.8),
        w,
        0x636460,
        5,
      )
    }
  }
  const wind = { value: 0 }
  const grass = land.clone()
  grass.emissive.setHex(0x486021)
  grass.onBeforeCompile = (shader) => {
    shader.uniforms.uWind = wind
    shader.vertexShader =
      'uniform float uWind; attribute float tip;\n' +
      shader.vertexShader.replace(
        '#include <begin_vertex>',
        `
      #include <begin_vertex>
      float breeze=sin(position.x*1.2+position.z*.59-uWind*2.7);
      transformed.x+=tip*(.24+.26*breeze+.11*sin(position.z*3.2-uWind*4.2));
      transformed.y-=tip*.065*abs(breeze);`,
      )
  }
  function blades({ x, y, z, r }) {
    const tips = []
    for (let i = 0; i < r * r * 16; i++) {
      const a = tau * rand(),
        d = Math.sqrt(rand()) * (r - 0.38)
      const X = x + d * cos(a),
        Z = z + d * sin(a)
      const wave = sin(X * 0.98 + cos(Z * 1.2)) + cos(Z * 1.24 + sin(X))
      const h = (0.16 + 0.13 * rand() + wave * 0.045) * (d < r * 0.39 ? 0.44 : 1)
      for (let j = 0; j < 3; j++) {
        const A = rand() * PI,
          dx = 0.038 * cos(A),
          dz = 0.038 * sin(A)
        const xx = X + rand() * 0.22,
          zz = Z + rand() * 0.22,
          height = h * (0.7 + 0.5 * rand())
        tri(
          [xx + dx, y, zz + dz],
          [xx - dx, y, zz - dz],
          [xx + 0.04, y + height, zz + 0.025],
          pick(wave > 0.6 ? [0xcbdc64, 0xdde781, 0xbad858] : [0x8cbd43, 0xa2c94c, 0x96bc4a]),
        )
        tips.push(0, 0, height)
      }
    }
    const mesh = bake(grass)
    mesh.geometry.setAttribute('tip', new THREE.Float32BufferAttribute(tips, 1))
    mesh.receiveShadow = true
  }
  function meadow({ x, y, z, r }) {
    for (let i = 0; i < r * r * 2.5; i++) {
      const a = tau * rand(),
        dist = Math.sqrt(rand()) * r * 0.97
      const X = x + cos(a) * dist,
        Z = z + sin(a) * dist
      const patch = sin(X * 1.12 + sin(Z)) + 0.66 * cos(Z * 1.72)
      if (patch < -0.47) continue
      const tone = patch > 0.68 ? 0xb3cf56 : 0x87b949
      const w = 0.26 + rand() * 0.68
      tri([X - w, y + 0.009, Z], [X + w, y + 0.009, Z - 0.14], [X + 0.16, y + 0.009, Z - 0.33], tone)
      if (dist > r * 0.31 && patch > 0.14 && rand() < 0.38) {
        const c = pick([0xfff8d2, 0xffcf45, 0xff8059, 0xfff9e8])
        for (let j = 0; j < 3; j++) {
          const xx = X + rand() * 0.49,
            zz = Z + rand() * 0.4,
            hh = 0.18 + rand() * 0.22
          tri([xx - 0.025, y, zz], [xx + 0.025, y, zz], [xx + 0.07, y + hh, zz], 0x518343)
          mound(xx + 0.07, y + hh, zz, 0.077, 0.062, 0.079, c, 4)
        }
      }
    }
  }
  function garden({ x, y, z, r }, islandIndex) {
    // Irregular azalea beds grow away from the landing line and the two spillways.
    for (let i = 0; i < 13; i++) {
      const a = (tau * i) / 13 + 0.1 * sin(i * 3 + islandIndex)
      if (Math.abs(cos(a)) < 0.43 || Math.abs(sin(a)) < 0.18) continue
      const d = r * (0.76 + rand() * 0.12),
        X = x + d * cos(a),
        Z = z + d * sin(a)
      const blossom = (i + islandIndex) % 3 === 0
      for (let j = 0; j < 6; j++) {
        const w = 0.27 + rand() * 0.42,
          xx = X + rand() * 1.44 - 0.72,
          zz = Z + rand() * 0.92 - 0.46
        mound(xx, y + 0.12, zz, w, w * 0.74, w * 0.74, pick([0x689a3f, 0x478546, 0x6da74a]), 6)
        if (blossom)
          for (let k = 0; k < 5; k++) {
            mound(
              xx + rand() * w - w / 2,
              y + 0.12 + w * 0.61,
              zz + rand() * w - w / 2,
              0.135,
              0.089,
              0.13,
              pick([0xff8792, 0xe95871, 0xffaf9c]),
              5,
            )
          }
      }
    }
    for (let i = 0; i < 19; i++) {
      const a = (i * tau) / 19,
        length = 2 + Math.floor(rand() * 7)
      for (let j = 0; j < length; j++) {
        const u = a + sin(j * 0.9) * 0.012,
          d = r * (1.015 - 0.007 * j)
        const w = (1 - j / length) * 0.34 + 0.105
        mound(
          x + cos(u) * d,
          y - 0.17 - j * 0.22,
          z + sin(u) * d,
          w,
          w * 0.79,
          w,
          pick([0x50863a, 0x658f41, 0x7b9e44]),
          5,
        )
      }
    }
  }
  function pavilion(x, y, z) {
    const post = (a, b, h, k, r, c) => pole([x + a, y + h, z + b], [x + a, y + k, z + b], r, r, c, 8)
    for (const a of [-1.9, 1.9])
      for (const b of [-1.9, 1.9]) {
        post(a, b, 0, 0.39, 0.36, 0xb0aa95)
        post(a, b, 0.39, 3.19, 0.2, 0xab4030)
        post(a, b, 2.72, 2.86, 0.24, 0xffbf56)
        post(a, b, 2.86, 3.23, 0.34, 0x258376)
      }
    for (let i = 0; i < 4; i++) {
      const corner = (j, h) => [
        x + Math.sign(cos((j * PI) / 2 + 0.785)) * 2.22,
        y + h,
        z + Math.sign(sin((j * PI) / 2 + 0.785)) * 2.22,
      ]
      pole(corner(i, 3.21), corner(i + 1, 3.21), 0.29, 0.29, 0x176258, 4)
      pole(corner(i, 3.43), corner(i + 1, 3.43), 0.14, 0.14, 0xc95631, 4)
    }
    const roof = (w, h, lift) =>
      Array.from({ length: 40 }, (_, i) => {
        const a = (PI * 0.5 * i) / 10 + 0.785398,
          m = Math.max(Math.abs(cos(a)), Math.abs(sin(a)))
        return [
          x + (w * cos(a)) / m,
          y + h + lift * Math.pow(Math.abs((i % 10) - 5) / 5, 3),
          z + (w * sin(a)) / m,
        ]
      })
    let prev = roof(3.12, 3.32, 0.62)
    for (const [w, h, lift, col] of [
      [3.16, 3.46, 0.62, 0xd48a47],
      [3.12, 3.59, 0.62, 0x253848],
      [1.8, 3.93, 0.27, 0x344c57],
      [0.36, 5.04, 0.02, 0x253948],
      [0, 5.25, 0, 0x243443],
    ]) {
      const next = roof(w, h, lift)
      connect(next, prev, [col])
      for (let i = 0; i < 40; i += 10) pole(prev[i], next[i], 0.095, 0.095, 0x536876)
      prev = next
    }
    mound(x, y + 5.37, z, 0.19, 0.39, 0.19, 0xe3a34d)
  }
  islands.forEach((island, i) => {
    const { x, y, z, r } = island
    rock(x, y, z, r, true)
    meadow(island)
    garden(island, i)
    for (const side of [-1, 1]) {
      const X = x + side * r * (0.69 + 0.06 * sin(i)),
        Z = z + side * r * 0.32 * (i % 2 ? -1 : 1)
      pine(X, y, Z, Math.min(1.68, r * 0.15) * (1 + rand() * 0.28), side)
      for (let j = 0; j < 6; j++) {
        const w = 0.25 + rand() * 0.67
        mound(
          X + rand() * 1.8 - 0.9,
          y + 0.1,
          Z + rand() * 1.85 - 0.92,
          w,
          w * 0.78,
          w * 0.74,
          pick([0x788076, 0x91937c, 0x6e7969]),
        )
      }
    }
    if (i === islands.length - 1) pavilion(x, y, z - r * 0.59)
    const mesh = bake(land)
    mesh.receiveShadow = mesh.castShadow = true
    blades(island)
  })
  for (let i = 0; i < 34; i++) {
    const x = (i % 2 ? 1 : -1) * (32 + rand() * 98),
      z = 75 - rand() * 310
    const y = -16 + rand() * 56,
      r = 3 + rand() * 11
    rock(x, y, z, r, false)
    if (i % 3 !== 0) pine(x, y, z, 0.68 + rand() * 1.25, i % 2 ? 1 : -1)
    if (i % 8 === 0) bake(land)
  }
  rock(-21, 26, 44, 9, false)
  pine(-21, 26, 44, 2, 1)
  pavilion(24, 32, 62)
  rock(24, 32, 62, 12, false)
  bake(land)

  // Two overlapping ridgelines surround the route without blocking the flight corridor.
  for (let layer = 0; layer < 2; layer++) {
    const n = layer ? 65 : 48
    for (let i = 0; i < n; i++) {
      const a = (tau * (i + rand() * 0.44)) / n,
        d = 93 + layer * 48 + rand() * 23
      const x = d * cos(a),
        z = (d + 66) * sin(a) - 70,
        w = 13 + rand() * 26
      const h = 22 + layer * 18 + rand() * 30 + 8 * sin(a * 7)
      const palette = layer ? [0x638aa3, 0x6d9cb5, 0x7296aa] : [0x4e8187, 0x649091, 0x52868d]
      let prev = loop(x, -18, z, w, w * 0.81, 9, 0.64)
      for (const [k, radius] of [
        [0.42, 0.73],
        [0.8, 0.38],
        [0.96, 0.16],
        [1, 0],
      ]) {
        const next = loop(x + w * k * 0.24, -18 + h * k, z, w * radius, w * radius * 0.79, 9, 0.85)
        for (const p of next) p[1] -= rand() * radius * 10
        connect(next, prev, palette)
        prev = next
      }
    }
    bake(land)
  }
  const clouds = []
  for (let layer = 0; layer < 2; layer++) {
    for (let i = 0; i < 36; i++) {
      const x = (rand() - 0.5) * 320,
        z = rand() * 380 - 260
      const y = layer === 0 ? -11 + rand() * 6 : 47 + rand() * 24
      if (layer && Math.abs(x) < 42 && z < 32 && z > -189) continue
      const w = 7 + rand() * 19
      for (let j = 0; j < 6; j++) {
        const size = w * (0.18 + rand() * 0.35)
        mound(
          x + (rand() - 0.5) * w * 1.6,
          y + rand() * 1.6,
          z + rand() * w * 0.34,
          size * 1.55,
          size * (layer ? 0.81 : 0.49),
          size,
          layer === 1 ? 0xfffcf1 : 0xe8f6f6,
          8,
          0.18,
          0xc1e3ee,
        )
      }
    }
    clouds.push(bake(cloudMat))
  }
  return function updateWorld(t) {
    wind.value = t
    clouds.forEach((mesh, i) => {
      mesh.position.x = sin(t * 0.026 + i) * 7
    })
  }
}
