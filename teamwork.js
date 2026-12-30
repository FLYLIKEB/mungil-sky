import { gap, height } from './terrain.js'
import * as T from 'three'
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js'
import { islands, distance } from './flight.js'

const home = islands[0]
const start = { x: -3.1, z: 4.1, y: home.y + 0.36 }
const target = { x: -3.1, z: 7.3, y: home.y }
const gold = 0xe6bb69
const wood = 0x73462a

export function createTeamwork(scene) {
  // Bake the stationary fittings and the articulated pieces separately.
  const pieces = []
  function part(geometry, color, x, y, z, rotation = 0) {
    geometry.rotateY(rotation).translate(x, y, z)
    const g = geometry.index ? geometry.toNonIndexed() : geometry
    const tint = new T.Color(color)
    const c = new Float32Array(g.attributes.position.count * 3)
    for (let i = 0; i < c.length; i += 3) tint.toArray(c, i)
    g.setAttribute('color', new T.BufferAttribute(c, 3))
    pieces.push(g)
  }
  const box = (w, h, d, ...args) => part(new T.BoxGeometry(w, h, d), ...args)
  const mat = new T.MeshLambertMaterial({ vertexColors: true })
  function bake(name) {
    const mesh = new T.Mesh(mergeGeometries(pieces), mat)
    pieces.length = 0
    mesh.name = name
    mesh.castShadow = mesh.receiveShadow = true
    scene.add(mesh)
    return mesh
  }

  part(new T.CylinderGeometry(1.18, 1.28, 0.21, 16), 0x69776e, 0, 0.09, 0)
  for (let i = 0; i < 16; i++) {
    const angle = i * Math.PI / 8
    const x = Math.sin(angle), z = Math.cos(angle)
    box(0.12, 1.04, 0.12, wood, x * 1.1, 0.55, z * 1.1, angle)
    box(0.14, 0.1, 0.14, gold, x * 1.1, 1.05, z * 1.1, angle)
    box(0.46, 0.1, 0.08, 0x465e58, x * 1.1, 0.78, z * 1.1, angle)
  }
  const gate = bake('솔재 · 봉인 울타리')
  gate.position.copy(target)
  part(new T.CylinderGeometry(0.9, 0.97, 0.21, 24), gold, 0, 0.17, 0)
  part(new T.CylinderGeometry(0.79, 0.79, 0.22, 24), 0x236c68, 0, 0.18, 0)
  for (let i = 0; i < 6; i++) {
    const angle = i * Math.PI / 3
    part(new T.OctahedronGeometry(1).scale(0.12, 0.055, 0.31), gold,
      Math.sin(angle) * 0.35, 0.3, Math.cos(angle) * 0.35, angle)
  }
  const plate = bake('백합 발판')
  plate.position.copy(target)
  part(new T.DodecahedronGeometry(0.43), 0x778887, 0, 0, 0)
  for (const angle of [0, Math.PI / 2])
    part(new T.TorusGeometry(0.398, 0.035, 5, 14), gold, 0, 0, 0, angle)
  const stone = bake('황동 띠 무게추')
  box(1.22, 0.57, 0.81, wood, 0, 0.31, 0)
  box(1.08, 0.08, 0.69, gold, 0, 0.59, 0)
  for (const x of [-0.48, 0.48]) box(0.11, 0.62, 0.85, 0x293e42, x, 0.32, 0)
  const chest = bake('옛 나루의 공물함')
  chest.position.set(-5.28, home.y, 5.85)
  box(1.27, 0.22, 0.88, 0x985835, 0, 0, -0.44)
  for (const x of [-0.48, 0.48]) box(0.11, 0.25, 0.92, gold, x, 0, -0.44)
  box(0.22, 0.22, 0.1, gold, 0, -0.1, -0.9)
  const lid = bake('공물함 뚜껑')
  lid.position.copy(chest.position).add(new T.Vector3(0, 0.7, 0.44))

  // A visible silk tether marks the grab without changing either character rig.
  const cord = new T.Mesh(new T.CylinderGeometry(0.032, 0.032, 1, 6), new T.MeshBasicMaterial({ color: 0xffdf8e }))
  const hand = new T.Vector3(), grip = new T.Vector3(), up = new T.Vector3(0, 1, 0)
  cord.visible = false
  scene.add(cord)
  const spark = new T.InstancedMesh(new T.OctahedronGeometry(0.075),
    new T.MeshBasicMaterial({ color: 0xffda83 }), 18)
  scene.add(spark)
  spark.frustumCulled = false
  spark.visible = false
  const matrix = new T.Matrix4(), origin = new T.Vector3()
  let owner, held, flight, journey, burst = 0, opening = 0, age = 0
  function load(j) {
    if (journey === j) return
    journey = j
    owner = held = flight = null
    opening = j.teamSeal ? 1 : 0
    burst = 0
    stone.position.copy(j.teamSeal && j.teamStone ? { ...target, y: target.y + 0.45 } : start)
  }
  function flare(where) {
    origin.copy(where)
    burst = 1
  }
  function nearby(q, other) {
    return other && q.ground === other.ground && !other.auto && distance(q, other) < 2.65
  }
  function hint(q, other, j) {
    load(j)
    if (q.ground < 0 || q.auto || j.phase || flight) return ''
    if (owner === q) return q.ground === 0 && !j.teamSeal && distance(q, target) < 6
      ? '금빛 발판에 던지기' : '던지기'
    if (held === q) return '손 놓기'
    if (nearby(q, other)) return Math.hypot(q.vx, q.vz) > 1.6 ? '동료 밀기' : '동료 잡기'
    if (!j.teamSeal && q.ground === 0) {
      if (distance(q, stone.position) < 2.25) return '무게추 잡기'
      if (distance(q, target) < 4 || distance(q, chest.position) < 2) return '황동 띠 돌을 찾아보세요'
    }
    return ''
  }
  function release() {
    if (held === stone) stone.position.copy(start)
    else if (held && held.ground >= 0) held.y = height(islands[held.ground], held.x, held.z)
    owner = held = null
  }
  function act(q, other, j) {
    const label = hint(q, other, j)
    if (!label) return ''
    if (held === q) {
      release()
      return '손을 놓았다'
    }
    const pushing = !owner && nearby(q, other) && Math.hypot(q.vx, q.vz) > 1.6
    if (!owner && !pushing) {
      if (!nearby(q, other) && distance(q, stone.position) >= 2.25)
        return '황동 띠 돌이나 동료를 울타리 너머 발판에 던지세요'
      owner = q
      held = nearby(q, other) ? other : stone
      age = 0
      return (held === stone ? '무게추' : '동료') + '를 잡았다 · 다시 눌러 던지기'
    }
    const body = pushing ? other : held
    const from = body === stone ? stone.position : body
    const island = islands[q.ground]
    const aim = !j.teamSeal && q.ground === 0 && distance(q, target) < 6
    const speed = Math.hypot(q.vx, q.vz)
    const dx = speed > 1 ? q.vx : from.x - q.x
    const dz = speed > 1 ? q.vz : from.z - q.z
    const length = Math.hypot(dx, dz) || 1
    const reach = pushing ? 2.8 : 4.8
    const end = aim ? { ...target } : {
      x: q.x + reach * dx / length, z: q.z + reach * dz / length, y: island.y,
    }
    const rebound = aim && pushing
    const slip = gap(island, end.x, end.z) > -0.7 || rebound
    if (slip) {
      end.x = q.x * 0.75 + island.x * 0.25
      end.z = q.z * 0.75 + island.z * 0.25
    }
    end.y = height(island, end.x, end.z)
    flight = { body, from: new T.Vector3().copy(from), end, time: 0, pushing, slip,
      success: aim && !pushing, rebound, island: q.ground }
    owner = held = null
    return pushing ? '동료를 밀었다' : '하나, 둘, 셋!'
  }

  function update(t, dt, p, p2, j, active) {
    load(j)
    let result = ''
    const present = q => q === p || q === p2 || q === stone
    if (owner && (!active || !present(owner) || !present(held) || owner.ground < 0 || owner.auto ||
      (held !== stone && (held.auto || held.ground !== owner.ground || distance(owner, held) > 3.4)))) release()
    cord.visible = false
    if (owner) {
      age += dt
      if (held === stone) stone.position.set(owner.x, owner.y + 1.98 + Math.sin(t * 4) * 0.04, owner.z)
      else {
        const d = distance(owner, held) || 1
        held.x = owner.x + (held.x - owner.x) * 0.78 / d
        held.z = owner.z + (held.z - owner.z) * 0.78 / d
        held.y = owner.y + 0.72 * Math.min(1, age * 5)
      }
      hand.set(owner.x, owner.y + 1.04, owner.z)
      if (held === stone) grip.copy(stone.position)
      else grip.set(held.x, held.y + 0.77, held.z)
      cord.visible = true
      cord.position.lerpVectors(hand, grip, 0.5)
      cord.scale.y = hand.distanceTo(grip)
      cord.quaternion.setFromUnitVectors(up, grip.sub(hand).normalize())
      if (age > 12) release()
    }
    if (flight) {
      const f = flight, q = f.body, isStone = q === stone
      if (!active || !present(q) || (!isStone && (q.auto || q.ground !== f.island))) {
        if (isStone) stone.position.copy(start)
        else if (q.ground >= 0) q.y = height(islands[q.ground], q.x, q.z)
        flight = null
      } else {
        f.time += dt
        const u = Math.min(1, f.time / (f.pushing ? 0.38 : 0.82))
        const where = isStone ? stone.position : q
        const arc = 4 * u * (1 - u)
        where.x = T.MathUtils.lerp(f.from.x, f.end.x, u)
        where.z = T.MathUtils.lerp(f.from.z, f.end.z, u)
        if (f.rebound) {
          const fraction = Math.max(0, 1 - 1.32 / Math.max(1.32, distance(f.from, target)))
          where.x += (target.x - f.from.x) * fraction * arc
          where.z += (target.z - f.from.z) * fraction * arc
        }
        where.y = T.MathUtils.lerp(f.from.y, f.end.y + (isStone ? 0.45 : 0), u) + arc * (f.pushing ? 0.32 : 2.1)
        if (u === 1) {
          flight = null
          flare(where)
          if (f.success && !j.teamSeal) {
            j.teamSeal = true
            j.teamStone = isStone
            j.timber += 1
            j.leaves += 2
            j.water += 2
            result = '옛 나루의 봉인이 풀렸다 · 목재 1, 찻잎 2, 샘물 2'
          } else {
            if (isStone) stone.position.copy(start)
            result = f.slip ? '아차, 미끄러졌다! · 멈춰 잡고 높이 던지세요' :
              isStone ? '무게추가 돌아왔다 · 발판 가까이에서 던지세요' : '무사히 착지했다'
          }
        }
      }
    }
    if (active && !j.teamSeal) {
      for (const q of [p, p2]) {
        if (!q || q.ground !== 0 || q === flight?.body || q === held || q.auto) continue
        const d = distance(q, target)
        if (d < 1.43) {
          q.x = target.x + (d ? (q.x - target.x) / d : 0) * 1.43
          q.z = target.z + (d ? (q.z - target.z) / d : -1) * 1.43
        }
      }
    }
    if (j.teamSeal) opening = Math.min(1, opening + dt * 1.5)
    gate.position.y = home.y - opening * 1.25
    gate.visible = opening < 1
    lid.rotation.x = opening * 1.91
    plate.position.y = home.y - opening * 0.21
    stone.rotation.y = t * (held === stone ? 2 : 0.18)
    burst = Math.max(0, burst - dt)
    spark.visible = burst > 0
    if (burst) {
      for (let i = 0; i < spark.count; i++) {
        const angle = i * 2.4, r = (1 - burst) * (1 + i % 3 * 0.36)
        matrix.makeScale(burst, burst * 2.6, burst)
        matrix.setPosition(origin.x + Math.sin(angle) * r, origin.y + 0.5 + 5 * burst * (1 - burst), origin.z + Math.cos(angle) * r)
        spark.setMatrixAt(i, matrix)
      }
      spark.instanceMatrix.needsUpdate = true
    }
    return result
  }
  return { update, act, hint, state: () => ({
    held: held === stone ? 'stone' : held ? 'partner' : '',
    throwing: !!flight, solved: !!journey?.teamSeal, target, stone: stone.position.toArray(),
  }) }
}
