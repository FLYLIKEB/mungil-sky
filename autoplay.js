// Use the same movement vector, flight controller and buttons as manual play.
// No item grants, teleportation, skipped damage or direct writes to progression.
import { inside, visitAim } from './homes.js'
import { homes, islands, paths, distance, waterTarget, names } from './flight.js'
import { places, near, guestSpot, canParry } from './journey.js'
export function createTour(click, trees, wildlife = null) {
  let running = false,
    tasks = [],
    home = -1,
    wait = 0,
    age = 0,
    label = '',
    route = 0,
    flying = false,
    tea = '',
    clearing = null,
    played = false,
    pushed = false,
    pending = null,
    laps = 0
  const flights = []
  // On the return from the hall, fetch the potter's spring water before
  // retracing the southern route. A completed request never schedules a cup.
  const circuit = [0, 4, 0, 1, 2, 3, 2, 5, 2, 1]
  function toggle(p, on) {
    running = on
    p.auto = false
    tasks = []
    pending = null
    flights.length = 0
    wait = age = 0
    home = -1
    route = 0
    flying = false
    clearing = null
    played = pushed = false
    laps = 0
    tea = ''
    label = '산책'
  }
  function plan(p, j) {
    home = p.ground
    clearing = null
    const next = circuit.indexOf(home)
    if (circuit[route] !== home) route = Math.max(0, next)
    const quest = places[home].resident && !j.questDone?.[home]
    const first = !j.finished
    const fox = wildlife?.spot(j)
    tasks = []
    tea = ''
    // Each visit has a reason. Do not spend quest supplies on an idle cup.
    if (home === 0 && !j.cups && !j.water) tasks.push('샘물')
    if (home === 0 && !pushed && !j.kills) tasks.push('바위 굴리기')
    if (j.foes[home].hp && [0, 1, 4].includes(home)) tasks.push('길 열기')
    if (fox && (fox.island === home || fox.tamed) && !played && (home === 0 || !first))
      tasks.push('여우와 친해지기', '배 쓰다듬기', '여우와 놀기')
    if (quest && !j.questStarted?.[home]) tasks.push('이야기')
    if (home === 0 && !j.felled.length) tasks.push('벌목')
    if (home === 1 && quest && !j.questTea?.[1]) tea = 'matcha'
    if (home === 2 && quest && j.spring && !j.questTea?.[2]) tea = 'oolong'
    if (home === 4 && quest && !j.questTea?.firstGreen) tea = 'green'
    if (home === 0 && j.questTea?.firstGreen && !j.questTea[4]) tea = 'green'
    if (home === 0 && first && !j.cups) tea = 'green'
    if (home === 3 && p.won) {
      if (j.build < 3) tasks.push('재건')
      if (first) tea = 'red'
      else if (j.promise !== undefined && !j.sharedTea) tea = 'white'
    }
    if (
      (home === 4 && !j.herbs) ||
      (home === 5 && !j.spring) ||
      (tea && (!j.water || !j.leaves)) ||
      (home === 0 && quest && j.leaves < 2)
    ) {
      if (!tasks.includes('샘물')) tasks.push('샘물')
    }
    if (quest && home === 0) tasks.push('답례')
    if (tea) tasks.push('차 한 잔')
    if (quest && home !== 0 && (ready(j) || tea === 'oolong' || tea === 'matcha')) tasks.push('답례')
    if (home === 3 && p.won && !j.introduced) tasks.push('손님')
    if (!first && places[home].witness && !j.memories?.[home] && !quest) tasks.push('찻길의 기억')
    if (!first && !tasks.length) tasks.push('산길 탐방')
    tasks.push('출발')
  }
  function ready(j) {
    if (!j.questStarted?.[home] || j.questDone?.[home]) return false
    return home === 0 ? j.leaves >= 2 : !!j.questTea?.[home]
  }
  function update(dt, p, j, mode, narrating = false, companion = null) {
    if (!running) return
    wait -= dt
    const threat = j.foes[p.ground]
    if (wait > 0 && !(mode === 'play' && threat?.active && canParry(p, j, threat))) return
    function act(id, delay = 0.4) {
      wait = delay
      click(id)
    }
    function done() {
      clearing = null
      tasks.shift()
      age = 0
      wait = 0.22
    }
    if (mode === 'end') {
      act('continue', 1)
      return
    }
    if (mode === 'talk') {
      act('nextLine', 0.25)
      return
    }
    if (mode !== 'play') return
    if (j.phase) {
      if (j.phase === 'build') {
        if (j.timber) act('openHall', 1.35)
        else act('leave')
      } else if (j.phase === 'choose') {
        // A rejected selection stays on the chooser. Never retry it indefinitely.
        if (tea && j.leaves && j.water) act(tea)
        else act('leave')
        tea = ''
      }
      return
    }
    function walk(a) {
      const d = Math.max(1.8, distance(p, a))
      return { x: (a.x - p.x) / d, z: (a.z - p.z) / d }
    }
    if (p.swim || p.climb) {
      label = '물가에서 등반'
      const a = waterTarget(p)
      return { x: a.dx, z: a.dz }
    }
    if (p.ground < 0) {
      p.auto = true
      flying = true
      return
    }
    // Arrival, not departure, commits an itinerary step. A gust that puts
    // us back on the departure island never repeats that island's errands.
    if (pending && p.ground === pending.from && !p.auto) {
      pending.retries++
      label = '다시 이륙 · ' + names[pending.to]
      p.dest = pending.to
      act('guide', 0.1)
      return
    }
    if (p.auto) return
    if (pending) {
      flights.push({ ...pending, landed: p.ground })
      if (flights.length > 24) flights.shift()
      if (p.ground === pending.to) {
        route = pending.next
        if (route === 0) {
          laps++
          played = false
        }
      }
      pending = null
    }
    if (flying && p.ground === home) {
      flying = false
      tasks = ['출발']
    }
    if (home !== p.ground || flying) {
      plan(p, j)
      flying = false
      age = 0
    }
    const a = places[home],
      f = j.foes[home]
    label = tasks[0] || '출발'
    const site=homes[home]
    const visiting=site && (site.role==='witness' ? label==='찻길의 기억' :
      label==='이야기' || (label==='답례' && ready(j)))
    if (site && !visiting && distance(p,islands[home])>islands[home].r+.6 && !f.active) {
      label='마을로 돌아가기'
      return walk(visitAim(site,p,false))
    }
    if (f.hp && (label === '길 열기' || f.active)) {
      label = '길 열기'
      const range = distance(p, f)
      if (f.wind > 0) {
        // Let a charge close the gap. Sidestep the first rush and heavy
        // ground strikes, then meet the next attack inside the sword arc.
        const evade = f.style === 'slam' || (f.style === 'rush' && f.cycle % 2 === 1)
        if (!j.rest && !evade && f.wind <= 0.24 && canParry(p, j, f)) act('cut', 0.68)
        else if (!j.rest && f.wind <= 0.058 && range < 4) act('roll', 0.48)
        return
      }
      if (!f.active || range > (f.broken ? 2.15 : 3.25)) return walk(f)
      if (j.rest || f.swing || f.hit) return
      if (f.block || f.broken) act(f.block || f.type === '멧돼지' ? 'heavy' : 'cut', 0.93)
      return
    }
    age += dt
    if (age > (visiting ? 24 : 9) && label !== '출발') {
      done()
      return
    }
    if (label === '바위 굴리기') {
      const rock = j.environment?.[home]?.rock
      if (!rock) return done()
      if (distance(p, rock) > 2.04) return walk(rock)
      pushed = true
      done()
      act('earth', 0.35)
      return
    }
    if (label === '여우와 친해지기' || label === '배 쓰다듬기' || label === '여우와 놀기') {
      const fox = wildlife.spot(j)
      if (fox.island !== home) return
      const d = distance(p, fox)
      // A companion comes to us. Never chase it through a wall or off a ledge.
      const space = wildlife.space
      if (space && (!space.safe(home, p) || (fox.tamed && age > 1.5 && !space.clear(home, p, fox)))) {
        clearing ??= space.clearing(home, p)
        if (!clearing || age > 4) return done()
      }
      if (clearing && distance(p, clearing) > 0.32) return walk(clearing)
      if (d > 2.15 || (space && !space.clear(home, p, fox))) {
        if (fox.tamed) return
        const via = space ? space.waypoint(home, p, fox) : fox
        if (!via) return done()
        return walk(via)
      }
      if (!wildlife.hint(p, j) || Math.hypot(p.vx, p.vz) > 0.55) return
      if (!fox.tamed) {
        act('pet', 1.32)
        return
      }
      done()
      if (label === '배 쓰다듬기') act('belly', 2.9)
      if (label === '여우와 놀기') {
        played = true
        act('playFox', 3.05)
      }
      return
    }
    if (label === '산길 탐방') {
      const island = islands[home]
      const mark = { x: island.x + (laps % 2 ? -1 : 1) * island.r * 0.47, z: island.z - island.r * 0.45 }
      if (distance(p, mark) > 1.1 && age < 3) return walk(mark)
      done()
      wait = 0.8
      return
    }
    if (label === '길 열기') {
      done()
      return
    }
    if (label === '출발') {
      if (narrating) return
      // Return the second infusion to the herbalist before leaving the east branch.
      const gift = home === 0 && j.questTea?.[4] && !j.questDone?.[4]
      const dest = gift
        ? 4
        : p.stage < 3
          ? home > 3
            ? paths[home][0]
            : home > p.stage
              ? home - 1
              : home + 1
          : circuit[(route + 1) % circuit.length]
      p.dest = paths[home].includes(dest) ? dest : paths[home][0]
      pending = { from: home, to: p.dest, next: gift ? 1 : (route + 1) % circuit.length, retries: 0 }
      label = '비행 · ' + names[p.dest]
      flying = true
      act('guide', 0.1)
      return
    }
    if (label === '벌목') {
      const tree = trees[home * 2 + 1]
      if (tree.felled) {
        done()
        return
      }
      if (distance(p, tree) > 1.9) {
        if (p.z > 1 && p.x < islands[home].x + 5.6) return walk({ x: tree.x, z: islands[home].z + 0.3 })
        return walk(tree)
      }
      act('cut', 0.68)
      return
    }
    const kind = {
      샘물: 'pick',
      이야기: 'villager',
      '찻길의 기억': 'witness',
      답례: 'villager',
      '차 한 잔': 'fire',
      재건: 'fire',
      손님: 'guest',
    }[label]
    if (
      (kind === 'guest' && !j.finished) ||
      (label === '차 한 잔' && (!j.leaves || !j.water || (home === 3 && j.build < 3))) ||
      (kind === 'pick' && j.regrow[home]) ||
      (kind === 'pick' && home === 1 && j.leaves && j.water) ||
      (label === '답례' && !ready(j))
    ) {
      done()
      return
    }
    const target =
      kind === 'witness'
        ? a.witness
        : kind === 'pick'
          ? a.spring
          : kind === 'villager'
            ? a.resident
            : kind === 'guest'
              ? guestSpot(j)
              : a.fire
    if (near(p, j) !== kind) return walk(visiting ? visitAim(site,p,true) : target)
    if (visiting && site.room && companion && companion.ground===home && age<12 &&
        !inside(site,companion)) return walk(site.at(0,.16))
    if (narrating && kind !== 'pick') {
      age = 0
      return
    }
    done()
    act('use', kind === 'pick' || kind === 'fire' ? 0.55 : 0.25)
  }
  return {
    toggle,
    update,
    itinerary: () => ({ pending, flights }),
    get running() {
      return running
    },
    get label() {
      return label
    },
  }
}
