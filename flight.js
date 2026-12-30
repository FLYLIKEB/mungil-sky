export const islands = [
  [0, 30, 0, 10],
  [-5, 21, -42, 10],
  [7, 27, -89, 11],
  [0, 32, -139, 13],
].map(([x, y, z, r]) => ({ x, y, z, r }))
export const seals = islands
  .slice(1)
  .map((a, i) => ({ ...a, x: a.x + [3, -4, 2][i], z: a.z + [1, -2, 1][i] }))
export const winds = islands.slice(1).map((b, i) => {
  const a = islands[i]
  return { x: (a.x + b.x) / 2, z: (a.z + b.z) / 2, y: b.y + 8, r: 6 }
})
export const distance = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
export function reset(p, stage = 0) {
  Object.assign(p, {
    ...islands[stage],
    stage,
    vx: 0,
    vy: 0,
    vz: 0,
    ground: stage,
    glide: false,
    auto: false,
    boost: false,
    won: false,
  })
}
export function action(p) {
  if (p.ground >= 0) {
    p.vy = 7
    p.ground = -1
  } else p.glide = !p.glide
}
export function step(p, dt, x, z) {
  if (p.won) return
  const target = islands[p.stage + 1],
    wind = winds[p.stage]
  const air = p.ground < 0
  if (p.auto) {
    const aim = p.ground === p.stage + 1 ? seals[p.stage] : p.stage && !p.boost ? wind : target
    const k = Math.max(aim === wind ? 1 : 5, distance(p, aim))
    x = (aim.x - p.x) / k
    z = (aim.z - p.z) / k
    if (air && p.vy < 0 && p.y < islands[p.stage].y - 1.6) p.glide = true
  }
  const speed = air ? (p.glide ? 12 : 14) : 9
  const blend = 1 - Math.exp(-(air ? 5 : 12) * dt)
  p.vx += (x * speed - p.vx) * blend
  p.vz += (z * speed - p.vz) * blend
  p.x += dt * p.vx
  p.z += dt * p.vz
  if (!air && distance(p, islands[p.ground]) > islands[p.ground].r) p.ground = -1
  if (p.ground < 0) {
    const old = p.y
    const current = winds.find((w) => distance(w, p) < w.r && p.y > w.y - 39 && p.y < w.y)
    if (current && p.glide) {
      p.vy = Math.min(13, p.vy + dt * 54)
      if (current === wind) p.boost = true
    } else if (p.glide) {
      p.vy += (-3.4 - p.vy) * (1 - Math.exp(-4 * dt))
    } else p.vy = Math.max(-29, p.vy - 23 * dt)
    p.y += dt * p.vy
    for (const [i, a] of islands.entries()) {
      if (distance(a, p) <= a.r && old >= a.y && p.y <= a.y && p.vy <= 0) {
        p.ground = i
        p.y = a.y
        p.vy = 0
        p.glide = false
        break
      }
    }
    if (p.y < 0 || distance(p, islands[p.stage]) > 105) {
      reset(p, p.stage)
      return 'rescue'
    }
  }
  if (p.ground === p.stage + 1 && distance(p, seals[p.stage]) < 1.9) {
    p.stage = p.ground
    p.boost = false
    p.auto = false
    p.won = p.stage === islands.length - 1
    return 'seal'
  }
}
