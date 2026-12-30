import { gap, height as elevation } from './terrain.js'
import { sceneryHit } from './scenery.js'
import { islands, distance } from './flight.js'
import { places } from './journey.js'

const { sin, cos, atan2, PI } = Math
const offset = (p, angle, r) => ({ x: p.x + r * sin(angle), z: p.z + r * cos(angle) })

// Obstacles are stored in world coordinates, heights relative to the turf.
// A segment with a radius covers the whole stride, including slow frames.
export function createFoxSpace(world, zones) {
  const fields = islands.map((home, i) => {
    const { fire, spring, resident, witness } = places[i]
    const solids = [...world.outcrops[i]]
    function add(p, r, height, dx = 0, dz = 0) {
      if (p) solids.push({ x: p.x + dx, z: p.z + dz, r, height })
    }
    add(fire, 0.66, 1.28, -0.41)
    add(fire, 0.68, 0.42, 0.69)
    add(spring, 0.57, 1.1, -0.27, -0.19)
    add(resident, 0.43, 1.97)
    if (i !== 4) add(resident, 0.45, 1.25, 0.83)
    add(witness, 0.42, 2)
    for (const tree of world.trees.slice(i * 2, i * 2 + 2)) {
      solids.push({ x: tree.x, z: tree.z, r: 0.39, get height() { return tree.felled ? 0.48 : 5 } })
    }
    // The deck and roof occupy the same bay throughout reconstruction.
    if (i === 3) for (let x = -2; x <= 2; x += 2)
      for (let z = -4.6; z <= -0.6; z += 2) add(fire, 1.44, 4.6, x, z)
    const rolling = { x: 0, z: 0, r: 0.65, height: 1.24 }
    solids.unshift(rolling)
    return { solids, rolling, home }
  })
  function field(i) {
    const f = fields[i]
    const rock = zones()[i].rock
    f.rolling.x = rock.x
    f.rolling.z = rock.z
    return f
  }
  function obstacle(f, a, b, pad, eye = false, exit = false) {
    const dx = b.x - a.x, dz = b.z - a.z
    const length = dx * dx + dz * dz || 1
    for (const o of f.solids) {
      const x = o.x - a.x, z = o.z - a.z, r = o.r + pad
      const u = Math.max(0, Math.min(1, (x * dx + z * dz) / length))
      const d2 = (x - u * dx) ** 2 + (z - u * dz) ** 2
      if (d2 >= r * r) continue
      // Old saves and free walking can leave a foot inside a baked rock.
      // Permit only a strictly outward path from an existing overlap.
      if (exit && x * dx + z * dz < 0) continue
      if (eye) {
        const entry = Math.max(0, u - Math.sqrt((r * r - d2) / length))
        if (a.y + entry * (b.y - a.y) > elevation(f.home,o.x,o.z) + o.height + pad) continue
      }
      return o
    }
    if (eye || length > 1) {
      const n = Math.ceil(Math.sqrt(length) * 2)
      for (let k = 1; k < n; k++) {
        const x = a.x + dx*k/n, z = a.z + dz*k/n
        const outside = gap(f.home, x, z) > -.27
        if (eye ? !outside && a.y + (b.y-a.y)*k/n < elevation(f.home,x,z)+pad : outside)
          return {x,z,r:.6}
      }
    }
    return sceneryHit(a,b,pad,eye)
  }
  function safe(f, p, edge = 0.85) {
    return gap(f.home, p.x, p.z) <= -edge && !obstacle(f, p, p, 0.24)
  }
  function pose(q, fox, kind) {
    if (q.ground < 0 || q.ground >= fields.length) return null
    const f = field(q.ground)
    if (!safe(f, q) || !safe(f, fox, 0.55) || obstacle(f, q, fox, 0.22)) return null
    const angle = atan2(fox.x - q.x, fox.z - q.z)
    for (const turn of [0, 1, -1, 2, -2, 3, -3, 4, -4]) {
      const heading = angle + turn * PI / 8
      const base = offset(q, heading, kind === 'play' ? 1.27 : 0.65)
      if (!safe(f, base, 1.08) || obstacle(f, q, base, 0.24) || obstacle(f, fox, base, 0.24)) continue
      const facing = heading + (kind === 'play' ? PI - 0.25 : PI / 2)
      const nose = offset(base, facing, 0.63), tail = offset(base, facing, -0.82)
      if (obstacle(f, tail, nose, 0.22) || obstacle(f, q, nose, 0.18)) continue
      return { base, heading, facing }
    }
    return null
  }
  // Follow a short tangent around a blocked line. Never steer the player.
  function waypoint(i, from, target) {
    const f = field(i)
    const hit = obstacle(f, from, target, 0.24)
    if (!hit) return target
    if (!safe(f, target, 0.35)) return null
    let best = null, cost = Infinity
    const angle = atan2(target.x - from.x, target.z - from.z)
    for (const side of [-1, 1]) for (const scale of [1, 1.5, 2.2, 3.2]) {
      const point = offset(hit, angle + side * PI / 2, (hit.r + 0.36) * scale)
      const length = distance(from, point) + distance(point, target)
      if (length >= cost || !safe(f, point, 1.1) || obstacle(f, from, point, 0.23) ||
          obstacle(f, point, target, 0.23)) continue
      best = point
      cost = length
    }
    if (best) return best
    // A corner or cluster can hide the far side of the first obstacle.
    // Search for a visible stepping stone that clears the next corner too.
    for (const len of [1.3, 2.5, 4]) {
      for (const turn of [1, -1, 2, -2, 3, -3, 4, -4, 5, -5]) {
        const point = offset(from, angle + turn * PI / 8, len)
        if (safe(f, point, 1.1) && !obstacle(f, from, point, 0.23) &&
            !obstacle(f, point, target, 0.23)) return point
      }
    }
    return null
  }
  function clearing(i, p) {
    const f = field(i)
    const inward = atan2(f.home.x - p.x, f.home.z - p.z)
    for (const len of [1.7, 2.6, 3.6]) {
      for (const turn of [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5]) {
        const point = offset(p, inward + turn * PI / 8, len)
        if (safe(f, point, 1.6) && !obstacle(f, point, point, 0.75) &&
            !obstacle(f, p, point, 0.28, false, true)) return point
      }
    }
    return null
  }
  // The tea camera sweeps from the front to the right of the hearth.
  // Keep the full resting pose clear, including the brush and the nose.
  function teaSeat(i, leader) {
    const f = field(i), fire = places[i].fire
    for (const [x, z] of [[-1.9, 1.45], [-2.3, 0], [2.5, -1.5], [-1.9, 2.8]]) {
      const seat = { x: fire.x + x, z: fire.z + z }
      if (distance(seat, leader) < 1.05 || !safe(f, seat, 1.2)) continue
      const yaw = atan2(0.66 - x, -0.52 - z)
      if (!obstacle(f, offset(seat, yaw, -0.9), offset(seat, yaw, 0.68), 0.29))
        return { ...seat, yaw }
    }
    return null
  }
  function landing(i, target, yaw) {
    const f = field(i)
    for (const r of [f.home.r - 2, f.home.r * 0.55, 2]) {
      for (let n = 0; n < 16; n++) {
        const point = offset(f.home, yaw + n * PI / 8, r)
        if (safe(f, point, 1.1) && !obstacle(f, point, target, 0.28)) return point
      }
    }
    return f.home
  }
  function view(i, a, b, eye) {
    const f = field(i)
    return !obstacle(f, a, eye, 0.15, true) && !obstacle(f, b, eye, 0.16, true)
  }
  return {
    solids: i => field(i).solids,
    pose, waypoint, view, clearing, landing, teaSeat,
    clear: (i, a, b) => !obstacle(field(i), a, b, 0.22),
    safe: (i, a) => safe(field(i), a),
  }
}

