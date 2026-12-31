import { homeSites, porch, visitAim, walkHeight } from './homes.js'
import { resolveScenery } from './scenery.js'
import { beachFloor } from './beaches.js'
import { radius, height, gap, routes } from './terrain.js'
export const names = ['솔재', '이슬터', '솔바람뜰', '빈 다실', '약초섬', '돌샘']
export const islands = [
  [0, 30, 0, 10],
  [-5, 21, -42, 10],
  [7, 27, -89, 11],
  [0, 32, -139, 13],
  [33, 29, 0, 9],
  [-28, 26, -89, 9],
].map(([x, y, z, r]) => ({ x, y, z, r }))
export const homes = homeSites(islands)
export const seals = islands
  .slice(1, 4)
  .map((a, i) => ({ ...a, x: a.x + [3, -4, 2][i], z: a.z + [1, -2, 1][i] }))
export const paths = [[1, 4], [2, 0], [3, 5, 1], [2], [0], [2]]
export const winds = [
  [0, 1],
  [1, 2],
  [2, 3],
  [0, 4],
  [2, 5],
].map(([from, to]) => {
  const a = islands[from],
    b = islands[to]
  return { x: (a.x + b.x) / 2, z: (a.z + b.z) / 2, y: Math.max(a.y, b.y) + 9, r: 6, from, to }
})
export const distance = (a, b) => Math.hypot(a.x - b.x, a.z - b.z)
// A deliberate fold is the only way to enter a manoeuvre. A normal cliff
// departure, automatic opening and a swimming dive never arm these controls.
function clearTricks(p) {
  p.folded = false
  p.canBank = false
  p.caughtJet = false
  p.plunge = p.surge = p.bank = p.trickTime = p.trickChain = 0
  p.trick = ''
}

function trick(p, name) {
  p.trick = name
  p.trickChain++
  p.trickTime = 2.4
}

function manoeuvre(p, dt, x, z) {
  p.surge = Math.max(0, p.surge - dt)
  p.trickTime = Math.max(0, p.trickTime - dt)
  p.bank *= Math.exp(-5 * dt)
  if (!p.trickTime) {
    p.trick = ''
    p.trickChain = 0
  }
  const input = Math.hypot(x, z)
  if (!p.glide) {
    if (p.folded && input >= .7 && p.vy < 0) {
      p.plunge = Math.min(1, p.plunge + dt * 2)
    } else p.plunge = Math.max(0, p.plunge - dt * 4)
    return
  }
  if (!p.surge || !p.canBank || input < .7) return
  const speed = Math.hypot(p.vx,p.vz)
  const cross = (p.vx*z-p.vz*x) / input
  const dot = (p.vx*x+p.vz*z) / input
  // Carry some momentum through a side turn. Reversing to brake is unchanged.
  if (speed > 9 && dot < .44*speed && Math.abs(cross) > .7*speed) {
    p.bank = Math.sign(cross)
    p.canBank = false
    const carry = Math.min(speed, 18) * .83 / input
    p.vx = x * carry + p.vx * .17
    p.vz = z * carry + p.vz * .17
    p.surge = Math.min(1.35, p.surge + .35)
    trick(p, '꽃잎 선회')
  }
}

export function reset(p, stage = 0, home = stage) {
  clearTricks(p)
  Object.assign(p, {
    ...islands[home],
    stage,
    vx: 0,
    vy: 0,
    vz: 0,
    ground: home,
    home,
    dest: paths[home][0],
    glide: false,
    auto: false,
    boost: false,
    queued: false,
    leaving: false,
    returnInland: null,
    rescueWind: false,
    lifting: false,
    won: stage === 3,
    swim: false,
    climb: false,
    wall: -1,
    dive: 0,
    grip: 0,
    splashAge: -1,
  })
}
export function action(p) {
  if (porch(homes[p.ground],p)) {
    p.leaving=true
    return
  }
  if (p.swim) {
    p.dive = 1.15
    return
  }
  if (p.climb) {
    const a = islands[p.wall]
    const push = 12 / distance(p, a)
    p.vx = (p.x - a.x) * push
    p.vz = (p.z - a.z) * push
    p.vy = 9
    p.climb = false
    p.wall = -1
    p.splashAge = -1
    return
  }
  if (p.ground >= 0) {
    p.queued = gap(islands[p.ground],p.x,p.z) > -1.7
    p.vy = 7
    p.ground = -1
  } else {
    p.queued = false
    p.glide = !p.glide
    if (!p.glide) {
      p.folded = !p.auto
      p.plunge = p.surge = p.bank = 0
    } else {
      if (!p.auto && p.folded && p.plunge >= .78 && p.vy < -7) {
        // Trade the fall for speed, without turning a folded glide into free altitude.
        p.surge = .8 + .4*p.plunge
        p.vy = Math.max(p.vy, -2.4)
        p.canBank = true
        p.caughtJet = false
        trick(p, '백합 가속')
      }
      p.folded = false
      p.plunge = 0
    }
  }
}
// Swimming, climbing and low-altitude gliding use the same shoreline.
export function waterTarget(p) {
  let index = 0,
    nearest = Infinity
  for (const [i, a] of islands.entries()) {
    const d = gap(a,p.x,p.z) - 0.55
    if (d < nearest) {
      index = i
      nearest = d
    }
  }
  const a = islands[index],
    d = distance(p, a)
  return { index, dx: d ? (a.x - p.x) / d : 1, dz: d ? (a.z - p.z) / d : 0, distance: Math.max(0, nearest) }
}

