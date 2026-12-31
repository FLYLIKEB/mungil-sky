import { gap as gapToCoast, height, radius as coastRadius } from './terrain.js'
import { inside, porch, visitAim, walkHeight } from './homes.js'
import { homes, action, distance, islands, names, paths, reset as land, step } from './flight.js'

const players =
  /^((?:플레이어|player|p)\s*[12](?!\d)(?:\s*번)?|[12]\s*(?:번|p)|문길|지우|둘\s*다|두\s*사람|함께|모두)(?:이|가|는|은|야|아|에게)?\s*[:：]?\s*/i
/** @type {[RegExp,number,number][]} */
const directions = [
  [/^(?:앞쪽?|전진|위|위쪽|forward)(?:으로|로)?$/i, 0, -1],
  [/^(?:뒤쪽?|후진|아래|back)(?:으로|로)?$/i, 0, 1],
  [/^(?:왼쪽?|좌측|left)(?:으로|로)?$/i, -1, 0],
  [/^(?:오른쪽?|우측|right)(?:으로|로)?$/i, 1, 0],
]
/** @type {[RegExp,string][]} */
const commands = [
  [/^(밀기|잡기|던지기|협동)$/, 'team'],
  [/^(환경|바위|물길|점화|소화)$/, 'earth'],
  [/^(여우|여우교감|쓰다듬기|여우쓰다듬기)$/, 'pet'],
  [/^(잠수|잠수하기)$/, 'dive'],
  [/^(벽점프|벽차기)$/, 'kick'],
  [/^(복귀|섬복귀|돌아가기)$/, 'back'],
  [/^(강공|강공격|방패깨기)$/, 'heavy'],
  [/^(모이기|모여|합류|불러|집결)$/, 'meet'],
  [/^(멈춰|멈춤|정지|그만|취소)$/, 'stop'],
  [/^(문길이?를?)?(따라가기|따라오기|따라와|따라가|동행)$/, 'follow'],
  [/^(안내|자동)(비행)?$/, 'guide'],
  [/^(백합을?)?(접기|접어)$/, 'fold'],
  [/^(백합을?)?(활공|펼쳐|펼치기|전개)$|^백합$/, 'glide'],
  [/^(점프|뛰어|도약|jump)$/i, 'jump'],
  [/^(채집|채취|줍기|주워|수집|따기)$/, 'gather'],
  [/^(공격|베기|베어|검술|받아치기|받아쳐|쳐라)$/, 'attack'],
  [/^(회피|피해|피하기)$/, 'dodge'],
  [/^(살피기|상호작용|사용|대화|화로)$/, 'interact'],
  [/^(대기|기다려|기다리기)$/, 'wait'],
  [/^(포옹|안아|안기)$/, 'hug'],
  [/^(뽀뽀|입맞춤|키스)$/, 'kiss'],
  [/^(상태|위치|현황)(확인)?$/, 'status'],
]
const actions = {
  team:'협동',earth:'환경',
  pet: '여우 교감',
  dive: '잠수',
  kick: '벽 점프',
  back: '섬 복귀',
  meet: '모이기',
  stop: '멈춤',
  follow: '따라오기',
  guide: '안내 비행',
  fold: '백합 접기',
  glide: '활공',
  jump: '점프',
  gather: '채집',
  attack: '베기',
  heavy: '강공',
  dodge: '회피',
  interact: '상호작용',
  wait: '대기',
  hug: '포옹',
  kiss: '뽀뽀',
  status: '상태 확인',
  turn: '시점 회전',
  move: '이동',
}
const actors = ['둘 다', '문길', '지우']
const joint = new Set(['hug', 'kiss', 'meet', 'follow'])