// Sweep around the subjects instead of lerping through their heads. Test the
// actual interpolated eye on entry and exit, including a user-dragged orbit.
export function frameFox(camera, space, p, fox, kind, angle, blend, observing = false) {
  const play = kind === 'play', belly = kind === 'belly'
  const hearth = p.ground === 0 && distance(p, islands[0]) < 1.5
  const eye = camera.position
  const x = (p.x + fox.x) / 2, z = (p.z + fox.z) / 2
  const start = atan2(eye.x - x, eye.z - z)
  const goal = atan2(fox.x - p.x, fox.z - p.z) +
    (play ? -1.18 : hearth ? 0.39 : belly ? 0.88 : 0.94) + angle
  const theta = start + atan2(sin(goal - start), cos(goal - start)) * blend
  const range = (play ? 2.55 : 2.34) * Math.max(1, (play ? 1.18 : 0.94) / camera.aspect)
  const r = Math.hypot(eye.x - x, eye.z - z) * (1 - blend) + range * blend
  const height = Math.max(p.y + 1, eye.y * (1 - blend) +
    (fox.y + (play ? 1.04 : belly ? 1.06 : hearth ? 1.75 : 1.34)) * blend)
  const a = { x: p.x, z: p.z, y: p.y + 0.75 }
  const b = { x: fox.x, z: fox.z, y: fox.y + (belly ? 0.31 : 0.43) }
  if (observing && space.view(p.ground, a, b, eye)) return
  for (const lift of [0, 1.1, 2.6, 4]) {
    for (const turn of [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7, 8]) {
      const yaw = theta + turn * PI / 8
      const span = r / (1 + lift * 0.3)
      eye.set(x + span * sin(yaw), height + lift, z + span * cos(yaw))
      if (space.view(p.ground, a, b, eye)) {
        camera.lookAt(x, p.y + 1.15 + ((play ? 0.65 : 0.57) - 1.15) * blend, z)
        return
      }
    }
  }
  eye.set(x, p.y + 4.5, z + 0.1)
  camera.lookAt(x, p.y + 0.5, z)
}