function swimStep(p, dt, x, z) {
  const blend = 1 - Math.exp(-7 * dt)
  p.vx += (x * 7 - p.vx) * blend
  p.vz += (z * 7 - p.vz) * blend
  p.x += p.vx * dt
  p.z += p.vz * dt
  p.dive = Math.max(0, p.dive - dt)
  const level = -15.9 - (p.dive > 0 ? 2.5 * Math.sin((Math.PI * p.dive) / 1.15) : 0)
  p.vy = ((level - p.y) * blend) / dt
  p.y += p.vy * dt
  const { index, dx, dz, distance: gap } = waterTarget(p)
  const a = islands[index]
  if (gap === 0) {
    const edge = radius(a,Math.atan2(-dz,-dx)) + .55
    p.x = a.x - dx * edge
    p.z = a.z - dz * edge
    const inward = Math.max(0, p.vx * dx + p.vz * dz)
    p.vx -= inward * dx
    p.vz -= inward * dz
  }
  p.y = Math.max(p.y,beachFloor(a,p.x,p.z))
  p.grip = gap <= 0.22 && x * dx + z * dz >= 0.3 && !p.dive && p.y >= -16.15 ? p.grip + dt : 0
  if (p.grip >= 0.16) {
    p.swim = false
    p.climb = true
    p.wall = index
    p.grip = p.vx = p.vy = p.vz = 0
  }
}

function climbStep(p, dt, x, z) {
  const a = islands[p.wall],
    d = distance(p, a)
  const dx = (a.x - p.x) / d,
    dz = (a.z - p.z) / d
  const input = x * dx + z * dz
  p.vy = input >= 0.3 ? 6.5 * Math.min(1, input * 1.6) : 0
  p.y += p.vy * dt
  // Ease over the lip during the last metre, without a teleport at the top.
  const edge = radius(a,Math.atan2(-dz,-dx))
  const top = height(a,a.x-dx*edge,a.z-dz*edge)
  const rim = edge + 0.55 - 1.35 * Math.max(0, Math.min(1, p.y - top + 1))
  p.x = a.x - dx * rim
  p.z = a.z - dz * rim
  if (p.y < top) return
  const index = p.wall
  if (p.home !== index) p.dest = paths[index][0]
  p.ground = p.home = index
  p.y = height(a,p.x,p.z)
  p.vy = 0
  p.wall = -1
  p.climb = false
  p.splashAge = -1
  return 'summit'
}

// Join a downhill trail before lining up with the original wind lane.
// The nearest bend moves with the pilot, so guidance can resume mid-hike.
const trails = islands.map(a => routes(a).slice(0,2))
function downhill(p) {
  const site=homes[p.ground]
  if (porch(site,p)) return visitAim(site,p,false)
  let closest = Infinity, aim = islands[p.home]
  for (const path of trails[p.home]) {
    for (let i=0; i<path.length; i++) {
      const d = distance(p,path[i])
      if (d >= closest) continue
      closest = d
      aim = path[Math.max(0,i-8)]
    }
  }
  return aim
}

