import { finish, contact, markSurfaces } from './surfaces.js'
import { grassMaterial, tuft } from './meadow.js'
import { clearCrowns, lobe, shadeLobes } from './grove.js'
import { places } from './journey.js'
import { gap, routes } from './terrain.js'
import { streams, bank } from './environment.js'
import * as THREE from 'three'

// One orbit drives the visible sun, glitter path and the hero's shadow.
export function solarOffset(hour, out) {
  const phase = (Math.PI * (hour - 6)) / 13
  const dusk = THREE.MathUtils.smoothstep(hour, 18.9, 20.4)
  return out
    .set(-0.82 * Math.cos(phase) - 0.21 - 1.2 * dusk, 0.095 + 0.92 * Math.sin(phase) + 0.81 * dusk, -1)
    .setLength(60)
}

// Tileable density, shared by the sky, reflected sky and passing cloud shadows.
// Keep its seed separate so changing the clouds never moves a landmark.
function cloudDensity() {
  const n = 128, data = new Uint8Array(n * n)
  let seed = 178
  for (let cells = 4; cells <= 64; cells *= 2) {
    const field = Float32Array.from({ length: cells * cells }, () =>
      ((seed = Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296)
    const sample = (x, y) => field[(y % cells) * cells + x % cells]
    for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
      const u = x * cells / n, v = y * cells / n
      const a = Math.floor(u), b = Math.floor(v)
      const f = THREE.MathUtils.smoothstep(u - a, 0, 1), g = THREE.MathUtils.smoothstep(v - b, 0, 1)
      const low = THREE.MathUtils.lerp(sample(a,b), sample(a+1,b), f)
      const high = THREE.MathUtils.lerp(sample(a,b+1), sample(a+1,b+1), f)
      data[y*n+x] += Math.round(THREE.MathUtils.lerp(low,high,g) * 512 / cells)
    }
  }
  const map = new THREE.DataTexture(data, n, n, THREE.RedFormat)
  map.wrapS = map.wrapT = THREE.RepeatWrapping
  map.generateMipmaps = true
  map.magFilter = THREE.LinearFilter
  map.minFilter = THREE.LinearMipMapLinearFilter
  map.needsUpdate = true
  return map
}

// All scenery is generated locally. A seeded stream keeps landmarks stable on retries.
export function createWorld(scene, islands) {
  let seed = 8220
  const rand = () => (seed = (Math.imul(1664525, seed) + 1013904223) >>> 0) / 4294967296
  const pick = (a) => a[Math.floor(rand() * a.length)]
  const { sin, cos, PI } = Math,
    tau = PI * 2
  const key = scene.children.find((o) => o.isDirectionalLight)
  const fill = scene.children.find((o) => o.isHemisphereLight)
  const daylight = (scene.userData.daylight = {
    sunDir: { value: new THREE.Vector3() },
    horizon: { value: new THREE.Color() },
    zenith: { value: new THREE.Color() },
    glow: { value: new THREE.Color() },
    night: { value: 0 },
    warmth: { value: 0 },
    midsummer: { value: 0 },
    time: { value: 0 },
    vapour: { value: cloudDensity() },
    drift: { value: new THREE.Vector2() },
  })
  const sky = new THREE.Mesh(
    new THREE.SphereGeometry(700, 32, 16),
    new THREE.ShaderMaterial({
      uniforms: daylight,
      side: THREE.BackSide,
      depthWrite: false,
      vertexShader: `varying vec3 ray;
      void main(){ray=position; gl_Position=projectionMatrix*viewMatrix*vec4(position+cameraPosition,1.);gl_Position.z=gl_Position.w;}`,
      fragmentShader: `varying vec3 ray;
      uniform vec3 sunDir,horizon,zenith,glow;
      uniform float night,warmth,time,midsummer;
      uniform sampler2D vapour;
      uniform vec2 drift;
      void main(){
        vec3 d=normalize(ray);
        vec3 c=mix(horizon,zenith,smoothstep(-.045,.54-.105*midsummer,d.y));
        c=mix(c,zenith*.50,smoothstep(.46,1.,d.y));
        float s=distance(d,sunDir);
        // Clear air keeps the aureole close to the sun, instead of whitening the sky.
        c+=glow*(.53*exp(-s*(4.+2.4*midsummer))+(.31+.32*midsummer)*exp(-s*16.));
        c+=vec3(.31,.092,.041)*warmth*(1.-.84*night)*exp(-abs(d.y-.052)*9.);
        // Project wisps onto a high cloud layer. Only rays above the horizon
        // receive this light, preserving the silhouettes of near objects.
        vec2 uv=(cameraPosition.xz+d.xz*(135.-cameraPosition.y)/max(.10,d.y+.085))*.0031-drift;
        float density=texture2D(vapour,uv).r*.75+texture2D(vapour,uv*2.75+drift*.6).r*.25;
        float veil=smoothstep(.48+.056*midsummer,.69,density)*smoothstep(.015,.24,d.y);
        vec3 cloud=mix(horizon,zenith,.18)+glow*(.12+.33*exp(-4.*s))*(1.-veil);
        c=mix(c,cloud,veil*(.69+.13*midsummer));
        // Rounded banks sit behind the hills on a distant cylindrical layer.
        vec2 bankUV=d.xz*.64+vec2(.33,-.25)*d.y-drift*.46;
        float bank=texture2D(vapour,bankUV).r+.18*texture2D(vapour,bankUV*3.8).r;
        float edge=bank-.39-1.45*abs(d.y-.124);
        float bankMask=smoothstep(.0,.035,edge)*smoothstep(.022,.108,d.y);
        vec3 cream=mix(horizon*.92,vec3(1.,.967,.84),smoothstep(.03,.21,d.y+.07-edge*.53));
        c=mix(c,cream,bankMask*.91*midsummer);
        vec3 lateral=normalize(vec3(-sunDir.z,0.,sunDir.x));
        vec2 delta=vec2(dot(d,lateral),dot(d,cross(lateral,sunDir)));
        vec2 radial=delta/max(.015,length(delta));
        float slit=texture2D(vapour,radial*.68+drift*.27).r;
        float shaft=smoothstep(.42,.71,slit)*smoothstep(.04,.22,s)*(1.-smoothstep(.3,1.12,s));
        c+=glow*shaft*(.158+.116*warmth)*(1.-.83*night)*(1.-veil);
        if(d.y>.05 && night>.01){
          vec2 q=d.xz/(d.y+.32)*105.;
          vec2 cell=floor(q);
          float star=fract(sin(dot(cell,vec2(83.79,17.03)))*4531.43);
          float radius=length(fract(q)-.5);
          c+=(1.-veil)*night*smoothstep(.12,.36,d.y)*step(.985,star)*(.65+.32*sin(time*2.+star*416.))*(1.-smoothstep(.03,.19,radius));
        }
        float disc=1.-smoothstep(.037,.039,s);
        float moon=1.-smoothstep(.028,.030,distance(d,sunDir+vec3(.016,.012,.004)));
        c=mix(c,mix(vec3(1.,.99,.78),vec3(.8,.92,1.),night),disc*(1.-night*moon));
        if(cameraPosition.y < -15.) c=mix(vec3(.002,.038,.071),vec3(.02,.44,.39),smoothstep(-.6,.9,d.y))*(1.-.74*night);
        gl_FragColor=vec4(c,1.);
        #include <tonemapping_fragment>
        #include <colorspace_fragment>
      }`,
    }),
  )
  sky.frustumCulled = false
  // Draw at far depth after opaque geometry so covered sky pixels can be skipped.
  sky.renderOrder = 100
  sky.userData.reflectSea = true
  scene.add(sky)

  // Cache the distance to the nearest shore once. The water uses this for sand,
  // submerged reefs and foam without rendering a second depth or reflection pass.
  const size = 512,
    bed = new Uint8Array(size * size).fill(255)
  function shore(x, z, rx, rz, depth = 0) {
    const cx = (x + 128) * 2,
      cy = (z + 198) * 2
    for (let j = Math.max(0, Math.floor(cy - rz * 2 - 32)); j < Math.min(size, cy + rz * 2 + 32); j++) {
      for (
        let i = Math.max(0, Math.floor(cx - rx * 2 - 32));
        i < Math.min(size, cx + rx * 2 + 32);
        i++
      ) {
        const d = (Math.hypot((i - cx) / rx, (j - cy) / rz) * 0.5 - 1) * Math.min(rx, rz) + depth
        const index = j * size + i
        bed[index] = Math.min(bed[index], Math.max(0, Math.round((d + 1) * 16)))
      }
    }
  }
  const shelf = (scene.userData.shelf = new THREE.DataTexture(bed, size, size, THREE.RedFormat))
  shelf.magFilter = shelf.minFilter = THREE.LinearFilter
  shelf.needsUpdate = true

  // Bake small details into a few vertex-coloured meshes, including the pine needles.
  const colors = new Map(), lobes = []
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
    shadeLobes(geo,lobes)
    const mesh = new THREE.Mesh(geo, mat)
    scene.add(mesh)
    positions = []
    rgb = []
    return mesh
  }
  const land = new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide })
  function mottledLight(shader) {
    shader.uniforms.vapour = daylight.vapour
    shader.uniforms.drift = daylight.drift
    shader.uniforms.sunDir = daylight.sunDir
    shader.uniforms.midsummer = daylight.midsummer
    shader.vertexShader = `
      uniform vec2 drift;
      uniform vec3 sunDir;
      varying vec2 cloudProjection;
    ` + shader.vertexShader.replace('#include <begin_vertex>', `
      #include <begin_vertex>
      vec3 site=(modelMatrix*vec4(position,1.)).xyz;
      cloudProjection=(site.xz+sunDir.xz*(135.-site.y)/max(.28,sunDir.y+.085))*.0031-drift;
    `)
    shader.fragmentShader = `
      uniform sampler2D vapour;
      uniform float midsummer;
      varying vec2 cloudProjection;
    ` + shader.fragmentShader.replace('#include <opaque_fragment>', `
      float shade=smoothstep(.41+.085*midsummer,.65,texture2D(vapour,cloudProjection).r);
      outgoingLight*=mix(vec3(1.09,1.065,1.02),vec3(.78,.84,.93),shade);
      #include <opaque_fragment>
    `)
  }
  land.onBeforeCompile = mottledLight
  const stoneLand = land.clone()
  stoneLand.emissive = land.emissive
  stoneLand.onBeforeCompile = mottledLight
  finish(scene,stoneLand)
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
  // Record the ground footprint before baking the island into one mesh.
  const outcrops = islands.map(() => [])
  let terrain = -1
  function mound(x, y, z, w, h, d, col, n = 7, rough = 0.25, bottom = col) {
    if (terrain >= 0) {
      const floor = islands[terrain].y
      const height = y + h - floor
      if (height > 0.24 && w > 0.24 && y - 0.58 * h < floor + 0.85) {
        const u = Math.max(0, (floor - y) / h)
        const scale = u < 0.65 ? 1 - 0.31 * u / 0.65 : 0.69 * (1 - u) / 0.35
        outcrops[terrain].push({ x, z, r: Math.max(w, d) * scale * (1 + rough / 2), height })
      }
    }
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
  // Keep the old mound's random stream for all neighbouring scenery.
  function cushion(x,y,z,w,h,d,col,n,rough,bottom=col) {
    for(let k=0;k<3*n;k++)rand()
    const cloud=col===0xfffcf1||col===0xe8f6f6
    const palette=cloud?[0x9bc2d9,0xc5def0,0xfff5df,0xfffef5]:[bottom,bottom,col,col]
    // Foliage gets more segments, a fuller height and leafy edges; the seed
    // stream above is consumed exactly as before.
    lobe(positions,tri,lobes,[x,y,z],w,cloud?h:h*1.3,d,palette,x+z,cloud?12:n+6,cloud?0:1)
  }
  function pine(x, y, z, s, dir, cut = -0.12) {
    const p = (a, b, c) => [x + dir * a * s, y + b * s, z + c * s]
    const trunk = [
      p(0, cut, 0),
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
      cushion(...tip, w * s, 0.41 * s, w * 0.77 * s, 0x21635a, 8, 0.44, 0x174b4c)
      cushion(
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
  // Keep the saved trunk centres, saw cuts and original crown shadows. Fine
  // shoots share the falling mesh. Root flares stay with the player’s stump.
  function oldPine(x,y,z,s,side,i) {
    const before = seed
    const at = (a,b,c) => [x+side*a*s,y+b*s,z+c*s]
    for (const [a,b,c] of [[-.73,1.56,.11],[1.67,1.97,.12],[.09,2.25,-.52],[.94,2.9,.1]]) {
      const sideBranch = a < .5 ? -1 : 1
      const elbow = at(a+sideBranch*.37,b-.15,c+.1)
      pole(at(a-sideBranch*.3,b-.22,c),elbow,.048*s,.029*s,0x5e4535,5)
      for(let j=0;j<3;j++){
        const angle = j*2.13+i*.58+side
        const dx = a+sideBranch*(.57+.28*cos(angle)), dz=c+.57*sin(angle)
        const h=b+.13+rand()*.23
        pole(elbow,at(dx,h,dz),.03*s,.009*s,0x76503b,4)
        const w=(.29+.22*rand())*s
        cushion(...at(dx,h,dz),w,w*.41,w*.79,i===5?0x416e69:0x3a7649,6,.49,0x244c3d)
        cushion(...at(dx,h+.08,dz),w*.82,w*.28,w*.71,
          i===5?0xcedfe0:pick([0x74a74d,0x59944f,0x8ab656]),6,.42)
      }
    }
    seed=before
  }
  function rock(x, y, z, r) {
    const n = 13
    let prev = loop(x, y, z, r, r, n)
    for (let i = 0; i < n; i++) tri(prev[(i + 1) % n], prev[i], [x, y, z], 0x74ab72)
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
    outcropRing(x,y,z,r,5)
  }
  function outcropRing(x,y,z,r,count) {
    for (let i = 0; i < count; i++) {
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
  const steps = [new THREE.Vector3(), new THREE.Vector3()]
  const clearings=[]
  const grass=grassMaterial(daylight,daylight.time,[steps[0],steps[0],steps[1],steps[1]])
  function blades(island, i) {
    const {x,y,z,r} = island
    const {fire,spring} = places[i]
    const road = routes(island).flat().filter(q=>Math.hypot(q.x-x,q.z-z)<r+2)
    const clear = (X,Z) => Math.hypot(fire.x-X,fire.z-Z)<1.56 ||
      Math.hypot(spring.x-X,spring.z-Z)<1.12 ||
      outcrops[i].some(q=>(q.x-X)**2+(q.z-Z)**2<(q.r+.1)**2) ||
      road.some(q=>(q.x-X)**2+(q.z-Z)**2<1.08)
    const roots=[], facing=[], tones=[], color=new THREE.Color()
    for (let k = 0; k < r * r * 16; k++) {
      const a = tau * rand(),
        d = Math.sqrt(rand()) * (r - 0.38)
      const X = x + d * cos(a),
        Z = z + d * sin(a)
      if (y === 32 && Math.abs(X - x) < 3.4 && Z < z - 4.4 && Z > z - 10.6) continue
      const bare = clear(X,Z)
      const wave = sin(X * 0.98 + cos(Z * 1.2)) + cos(Z * 1.24 + sin(X))
      const h = (0.16 + 0.13 * rand() + wave * 0.045) * (0.76 + .24*THREE.MathUtils.smoothstep(d,r*.12,r*.43))
      for (let j = 0; j < 3; j++) {
        const angle=rand()*tau, xx=X+(rand()-.5)*.52, zz=Z+(rand()-.5)*.52
        const size=h*(1.73+.65*rand()), tone=rand()
        if(bare || (i===5 && tone>.14))continue
        const base=i===5?0x91aeb0:i===2?0xc79339:wave>.6?0xa0cf53:0x6cba51
        color.setHex(base).multiplyScalar(.76+.31*tone+.055*wave)
        // Two finer companions per blade from a fixed offset, so the shared
        // random stream (trees, rocks, landmarks) is consumed exactly as before.
        for (let c = 0; c < 3; c++) {
          const ox = c ? 0.2 * cos(angle + c * 2.1) : 0, oz = c ? 0.2 * sin(angle + c * 2.1) : 0
          // Keep the stream's open water clear so the fish in it stay visible.
          if (bank({ x: xx + ox, z: zz + oz }, streams[i]) < 0.72) continue
          roots.push(xx + ox, y, zz + oz, -size * (i === 5 ? 0.55 : 1) * (c ? 0.72 : 0.88))
          facing.push(cos(angle + c * 1.9), sin(angle + c * 1.9), 0, 0)
          tones.push(color.r * (c ? 0.94 : 1), color.g * (c ? 0.96 : 1), color.b)
        }
      }
    }
    const geometry=tuft(true,true)
    geometry.setAttribute('root',new THREE.InstancedBufferAttribute(new Float32Array(roots),4))
    geometry.setAttribute('shoot',new THREE.InstancedBufferAttribute(new Float32Array(facing),4))
    geometry.setAttribute('pigment',new THREE.InstancedBufferAttribute(new Float32Array(tones),3))
    geometry.instanceCount=roots.length/4
    geometry.boundingSphere=new THREE.Sphere(new THREE.Vector3(x,y,z),r+1)
    const mesh=new THREE.Mesh(geometry,grass)
    clearings.push(mesh)
    scene.add(mesh)
    mesh.userData.leafLight = true
    mesh.receiveShadow = true
  }
  function meadow({ x, y, z, r }) {
    for (let i = 0; i < r * r * 2.5; i++) {
      const a = tau * rand(),
        dist = Math.sqrt(rand()) * r * 0.97
      const X = x + cos(a) * dist,
        Z = z + sin(a) * dist
      if (y === 32 && Math.abs(X - x) < 3.4 && Z < z - 4.4 && Z > z - 10.6) continue
      const patch = sin(X * 1.12 + sin(Z)) + 0.66 * cos(Z * 1.72)
      if (patch < -0.47) continue
      rand() // Preserve flower patch locations.
      if (dist > r * 0.31 && patch > 0.14 && rand() < 0.38) {
        const c = pick([0xfff8d2, 0xffcf45, 0xa184ed, 0xfff9e8])
        for (let j = 0; j < 3; j++) {
          const xx = X + rand() * 0.49,
            zz = Z + rand() * 0.4,
            hh = 0.41 + rand() * 0.25
          tri([xx - 0.025, y, zz], [xx + 0.025, y, zz], [xx + 0.07, y + hh, zz], 0x518343)
          // Five shallow petals cup the ochre centre.
          const heart=[xx+.07,y+hh,zz]
          for(let k=0;k<5;k++){
            const a=k*tau/5+xx, dx=.105*cos(a), dz=.105*sin(a)
            const petal=(r,t)=>[heart[0]+dx*r-dz*t,heart[1]+r*(.036-.045*sin(a)),zz+dz*r+dx*t]
            tri(heart,petal(.69,-.39),petal(1,0),c)
            tri(heart,petal(1,0),petal(.69,.39),c)
          }
          mound(...heart,.036,.033,.036,0xffba35,4)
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
              pick([0xf7edbc, 0xb2ad70, 0xf5e9d2]),
              5,
            )
          }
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
  // Broken ferry markers stand clear of the central path and each spillway.
  function battlefield(x, y, z, i) {
    const sign = i % 2 ? -1 : 1
    const at = (u, h, v) => [x + sign * u, y + h, z + v]
    for (let k = 0; k < 6; k++) {
      const h = [2, 3, 2, 1, 1, 2][(k + i) % 6]
      for (let row = 0; row < h; row++) {
        const u = (k - 2.5) * 0.59 + row * 0.115
        mound(
          ...at(u, 0.16 + 0.31 * row, 0.12 * sin(k)),
          0.43,
          0.3,
          0.36,
          [0x696959, 0x888475, 0x5d6158][(k + row) % 3],
          5,
          0.16,
          0x373e39,
        )
        if (row === h - 1 && k % 2 === 0)
          mound(...at(u, 0.38 + 0.31 * row, 0.17), 0.31, 0.08, 0.28, 0x708045, 6)
      }
    }
    pole(at(-1.24, 0.03, 0.45), at(-1.36, 1.81, 0.34), 0.154, 0.12, 0x40342d, 4)
    pole(at(-1.36, 1.78, 0.34), at(-1.41, 2.03, 0.34), 0.12, 0.026, 0x242524, 4)
    pole(at(-1.27, 1.23, 0.38), at(1.84, 0.16, 0.64), 0.145, 0.13, 0x45352a, 4)
    for (let n = 0; n < 6; n++) {
      const p = at(0.23 * n - 0.28, 0.15, 0.77 + 0.13 * cos(n))
      pole(p, at(0.23 * n - 0.25, 0.22 + 0.025 * n, 1.02 + 0.11 * cos(n)), 0.125, 0.13, 0x354246, 6)
    }
    // The former indigo ensign is split into narrow frayed strips.
    pole(at(1.3, 0, 0), at(0.97, 2.69, -0.15), 0.053, 0.039, 0x503d2b)
    pole(at(0.83, 2.48, -0.14), at(1.83, 2.54, -0.14), 0.035, 0.032, 0x392d24)
    for (let n = 0; n < 6; n++) {
      const hem = (k) => at(1.08 + k * 0.115 + 0.11, 1.35 + 0.21 * sin(k * 4 + i), -0.12 + 0.07 * sin(k))
      const top = (k) => at(1.08 + k * 0.115, 2.46 + k * 0.007, -0.14)
      const col = n === 0 || n === 5 ? 0x8e7550 : 0x34475b
      tri(top(n), top(n + 1), hem(n), col)
      tri(top(n + 1), hem(n + 1), hem(n), col)
    }
  }
  // The stump is part of the static island. Each crown has its own hinge at
  // the saw cut, so grass, rocks and the other pine never rotate with it.
  const trees = [], trunks = []
  function stump(x, y, z, scale, cut) {
    const savedSeed = seed
    const radius = scale * .177
    let rim = loop(x, y - .07, z, radius * 1.45, radius * 1.45, 12, .24)
    for (const [height,width,color] of [
      [cut * .57,1.08,0x51352b], [cut,1,0x684331], [cut,.76,0x95623c],
      [cut,.63,0xffcf82], [cut,.56,0xb9783b], [cut,.31,0xf2b868], [cut,0,0xda9049],
    ]) {
      const next = loop(x,y+height,z,radius*width,radius*width,12,.06)
      connect(rim,next,[color])
      rim = next
    }
    for(let j=0;j<6;j++) {
      const a = j*2.4+x, reach = radius*(1.6+.6*rand())
      pole([x,y+cut*.48,z], [x+reach*cos(a),y+.06,z+reach*sin(a)],
        radius*.58,radius*.27,0x634737,5)
      pole([x+reach*cos(a),y+.06,z+reach*sin(a)],
        [x+reach*1.39*cos(a+.2),y-.025,z+reach*1.39*sin(a+.2)],
        radius*.275,.014,0x75513c,4)
    }
    seed = savedSeed
  }
  // One transient draw for flying wood chips, even if two players chop at once.
  const chips = new THREE.InstancedMesh(new THREE.OctahedronGeometry(1),
    new THREE.MeshLambertMaterial({color:0xffcb79}), islands.length*2*12)
  chips.frustumCulled = false
  chips.visible = false
  scene.add(chips)
  const chip = new THREE.Object3D()
  islands.forEach((island, i) => {
    const { x, y, z, r } = island
    terrain = i
    // Keep V2's flower beds, pines and rock collision footprints stable
    // after removing the old disc and its buried ivy geometry.
    seed = [1214779160, 1261993449, 3141625788, 27892383, 2193554186, 60799721][i]
    outcropRing(x,y,z,r,17)
    terrain = -1
    meadow(island)
    garden(island, i)
    seed = [477854954,2354416617,1735873560,1340038479,2339795914,1746083276][i]
    const ranges=[]
    const base = bake(land)
    base.userData.leafLight = true
    base.receiveShadow = base.castShadow = true
    for (const side of [-1, 1]) {
      const X = x + side * r * (0.69 + 0.06 * sin(i)),
        Z = z + side * r * 0.32 * (i % 2 ? -1 : 1)
      const scale = Math.min(1.68, r * .15) * (1 + rand() * .28)
      const cut = scale * .31
      const groundPositions = positions, groundColors = rgb
      positions = []; rgb = []
      terrain = -1
      pine(X, y, Z, scale, side, .27)
      oldPine(X, y, Z, scale, side, i)
      terrain = i
      const tree = bake(land)
      tree.geometry.translate(-X,-y-cut,-Z)
      tree.position.set(X,y+cut,Z)
      tree.castShadow = true
      const id = trees.length
      trees.push({x:X,y,z:Z,id,felled:false,scale,side})
      trunks.push({tree, side, cut, started: -Infinity})
      positions = groundPositions; rgb = groundColors
      const start=positions.length/3
      stump(X,y,Z,scale,cut)
      ranges.push([start,positions.length/3,6,y])
      contact(scene,X,Z,scale*.18)
      for (let j = 0; j < 6; j++) {
        const w = 0.25 + rand() * 0.67
        const first=positions.length/3
        const rx=X + side * (.8 + rand() * .77), rz=Z + rand() * 2.6 - 1.3
        mound(
          rx,
          y + 0.05,
          rz,
          w,
          w * 0.78,
          w * 0.74,
          pick([0x788076, 0x91937c, 0x6e7969]),
        )
        ranges.push([first,positions.length/3,5,y])
        contact(scene,rx,rz,w*.72,w*.53)
      }
    }
    if (i !== 5) battlefield(x + (i % 2 ? -1 : 1) * r * 0.49, y, z - r * 0.58, i)
    const mesh = bake(stoneLand)
    markSurfaces(mesh.geometry,ranges)
    mesh.receiveShadow = mesh.castShadow = true
    terrain = -1
    blades(island,i)
  })
  for (let i = 0; i < 34; i++) {
    const x = (i % 2 ? 1 : -1) * (32 + rand() * 98),
      z = 75 - rand() * 310
    const y = -16 + rand() * 56,
      r = 3 + rand() * 11
    if (islands.some((a) => gap(a, x, z) < r + 12)) continue
    if (y >= -15 && y < r - 15) shore(x, z, r * 0.8, r * 0.8)
    rock(x, y, z, r)
    if (i % 3 !== 0) pine(x, y, z, 0.68 + rand() * 1.25, i % 2 ? 1 : -1)
    if (i % 8 === 0) bake(land)
  }
  rock(-21, 26, 44, 9)
  pine(-21, 26, 44, 2, 1)
  pavilion(24, 32, 62)
  rock(24, 32, 62, 12)
  bake(land)

  // Two overlapping ridgelines surround the route without blocking the flight corridor.
  for (let layer = 0; layer < 2; layer++) {
    const n = layer ? 65 : 48, peaks = []
    for (let i = 0; i < n; i++) {
      const first = positions.length / 3
      const a = (tau * (i + rand() * 0.44)) / n,
        d = 119 + layer * 34 + rand() * 23
      const x = d * cos(a),
        z = (d + 66) * sin(a) - 70,
        w = 13 + rand() * 26
      const h = 22 + layer * 18 + rand() * 30 + 8 * sin(a * 7)
      const palette = layer ? [0x638aa3, 0x6d9cb5, 0x7296aa] : [0x4e8187, 0x649091, 0x52868d]
      shore(x, z, w * 0.86, w * 0.69)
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
      peaks.push([first, positions.length / 3, x, z, w])
    }
    // Rounded shading across the jittered facets, like a far hill in haze.
    const { normal, position } = bake(land).geometry.attributes, at = new THREE.Vector3()
    for (const [first, end, x, z, w] of peaks)
      for (let k = first; k < end; k++) {
        at.set(position.getX(k) - x, w * 0.55, position.getZ(k) - z).normalize()
        normal.setXYZ(k, at.x, at.y, at.z)
      }
  }
  // Wave-washed skerries, distinct from the traversable islands high above.
  for (const [x, z, r] of [
    [24, -27, 4.3],
    [-34, -54, 5.2],
    [29, -116, 6],
    [-17, -143, 3.2],
    [-30, 16, 5.3],
    [55, -74, 7],
  ]) {
    for (let i = 0; i < 7; i++) {
      const xx = x + (i - 3) * r * 0.67,
        zz = z + sin(i * 1.73) * r * 0.52
      const w = r * (0.28 + 0.58 * rand()),
        h = w * (0.7 + rand())
      if (islands.some(a => gap(a, xx, zz) < w + 4)) continue
      shore(xx, zz, w * 0.86, w * 0.66)
      mound(xx, -15.18, zz, w, h, w * 0.76, 0x617376, 8, 0.27, 0x314754)
      if (i % 3 === 1) mound(xx, -15.18 + h * 0.81, zz, w * 0.49, h * 0.36, w * 0.4, 0x768457, 7)
      shore(xx + 2, zz + 3, w * 1.7, w * 1.4, 3.6)
    }
  }
  bake(land)
  const clouds = []
  for (let layer = 0; layer < 2; layer++) {
    for (let i = 0; i < 36; i++) {
      const x = (rand() - 0.5) * 320,
        z = rand() * 380 - 260
      const y = layer === 0 ? -11 + rand() * 6 : 47 + rand() * 24
      if (layer && Math.abs(x) < 111 && z < 74 && z > -222) continue
      const w = 7 + rand() * 19
      for (let j = 0; j < 6; j++) {
        const size = w * (0.18 + rand() * 0.35)
        cushion(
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
    const material = cloudMat.clone()
    if (!layer) {
      material.transparent = true
      material.opacity = 0.29
      material.depthWrite = false
      material.side = THREE.FrontSide
    }
    clouds.push(bake(material))
  }
  const tint = new THREE.Color()
  function grade(color, day, warm, dark) {
    return color
      .setHex(day)
      .lerp(tint.setHex(warm), daylight.warmth.value)
      .lerp(tint.setHex(dark), daylight.night.value)
  }
  function updateWorld(t, eye, p, hour = 12) {
    // Past the shader's fade radius every ribbon is invisible. Cull the
    // whole clearing per camera, including the second player's view.
    for(const mesh of clearings){
      const sphere=mesh.geometry.boundingSphere
      mesh.visible=sphere.center.distanceToSquared(eye)<(36+sphere.radius)**2
    }
    if (scene.userData.groves) clearCrowns(scene.userData.groves,eye,p)
    const night = (daylight.night.value = THREE.MathUtils.smoothstep(hour, 18.32, 20.18))
    const warm = (daylight.warmth.value =
      (1 - THREE.MathUtils.smoothstep(hour, 6, 9.6)) * 0.71 +
      THREE.MathUtils.smoothstep(hour, 15, 18.44))
    // Keep the original low-sun palette and the full dusk transition.
    const noon = daylight.midsummer.value = THREE.MathUtils.smoothstep(hour, 8, 11.3) *
      (1 - THREE.MathUtils.smoothstep(hour, 14.5, 17.8))
    daylight.time.value = t
    daylight.drift.value.set(.0047*t, .0013*t)
    solarOffset(hour, daylight.sunDir.value).normalize()
    grade(daylight.horizon.value, 0xe4f7ec, 0xffbd83, 0x514677)
    grade(daylight.zenith.value, 0x428fce, 0x63599a, 0x0b1c47)
    grade(daylight.glow.value, 0xffedb6, 0xff8038, 0x4875b6)
    grade(clouds[0].material.color, 0xd0eceb, 0xffc498, 0x534f7f)
    grade(clouds[1].material.color, 0xfffcef, 0xffbaa1, 0x534b78)
    daylight.horizon.value.lerp(tint.setHex(0xa9e4fa), noon)
    daylight.zenith.value.lerp(tint.setHex(0x268fcd), noon)
    daylight.glow.value.lerp(tint.setHex(0xfff4cd), noon)
    // Shift illumination from the sky to the sun while keeping the total
    // irradiance of an upward-facing surface nearly constant at noon.
    if (key) {
      grade(key.color, 0xfff1cf, 0xffaa69, 0xa0ceff).lerp(tint.setHex(0xfff6df), noon)
      key.shadow.radius = 2.6 - .65 * noon
      key.intensity = THREE.MathUtils.lerp(2.08 - 0.18 * warm + .62 * noon, 0.93, night)
    }
    if (fill) {
      grade(fill.color, 0xfffbef, 0xffd2c1, 0xb3c2ff).lerp(tint.setHex(0xd9f5ff), noon)
      grade(fill.groundColor, 0xa8bfd1, 0xad94b8, 0x8378bb)
      fill.intensity = THREE.MathUtils.lerp(1.8 - .39 * noon, 1.03, night)
    }
    if (scene.fog) {
      grade(scene.fog.color, 0x9ed9d9, 0xf6ad94, 0x474c77)
      const under = eye.y < -15
      if (under) grade(scene.fog.color, 0x087982, 0x176576, 0x0a354f)
      scene.fog.near = under ? 1 : 30 - 9 * noon
      scene.fog.far = under ? 47 : 223 - night * 29 - 30 * noon
    }
    chips.count = 0
    for (const { id, x:X, z:Z, y, felled } of trees) {
      const {tree,side,cut,started} = trunks[id]
      if (felled) {
        const age = Math.max(0,t-started)
        tree.visible = age < 1.48
        if (!tree.visible) continue
        // Pivot away from the walking lane, bounce, then disappear over the rim.
        const u = Math.min(1,age/.93)
        const bounce = Math.max(0,age-.93)
        tree.rotation.z = -side*(1.38*u*u - .16*sin(16*bounce)*Math.exp(-6*bounce))
        tree.position.x = X + side*7*bounce*bounce
        tree.position.y = y+cut - 5*bounce*bounce
        tree.scale.setScalar(1-THREE.MathUtils.smoothstep(age,1.16,1.48))
        for(let k=0;k<12;k++){
          const a = k*2.4+id, reach = age*(1.45+.37*(k%4))
          const height = cut + age*(1.6+.51*(k%5))-5.2*age*age
          if(height<0)continue
          chip.position.set(X+reach*cos(a),y+height,Z+reach*sin(a))
          chip.rotation.set(a+age*8,age*7,a)
          chip.scale.set(.092,.025,.043)
          chip.updateMatrix()
          chips.setMatrixAt(chips.count++,chip.matrix)
        }
        continue
      }
      // Small flex at the saw hinge. Both players see the same gust.
      tree.rotation.z = .009*sin(.91*t+.27*X+.12*Z)+.003*sin(2.1*t+id)
      const dx = eye.x - p.x,
        dz = eye.z - p.z
      const u = THREE.MathUtils.clamp(
        ((X - p.x) * dx + (Z - p.z) * dz) / (dx * dx + dz * dz + 0.0001),
        0,
        1,
      )
      tree.visible = eye.y < y || p.y > y + 8 || u < .05 ||
        Math.hypot(p.x + u * dx - X, p.z + u * dz - Z) > 1.75
    }
    chips.visible = chips.count > 0
    if(chips.visible) chips.instanceMatrix.needsUpdate = true
    clouds.forEach((mesh, i) => {
      mesh.visible = !i || eye.y < 47
      mesh.position.x = sin(t * 0.026 + i) * 7
    })
  }
  updateWorld.footsteps = (p,q) => {
    steps[0].set(p.x,p.y,p.z)
    if (q) steps[1].set(q.x,q.y,q.z)
    else steps[1].set(0,-100,0)
  }
  updateWorld.outcrops = outcrops
  updateWorld.trees = trees
  scene.userData.pines = trees
  updateWorld.fell = (id) => {
    if (!Number.isInteger(id) || !trees[id] || trees[id].felled) return false
    trees[id].felled = true
    trunks[id].started = daylight.time.value
    trunks[id].tree.visible = true
    return true
  }
  updateWorld.restoreTrees = (ids = []) => {
    const cutIds = new Set(ids)
    chips.visible = false
    for (const info of trees) {
      const trunk = trunks[info.id]
      trunk.started = -Infinity
      info.felled = cutIds.has(info.id)
      trunk.tree.visible = !info.felled
      trunk.tree.rotation.z = 0
      trunk.tree.position.set(info.x, info.y + trunk.cut, info.z)
      trunk.tree.scale.setScalar(1)
    }
  }
  return updateWorld
}
