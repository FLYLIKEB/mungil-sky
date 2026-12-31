import { finish } from './surfaces.js'
import { height, radius as coastRadius } from './terrain.js'
import { resolveScenery } from './scenery.js'
import * as T from 'three'
import { islands, distance } from './flight.js'
import { places } from './journey.js'

export const streams = islands.map((a, i) => {
  const spring = places[i].spring
  const x = a.x + (i === 2 ? -1 : 1) * (a.r - 0.12) - spring.x,
    z = a.z - spring.z
  const length = Math.hypot(x, z)
  return { spring, length, dx: x / length, dz: z / length }
})
export function bank(q, s) {
  const x = q.x - s.spring.x,
    z = q.z - s.spring.z
  const u = T.MathUtils.clamp(x * s.dx + z * s.dz, 0, s.length)
  return Math.hypot(x - s.dx * u, z - s.dz * u)
}
function patch(a, island) {
  return {
    rock: { x: a.x - 1.93, z: a.z + (island === 4 ? 2.4 : -0.44), vx: 0, vz: 0, spin: 0 },
    charge: 0,
    recharge: 0,
    fire: 0,
    tree: -1,
    wet: 0,
    blocked: false,
    prizes: [],
    cooldown: 0,
    contact: 0,
  }
}

// Six permanently positioned stream beds and a single instanced draw per prop type.
export function createEnvironment(scene) {
  const trees = scene.userData.pines ?? []
  const dummy = new T.Object3D(),
    color = new T.Color()
  function batch(geometry, material, count) {
    const mesh = new T.InstancedMesh(geometry, material, count)
    mesh.frustumCulled = false
    mesh.count = 0
    scene.add(mesh)
    return mesh
  }
  // A worn river stone: soft lumps, lichen patches and one pale vein that
  // shows the roll. Same radius as the old faceted ball, so pushes read alike.
  const slate = new T.Color(0x6a6f6a), lichen = new T.Color(0x8b9160), vein = new T.Color(0xcfc3a0)
  function riverStone(across, rings) {
    const geo = new T.SphereGeometry(0.65, across, rings)
    const colors = [], at = geo.attributes.position, tone = new T.Color()
    for (let i = 0; i < at.count; i++) {
      const x = at.getX(i), y = at.getY(i), z = at.getZ(i)
      const lump = 1 + 0.05 * Math.sin(3.1 * x + 1.7 * z) + 0.04 * Math.cos(4.3 * y - 2.2 * x) + 0.025 * Math.sin(7 * z + 5 * y)
      at.setXYZ(i, x * lump * 1.04, y * lump * 0.9, z * lump)
      const patch = Math.sin(5.2 * x + 2.1) * Math.cos(4.4 * z - 1.3) + 0.6 * Math.sin(6.1 * y + 3.3 * x)
      tone.copy(slate).multiplyScalar(0.92 + 0.12 * Math.sin(9 * x + 7 * y))
      if (patch > 0.35) tone.lerp(lichen, Math.min(1, (patch - 0.35) * 2.4))
      if (Math.abs(0.8 * x - 0.6 * y) < 0.05) tone.lerp(vein, 0.8)
      colors.push(tone.r, tone.g, tone.b)
    }
    geo.computeVertexNormals()
    geo.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
    return geo
  }
  const stone = riverStone(22, 14)
  const rocks = batch(
    stone,
    finish(scene, new T.MeshLambertMaterial({ vertexColors: true }), 8),
    islands.length,
  )
  rocks.castShadow = rocks.receiveShadow = true
  const sparks = batch(new T.OctahedronGeometry(1), new T.MeshBasicMaterial(), islands.length * 44)
  function mote(x, y, z, w, h, c, angle = 0) {
    dummy.position.set(x, y, z)
    dummy.rotation.set(0, angle, Math.sin(angle) * 0.25)
    dummy.scale.set(w, h, w)
    dummy.updateMatrix()
    sparks.setMatrixAt(sparks.count, dummy.matrix)
    sparks.setColorAt(sparks.count++, color.setHex(c))
  }
  // Soft flame light is additive and depth-tested, without adding shadow maps
  // or changing the directional light of the other player's island.
  const halos = new T.BufferGeometry()
  const knots = new T.BufferAttribute(new Float32Array(islands.length * 3 * 3), 3)
  halos.setAttribute('position', knots)
  const glow = new T.Points(
    halos,
    new T.ShaderMaterial({
      transparent: true,
      depthWrite: false,
      blending: T.AdditiveBlending,
      vertexShader: `
      void main(){
        vec4 p=modelViewMatrix*vec4(position,1.);
        gl_PointSize=clamp(940./max(.1,-p.z),1.,390.);
        gl_Position=projectionMatrix*p;
      }`,
      fragmentShader: `
      void main(){
        float a=1.-smoothstep(.0,.5,length(gl_PointCoord-.5));
        gl_FragColor=vec4(1.,.39,.047,.6*a*a);
      }`,
    }),
  )
  glow.frustumCulled = false
  scene.add(glow)
  const clock = { value: 0 },
    charge = { value: new Float32Array(islands.length) }
  const verts = [],
    ids = [],
    uv = []
  const stones = batch(riverStone(9, 6), new T.MeshLambertMaterial({ vertexColors: true }), islands.length * 40)
  streams.forEach(({ spring, length, dx, dz }, i) => {
    for (let n = 0; n < 40; n++) {
      const side = n % 2 ? 1 : -1,
        d = (length * (n + 0.5)) / 40
      const offset = side * (0.66 + 0.14 * Math.sin(d * 2.5 + n * 0.4))
      const w = 0.11 + 0.18 * (0.5 + 0.5 * Math.sin(3.47 * n + i))
      dummy.position.set(
        spring.x + dx * d - dz * offset,
        spring.y + 0.045,
        spring.z + dz * d + dx * offset,
      )
      dummy.rotation.set(n, i, n * 0.57)
      dummy.scale.set(w * 1.4, w, w)
      dummy.updateMatrix()
      stones.setMatrixAt(stones.count++, dummy.matrix)
    }
    for (const [u, v] of [
      [0, -1],
      [0, 1],
      [1, 1],
      [0, -1],
      [1, 1],
      [1, -1],
    ]) {
      verts.push(
        spring.x + dx * length * u - dz * 0.79 * v,
        spring.y + 0.067,
        spring.z + dz * length * u + dx * 0.79 * v,
      )
      ids.push(i)
      uv.push(u * length, v)
    }
  })
  const bed = new T.BufferGeometry()
  bed.setAttribute('position', new T.Float32BufferAttribute(verts, 3))
  bed.setAttribute('uv', new T.Float32BufferAttribute(uv, 2))
  bed.setAttribute('channel', new T.Float32BufferAttribute(ids, 1))
  scene.add(
    new T.Mesh(
      bed,
      new T.ShaderMaterial({
        uniforms: { clock, charge, night: scene.userData.daylight?.night ?? { value: 0 } },
        side: T.DoubleSide,
        vertexShader: `
      attribute float channel;
      uniform float charge[${islands.length}];
      varying vec2 pos;
      varying float current;
      void main(){
        pos=uv;current=charge[int(channel)];
        gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);
      }`,
        fragmentShader: `
      uniform float clock,night;
      varying vec2 pos;
      varying float current;
      void main(){
        float w=abs(pos.y+.073*sin(pos.x*2.9+clock*.55));
        if(w>.78+.11*cos(pos.x*3.)+.065*sin(pos.x*8.1))discard;
        float phase=pos.x*5.-clock*(current<0.?.5:6.)-w*2.7;
        float glint=smoothstep(.76,.98,sin(phase)+.19*sin(pos.y*13.+clock*3.));
        vec3 c=mix(vec3(.017,.25,.31),vec3(.13,.62,.55),w);
        c+=(.13*glint+.23*smoothstep(.59,.86,w))*(1.-.76*night);
        c*=1.-.61*night;
        if(current>0.){
          float arc=abs(pos.y-.32*sin(pos.x*7.+floor(clock*15.))-.13*sin(pos.x*32.));
          c+=current>2.7?vec3(.64,.32,.014):vec3(.24,.53,.92)*(.7+1.9*(1.-smoothstep(.025,.095,arc)));
        }
        gl_FragColor=vec4(c,1.);
        #include <colorspace_fragment>
      }`,
      }),
    ),
  )
  let zones = [],
    session
  function load(j) {
    if (session === j) return
    session = j
    zones = j.environment ??= islands.map(patch)
  }
  function target(q, j) {
    load(j)
    if (!q || q.ground < 0 || j.phase) return
    const i = q.ground,
      zone = zones[i],
      stream = streams[i]
    if (!zone) return
    const tree = trees.find((a) => !a.felled && Math.floor(a.id / 2) === i && distance(a, q) < 2.2)
    if (zone.fire > 0 && distance(q, trees[zone.tree]) < 2.85) return { kind: 'out', zone }
    if (distance(q, zone.rock) < 2.18) return { kind: 'push', zone }
    if (tree && !zone.fire && !zone.wet) return { kind: 'fire', zone, tree }
    if (bank(q, stream) < 1.6) return { kind: 'spark', zone }
  }
  function hint(q, j) {
    const a = target(q, j)
    if (!a) return ''
    if (a.kind === 'push') return '바위 굴리기'
    if (a.kind === 'out') return j.water ? '샘물로 끄기' : '불 끄기 · 샘물 필요'
    if (a.kind === 'fire') return '솔잎에 불 붙이기'
    if (a.zone.blocked) return '물길 막힘 · 돌을 밀기'
    if (a.zone.charge) return '감전 주의 · 물 밖으로'
    return a.zone.recharge ? '벼락돌 충전 중' : '개울에 벼락 흘리기'
  }
  function reward(z, j, key) {
    if (z.prizes.includes(key)) return ''
    z.prizes.push(key)
    j.leaves++
    return ' · 찻잎 +1'
  }
  function act(q, j) {
    const a = target(q, j)
    if (!a) return ''
    const z = a.zone,
      r = z.rock
    if (a.kind === 'push') {
      const d = distance(q, r)
      if (z.contact > 0) return '바위가 구르고 있다'
      r.vx = d ? ((r.x - q.x) * 11) / d : -11
      r.vz = d ? ((r.z - q.z) * 11) / d : 0
      q.vx = -r.vx * 0.28
      q.vz = -r.vz * 0.28
      z.contact = 0.35
      return '바위를 밀었다 · 되튀는 돌을 피하세요'
    }
    if (a.kind === 'out') {
      if (!j.water) return '샘물이 필요합니다 · 돌샘에서 E'
      j.water--
      z.fire = 0
      z.wet = 9
      return '불을 껐다 · 샘물 −1' + reward(z, j, 'rescue')
    }
    if (a.kind === 'fire') {
      z.tree = a.tree.id
      z.fire = 9
      return '마른 솔잎에 불이 붙었다 · 샘물로 끄기 Y'
    }
    if (z.blocked || z.recharge > 0) return hint(q, j)
    z.charge = 3.7
    z.recharge = 9
    return '1초 뒤 방전 · 개울에서 벗어나세요'
  }

  // A predator, a rolling stone or a running neighbour can start a chain
  // reaction. The tame fox keeps its owner-following behaviour.
  function warnAnimals(i, z, foe, j) {
    const animals = scene.userData.wildAnimals
    if (!animals) return
    for (const a of animals) {
      if (a.island !== i || a.cooldown > 0 || a.alarm > 0 || (a === animals[0] && j.pet?.tamed)) continue
      const pos = a.root.position
      let scare
      if (foe?.hp && foe.active && distance(pos, foe) < 4.5) scare = foe
      else if (Math.hypot(z.rock.vx, z.rock.vz) > 2 && distance(pos, z.rock) < 3.7) scare = z.rock
      else if (z.fire && distance(pos, trees[z.tree]) < 4.1) scare = trees[z.tree]
      else if (z.charge && bank(pos, streams[i]) < 1.85) scare = streams[i].spring
      else
        scare = animals.find(
          (b) => b !== a && b.island === i && b.alarm > 0.8 && distance(b.root.position, pos) < 2.9,
        )?.root.position
      if (scare) {
        a.target = Math.atan2(pos.x - scare.x, pos.z - scare.z)
        a.alarm = 1.6
        a.cooldown = 4.4
      }
    }
  }
  function update(t, dt, p, p2, j, active) {
    load(j)
    clock.value = t
    rocks.count = sparks.count = 0
    let message = '',
      lightCount = 0
    const players = p2 ? [p, p2] : [p]
    for (const [i, z] of zones.entries()) {
      const a = islands[i],
        s = streams[i],
        r = z.rock,
        f = j.foes?.[i],
        tree = trees[z.tree]
      if (!tree || tree.felled) z.fire = 0
      if (active && !j.phase) {
        for (const key of ['fire', 'wet', 'charge', 'recharge', 'cooldown', 'contact'])
          z[key] = Math.max(0, z[key] - dt)
        for (let left = dt; left > 0; left -= 1 / 60) {
          const h = Math.min(left, 1 / 60),
            speed = Math.hypot(r.vx, r.vz)
          if (speed < 0.075) {
            r.vx = r.vz = 0
            break
          }
          r.x += r.vx * h
          r.z += r.vz * h
          r.spin += (speed * h) / 0.65
          const damping = Math.exp(-h * (bank(r, s) < 0.8 ? 2.2 : 0.93))
          r.vx *= damping
          r.vz *= damping
          r.y = height(a, r.x, r.z) + .57
          resolveScenery(r)
          const rim = distance(r, a)
          const edge = coastRadius(a, Math.atan2(r.z - a.z, r.x - a.x))
          if (rim > edge - 0.7) {
            const nx = (r.x - a.x) / rim,
              nz = (r.z - a.z) / rim
            r.x = a.x + nx * (edge - 0.7)
            r.z = a.z + nz * (edge - 0.7)
            const kick = Math.max(0, r.vx * nx + r.vz * nz) * 1.72
            r.vx -= nx * kick
            r.vz -= nz * kick
          }
          for (const pine of trees) {
            if (pine.felled || Math.floor(pine.id / 2) !== i) continue
            const d = distance(r, pine)
            if (d >= 0.89 || !d) continue
            const nx = (r.x - pine.x) / d,
              nz = (r.z - pine.z) / d
            const impulse = 1.55 * Math.min(0, r.vx * nx + r.vz * nz)
            r.x = pine.x + nx * 0.89
            r.z = pine.z + nz * 0.89
            r.vx -= nx * impulse
            r.vz -= nz * impulse
          }
          if (f?.hp && speed > 2.5 && distance(r, f) < 1.21 && z.contact < 0.34) {
            f.contact = 0.25
            f.recoilX = r.vx / speed
            f.recoilZ = r.vz / speed
            f.broken = 2
            f.cool = 2
            f.wind = 0
            f.hit = 0.31
            f.block = 0
            // Defeat and wave progression still belong to the combat system.
            f.hp = Math.max(1, f.hp - 2)
            r.vx *= -0.6
            r.vz *= -0.6
            z.contact = 0.6
            message = '바위에 맞아 ' + f.type + '의 균형이 무너졌다' + reward(z, j, 'rock')
          }
        }
        z.blocked = bank(r, s) < 0.7
        if (z.blocked) z.charge = 0
        const live = z.charge > 0 && z.charge <= 2.7
        const burning = z.fire > 0 && z.fire < 7
        if (f?.hp && ((live && bank(f, s) < 0.79) || (burning && distance(f, tree) < 1.9))) {
          f.wind = 0
          f.cool = 1.9
          f.broken = 1.8
          f.block = 0
          f.hit = 0.14
          const key = live ? 'shock' : 'heat'
          if (!z.prizes.includes(key)) message = f.type + '의 발이 묶였다' + reward(z, j, key)
        }
        for (const q of players) {
          if (q.ground !== i || q.auto) continue
          const wet = bank(q, s) < 0.77
          if (wet && !z.blocked && distance(q, a) < a.r - 1) {
            q.vx += s.dx * dt * 4.1
            q.vz += s.dz * dt * 4.1
          }
          const d = distance(q, r),
            speed = Math.hypot(r.vx, r.vz)
          const impact = d < 0.95 && speed > 2.5 && !z.contact
          if (d < 0.94) {
            const nx = d ? (q.x - r.x) / d : 1,
              nz = d ? (q.z - r.z) / d : 0
            // Walking into a resting stone slides it slowly. Only a deliberate
            // throw builds enough speed to stagger an opponent.
            if (!impact && speed < 2.5 && distance(r, a) < coastRadius(a, Math.atan2(r.z - a.z, r.x - a.x)) - 1.1) {
              const push = Math.min(1.8, Math.max(0, -(q.vx * nx + q.vz * nz)))
              r.vx = -nx * push
              r.vz = -nz * push
            }
            q.x = r.x + 0.94 * nx
            q.z = r.z + 0.94 * nz
            if (impact) {
              q.vx = nx * 7
              q.vz = nz * 7
              r.vx *= -0.43
              r.vz *= -0.43
              z.contact = 0.55
            }
          }
          if (
            !z.cooldown &&
            !j.hurt &&
            !(q === p ? j : q).dodge &&
            ((wet && live) || (burning && distance(tree, q) < 1.29) || impact)
          ) {
            z.cooldown = 2.9
            j.hurt = 0.44
            j.impact = 0.16
            if (j.armor) {
              j.armor--
              message = '차의 온기가 충격을 막았다'
            } else {
              j.hp = Math.max(2, j.hp - 2)
              message = impact
                ? '바위에 부딪혔다'
                : wet && live
                  ? '감전 · 물에서 벗어나세요'
                  : '뜨거운 불길 · 샘물로 끄기 Y'
            }
          }
        }
        if (players.some((q) => q.ground === i)) warnAnimals(i, z, f, j)
      }
      charge.value[i] = z.blocked ? -1 : z.charge
      dummy.position.set(r.x, height(a, r.x, r.z) + 0.57, r.z)
      dummy.rotation.set(r.spin * 0.68, r.spin * 0.21, -r.spin * 0.77)
      dummy.scale.set(1, 1, 1)
      dummy.updateMatrix()
      rocks.setMatrixAt(rocks.count++, dummy.matrix)
      const crystal = s.spring
      mote(
        crystal.x + s.dx * 1.1,
        a.y + 0.31,
        crystal.z + s.dz * 1.1,
        0.15,
        0.34,
        z.charge ? 0xfff49c : 0x64eeff,
        t,
      )
      if (z.charge > 0)
        for (let k = 0; k < 9; k++) {
          const d = s.length * ((k / 9 + t * 1.4) % 1)
          mote(
            crystal.x + s.dx * d,
            a.y + 0.23 + 0.1 * Math.sin(k + t * 15),
            crystal.z + s.dz * d,
            0.044,
            0.16,
            0xfff58e,
            t * 23 + k,
          )
        }
      if (z.fire > 0 || z.wet > 8) {
        const steam = !z.fire,
          age = steam ? 9 - z.wet : 9 - z.fire
        if (!steam) {
          const spread = Math.min(1, Math.max(0, age - 1.45) / 2.8)
          for (let n = 0; n < 3; n++) {
            const angle = t * 1.8 + n * 2.1
            knots.setXYZ(
              lightCount++,
              tree.x + Math.sin(angle) * 0.42,
              tree.y + 0.33 + spread * n * 0.78,
              tree.z + 0.41 * Math.cos(angle),
            )
          }
        }
        for (let k = 0; k < 30; k++) {
          const angle = k * 2.4,
            u = (t * 1.77 + k * 0.293) % 1
          const lift = steam ? 1.3 : Math.min(3.6, 0.54 + Math.max(0, age - 1.6) * 1.14)
          const radius = (0.46 + 0.26 * Math.sin(k)) * (1 - u * 0.56)
          const tinder = Math.max(0, 1 - age * 0.45) * (i % 2 ? -0.54 : 0.54)
          const w = (1 - u) * 0.17 * Math.min(1, steam ? z.wet - 8 : z.fire)
          mote(
            tree.x + tinder + Math.cos(angle) * radius + u * 0.23,
            a.y + 0.18 + u * lift,
            tree.z + Math.sin(angle) * radius,
            w,
            w * (steam ? 1.15 : 2.6),
            steam ? 0xb0e9eb : k % 3 ? 0xff781c : 0xffda57,
            t * 4 + k,
          )
        }
      }
    }
    glow.visible = lightCount > 0
    if (glow.visible) {
      halos.setDrawRange(0, lightCount)
      knots.needsUpdate = true
    }
    rocks.instanceMatrix.needsUpdate = sparks.instanceMatrix.needsUpdate = true
    if (sparks.instanceColor) sparks.instanceColor.needsUpdate = true
    return message
  }
  return { update, act, hint, state: () => zones }
}