export function step(p, dt, x, z) {
  if (p.splashAge >= 0) p.splashAge += dt
  if (p.swim || p.climb) {
    if (p.auto) {
      reset(p, p.stage, p.home)
      return 'rescue'
    }
    if (p.swim) {
      if (dt > 0) swimStep(p, dt, x, z)
      return
    }
    return climbStep(p, dt, x, z)
  }
  const target = islands[p.dest],
    air = p.ground < 0
  if (p.auto) {
    const home = islands[p.home]
    // Below the rear lip, route through a local return gust before crossing the island.
    const rear = (p.x - home.x) * (target.x - home.x) + (p.z - home.z) * (target.z - home.z) < 0
    // Below eight metres, even a lateral detour around the cliff can exhaust
    // the remaining glide time before the route's updraft is reached.
    if (air && ((rear && p.y < home.y - 0.2) || p.y < 8)) p.rescueWind = true
    if (!air || p.y > home.y + 12) p.rescueWind = false
    const jet = winds.find(
      (w) => (w.from === p.home && w.to === p.dest) || (w.to === p.home && w.from === p.dest),
    )
    if (
      air &&
      jet &&
      p.y < target.y + 2 &&
      distance(p, target) > target.r &&
      (p.y < target.y || distance(p, jet) < 6)
    )
      p.lifting = true
    if (!air || p.y >= target.y + 5) p.lifting = false
    if (p.rescueWind) {
      p.glide = true
      p.lifting = true
    }
    // Approach the wind lane through the flat harbour, never cut straight
    // across the cove between two headlands or turn around at the lip.
    if (air) p.returnInland = null
    else if (distance(p,home)<home.r-.6) p.returnInland = false
    else p.returnInland ??= distance(p,home)>home.r+1.5
    const aim = p.rescueWind
      ? p
      : p.returnInland
        ? downhill(p)
        : p.lifting && jet
          ? jet
          : p.ground === p.stage + 1 && p.stage < 3
            ? seals[p.stage]
            : target
    const k = Math.max(5, distance(p, aim))
    x = (aim.x - p.x) / k
    z = (aim.z - p.z) / k
    if (air && p.vy < 0 && p.y < islands[p.home].y - 1.4) p.glide = true
  }
  if (!p.auto) {
    p.returnInland = null
    p.rescueWind = false
    p.lifting = false
  }
  if (p.leaving) {
    const site=homes[p.ground]
    if (p.auto || x || z || !porch(site,p)) p.leaving=false
    else {
      const aim=site.local(p).v>3.6 ? site.at(0,4.65) : visitAim(site,p,false),d=Math.max(1.8,distance(p,aim))
      x=(aim.x-p.x)/d
      z=(aim.z-p.z)/d
    }
  }
  if (p.queued && p.vy < 0) {
    p.queued = false
    p.glide = true
  }
  if (air && !p.auto) manoeuvre(p, dt, x, z)
  else if (p.folded || p.surge || p.trickTime || p.bank) clearTricks(p)
  const speed = air ? (p.glide ? 12 + 7*Math.min(1,p.surge*2) : 14 + 4*p.plunge) : 9
  const blend = 1 - Math.exp(-(air ? 5 : 12) * dt)
  p.vx += (x * speed - p.vx) * blend
  p.vz += (z * speed - p.vz) * blend
  const oldX = p.x, oldZ = p.z
  p.x += dt * p.vx
  p.z += dt * p.vz
  resolveScenery(p)
  if (!air) {
    const a = islands[p.ground]
    if (gap(a,p.x,p.z)>0) p.ground = -1
    else p.y = walkHeight(homes[p.ground],p,height(a,p.x,p.z))
  }
  if (p.ground < 0) {
    const old = p.y
    const current = winds.find((w) => distance(w, p) < w.r && p.y > 0 && p.y < w.y)
    if ((current || p.rescueWind) && p.glide) {
      if (p.surge && current && !p.caughtJet) {
        p.caughtJet = true
        p.surge = Math.min(1.35, p.surge + .45)
        trick(p, '바람 타기')
      }
      const riding = p.caughtJet && p.surge > 0
      p.vy = Math.min(riding ? 17 : 14, p.vy + dt * (riding ? 84 : 58))
      p.boost = true
    } else if (p.glide) {
      p.vy += (-3.4 - p.vy) * (1 - Math.exp(-4 * dt))
    } else p.vy = Math.max(-29 - 8*p.plunge, p.vy - (23 + 18*p.plunge) * dt)
    p.y += dt * p.vy
    for (const [i, a] of islands.entries()) {
      if (gap(a,p.x,p.z)>0) continue
      const floor = height(a,p.x,p.z)
      // Test the previous sample too: a rising slope can meet a glider
      // even when the old foot height is below the *new* sample.
      if (old >= height(a,oldX,oldZ)-.02 && p.y <= floor) {
        clearTricks(p)
        p.queued = false
        p.lifting = false
        const moved = i !== p.home
        p.ground = p.home = i
        p.y = floor
        p.vy = 0
        p.glide = false
        p.boost = false
        if (moved) {
          p.dest = paths[i][0]
          if (i !== p.stage + 1 || p.stage === 3) p.auto = false
        }
        break
      }
    }
    // A low approach should meet the cliff, never fly through its rock.
    if (p.ground < 0)
      for (const a of islands) {
        const d = distance(p, a)
        const edge = radius(a,Math.atan2(p.z-a.z,p.x-a.x)) + .55
        // A pilot still brushing the outer lip needs room to walk off it.
        const clearance = d >= edge - .55 ? .2 : 0
        if (d < edge && d > 0 && p.y < height(a,p.x,p.z) - clearance) {
          p.x = a.x + ((p.x - a.x) * edge) / d
          p.z = a.z + ((p.z - a.z) * edge) / d
        }
      }
    if (p.y <= -15 && p.cinematic) {
      clearTricks(p)
      Object.assign(p, {
        y: -15,
        vy: 0,
        swim: true,
        splashAge: 0,
        glide: false,
        auto: false,
        queued: false,
        boost: false,
        rescueWind: false,
        lifting: false,
      })
      return 'splash'
    }
    if (p.y <= -15 || islands.every(a => distance(p,a) > 72)) {
      reset(p, p.stage, p.home)
      return 'rescue'
    }
  }
  if (p.stage < 3 && p.ground === p.stage + 1 && distance(p, seals[p.stage]) < 1.9) {
    p.stage = p.ground
    p.auto = false
    p.won = p.stage === 3
    return 'seal'
  }
}