// Accept only complete clauses. A typo or a negation cancels the whole submission.
export function parseOrders(text, who = 1) {
  const clauses = text
    .trim()
    .replace(/문길이?와\s*지우|문길과\s*지우|지우와\s*문길/g, '둘 다')
    .split(/[,，;；\n→]+|(?:그리고|그다음|그 다음|이어서)|(?<=하고|가고|한 뒤|한 다음)\s+/)
  const orders = []
  for (let clause of clauses) {
    clause = clause.trim().replace(/한 (뒤|다음)$/, '')
    if (!clause) continue
    const subject = clause.match(players)
    if (subject) {
      who = /둘|두|함께|모두/.test(subject[1]) ? 0 : /2|지우/.test(subject[1]) ? 2 : 1
      clause = clause.slice(subject[0].length)
    }
    clause = clause
      .replace(/\s+/g, '')
      .replace(/[.!。]+$/, '')
      .replace(/(?:해주세요|해줘|하세요|하고|해요|(?<!피|향)해|하기|줘|요)$/, '')
    const time = clause.match(/\d+(?:\.\d+)?(초|s|미터|m|걸음)(?:동안)?/i)
    const duration = time ? parseFloat(time[0]) / (/초|s/i.test(time[1]) ? 1 : 9) : 0.5
    if (time) clause = clause.replace(time[0], '')
    const turn = clause.match(
      /^(?:시점|카메라)?(왼쪽|오른쪽|좌|우|뒤)(?:으?로)?(?:(\d{1,3})도)?(?:돌아|돌려|회전|보기|봐|향해|향하기)$/,
    )
    const direction = directions.find(([re]) =>
      re.test(clause.replace(/(?:이동|걸어|걷기|가고|가|가기|수영|등반)$/, '')),
    )
    const pair = clause.match(/^(문길|지우)(?:이?에게|한테|와|과|을|를)(포옹|안아|뽀뽀|입맞춤|키스)$/)
    if (pair && who === (pair[1] === '지우' ? 2 : 1)) return []
    const verb = turn
      ? 'turn'
      : direction
        ? 'move'
        : commands.find(([re]) => re.test(pair?.[2] || clause))?.[1]
    if (!verb || orders.length >= 24 || duration <= 0 || duration > 30) return []
    if (time && verb !== 'move' && !(verb === 'wait' && /초|s/i.test(time[1]))) return []
    const order = { who, verb, duration, x: direction?.[1] || 0, z: direction?.[2] || 0 }
    if (turn) {
      const degrees = Number(turn[2] ?? (turn[1] === '뒤' ? 180 : 90))
      if (!degrees || degrees > 360) return []
      Object.assign(order, { angle: ((degrees * Math.PI) / 180) * (/우|오른/.test(turn[1]) ? -1 : 1) })
    }
    orders.push(order)
  }
  return orders
}

export function describePlayer(n, q, info = {}) {
  const air = q.ground < 0
  const place = q.swim
    ? '물속'
    : q.climb
      ? names[q.wall]
      : air
        ? names[q.home] + '→' + names[q.dest]
        : names[q.ground]
  const state = q.swim
    ? q.dive
      ? '잠수'
      : '수영'
    : q.climb
      ? q.vy
        ? '등반'
        : '매달림'
      : q.auto
        ? '안내' + (q.glide ? ' 활공' : '')
        : q.glide
          ? '활공'
          : air
            ? q.vy > 0
              ? '상승'
              : '하강'
            : Math.hypot(q.vx, q.vz) > 0.15
              ? '이동'
              : '정지'
  const nearby =
    { pick: '채집 가능', growing: '새싹 대기', fire: '화로', guest: '대화 가능' }[info.near] || info.near
  return (
    'P' +
    n +
    ' ' +
    actors[n] +
    ' · ' +
    place +
    ' ' +
    Math.round(q.y) +
    'm · ' +
    state +
    (nearby ? ' · ' + nearby : '')
  )
}

