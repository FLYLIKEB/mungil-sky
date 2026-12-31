import * as T from 'three'
import { streams, bank } from './environment.js'

const { sin, cos, atan2, hypot, min, max, PI } = Math
const SEA = -15

// Plain animal reflex. A hand in the water draws them in, a still figure on
// the bank lets them drift closer, a running step or a jump scatters them.
export function mood(gap, speed, fear, hand) {
  if (fear > 0) return 'flee'
  if (hand) return 'hand'
  if (gap < 4 && speed > 6) return 'startle'
  if (gap < 4.6 && speed < 4.5) return 'gather'
  return 'idle'
}

// Three fish in every stream and a small school that keeps a swimmer company.
// One instanced draw for the fish, one for ripples, one for droplets.
export function createFish(scene, sound) {
  const source = scene.userData.visitor.geometry
  const shape = new T.BufferGeometry()
  shape.setAttribute('position', source.attributes.position)
  shape.setAttribute('color', source.attributes.tint)
  shape.computeVertexNormals()
  const fishes = []
  streams.forEach((s, i) => {
    for (const k of [0.3, 0.55, 0.8]) {
      const home = { x: s.spring.x + s.dx * s.length * k, z: s.spring.z + s.dz * s.length * k }
      fishes.push({ brook: s, island: i, home, y: s.spring.y + 0.12, size: 0.42, ...home, vx: 0, vz: 0, yaw: 0, fear: 0, phase: k * 9 + i })
    }
  })
  const school = []
  for (let n = 0; n < 7; n++) {
    const f = { island: -1, home: null, y: SEA, size: 0.42 + 0.05 * (n % 3), x: 0, z: 0, vx: 0, vz: 0, yaw: 0, fear: 0, phase: n * 1.7, slot: n }
    school.push(f)
    fishes.push(f)
  }
  const mesh = new T.InstancedMesh(shape, new T.MeshLambertMaterial({ vertexColors: true, transparent: true, opacity: 0.86 }), fishes.length)
  mesh.frustumCulled = false
  mesh.renderOrder = 2
  scene.add(mesh)

  const glow = (geometry, count) => {
    const m = new T.InstancedMesh(geometry, new T.MeshBasicMaterial({ transparent: true, depthWrite: false, blending: T.AdditiveBlending }), count)
    m.frustumCulled = false
    m.renderOrder = 3
    m.instanceMatrix.setUsage(T.DynamicDrawUsage)
    scene.add(m)
    return m
  }
  const rings = glow(new T.RingGeometry(0.86, 1, 28).rotateX(-PI / 2), 8)
  const drops = glow(new T.IcosahedronGeometry(0.028, 0), 18)
  const ripples = Array.from({ length: 8 }, () => ({ x: 0, y: 0, z: 0, size: 0, age: 9 }))
  const beads = Array.from({ length: 18 }, () => ({ x: 0, y: 0, z: 0, vx: 0, vy: 0, vz: 0, fall: 0, age: 9 }))
  let ring = 0, bead = 0
  // Under the surface the droplets become rising air beads.
  function ripple(x, y, z, size = 0.5, splash = 0, bubbles = false) {
    if (!bubbles) Object.assign(ripples[ring++ % 8], { x, y, z, size, age: 0 })
    for (let n = 0; n < splash; n++) {
      const a = n * 2.4 + x
      Object.assign(beads[bead++ % 18], { x, y, z, vx: cos(a) * 0.6, vy: 1.4 + 0.3 * (n % 3), vz: sin(a) * 0.6, age: 0, fall: bubbles ? -1.2 : 4.5 })
    }
  }

  // Nearest point of the player's island stream, as a bond target.
  const brookTarget = { name: '물고기', brook: true, island: -1, alarm: 0, cooldown: 0, root: new T.Object3D() }
  scene.userData.brook = (p) => {
    if (p.ground < 0) return null
    const s = streams[p.ground]
    if (bank(p, s) > 1.45) return null
    const u = T.MathUtils.clamp((p.x - s.spring.x) * s.dx + (p.z - s.spring.z) * s.dz, 0.4, s.length - 0.4)
    brookTarget.island = p.ground
    brookTarget.root.position.set(s.spring.x + s.dx * u, s.spring.y, s.spring.z + s.dz * u)
    return brookTarget
  }

  const dummy = new T.Object3D(), color = new T.Color(), hand = new T.Vector3()
  function show(inst, k, a) {
    dummy.rotation.set(0, 0, 0)
    dummy.updateMatrix()
    inst.setMatrixAt(k, dummy.matrix)
    inst.setColorAt(k, color.setRGB(0.55 * a, 0.75 * a, 0.72 * a))
    inst.instanceMatrix.needsUpdate = true
    inst.instanceColor.needsUpdate = true
  }
  let company = 0, rest = 0, wasSwim = false, lastKind = '', nibble = 0, scatterCue = false
  const seen = { gather: 0, hand: 0, flee: 0, school: 0, beside: 0, nearest: Infinity }
  function update(t, dt, p, bond, hero) {
    const speed = hypot(p.vx, p.vz)
    const touching = bond.name === '물고기' && !!bond.kind
    if (touching) {
      const arm = hero.teaRig.limbs[1].arm
      arm.updateWorldMatrix(true, false)
      arm.localToWorld(hand.set(0, -0.46, 0))
      const s = !p.swim && streams[p.ground]
      if (s) {
        // The fingertips dip at the bank; the fish answer in the open water beside them.
        const u = (hand.x - s.spring.x) * s.dx + (hand.z - s.spring.z) * s.dz
        const across = T.MathUtils.clamp((hand.x - s.spring.x) * -s.dz + (hand.z - s.spring.z) * s.dx, -0.36, 0.36)
        hand.set(s.spring.x + s.dx * u - s.dz * across, s.spring.y + 0.1, s.spring.z + s.dz * u + s.dx * across)
      }
    }
    if (touching && bond.kind !== lastKind) {
      sound?.cue('ripple')
      const under = p.swim && p.y < -16.6
      ripple(hand.x, under ? hand.y : p.swim ? SEA + 0.01 : hand.y, hand.z, 0.4, 6, under)
    }
    lastKind = touching ? bond.kind : ''
    if (touching && (nibble -= dt) < 0) {
      nibble = 1.1
      if (!p.swim || p.y > -16.6) ripple(hand.x, p.swim ? SEA + 0.01 : hand.y, hand.z, 0.22)
    }
    // The school joins a swimmer for a while, drifts off, and returns later.
    if (p.swim && !wasSwim && rest <= 0) {
      company = 16
      school.forEach((f, n) => Object.assign(f, { x: p.x + 5 * cos(n), z: p.z + 5 * sin(n), vx: 0, vz: 0, fear: 0 }))
    }
    wasSwim = p.swim
    if (company > 0 && ((company -= dt) <= 0 || !p.swim)) {
      company = 0
      rest = 24
    }
    rest = max(0, rest - dt)
    const deep = p.y < -16.6
    let index = 0, startled = null
    Object.assign(seen, { gather: 0, hand: 0, flee: 0, school: 0, beside: 0, nearest: Infinity })
    for (const f of fishes) {
      const sea = !f.brook
      const live = sea ? company > 0 || f.fade > 0 : f.island === p.ground || hypot(f.x - p.x, f.z - p.z) < 60
      f.fade = T.MathUtils.clamp((f.fade || 0) + (sea && company <= 0 ? -dt : dt) * 0.8, 0, 1)
      if (!live || (sea && f.fade <= 0)) {
        dummy.scale.setScalar(0)
        dummy.updateMatrix()
        mesh.setMatrixAt(index++, dummy.matrix)
        continue
      }
      const gap = hypot(f.x - p.x, f.z - p.z)
      const near = sea ? p.swim : p.ground === f.island
      f.fear = max(0, f.fear - dt)
      let m = near ? mood(gap, sea ? 0 : speed, f.fear, touching && (sea || bond.kind)) : 'idle'
      if (m === 'startle' || (!sea && near && p.vy > 3 && gap < 4)) {
        f.fear = 2.4
        startled = f
        m = 'flee'
      }
      if (m in seen) seen[m]++
      if (sea) seen.school++, (seen.beside = max(seen.beside, gap))
      else seen.nearest = min(seen.nearest, gap)
      const swirl = t * (sea ? 0.9 : 1.6) + f.phase
      let gx, gz, pace
      if (m === 'flee') {
        const d = max(0.01, gap)
        gx = f.x + ((f.x - p.x) / d) * 3
        gz = f.z + ((f.z - p.z) / d) * 3
        pace = 3.2
      } else if (m === 'hand') {
        const r = sea ? 0.5 + 0.12 * (f.slot % 3) : 0.28
        gx = hand.x + r * cos(swirl * 1.4)
        gz = hand.z + r * sin(swirl * 1.4)
        pace = 1.4
      } else if (sea) {
        // Swim alongside, a little behind and to the side, never in front of the face.
        const side = (f.slot % 2 ? 1 : -1) * (0.9 + 0.3 * (f.slot >> 1))
        const heading = speed > 0.4 ? atan2(p.vx, p.vz) : hero.root.rotation.y
        const back = -0.4 - 0.35 * (f.slot >> 1)
        gx = p.x + side * cos(heading) + back * sin(heading) + 0.2 * sin(swirl)
        gz = p.z - side * sin(heading) + back * cos(heading) + 0.2 * cos(swirl)
        pace = max(1.5, speed + min(4, gap * 2))
      } else if (m === 'gather') {
        // Hold in the open water a little to the side of the figure on the bank, on their own side.
        const s = f.brook, near = (p.x - s.spring.x) * s.dx + (p.z - s.spring.z) * s.dz
        const home = (f.home.x - s.spring.x) * s.dx + (f.home.z - s.spring.z) * s.dz
        const u = near + (home > near ? 0.9 : -0.9)
        gx = s.spring.x + s.dx * u + 0.3 * cos(swirl)
        gz = s.spring.z + s.dz * u + 0.3 * sin(swirl)
        pace = 0.7
      } else {
        gx = f.home.x + 0.5 * f.brook.dx * sin(swirl * 0.4)
        gz = f.home.z + 0.5 * f.brook.dz * sin(swirl * 0.4)
        pace = 0.45
      }
      const dx = gx - f.x, dz = gz - f.z, d = hypot(dx, dz)
      const w = 1 - Math.exp(-3 * dt)
      const v = min(pace, d * 2)
      f.vx += ((d ? (dx / d) * v : 0) - f.vx) * w
      f.vz += ((d ? (dz / d) * v : 0) - f.vz) * w
      f.x += f.vx * dt
      f.z += f.vz * dt
      if (f.brook) {
        // Stay inside the wet strip of the stream bed.
        const s = f.brook
        const u = T.MathUtils.clamp((f.x - s.spring.x) * s.dx + (f.z - s.spring.z) * s.dz, 0.2, s.length - 0.2)
        const across = T.MathUtils.clamp((f.x - s.spring.x) * -s.dz + (f.z - s.spring.z) * s.dx, -0.48, 0.48)
        f.x = s.spring.x + s.dx * u - s.dz * across
        f.z = s.spring.z + s.dz * u + s.dx * across
      }
      const moving = hypot(f.vx, f.vz)
      if (moving > 0.05) f.yaw += atan2(sin(atan2(-f.vz, f.vx) - f.yaw), cos(atan2(-f.vz, f.vx) - f.yaw)) * min(1, dt * 6)
      // At the surface only the backs and fins break the water beside the swimmer.
      const y = sea ? (deep ? p.y + 0.35 + 0.15 * sin(swirl) : SEA - 0.05 + 0.025 * sin(swirl * 1.3)) : f.y
      dummy.position.set(f.x, m === 'hand' && sea && deep ? hand.y - 0.05 + 0.04 * sin(swirl * 2) : y, f.z)
      dummy.rotation.set(0, f.yaw + 0.18 * sin(t * (4 + moving * 3) + f.phase), 0)
      dummy.scale.setScalar(f.size * (sea ? f.fade * (deep ? 0.6 : 1) : 1))
      dummy.updateMatrix()
      mesh.setMatrixAt(index, dummy.matrix)
      mesh.setColorAt(index++, color.setScalar(1))
    }
    mesh.instanceMatrix.needsUpdate = true
    if (mesh.instanceColor) mesh.instanceColor.needsUpdate = true
    if (startled && !scatterCue) {
      ripple(startled.x, startled.y + 0.01, startled.z, 0.6)
      sound?.cue('ripple')
    }
    scatterCue = !!startled
    for (const [k, r] of ripples.entries()) {
      const a = max(0, 1 - (r.age += dt) / 1.3)
      dummy.position.set(r.x, r.y, r.z)
      dummy.scale.setScalar(a ? r.size * (0.3 + r.age * 1.1) : 0)
      show(rings, k, a)
    }
    for (const [k, r] of beads.entries()) {
      const a = max(0, 1 - (r.age += dt) / 0.7)
      r.vy -= r.fall * dt
      dummy.position.set((r.x += r.vx * dt), (r.y += r.vy * dt), (r.z += r.vz * dt))
      dummy.scale.setScalar(a ? 1 : 0)
      show(drops, k, a)
    }
  }
  update.state = () => ({ ...seen })
  return update
}
