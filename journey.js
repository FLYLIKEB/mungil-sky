import { blocked, leaveField } from './combat-space.js'
import { inside } from './homes.js'
import { homes, islands, distance, reset } from './flight.js'

import {witnessSpot} from './witnesses.js'
import { questBrew } from './quests.js'
const waves = [
  ['늑대'],
  ['호랑이', '멧돼지', '늑대'],
  ['반달가슴곰', '표범', '호랑이'],
  [],
  ['멧돼지', '호랑이', '표범'],
  ['표범', '늑대', '반달가슴곰'],
]
// Only the first resident returns, once every combat wave has left.
export function peacefulSpecies(i, f) {
  const list = waves[i]
  return list?.length && f?.hp === 0 && f.wave === list.length - 1 && !f.hit &&
    !f.exit && !f.active && !f.wind && !f.swing ? list[0] : ''
}
export function restoreAnimals(j) {
  j.foes.forEach((f, i) => {
    f.type = waves[i][f.wave || 0]
  })
}
export const places = islands.map((a, i) => {
  const spot = (x, z) => ({ x: a.x + x, y: a.y, z: a.z + z })
  return {
    fire: i === 3 ? spot(0, -4.8) : spot(2, 1.6),
    spring: i === 3 ? spot(3, -1) : spot(2, -2.6),
    witness:witnessSpot(i),
    resident: homes[i]?.role==='villager' ? homes[i].spot : i===4 ? spot(4.5,2.8) : null,
    den: spot(-4.4, -1),
  }
})
export function fresh() {
  return {
    truce: '',
    timber: 0,
    felled: [],
    treeCuts: {},
    build: 0,
    style: '',
    cups: 0,
    strokes: 0,
    steep: 0,
    bright: 0,
    strong: 0,
    herbs: false,
    spring: false,
    hp: 6,
    leaves: 0,
    water: 0,
    armor: 0,
    clear: 0,
    roast: 0,
    kills: 0,
    slash: 0,
    combo: 0,
    chain: 0,
    counter: 0,
    impact: 0,
    dodge: 0,
    hurt: 0,
    guard: 0,
    rest: 0,
    drink: 0,
    harvest: 0,
    finished: false,
    tea: 'green',
    phase: '',
    clock: 0,
    heat: 0,
    flavor: '',
    source: -1,
    regrow: places.map(() => 0),
    foes: places.map(({ den }, i) => ({
      ...den,
      hp: [3, 7, 9, 0, 10, 6][i],
      type: waves[i][0],
      wave: 0,
      wind: 0,
      cycle: 0,
      block: 0,
      broken: 0,
      reach: 2.6,
      style: 'sweep',
      cool: 0.55,
      hit: 0,
      swing: 0,
      active: false,
    })),
  }
}
export function near(p, j) {
  if (p.ground < 0) return ''
  const a = places[p.ground]
  if (p.ground === 3 && j.finished && distance(p, guestSpot(j)) < 1.72) return 'guest'
  const site=homes[p.ground]
  if(site?.room && inside(site,p)) return distance(p,site.spot)<1.85 ? site.role : ''
  if(a.witness && !(site?.room && site.role==='witness') && distance(p,a.witness)<1.85)return 'witness'
  if (a.resident && !(site?.room && site.role==='villager') && distance(p,a.resident)<1.88 &&
      (site?.kind!=='oribe' || site.local(p).v>=1.5)) return 'villager'
  if (distance(p, a.spring) < 2.35) return j.regrow[p.ground] > 0 ? 'growing' : 'pick'
  if (distance(p, a.fire) < 2.6) return 'fire'
  return ''
}
export function gather(p, j) {
  if (near(p, j) !== 'pick') return ''
  j.herbs ||= p.ground === 4
  j.spring ||= p.ground === 5
  j.regrow[p.ground] = 9
  j.harvest = 0.65
  const amount = p.ground === 4 ? 3 : 1
  j.leaves += amount
  j.water += p.ground === 5 ? 4 : 1
  return p.ground === 4
    ? '약초섬 · 세 묶음을 얻었다'
    : p.ground === 5
      ? '돌샘 · 샘물 네 병을 채웠다'
      : '찻잎 한 묶음과 맑은 샘물을 얻었다'
}
export const parryWindow = (j) => (j.roast > 0 ? 0.74 : 0.42)
// The attacking animal must be within the sword arc, not merely somewhere in
// the future path of a charge. The same contact test drives HUD, audio and AI.
export function inArc(p, f) {
  if (f.style === 'slam' || !Number.isFinite(f.angle)) return true
  const dx = p.x - f.x,
    dz = p.z - f.z
  const along = dx * Math.sin(f.angle) + dz * Math.cos(f.angle)
  return f.style === 'rush'
    ? along >= 0 && Math.abs(dx * Math.cos(f.angle) - dz * Math.sin(f.angle)) <= 0.87
    : along >= distance(p, f) * 0.27
}
export function canParry(p, j, f) {
  return !!f && f.wind > 0 && f.wind <= parryWindow(j) && distance(p, f) <= 2.24 && inArc(p, f) && !blocked(p, f)
}
const behaviour = {
  호랑이: {
    alert: 3.65,
    pace: 3.5,
    flank: 1.45,
    wait: 1.15,
    wind: 1.05,
    style: ['sweep', 'rush', 'slam'],
  },
  반달가슴곰: {
    alert: 2.22,
    pace: 2.2,
    flank: 0.23,
    wait: 2,
    wind: 1.48,
    style: ['slam', 'sweep', 'slam'],
  },
  멧돼지: {
    alert: 2.93,
    pace: 3.2,
    flank: 0.05,
    wait: 1.9,
    wind: 1.18,
    style: ['rush', 'rush', 'sweep'],
  },
  표범: {
    alert: 4.25,
    pace: 4.7,
    flank: 2.38,
    wait: 0.76,
    wind: 0.88,
    style: ['rush', 'sweep', 'rush'],
  },
  늑대: {
    alert: 3.25,
    pace: 3.4,
    flank: 1.7,
    wait: 1.25,
    wind: 1.05,
    style: ['rush', 'sweep', 'sweep'],
  },
}
export function fight(p, j, kind) {
  if (p.ground < 0 || j.phase) return ''
  const f = j.foes[p.ground]
  const timed = canParry(p, j, f)
  if (j.rest > 0 && !(timed && j.slash > 0)) return ''
  const expert = p.ground !== 0
  const d = distance(p, f) || 0.001
  if (kind === 'dodge') {
    if (f.active && d < 4) {
      const dir = p.x > f.x ? 1 : -1
      p.vx = ((dir * (p.z - f.z)) / d) * 13
      p.vz = ((-dir * (p.x - f.x)) / d) * 13
      if (timed) j.counter = 0.92
    }
    j.dodge = j.bright ? 0.79 : 0.42
    j.rest = 0.55
    return '회피'
  }
  if (f.wind > 0 && f.wind <= parryWindow(j) && !timed)
    return d > 2.24 ? '아직 멀어요 · 다가올 때 받아치기' : '공격선 밖 · 회피 유지'
  const heavy = kind === 'heavy'
  j.combo = heavy ? 3 : j.chain > 0 ? (j.combo % 3) + 1 : 1
  j.chain = 0.95
  j.slash = 0.38
  j.rest = heavy ? 0.78 : 0.42
  j.guard = 0
  if (!f.hp || blocked(p, f) || d > (heavy ? 2.67 : 2.49)) return ''
  f.active = true
  const nx = (f.x - p.x) / d,
    nz = (f.z - p.z) / d
  j.impact = heavy ? 0.23 : 0.13
  if (expert && f.block > 0 && !timed) {
    if (!heavy && j.combo !== 3) {
      j.chain = 0
      return '경계 · L 강공으로 깨기'
    }
    f.block = 0
    f.broken = 1.6
    f.cool = 1.8
    return strike(j, f, 2, '균형 무너짐')
  }
  if (timed) {
    f.broken = 1.25
    f.block = 0
    j.counter = 0.58
    j.impact = 0.27
    f.recoilX = nx
    f.recoilZ = nz
    f.contact = 0.24
    f.wind = 0
    f.cool = 1.9
    return strike(j, f, 2, '받아치기')
  }
  const stagger = expert && f.broken > 0
  if (expert && !f.wind && !stagger && !heavy) {
    f.block = 1.15
    f.cool = 1.2
  }
  if (expert && heavy && !f.wind) {
    f.x += nx * 0.32
    f.z += nz * 0.32
  }
  if (expert && f.wind > 0 && !timed && heavy) return '공격 예고 · 피하거나 금빛에 받아치세요'
  return strike(
    j,
    f,
    j.strong || heavy || stagger ? 2 : 1,
    heavy ? '강공' : j.combo === 3 ? '마무리 베기' : '베기',
  )
}
function strike(j, f, damage, label) {
  f.hp = Math.max(0, f.hp - damage)
  f.hit = 0.24
  if (f.hp) return label + '  ·  ' + f.hp + ' 남음'
  j.kills++
  j.leaves += 2
  f.wind = 0
  f.active = false
  f.wait = 5
  f.exit = 2.5
  f.exitYaw = undefined
  f.contact = f.swing = f.broken = f.block = 0
  return (f.type || '야생동물') + ' 물러남 · 찻잎 +2'
}
export function updateExits(p, j, dt, partner = null) {
  // A departing animal must not freeze on the old island during flight.
  for (const [i,f] of j.foes.entries()) {
    if (f.hp || !(f.exit > 0)) continue
    const leader = partner?.ground === i ? partner : p
    leaveField(leader, f, dt, i, leader === p ? partner : p)
  }
}
export function tick(p, j, dt, partner = null, spawnWave = (_i, den, _type) => den) {
  for (const key of [
    'slash',
    'chain',
    'counter',
    'impact',
    'dodge',
    'guard',
    'hurt',
    'rest',
    'drink',
    'harvest',
    'clear',
    'roast',
    'bright',
    'strong',
  ])
    j[key] = Math.max(0, (j[key] || 0) - dt)
  j.regrow = j.regrow.map((v) => Math.max(0, v - dt))
  updateExits(p, j, dt, partner)
  if (j.phase) {
    j.clock += dt
    if (j.phase === 'heat') j.heat = Math.min(100, 48 + j.clock * 10)
    return ''
  }
  if (
    partner &&
    partner.ground >= 0 &&
    (partner.ground !== p.ground || distance(partner, j.foes[p.ground]) < distance(p, j.foes[p.ground]))
  ) {
    const msg = enemyTurn(partner, j, dt, partner.dodge, spawnWave)
    if (partner.ground === p.ground) return msg
    return enemyTurn(p, j, dt, j.dodge, spawnWave) || msg
  }
  return enemyTurn(p, j, dt, j.dodge, spawnWave)
}
function enemyTurn(p, j, dt, dodge, spawnWave) {
  const f = j.foes[p.ground]
  if (!f) return ''
  f.hit = Math.max(0, f.hit - dt)
  f.swing = Math.max(0, f.swing - dt)
  f.block = Math.max(0, (f.block || 0) - dt)
  f.broken = Math.max(0, (f.broken || 0) - dt)
  const next = (f.wave || 0) + 1,
    type = waves[p.ground][next]
  if (!f.hp && type && f.wait > 0 && (f.wait -= dt) <= 0) {
    const site = spawnWave(p.ground, places[p.ground].den, type)
    if (!site) {
      f.wait = 0.75
      return ''
    }
    Object.assign(f, site, {
      exit: 0,
      wave: next,
      type,
      hp: 5 + 2 * next,
      cycle: next,
      wind: 0,
      block: 0,
      broken: 0,
      cool: 1.2,
      active: false,
    })
    return type + ' · 왼쪽 길에 나타났다'
  }
  if (!f.hp || p.auto) return ''
  const d = distance(p, f)
  const animal = behaviour[f.type] || behaviour['늑대']
  if (f.contact > 0) {
    const push = f.style==='rush' ? Math.max(0,Math.min(f.contact,.155)-Math.max(0,f.contact-dt))*(.252/.155) : Math.min(f.contact, dt)*1.05
    f.x += f.recoilX * push
    f.z += f.recoilZ * push
    f.contact -= dt
  }
  if (d < animal.alert) f.active = true
  if (!f.active) return ''
  if (d > (f.type === '반달가슴곰' ? 4.6 : 7) || near(p, j) === 'fire') {
    Object.assign(f, spawnWave(p.ground, places[p.ground].den, f.type), { active: false, wind: 0, cool: 0.55 })
    return ''
  }
  const expert = p.ground !== 0
  f.cycle ||= 0
  if (f.wind > 0) {
    if (f.style === 'rush' && f.wind < 0.56 && f.charge > 0 && d > 1.56) {
      const step = Math.min(f.charge, dt * (f.type === '멧돼지' ? 6.2 : 4.7))
      f.x += Math.sin(f.angle) * step
      f.z += Math.cos(f.angle) * step
      f.charge -= step
      f.reach = Math.max(1.94, f.reach - step)
    }
    f.wind = Math.max(0, f.wind - dt * (f.wind <= parryWindow(j) ? 0.19 : 1))
    if (!f.wind) {
      f.swing = 0.35
      f.cool = animal.wait
      if (blocked(p, f) || distance(p, f) > (f.reach || 2.6) || (expert && !inArc(p, f)) || dodge > 0) {
        f.broken = f.type === '멧돼지' ? 2.1 : 1.25
        return '피했다'
      }
      j.impact = 0.22
      if (expert) {
        p.vx = ((p.x - f.x) / Math.max(d, 0.1)) * 10
        p.vz = ((p.z - f.z) / Math.max(d, 0.1)) * 10
      }

      if (j.armor) {
        j.armor--
        return '차의 온기가 충격을 막았다'
      }
      j.hp -= 2
      j.hurt = 0.5
      if (j.hp <= 0) {
        j.hp = 6
        const island = p.ground
        reset(p, p.stage, p.home)
        Object.assign(f, spawnWave(island, places[island].den, f.type), { active: false, wind: 0 })
        return '솔바람이 문길을 일으켰다 · 기력 회복'
      }
      return '피격 · 금빛이 번쩍일 때 받아치기'
    }
  } else if (expert) {
    if (f.broken > 0 || f.swing > 0) return ''
    const dx = (p.x - f.x) / Math.max(0.01, d),
      dz = (p.z - f.z) / Math.max(0.01, d)
    const style = animal.style[f.cycle % 3]
    const target = style === 'rush' ? 3.1 : 1.76
    const stride = Math.min(animal.pace, Math.max(-1.9, (d - target) * 3))
    const strafe = (f.cycle % 2 ? -1 : 1) * (f.block > 0 ? 1.65 : animal.flank)
    f.x += (dx * stride - dz * strafe) * dt
    f.z += (dz * stride + dx * strafe) * dt
    f.cool -= dt
    // Let a rusher get back to launch distance after skirting cover.
    // A cornered animal can still attack after a short delay.
    const ready = style !== 'rush' || d >= 2.85 || f.cool < -1.45
    if (ready && f.cool <= 0 && !blocked(p, f) && d < target + 0.65 && f.block <= 0) {
      f.style = style
      f.angle = Math.atan2(dx, dz)
      f.reach = style === 'rush' ? 3.65 : style === 'slam' ? 2.55 : 2.24
      f.wind = style === 'slam' ? 1.45 : animal.wind
      f.charge = style === 'rush' ? 1.9 : 0
      f.cycle = (f.cycle || 0) + 1
    }
  } else if (d > 1.65) {
    f.x += ((p.x - f.x) / d) * dt * 2.4
    f.z += ((p.z - f.z) / d) * dt * 2.4
  } else {
    f.cool -= dt
    if (f.cool <= 0 && !blocked(p, f)) f.wind = 1.05
  }
  return ''
}
export const teas = {
  green: ['녹차', 75, 2, '젖은 풀잎', '바람 감지'],
  white: ['백차', 85, 4, '마른 꽃과 꿀', '기력 회복'],
  yellow: ['황차', 80, 3, '부드러운 밤 향', '충격 보호'],
  oolong: ['청차 · 우롱', 95, 3, '난초와 볶은 곡물', '받아치기 연장'],
  red: ['홍차', 90, 3, '잘 익은 자두', '검력 강화'],
  dark: ['흑차', 100, 4, '비 온 뒤 숲', '회피 연장'],
  matcha: ['말차 · 녹차', 78, 0, '고운 새싹과 크림', '기력과 보호'],
}
export function choose(j, tea) {
  if (j.phase !== 'choose' || !Object.hasOwn(teas, tea)) return ''
  if (!j.leaves || !j.water)
    return (
      '부족한 재료 · ' +
      [!j.leaves ? '찻잎' : '', !j.water ? '샘물' : ''].filter(Boolean).join(' · ') +
      '\n돌샘 옆에서 채집하세요.'
    )
  j.tea = tea
  j.phase = 'heat'
  j.clock = 0
  j.strokes = 0
  j.heat = 48
  j.steep = 0
  return ''
}
export function serve(j, ground) {
  const matcha = j.tea === 'matcha'
  const [name, temp, seconds, scent, effect] = teas[j.tea]
  if (j.phase === 'heat') {
    j.phase = matcha ? 'whisk' : 'steep'
    j.clock = 0
    return ''
  }
  if (j.phase === 'whisk') {
    j.strokes++
    if (j.strokes >= 7) {
      j.phase = 'sip'
      j.clock = 0
    }
    return ''
  }
  if (j.phase === 'steep') {
    j.steep = j.clock
    j.phase = 'pour'
    j.clock = 0
    return ''
  }
  if (j.phase === 'pour') {
    j.phase = 'sip'
    j.clock = 0
    return ''
  }
  if (j.phase !== 'sip') return ''
  j.leaves--
  j.water--
  j.drink = 1.6
  j.cups++
  questBrew(j, ground)
  const good =
    Math.abs(j.heat - temp) <= 6 &&
    (matcha || Math.abs(j.steep - seconds * (j.questDone?.[2] ? 0.85 : 1)) <= 1.5)
  const duration = (good ? 120 : 45) * (j.questDone?.[1] ? 1.1 : 1)
  if (j.tea === 'green') j.clear = duration
  if (j.tea === 'oolong') j.roast = duration
  if (j.tea === 'yellow' || matcha) j.armor += good ? 2 : 1
  if (j.tea === 'red') j.strong = duration
  if (j.tea === 'dark') j.bright = duration
  if (j.tea === 'white' || matcha) j.hp = Math.min(6, j.hp + (good ? 4 : 2))
  j.flavor =
    name +
    ' · ' +
    scent +
    (good
      ? '의 긴 여운'
      : j.heat > temp + 6 || j.steep > seconds + 1.5
        ? '에 섞인 떫은맛'
        : '이 옅게 남는다')
  j.finished ||= ground === 3 && j.build === 3
  j.phase = ''
  return j.flavor + ' · ' + effect
}

export function guestSpot(j) {
  const a = places[3].fire,
    open = j.style === 'open'
  return { x: a.x - 1.08, y: a.y + (open ? 1.50 : 1.35), z: a.z - (open ? 1.76 : 2.18) }
}