export function createCoop(p, callbacks) {
  const p2 = { cinematic: true, slash: 0, harvest: 0, dodge: 0, hurt: 0, drink: 0 }
  const keys = new Set()
  const zero = { x: 0, z: 0 }
  let enabled = false,
    follow = true,
    playing = false
  let orders = [],
    active = null,
    remaining = 0
  let ui,
    selected = 1,
    result = '',
    refreshIn = 0
  function report(message) {
    result = message
    ui?.say(message)
  }
  // Follow across multiple hops if the pair split up before following was enabled.
  function nextIsland(from, to) {
    const seen = new Set([from]),
      queue = paths[from].map((id) => [id, id])
    for (const [id, first] of queue) {
      if (id === to) return first
      if (seen.has(id)) continue
      seen.add(id)
      for (const hop of paths[id]) if (!seen.has(hop)) queue.push([hop, first])
    }
    return -1
  }
  function meet() {
    land(p2, 3, p.home)
    const a = islands[p.home]
    const offset = p.x > a.x ? -1.3 : 1.3
    Object.assign(p2, {
      x: p.x + offset,
      y: p.y,
      z: p.z,
      ground: p.ground,
      glide: p.glide,
      swim: p.swim,
      climb: p.climb,
      wall: p.wall,
      dive: p.dive,
      splashAge: p.splashAge,
      vy: p.vy,
      dest: p.dest,
    })
    if (p.ground >= 0 && gapToCoast(a, p2.x, p2.z) > -0.2) {
      p2.x = a.x + (p.x - a.x) * 0.83
      p2.z = a.z + (p.z - a.z) * 0.83
    }
    if (p.ground >= 0) p2.y = walkHeight(homes[p.ground],p2,height(a, p2.x, p2.z))
    follow = true
  }
  function stop() {
    orders = []
    active = null
    remaining = 0
    keys.clear()
  }
  function setEnabled(value) {
    enabled = value
    stop()
    if (enabled) meet()
    else selected = 1
    ui?.refresh()
  }
  function reset() {
    result = ''
    setEnabled(false)
    ui?.close()
    follow = true
    land(p2, 3, 0)
    p2.slash = p2.harvest = p2.dodge = 0
  }
  reset()
  function run(text) {
    const next = parseOrders(text, selected)
    if (!next.length) {
      report('해석 실패 · 예시　문길 앞으로 1초, 지우 점프')
      return false
    }
    if (!enabled && next.some((o) => o.who !== 1 || joint.has(o.verb))) setEnabled(true)
    stop()
    orders = next
    report(next.length + '개 지시 대기')
    return true
  }
  function dispatch(n, verb) {
    if (verb === 'turn') {
      callbacks.turn?.(n, active.angle)
      return (
        (active.angle > 0 ? '왼쪽 ' : '오른쪽 ') +
        Math.round((Math.abs(active.angle) * 180) / Math.PI) +
        '° 회전'
      )
    }
    if (verb === 'status')
      return describePlayer(n, n === 1 ? p : p2, callbacks.status?.(n, n === 1 ? p : p2))
    if (verb === 'hug' || verb === 'kiss') return callbacks.act(n, verb)
    const target = n === 1 ? p : p2
    if (verb === 'back' || (verb === 'guide' && (target.swim || target.climb))) {
      if (n === 2) follow = false
      land(target, target.stage, target.home)
      return '마지막 섬 복귀'
    }
    if (verb === 'dive' && !target.swim) return '물속에서만 잠수 가능'
    if (verb === 'kick' && !target.climb) return '등반 중에만 벽 점프 가능'
    if (verb === 'dive' || verb === 'kick') verb = 'jump'
    if (verb === 'meet') {
      meet()
      return
    }
    if (verb === 'follow') {
      follow = true
      p2.auto = false
      return
    }
    if (verb === 'stop' || verb === 'move') {
      target.auto = false
      if (n === 2) follow = false
      return
    }
    if (verb === 'glide' || verb === 'fold') {
      if (target.swim || target.climb || target.ground >= 0) return '공중에서만 가능 · 점프 후 활공'
      if (target.glide === (verb === 'glide')) return target.glide ? '이미 활공 중' : '이미 접음'
      verb = 'jump'
    }
    if (verb === 'wait') return
    if (verb === 'interact') {
      const info = callbacks.status?.(n, target)
      if (info && n === 2 && ['fire', 'guest'].includes(info.near)) return '화로·대화는 문길 상호작용'
      if (info && !info.near) return '돌샘이나 화로에 더 가까이 가세요'
    }
    if (n === 1) {
      return callbacks.act(1, verb)
    }
    if (verb === 'guide') {
      follow = false
      p2.auto = !p2.auto
      return
    }
    if (verb === 'jump') {
      follow = false
      p2.auto = false
      action(p2)
      return
    }
    if (verb === 'attack' || verb === 'heavy') p2.slash = 0.38
    if (verb === 'dodge') p2.dodge = 0.42
    if (verb === 'gather') p2.harvest = 0.65
    return callbacks.act(2, verb)
  }
  function movement() {
    return playing && active?.verb === 'move' && active.who !== 2 ? { x: active.x, z: active.z } : zero
  }
  let frame = 1 / 60
  function update(dt, yaw, canPlay) {
    frame = dt
    playing = canPlay
    if (!playing) {
      keys.clear()
      return
    }
    refreshIn -= dt
    if (refreshIn <= 0) {
      ui?.status()
      refreshIn = 0.16
    }
    remaining -= dt
    if (remaining < 1e-8) {
      active = orders.shift()
      if (active) {
        remaining = ['move', 'wait'].includes(active.verb) ? active.duration : 0.46
        const { who, verb, x, z } = active
        if (who) selected = who
        const targets = who
          ? [who]
          : joint.has(verb) || (verb === 'turn' && !callbacks.status?.(1, p)?.split)
            ? [1]
            : [1, 2]
        const details = targets.map((n) => dispatch(n, verb)).filter((v) => typeof v === 'string' && v)
        const direction = x < 0 ? '왼쪽 ' : x > 0 ? '오른쪽 ' : z < 0 ? '앞으로 ' : z > 0 ? '뒤로 ' : ''
        const message = details.length ? details.join(' · ') : direction + actions[verb]
        report(
          (verb === 'status' ? '' : actors[who] + ' · ') +
            message +
            (orders.length ? ' · 남은 지시 ' + orders.length : ''),
        )
        ui?.status()
      }
    }
    if (!enabled) return
    for (const k of ['slash', 'dodge', 'harvest']) p2[k] = Math.max(0, p2[k] - dt)
    if (p2.swim && p2.dive > 0 && keys.has('0')) p2.dive = Math.max(0.58, p2.dive)
    const order = active?.verb === 'move' && active.who !== 1 ? active : zero
    const x = Number(keys.has('6')) - Number(keys.has('4')) + order.x
    const z = Number(keys.has('5')) - Number(keys.has('8')) + order.z
    if (porch(homes[p2.ground],p2)) yaw=homes[p2.ground].angle
    const norm = Math.max(1, Math.hypot(x, z))
    let dx = (x * Math.cos(yaw) + z * Math.sin(yaw)) / norm,
      dz = (z * Math.cos(yaw) - x * Math.sin(yaw)) / norm
    if (follow) {
      const headingOut = p.auto && !(p.stage < 3 && p.ground === p.stage + 1)
      const waiting = headingOut && p2.home === p.dest && p.home !== p2.home
      const dest = waiting
        ? -1
        : p.home !== p2.home
          ? nextIsland(p2.home, p.home)
          : headingOut
            ? p.dest
            : -1
      if (!p2.auto && paths[p2.home].includes(dest)) {
        p2.dest = dest
        p2.auto = true
      }
      if (!p2.auto && !waiting) {
        const d = distance(p, p2)
        const speed = Math.min(1, Math.max(0, (d - 1.15) / 1.35))
        dx = ((p.x - p2.x) * speed) / (d || 1)
        dz = ((p.z - p2.z) * speed) / (d || 1)
        // Turn at the threshold instead of chasing the leader through a jamb.
        const site=homes[p.ground]
        if (site?.room && p2.ground===p.ground) {
          const entering=inside(site,p) && !inside(site,p2)
          const leaving=!porch(site,p) && porch(site,p2)
          if (entering || leaving) {
            const aim=visitAim(site,p2,entering)
            const range=Math.max(1.8,distance(p2,aim))
            dx=(aim.x-p2.x)/range
            dz=(aim.z-p2.z)/range
          }
        }
        if (p2.swim || p2.climb) {
          if (p.climb || p.ground >= 0 || p2.climb) {
            const island = islands[p2.climb ? p2.wall : p.climb ? p.wall : p.ground]
            const length = distance(p2, island) || 1
            dx = (island.x - p2.x) / length
            dz = (island.z - p2.z) / length
          }
        } else if (p2.ground < 0) p2.glide = p.glide || p.ground >= 0
      }
    }
    for (let left = dt; left > 0; left -= 1 / 120) step(p2, Math.min(left, 1 / 120), dx, dz)
  }
  // The largest lily petal extends 2.18 m from the centre. Leave enough
  // room for bank and sway; never displace the leader off a seal or a ledge.
  function separate() {
    if (!enabled) return
    const both = p.glide && p2.glide
    if (!both && Math.abs(p.y - p2.y) > 2.85) return
    const d = distance(p, p2)
    const clearance = both ? 4.6 : p.glide || p2.glide ? 2.65 : 1.2
    // Spread into the two lanes before the canopies open, not in a single jump.
    const formation = follow && p.auto && p2.auto && p.home === p2.home && p.dest === p2.dest
    const gap = formation ? Math.max(clearance, Math.min(4.6, d + 5 * frame)) : clearance
    if (d >= gap) return
    if (p2.climb) {
      const a = islands[p2.wall],
        reach = distance(p2, a)
      const side = (p.x - a.x) * (p2.z - a.z) - (p.z - a.z) * (p2.x - a.x) < 0 ? -1 : 1
      const angle = Math.atan2(p.z - a.z, p.x - a.x) + side * 2 * Math.asin(gap / (2 * reach))
      const radius = coastRadius(a, angle) + reach - coastRadius(a, Math.atan2(p2.z - a.z, p2.x - a.x))
      p2.x = a.x + radius * Math.cos(angle)
      p2.z = a.z + radius * Math.sin(angle)
      return
    }
    const dx = p2.x - p.x,
      dz = p2.z - p.z
    let angle = Math.atan2(dz, dx)
    if (formation || (both && (follow || p2.auto))) {
      const a = islands[p.home],
        b = islands[p.dest]
      const rx = a.z - b.z,
        rz = b.x - a.x
      const side = rx * dx + rz * dz < 0 ? -1 : 1
      const turn = Math.atan2(side * rz, side * rx) - angle
      angle += Math.min(3 * frame, Math.max(-3 * frame, Math.atan2(Math.sin(turn), Math.cos(turn))))
    }
    // Try the closest free direction first, then turn along the cliff or wall.
    // Also sample between start and destination to avoid crossing thin fences.
    const q = { ...p2, x: p2.x, z: p2.z }
    for (let n = 0; n < 32; n++) {
      const turn = angle + (Math.ceil(n / 2) * (n % 2 ? 1 : -1) * Math.PI) / 16
      const nx = Math.cos(turn),
        nz = Math.sin(turn)
      const x = p.x + nx * gap,
        z = p.z + nz * gap
      if (p2.ground >= 0) {
        const island = islands[p2.ground]
        if (gapToCoast(island, x, z) > -0.08) {
          if (d >= clearance) return
          continue
        }
      } else if (islands.some((a) => gapToCoast(a, x, z) < 0.55 && p2.y < height(a, x, z) - 0.2))
        continue
      if (callbacks.constrain) {
        const count = Math.ceil(Math.hypot(x - p2.x, z - p2.z) / 0.25)
        let blocked = false
        for (let i = 1; i <= count; i++) {
          const tx = p2.x + ((x - p2.x) * i) / count,
            tz = p2.z + ((z - p2.z) * i) / count
          q.x = tx
          q.z = tz
          callbacks.constrain(q)
          if (Math.abs(q.x - tx) + Math.abs(q.z - tz) > 1e-5) {
            blocked = true
            break
          }
        }
        if (blocked) continue
      }
      p2.x = x
      p2.z = z
      if (p2.ground >= 0) p2.y = walkHeight(homes[p2.ground],p2,height(islands[p2.ground], x, z))
      const inward = Math.min(0, p2.vx * nx + p2.vz * nz)
      p2.vx -= inward * nx
      p2.vz -= inward * nz
      return
    }
  }
  function save() {
    return { enabled, follow, home: p2.home, x: p2.x, z: p2.z, ground: p2.ground, dest: p2.dest }
  }
  function restore(data) {
    reset()
    if (!data?.enabled) return
    setEnabled(true)
    if (
      Number.isInteger(data.home) &&
      islands[data.home] &&
      data.ground === data.home &&
      Number.isFinite(data.x) &&
      Number.isFinite(data.z) &&
      gapToCoast(islands[data.home], data.x, data.z) <= -0.08
    ) {
      land(p2, 3, data.home)
      p2.x = data.x
      p2.z = data.z
      p2.y = walkHeight(homes[data.home],p2,height(islands[data.home], p2.x, p2.z))
      if (paths[data.home].includes(data.dest)) p2.dest = data.dest
    }
    follow = data.follow !== false
    ui?.refresh()
  }
  if (typeof document !== 'undefined') {
    const host = document.createElement('div')
    host.id = 'party'
    host.innerHTML = `<style>
    #party{position:absolute;right:var(--pad,3%);top:calc(var(--edge,3%) + 48px);pointer-events:auto;z-index:2;text-align:right;max-width:92vw}
    #party button{font-size:13px;padding:7px 12px;min-height:34px}
    #party form{max-height:calc(100dvh - 118px);overflow:auto;touch-action:pan-y;margin-top:5px;padding:12px;background:#102730ed;border:1px solid #c7b58385;border-radius:10px;max-width:350px;text-align:left}
    #party input{pointer-events:auto;touch-action:manipulation;user-select:text;-webkit-user-select:text;padding:10px;width:100%;border:1px solid #dcd2a9;background:#fffbea;color:#152c30;font-size:15px;border-radius:5px;margin:8px 0}
    #party output{display:block;line-height:1.5;font-size:12px;color:#fff6cd;margin-top:8px}
    #party [aria-pressed=true]{color:#172b2c;background:#efd9a1}
    #party .readout{font-size:12px;line-height:1.6;color:#fff8e5;font-variant-numeric:tabular-nums;margin-top:6px}
    #party small{display:block;font-size:12px;line-height:1.5;margin-top:6px}
    @media(max-width:760px){#party form{max-height:calc(100dvh - 228px)}#party{top:calc(var(--edge,3%) + 145px)}#party button{font-size:12px;padding:7px 9px}}
    @media(max-height:560px){#party{top:38px}#party form{max-height:calc(100dvh - 90px)}}
    </style>
    <button id="partyOpen" type="button" aria-expanded="false">동행 · /</button>
    <form hidden><button type="button" id="partyToggle">2인 시작</button>
    <button type="button" id="partyMeet">모이기</button> <button type="button" id="partyFollow">따라오기</button>
    <button type="button" id="splitView">좌우 분할</button>
    <div class="readout"><button type="button" id="actor1">P1 문길</button> <button type="button" id="actor2">P2 지우</button> <span id="partyHp"></span>
    <div id="partyP1"></div><div id="partyP2"></div></div>
    <input id="partyText" autocomplete="off" maxlength="240" aria-label="동행 지시" placeholder="문길 앞으로 1초, 지우 점프, 둘 다 공격">
    <button type="submit">실행</button> <button type="button" id="partyStop">멈춤</button>
    <output aria-live="polite">이름을 생략하면 선택한 사람에게 지시합니다.</output>
    <small>왼쪽 회전 · 점프, 활공 · 안내 비행 · 채집 · 공격 · 회피 · 포옹 · 뽀뽀<br>문길 상호작용 · 지우 8/4/5/6 이동, 0 점프·잠수, 3 복귀, 7 채집·이야기, 9 베기</small></form>`
    document.getElementById('hud').append(host)
    const form = host.querySelector('form'),
      input = host.querySelector('input'),
      label = host.querySelector('output')
    const open = document.getElementById('partyOpen'),
      toggle = document.getElementById('partyToggle')
    function panel(on) {
      form.hidden = !on
      open.setAttribute('aria-expanded', String(on))
      if (!on) input.blur()
      else ui.status()
    }
    ui = {
      status() {
        if (form.hidden) return
        const info = callbacks.status?.(1, p) || {}
        const display = (id, text) => {
          const node = document.getElementById(id)
          if (node.textContent !== text) node.textContent = text
        }
        for (const n of [1, 2])
          document.getElementById('actor' + n).setAttribute('aria-pressed', String(n === selected))
        display('partyHp', Number.isFinite(info.hp) ? '기력 ' + info.hp + '/6' : '')
        display('partyP1', describePlayer(1, p, info))
        display(
          'partyP2',
          enabled
            ? describePlayer(2, p2, callbacks.status?.(2, p2)) + (follow ? ' · 동행' : '')
            : 'P2 지우 · 선택하면 합류',
        )
      },
      close() {
        panel(false)
        input.value = ''
        label.textContent = '이름을 생략하면 선택한 사람에게 지시합니다.'
      },
      say(text) {
        label.textContent = text
      },
      refresh() {
        open.textContent = enabled ? '두 사람 · /' : '동행 · /'
        this.status()
        toggle.textContent = enabled ? '1인 전환' : '2인 시작'
      },
    }
    host.addEventListener('click', (e) => {
      if (e.target instanceof HTMLButtonElement && e.detail > 0) e.target.blur()
    })
    input.onfocus = () => keys.clear()
    open.onclick = () => panel(form.hidden)
    for (const n of [1, 2])
      document.getElementById('actor' + n).onclick = () => {
        if (n === 2 && !enabled) setEnabled(true)
        selected = n
        ui.status()
        input.focus()
      }
    toggle.onclick = () => {
      setEnabled(!enabled)
      report(enabled ? '지우가 문길을 따라갑니다' : '문길 혼자 여행합니다')
    }
    document.getElementById('partyMeet').onclick = () => run('지우 모이기')
    document.getElementById('partyFollow').onclick = () => run('지우 따라와')
    document.getElementById('partyStop').onclick = () => {
      run(enabled ? '둘 다 멈춤' : '문길 멈춤')
      report('멈춤')
    }
    form.onsubmit = (e) => {
      e.preventDefault()
      if (run(input.value)) {
        input.value = ''
        input.blur()
      }
    }
    const digit = (e) => e.code.match(/^(?:Digit|Numpad)([03456789])$/)?.[1]
    window.addEventListener(
      'keydown',
      (e) => {
        if (
          e.target instanceof HTMLButtonElement &&
          host.contains(e.target) &&
          ['Enter', 'Space'].includes(e.code)
        ) {
          e.stopPropagation()
          return
        }
        if (e.target === input) {
          if (!e.isComposing && e.code === 'Escape') {
            e.preventDefault()
            panel(false)
          }
          e.stopPropagation()
          return
        }
        if (!playing || e.altKey || e.metaKey || e.ctrlKey) return
        if (
          e.isComposing ||
          e.target instanceof HTMLInputElement ||
          e.target instanceof HTMLTextAreaElement ||
          (e.target instanceof HTMLElement && e.target.isContentEditable)
        )
          return
        if (e.code === 'Escape' && !form.hidden) {
          e.preventDefault()
          panel(false)
          return
        }
        if (e.code === 'Slash') {
          e.preventDefault()
          panel(true)
          input.focus()
          return
        }
        const key = digit(e)
        if (!enabled || !key) return
        e.preventDefault()
        if (e.repeat) return
        if (key === '0') keys.add(key)
        if ('4568'.includes(key)) {
          follow = false
          p2.auto = false
          keys.add(key)
        } else dispatch(2, { 0: 'jump', 3: 'back', 7: 'interact', 9: 'attack' }[key])
      },
      true,
    )
    window.addEventListener('keyup', (e) => keys.delete(digit(e)))
    window.addEventListener('blur', () => keys.clear())
  }
  return {
    p2,
    get result() {
      return result
    },
    get enabled() {
      return enabled
    },
    update,
    run,
    movement,
    separate,
    save,
    restore,
    reset,
    hide(hidden) {
      if (ui) document.getElementById('party').hidden = hidden
    },
  }
}
