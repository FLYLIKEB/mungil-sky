import { direction, perform } from './expression.js'
import { createLily } from './lily.js'
import { dressHero } from './contour.js'
import { actionLabel, setHidden, trackInput } from './action-label.js'
import { canResume, createPrologue } from './prologue.js'
import { createWindCourse } from './wind-course.js'
import { inspectSave } from './save-guard.js'
import { combatStep, battleView, waveSite } from './combat-space.js'
import { createAtmosphere } from './atmosphere.js'
import { createGlow } from './glow.js'
import { createSunlight } from './sunlight.js'
import { addTerrain, gap as gapToCoast, height } from './terrain.js'
import { createBond } from './bond.js'
import { createFieldGuide } from './field-guide.js'
import { createFoxSpace, frameFox } from './fox-space.js'
import { createPetting } from './petting.js'
import { createLab } from './lab.js'
import { createEnvironment } from './environment.js'
import { createTeamwork } from './teamwork.js'
import { createNarrative } from './narrative.js'
import { createTrail } from './trails.js'
import { createLesson, createCeremony } from './ceremony.js'
import { createTour } from './autoplay.js'
import { createUnderwater } from './underwater.js'
import { createFish } from './fish.js'
import { createWildlife } from './wildlife.js'
import { createMeadow } from './meadow.js'
import { addScenery, avoidScenery, resolveScenery } from './scenery.js'
import { addBeaches } from './beaches.js'
import { createCliffs } from './cliffs.js'
import { chroniclePages } from './chronicle.js'
import { porch, walkHeight, visitAim } from './homes.js'
import { homes, waterTarget } from './flight.js'
import { questHint, questPages, questTalk } from './quests.js'
import { createVillagers, villagerSpot } from './villagers.js'
import { createAffection } from './affection.js'
import { lightLilies, skyLighting } from './sky-light.js'
import { seaMirror } from './sea-mirror.js'
import { createCompanion } from './companion.js'
import { createSound } from './sound.js'
import { conversation, pages, ending, repair, repairLines, repairNames } from './story.js'
import {
  guestSpot,
  restoreAnimals,
  teas,
  canParry,
  fresh,
  places,
  near,
  tick,
  updateExits,
  gather,
  fight,
  choose,
  serve,
} from './journey.js'
import { renderTeaUI } from './tea-ui.js'
import { createCoop } from './coop.js'
import { createCamps, constrainHall } from './camp.js'
import { createWind } from './wind.js'
import * as T from 'three'
import { createHero } from './character.js'
import { createMungilTail } from './mungil-tail.js'
import { createSplash } from './waterfall.js'
import { createWorld, solarOffset } from './world.js'
import { createEffects } from './effects.js'
import { islands, paths, names, seals, reset, action, step, distance } from './flight.js'
const $ = (id) => document.getElementById(id)
// Per-frame HUD text. Replacing an unchanged text node still restyles and
// lays out the HUD, so write only when the text differs.
function text(id, value) {
  const e = $(id)
  if (e.textContent !== value) e.textContent = value
}
const canvas = document.querySelector('canvas'),
  renderer = new T.WebGLRenderer({ canvas, antialias: true })
const scene = new T.Scene(),
  camera = new T.PerspectiveCamera(48, 1, 0.035, 950)
scene.fog = new T.Fog(0xc8e8ef, 35, 220)
const sun = new T.DirectionalLight(0xfff1cf, 2)
scene.add(new T.HemisphereLight(0xfffbef, 0xa8bfd1, 1.8), sun, sun.target)
sun.position.set(-32, 48, 20)
renderer.shadowMap.enabled = true
renderer.shadowMap.type = T.PCFShadowMap
sun.castShadow = true
sun.shadow.mapSize.set(1024, 1024)
Object.assign(sun.shadow.camera, { left: -12, right: 12, top: 12, bottom: -12, near: 1, far: 100 })
sun.shadow.normalBias = 0.018
sun.shadow.bias = -0.0003
const world = createWorld(scene, islands),
  hero = createHero(),
  updateTail = createMungilTail(hero),
  effects = createEffects(scene, islands)
dressHero(hero.root)
lightLilies(hero.root)
scene.add(hero.root)
addTerrain(scene, islands)
createCliffs(scene)
addBeaches(scene, islands)
addScenery(scene, islands)
const updateMeadow = createMeadow(scene, islands, matchMedia('(pointer: coarse)').matches || innerWidth < 700)
const sunlight = createSunlight(scene, world.trees)
const atmosphere = createAtmosphere(renderer, scene, world.trees)
const glow = createGlow(renderer, scene, camera)
const compactLight = matchMedia('(pointer: coarse)').matches || innerWidth < 700 || navigator.hardwareConcurrency <= 4
const updateSky = skyLighting(renderer,scene,compactLight)
const reflectSea = seaMirror(renderer,scene,compactLight)
const underwater = createUnderwater(scene),
  wildlife = createWildlife(scene)
const splash = createSplash(scene),
  splash2 = createSplash(scene, 2)
function pose(q, body) {
  const a = islands[q.wall]
  return {
    ...body,
    swim: q.swim && q.y < -15.45,
    climb: q.climb,
    diveDepth: Math.max(0, -15.9 - q.y),
    speed: Math.hypot(q.vx, q.vz, q.climb ? q.vy : 0),
    wallYaw: a ? Math.atan2(a.x - q.x, a.z - q.z) : NaN,
  }
}
let waterAge = -1,
  hour = 12
const hours = [6.7, 12, 18.28, 20.1]
function setTime(h) {
  hour = hours.includes(h) ? h : 12
  $('hour').textContent = ['아침', '낮', '노을', '저녁'][hours.indexOf(hour)]
}
$('hour').onclick = () => {
  setTime(hours[(hours.indexOf(hour) + 1) % 4])
  save()
}
const windFX = createWind(scene)
const ceremony = createCeremony(scene, hero),
  demonstrate = createLesson(scene)
const faces = new Map([['문길', hero.express]])
const camps = createCamps(scene, faces),
  villagers = createVillagers(scene, faces)
let j = fresh()
const sound = createSound()
const pair = createAffection(sound, scene)
trackInput()
const lily = createLily(() => toggleTour(false))
window.addEventListener('pointerdown', () => sound.unlock(), true)
window.addEventListener('keydown', () => sound.unlock(), true)
window.addEventListener('touchend', () => sound.unlock(), true)
document.addEventListener('click', (e) => {
  if (e.target instanceof Element && e.target.closest('button')) sound.cue('select')
})
$('music').onclick = () => {
  const on = sound.music.toggle()
  $('music').textContent = on ? '배경음악 켬' : '배경음악 끔'
  $('music').setAttribute('aria-pressed', String(on))
}
$('sound').onclick = () => {
  $('sound').textContent = sound.toggle() ? '소리 켬' : '소리 끔'
}
const p = { cinematic: true }
reset(p)
const robes = ['ink', 'rust', 'moss', 'snow', 'plum', 'ash', 'river', 'ember']
let outfit = 'ink',
  dressing = false,
  backView = false
function dress(id, full = true) {
  if (!robes.includes(id)) id = 'ink'
  outfit = id
  dressing = full
  spin = backView ? Math.PI : 0
  $('intro').classList.toggle('dressing', full)
  for (const key of robes) $(key).setAttribute('aria-pressed', String(id === key))
  $('turn').textContent = backView ? '앞모습' : '뒷모습'
  hero.setOutfit(id)
}
for (const key of robes) $(key).onclick = () => dress(key)
$('profile').onclick = () => {
  backView = false
  dress(outfit, false)
  spin = Math.PI / 2 + 0.24
}
$('change').onclick = () => {
  if (p.ground < 0) {
    announce('착지한 뒤 갈아입으세요')
    return
  }
  keys.clear()
  mode = 'closet'
  backView = false
  dress(outfit)
  $('intro').classList.add('changing')
  $('intro').hidden = $('shade').hidden = $('wear').hidden = false
  $('hud').hidden = true
}
$('wear').onclick = () => {
  mode = 'play'
  $('intro').classList.remove('changing')
  $('intro').hidden = $('shade').hidden = $('wear').hidden = true
  $('hud').hidden = false
  hero.root.rotation.y = heading
  save()
  announce($(outfit).textContent + ' 옷으로 갈아입었습니다')
}
$('turn').onclick = () => {
  backView = !backView
  dress(outfit)
}
$('detail').onclick = () => {
  backView = false
  dress(outfit, false)
}
let zoom = 1
let stickX = 0,
  stickZ = 0,
  range = 5.3,
  noticeUntil = 0,
  heading = Math.PI
let mode = 'intro',
  yaw = 0,
  pitch = 0.28,
  spin = 0,
  t = 0,
  last = performance.now(),
  elapsed = 0
function resize() {
  camera.aspect = innerWidth / innerHeight
  camera.updateProjectionMatrix()
  renderer.setPixelRatio(Math.min(devicePixelRatio, 1.5))
  renderer.setSize(innerWidth, innerHeight)
  glow?.setSize(innerWidth, innerHeight)
}
resize()
window.onresize = resize
dress('ink', false)
function begin() {
  wildlife.calledBy = null
  petting.stop()
  bond.stop()
  foxBlend = 0
  coop.reset()
  setSplit(false)
  rightYaw = 0
  rightPitch = 0.17
  rightZoom = 1
  j = fresh()
  world.restoreTrees([])
  keys.clear()
  $('ritual').hidden = true
  zoom = 1
  mode = 'play'
  reset(p)
  p.courseSeen = false
  p.openAt = -1
  yaw = 0
  pitch = 0.28
  elapsed = 0
  range = 5.3
  heading = Math.PI
  noticeUntil = 0
  $('intro').hidden = $('shade').hidden = $('end').hidden = true
  $('hud').hidden = false
}
$('guide').onclick = () => {
  p.auto = !p.auto
  if (p.auto) {
    yaw = Math.atan2(p.x - islands[p.dest].x, p.z - islands[p.dest].z)
    pitch = 0.32
  }
}
$('jump').onclick = () => {
  p.auto = false
  if (p.glide && t - p.openAt < 0.5) {
    announce('백합을 펼쳤습니다 · 잠시 뒤 다시 눌러 접기')
    return
  }
  action(p)
  if (p.glide) p.openAt = t
}
$('back').onclick = () => {
  reset(p, p.stage, p.home)
  yaw = 0
  pitch = 0.28
}
$('home').onclick = () => {
  save()
  mode = 'intro'
  writable = undefined
  showLaunch()
  reset(p)
  backView = false
  dress(outfit, false)
  $('intro').hidden = $('shade').hidden = false
  $('hud').hidden = true
}
$('route').onclick = () => {
  if (p.ground < 0) return
  const options = paths[p.home]
  p.dest = options[(options.indexOf(p.dest) + 1) % options.length]
  p.auto = false
  yaw = Math.atan2(p.x - islands[p.dest].x, p.z - islands[p.dest].z)
}
$('continue').onclick = () => {
  mode = 'play'
  $('end').hidden = true
  $('hud').hidden = false
}
const keys = new Set()
let warning = '',
  page = 0,
  saveAt = 0
const slot = 'mungil.tea.v2'
function pineNear(q) {
  if (q.ground < 0 || j.foes[q.ground]?.active) return
  return world.trees.find((a) => !a.felled && Math.floor(a.id / 2) === q.ground && distance(q, a) < 2.1)
}
function boundaries(q) {
  constrainHall(q, j)
  if (q.ground < 0) return
  const site=homes[q.ground]
  const npc = places[q.ground].resident
  function repel(a, r) {
    const d = distance(q, a)
    if (d < r) {
      // A head-on approach to a resident can cancel every step towards
      // a seal. Spend that blocked motion following the obstacle's arc.
      const nx = d ? (q.x - a.x) / d : 1, nz = d ? (q.z - a.z) / d : 0
      const across = nz * q.vx - nx * q.vz
      const arc = q.auto ? Math.sign(across || 1) * Math.min(.08, r - d) / r : 0
      q.x = a.x + (nx * Math.cos(arc) + nz * Math.sin(arc)) * r
      q.z = a.z + (nz * Math.cos(arc) - nx * Math.sin(arc)) * r
    }
  }
  if (places[q.ground].witness) repel(places[q.ground].witness, 0.83)
  if (npc) {
    repel(npc, 0.76)
    if (site?.table) repel(site.table, 0.59)
  }
  if (site && distance(q,site)<5) {
    resolveScenery(q)
    q.y=walkHeight(site,q,height(islands[q.ground],q.x,q.z))
  }
  for (const a of world.trees) if (!a.felled && Math.floor(a.id / 2) === q.ground) repel(a, 0.62)
}
function chop(q, kind) {
  const tree = pineNear(q),
    body = q === p ? j : q
  if (!tree || kind === 'dodge') return ''
  if (body.rest > 0) return '베는 중'
  body.rest = 0.45
  body.slash = 0.38
  body.combo = kind === 'heavy' ? 3 : 1
  q.woodYaw = Math.atan2(tree.x - q.x, tree.z - q.z)
  j.treeCuts[tree.id] = (j.treeCuts[tree.id] || 0) + (kind === 'heavy' ? 2 : 1)
  let result = '소나무 · 한 번 더 베기'
  if (j.treeCuts[tree.id] >= 2 && world.fell(tree.id)) {
    j.felled.push(tree.id)
    j.timber++
    result = '소나무 목재 +1 · 빈 다실 화로에서 재건'
    sound.cue('build')
  } else sound.cue('chop')
  announce(result)
  save()
  return result
}
const guidebook = createFieldGuide(renderer)
$('animals').onclick = () => {
  if (mode !== 'play' || j.phase || lab.state().open) return
  $('morePanel').hidden = true
  keys.clear()
  coop.update(0, yaw, false)
  guidebook.toggle()
}
const lab = createLab(scene, hero, renderer)
$('labOpen').hidden = false
$('labOpen').onclick = () => {
  if (mode !== 'play' || j.phase) return
  $('morePanel').hidden = true
  keys.clear()
  coop.update(0, yaw, false)
  lab.toggle()
}
const earth = createEnvironment(scene),
  team = createTeamwork(scene)
function extra(kind, who = 1) {
  const q = who === 1 ? p : coop.p2,
    other = coop.enabled ? (who === 1 ? coop.p2 : p) : null
  if (mode !== 'play' || j.phase || pair.kind) return ''
  const msg = kind === 'earth' ? earth.act(q, j) : team.act(q, other, j)
  if (msg) {
    announce(msg)
    sound.cue('pick')
    save()
  }
  return msg
}
$('earth').onclick = () => extra('earth')
$('team').onclick = () => extra('team')
const narrative = createNarrative(sound)
const trail = createTrail(scene)
const windCourse = createWindCourse(scene, renderer, hero,
  () => mode === 'play' && (p.ground === 0 || (p.stage === 3 && p.ground >= 0)) &&
    !tour.running && !j.phase && !p.auto && !trail.state() && !pair.kind && !observing &&
    !j.foes[p.ground]?.active && !guidebook.state().open && !lab.state().open &&
    !$('hud').hidden && $('morePanel').hidden && !document.body.classList.contains('petting'),
  () => { keys.clear(); stickX = stickZ = 0 }, atmosphere)
let petAngle = 0,
  observing = 0,
  angleOffset = 0,
  tiltFox = 0.13
$('more').onclick = () => {
  $('morePanel').hidden = !$('morePanel').hidden
}
$('trail').onclick = () => {
  $('morePanel').hidden = true
  announce(trail.start(p, j))
}
$('cash').onclick = () => {
  announce(trail.claim(j, false))
  save()
}
$('bet').onclick = () => announce(trail.claim(j, true))
$('observe').onclick = () => {
  if (!wildlife.hint(p, j)) {
    observing = 0
    return
  }
  observing = (observing + 1) % 4
  angleOffset = 0
  tiltFox = 0.13
}
const foxSpace = createFoxSpace(world, () => earth.state())
wildlife.space = foxSpace
const petting = createPetting(scene, foxSpace)
const fish = createFish(scene, sound)
const bond = createBond(scene, foxSpace, announce, save)
$('bond').onclick = () => bond.act(p, j)
$('bondPlay').onclick = () => bond.act(p, j, true)
$('bondExit').onclick = () => bond.stop(true)
function greet() {
  if (bond.domestic() && !tour.running && mode === 'play') return bond.act(p, j)
  return pet(p)
}
let foxView = '', foxBlend = 0, callUntil = 0
$('belly').onclick = () => pet(j.pet?.owner === 2 && coop.enabled ? coop.p2 : p, 'belly')
$('playFox').onclick = () => pet(j.pet?.owner === 2 && coop.enabled ? coop.p2 : p, 'play')
function pet(q, kind = 'back') {
  if (!q || j.phase || mode !== 'play' || q.auto || j.foes[q.ground]?.active || pair.kind) return ''
  const state = q === p ? j : q
  if (wildlife.calledBy || state.slash || state.dodge || state.hurt) return ''
  if (kind === 'back' && wildlife.canCall(q, j) && !tour.running &&
      (!wildlife.hint(q, j) || Math.hypot(q.vx, q.vz) > 0.5)) {
    // Stop a held pursuit at the call site. A fresh movement input still works.
    if (q === p) {
      for (const key of ['KeyW', 'KeyA', 'KeyS', 'KeyD', 'ArrowUp', 'ArrowLeft', 'ArrowDown', 'ArrowRight'])
        keys.delete(key)
      q.vx = q.vz = 0
    }
    wildlife.calledBy = q
    callUntil = t + 5
    const text = '여우가 다가옵니다 · 이동을 멈추고 기다리세요'
    announce(text)
    return text
  }
  if (!wildlife.hint(q, j)) {
    announce('솔재 샘 근처에서 G · 여우 부르기')
    return ''
  }
  if (!petting.start(q, kind)) {
    if (!tour.running) announce('바위와 벼랑에서 조금 떨어진 평지에서 불러 주세요')
    return ''
  }
  const text = wildlife.interact(q, j)
  if (text) {
    petAngle = 0
    if (observing) observing = 2
    sound.cue('pair')
    announce(
      kind === 'belly'
        ? '배를 내밀고 꼬리를 흔듭니다'
        : kind === 'play'
          ? '손을 따라 폴짝 뜁니다'
          : text,
    )
    save()
  }
  return text
}
$('pet').onclick = greet
$('pet2').onclick = () => pet(coop.p2)
const coop = createCoop(p, {
  constrain: boundaries,
  status: (_n, q) => ({ hp: j.hp, near: near(q, j), split }),
  turn: (n, angle) => {
    if (n === 2 && split) rightYaw += angle
    else yaw += angle
  },
  act(who, verb) {
    if (mode !== 'play' || j.phase) return
    if (verb === 'earth' || verb === 'team') return extra(verb, who)
    if (verb === 'pet') return pet(who === 1 ? p : coop.p2)
    if (verb === 'hug' || verb === 'kiss') {
      pair.start(verb)
      return pair.kind ? (verb === 'hug' ? '껴안기' : '뽀뽀') : '같은 섬에서 더 가까이 서세요'
    }
    if (who === 1) {
      const key = {
        interact: 'use',
        attack: 'cut',
        heavy: 'heavy',
        dodge: 'roll',
        jump: 'jump',
        guide: 'guide',
      }[verb]
      if (key) $(key).click()
      else if (verb === 'gather') {
        const result = gather(p, j)
        if (result) {
          sound.cue('pick')
          save()
        }
        return result || '돌샘에 더 가까이 가세요'
      }
      return
    }
    const q = coop.p2
    if (verb==='interact' && ['villager','witness'].includes(near(q,j))) {
      interact(q)
      return '지우 · 이야기'
    }
    if (verb === 'gather' || verb === 'interact') {
      const prior = j.harvest
      const gathered = gather(q, j)
      j.harvest = prior
      if (gathered) {
        sound.cue('pick')
        save()
      }
      announce(gathered ? '지우 · ' + gathered : '지우 · 돌샘 앞으로 가세요')
      return gathered || '돌샘 앞으로 가세요'
    } else if (verb === 'attack' || verb === 'heavy' || verb === 'dodge') {
      const treeHit = chop(q, verb)
      if (treeHit) return treeHit
      const team = { ...j, rest: q.rest || 0, slash: 0 }
      const hit = fight(q, team, verb === 'heavy' ? 'heavy' : verb === 'dodge' ? 'dodge' : 'slash')
      q.combo = team.combo
      q.counter = team.counter
      j.impact = team.impact
      q.rest = team.rest
      j.leaves = team.leaves
      j.kills = team.kills
      if (hit) announce('지우 · ' + hit)
      sound.cue('hit')
      return hit || '베기'
    }
  },
})
let companion,
  split = false
function setSplit(on) {
  split = on
  $('splitView').textContent = split ? '공유 화면' : '좌우 분할'
}
$('splitView').onclick = () => {
  if (!coop.enabled) $('partyToggle').click()
  setSplit(!split)
  save()
}
// Test the full camera boom, including the shared view. Raise it over a
// hillside, but shorten it at a cliff so a swimmer keeps sight of the wall.
function clearView(eye, p, focus) {
  const dx = eye.x - p.x, dz = eye.z - p.z
  const steps = Math.max(4, Math.ceil(Math.hypot(dx, dz) / 0.25))
  for (let i = 1; i <= steps; i++) {
    const u = i / steps, x = p.x + dx * u, z = p.z + dz * u
    for (const a of islands) {
      if (Math.abs(x - a.x) > 70 || Math.abs(z - a.z) > 70 || gapToCoast(a, x, z) > 0.32) continue
      const floor = height(a, x, z) + 0.36
      if (focus + (eye.y - focus) * u >= floor) continue
      const lift = (floor - focus) / u
      if (lift < 8) eye.y = focus + lift
      else {
        if (i < steps * 0.45) {
          const away = Math.atan2(p.x - a.x, p.z - a.z)
          eye.set(p.x + Math.sin(away) * 4, focus + 2.1, p.z + Math.cos(away) * 4)
        } else eye.lerp(v.set(p.x, focus, p.z), 1 - (i - 1) / steps)
        return
      }
    }
  }
  avoidScenery(eye, p, focus)
}
function orbit(camera, p, yaw, pitch, zoom, range) {
  const site=homes[p.ground]
  const entry=porch(site,p)
  const local=site && distance(p,site)<6.5 ? site.local(p) : null
  const lane=local && site.room && Math.abs(local.u)<1.8 && local.v>=4 && local.v<6.3
  if (entry || lane) {
    const {u,v}=local
    const room=v<1.12 || (v<2.1 && Math.abs(u)>.85)
    // Keep both faces in the frame. The opposite shop overhangs the
    // merchant's lane, so its approach camera looks along the street.
    const eye=room ? site.at(u>.65?-1.65:1.65,1.94)
      : lane ? (site.i===0 ? site.at(-2.4,6.02) : site.at(.6,v+3.35)) : site.at(0,Math.min(v+2.5,6))
    const target=site.at(room?u*.55+(site.table ? .15 : 0):u,room?v*.45-.21:v-.8)
    camera.position.set(eye.x,site.y+(room?2.74:lane?1.75:2.04),eye.z)
    camera.lookAt(target.x,site.y+(room?(camera.aspect<.85?1.47:1.15):.91),target.z)
    camera.fov=camera.aspect<.85?68:58
    camera.updateProjectionMatrix()
    return
  }
  if (p.swim) {
    range = 3.25
    pitch = p.y < -16.6 ? 0.03 : Math.max(0.13, pitch)
  }
  if (p.climb) {
    range = 4
    pitch = 0.13
  }
  // Pulling the camera all the way up reveals the paths on either side
  // of a ridge. The ordinary walking and flight camera keeps its old range.
  const survey = p.swim || p.climb ? 0 : T.MathUtils.smoothstep(pitch, .90, 1.28)
  const r = range * (camera.aspect < 0.8 ? 1.38 : 1) * zoom * (1 + survey * 7)
  const focus = p.y + 1.15 + Math.max(0, 1 - zoom) * 0.48
  camera.position.set(
    p.x + r * Math.sin(yaw) * Math.cos(pitch),
    focus + r * Math.sin(pitch),
    p.z + r * Math.cos(yaw) * Math.cos(pitch),
  )
  if (j.build >= 2 && p.ground === 3 && distance(p, places[3].fire) < 10) {
    camera.position.y = Math.max(camera.position.y, focus + Math.min(1.7, r * 0.32))
  }
  if (p.swim) {
    const a = waterTarget(p),
      wall = islands[a.index]
    if (a.distance < 3.5) {
      const tangent = Math.sin(yaw) * a.dz - Math.cos(yaw) * a.dx
      const angle =
        Math.atan2(-a.dx, -a.dz) -
        (tangent < 0 ? -1 : 1) * Math.max(0.8, Math.min(1.44, Math.abs(tangent) * 1.6))
      camera.position.set(p.x + Math.sin(angle) * 3.1, focus + 0.7, p.z + Math.cos(angle) * 3.1)
    } else if (gapToCoast(wall, camera.position.x, camera.position.z) < 1.6) {
      camera.position.set(p.x - a.dx * 3, focus + 0.7, p.z - a.dz * 3)
    }
  }
  if (p.swim && p.y < -16.6)
    camera.position.y = p.y + 1.15 + Math.sin(T.MathUtils.clamp(pitch, -0.12, 0.24)) * 1.8
  clearView(camera.position, p, focus)
  camera.lookAt(p.x, focus, p.z)
}
const secondCamera = camera.clone()
camera.layers.enable(1)
secondCamera.layers.enable(2)
let rightYaw = 0,
  rightPitch = 0.17,
  rightZoom = 1
const rightPointers = new Set()
function onRight(x) {
  return mode === 'play' && !j.phase && coop.enabled && split && x >= innerWidth / 2
}
canvas.onlostpointercapture = (e) => rightPointers.delete(e.pointerId)
function renderParty(dt) {
  const q = coop.p2
  const on = coop.enabled && mode === 'play' && !j.phase
  if (companion) companion.root.visible = on
  if (!on) return false
  if (!companion) {
    companion = createCompanion()
    faces.set('지우', companion.express)
    dressHero(companion.root)
    lightLilies(companion.root)
    scene.add(companion.root)
  }

  companion.root.position.copy(q)
  const moving = Math.hypot(q.vx, q.vz) > 0.13
  if (q.slash && Number.isFinite(q.woodYaw)) companion.root.rotation.y = q.woodYaw
  else if (moving) companion.root.rotation.y = Math.atan2(q.vx, q.vz)
  companion.update(
    t,
    dt,
    q.slash
      ? 'slash'
      : q.harvest
        ? 'pick'
        : q.dodge
          ? 'dodge'
          : q.ground < 0 && !(q.swim && q.y >= -15.45)
            ? q.glide
              ? 'glide'
              : 'dive'
            : moving
              ? 'run'
              : 'idle',
    pose(q, q),
  )
  const gap = Math.hypot(p.x - q.x, p.z - q.z, p.y - q.y)
  if (split || porch(homes[p.ground],p) || porch(homes[q.ground],q) || gap > Math.min(10, 7 * camera.aspect)) {
    secondCamera.aspect = split ? camera.aspect / 2 : 1.45
    secondCamera.updateProjectionMatrix()
    orbit(
      secondCamera,
      q,
      split ? rightYaw : yaw,
      split ? rightPitch : 0.28,
      split ? rightZoom : 1,
      q.ground >= 0 ? 5.3 : 7.4,
    )
    return true
  }
  const middle = new T.Vector3((p.x + q.x) / 2, (p.y + q.y) / 2 + 1.15, (p.z + q.z) / 2)
  camera.position
    .sub(v.set(p.x, p.y + 1.15, p.z))
    .setLength(Math.max(5.4, (gap * 1.45) / Math.min(1, camera.aspect) + 2.4))
    .add(middle)
  clearView(camera.position, middle, middle.y)
  camera.lookAt(middle)
  return false
}
let writable, offered, confirmTimer, readyAt = Infinity
const restart = /** @type {HTMLDialogElement} */ ($('restart'))
const development = !!document.getElementById('liveInitial')
function readSave() {
  try {
    return inspectSave(localStorage.getItem(slot))
  } catch {
    return undefined
  }
}
function showLaunch() {
  const saved = readSave()
  $('resume').hidden = !saved?.data
  $('resume').toggleAttribute('disabled', !saved?.data)
  $('start').toggleAttribute('disabled', !saved || (development && !!saved.data))
  $('start').classList.toggle('gold', !saved?.data)
  $('start').textContent = saved?.data ? '새 여정' : '여정 시작'
  $('saveNotice').hidden = !!saved
  $('launch').inert = false
}
function save() {
  if (mode === 'intro' || writable === undefined) return
  try {
    if (localStorage.getItem(slot) !== writable) {
      writable = undefined
      announce('저장 내용이 바뀌어 자동 저장을 멈췄습니다')
      return
    }
    const raw = JSON.stringify({
      version: 2,
      prologue: prologue.checkpoint(),
      split,
      hour,
      party: coop.save(),
      outfit,
      stage: p.stage,
      home: p.home,
      elapsed,
      j: { ...j, phase: '', clock: 0 },
    })
    localStorage.setItem(slot, raw)
    writable = raw
  } catch {
    announce('저장할 수 없습니다. 기존 저장을 확인해 주세요')
  }
}
function startFresh(raw) {
  writable = undefined
  begin()
  writable = raw
  openRuins()
  save()
}
function chooseStart(e) {
  if (e.timeStamp < readyAt || restart.open || (mode !== 'intro' && mode !== 'end')) return
  const saved = readSave()
  if (!saved) {
    if (mode === 'intro') showLaunch()
    return
  }
  if (!saved.data && mode === 'intro' && !$('resume').hidden) return showLaunch()
  if (!saved.data) return startFresh(null)
  if (development && mode === 'intro') return
  offered = saved.raw
  $('replaceSave').setAttribute('disabled', '')
  restart.showModal()
  clearTimeout(confirmTimer)
  confirmTimer = setTimeout(() => {
    if (restart.open) $('replaceSave').removeAttribute('disabled')
  }, 600)
}
$('start').onclick = $('retry').onclick = chooseStart
$('keepSave').onclick = () => restart.close()
$('replaceSave').onclick = () => {
  if (!restart.open) return
  restart.close()
  if (readSave()?.raw === offered) startFresh(offered)
  else if (mode === 'intro') showLaunch()
}
$('resume').onclick = e => {
  if (e.timeStamp < readyAt || mode !== 'intro' || restart.open) return
  const saved = readSave()
  if (!saved?.data) return showLaunch()
  const { data } = saved
  writable = undefined
  begin()
  dress(data.outfit || 'ink', false)
  reset(p, data.stage, data.home)
  j = { ...fresh(), ...data.j }
  restoreAnimals(j)
  world.restoreTrees(j.felled)
  p.courseSeen = p.won
  elapsed = data.elapsed
  coop.restore(data.party)
  setTime(data.hour)
  setSplit(!!data.split)
  writable = saved.raw
  if (canResume(data)) openRuins(data.prologue)
}
function openRuins(state = undefined) {
  mode = 'prologue'
  $('hud').hidden = true
  prologue.start(state)
  j.hp = prologue.health()
}
function turn(n) {
  const all = [...pages(p, j), ...questPages(j, p), ...chroniclePages(j)]
  page = T.MathUtils.clamp(n, 0, all.length - 1)
  $('chapter').textContent = all[page][0]
  $('memory').textContent = all[page][1]
  $('memory').scrollTop = 0
  $('prevPage').toggleAttribute('disabled', !page)
  $('nextPage').toggleAttribute('disabled', page === all.length - 1)
  sound.cue('book')
}
$('journal').onclick = () => {
  keys.clear()
  mode = 'book'
  $('hud').hidden = true
  $('book').hidden = false
  turn(pages(p, j).length + questPages(j, p).length - 1)
}
$('prevPage').onclick = () => turn(page - 1)
$('nextPage').onclick = () => turn(page + 1)
$('closeBook').onclick = () => {
  mode = 'play'
  $('book').hidden = true
  $('hud').hidden = false
}
let autoTea = true
const tour = createTour((id) => $(id).click(), world.trees, wildlife)
const prologue = createPrologue(hero, renderer, () => {
  j.hp = prologue.health()
  save()
}, toggleTour, () => tour.running, completed => {
  mode = 'play'
  $('hud').hidden = false
  keys.clear()
  j.hp = 6
  if (completed) Object.assign(j, { bridgeLily: true })
  sound.silence()
  save()
}, () => sound.dialogueBusy)
// The prologue subtitle reads 'speaker　line'; speak whatever it shows now.
let prologueLine = null
function speakPrologue() {
  const shown = $('ruins')?.querySelector('p')?.textContent || ''
  const [speaker, text] = shown.split('　')
  if (!text) return
  if (prologueLine?.shown !== shown) prologueLine = { shown, text, speaker, offset: 0, done: false }
  if (sound.enabled && !document.hidden && !prologueLine.done && !sound.dialogueBusy) sound.speak(prologueLine)
}
function toggleTour(on) {
  tour.toggle(p, on)
  wildlife.calledBy = null
  if (on) {
    keys.clear()
    if (mode === 'talk') resumeLeft = 0.85
    if (!autoTea) $('autoTea').click()
    if (coop.enabled) coop.run('지우 따라오기')
  }
  $('stopTrip').hidden = !on || mode === 'prologue'
  $('tour').setAttribute('aria-pressed', String(on))
  $('tour').textContent = on ? 'Ⅱ 자동 여행 중' : '▷ 자동 여행'
}
$('tour').onclick = () => toggleTour(!tour.running)
window.addEventListener(
  'keydown',
  (e) => {
    if (
      guidebook.state().open ||
      lab.state().open ||
      e.target instanceof HTMLInputElement ||
      e.metaKey ||
      e.ctrlKey ||
      e.altKey ||
      e.isComposing
    )
      return
    if (e.code === 'KeyP' && !e.repeat && (tour.running || mode === 'talk' || (mode === 'play' && !j.phase))) {
      e.preventDefault()
      toggleTour(!tour.running)
      return
    }
    if (
      tour.running &&
      !e.repeat &&
      /^(Key[ABCDEFGHIJKLMNOPQRSTUVWXYZ]|Arrow(Up|Left|Down|Right)|Space|Slash|Enter|Escape|Digit[0-9]|Numpad[0-9])$/.test(
        e.code,
      )
    )
      toggleTour(false)
  },
  true,
)
window.addEventListener(
  'pointerdown',
  (e) => {
    if (
      mode !== 'prologue' && tour.running &&
      e.target instanceof Element &&
      e.target.closest('button,#stick,input') &&
      !e.target.closest('#tour,#stopTrip')
    )
      toggleTour(false)
  },
  true,
)

function showCamp() {
  const panel = $('ritual')
  panel.hidden = !j.phase
  $('hud').hidden = !!j.phase
  panel.dataset.phase = j.phase
  panel.dataset.auto = String(autoTea)
  if (!j.phase) return
  if (j.phase !== 'build') {
    renderTeaUI(j, warning)
    return
  }
  for (const key of ['choices', 'serve', 'meter', 'teaValue']) $(key).hidden = true
  $('repairs').hidden = false
  $('ritualName').textContent = '다실을 잇다　' + j.build + ' / 3'
  $('recipe').textContent =
    repairLines[j.build] +
    (j.timber
      ? '\n' +
        (j.felled.length > (j.pineUsed || 0) ? '직접 벤 소나무' : '회수한 목재') +
        ' 1 사용 · 보유 ' +
        j.timber
      : '\n소나무에 다가가 J 두 번으로 목재를 모으세요.')
  $('openHall').textContent = j.build === 2 ? '1　긴 평상 · 모두에게' : repairNames[j.build]
  $('quietHall').hidden = j.build !== 2
  $('quietHall').textContent = '2　돌정원 · 두 사람'
}
$('autoTea').onclick = () => {
  autoTea = !autoTea
  $('autoTea').setAttribute('aria-pressed', String(autoTea))
  showCamp()
}
let finishSip = false,
  finishPour = false
function brew() {
  if (finishPour && j.phase === 'pour' && j.clock >= 1.85) {
    $('serve').click()
    return
  }
  if (finishSip && j.phase === 'sip' && j.clock >= 2.6) {
    finishSip = false
    $('serve').click()
    return
  }
  const [, degrees, seconds] = teas[j.tea]
  if (
    autoTea &&
    {
      heat: j.heat >= degrees,
      steep: j.clock >= seconds * (j.questDone?.[2] ? 0.85 : 1),
      whisk: j.clock >= (lesson ? 1.88 : 1) + j.strokes * 0.48,
      pour: j.clock > 2,
      sip: j.clock > 2.6,
    }[j.phase]
  )
    $('serve').click()
  showCamp()
}
let resident = null,
  lines = [],
  lineIndex = 0,
  spokenLine,
  readLeft = 0,
  resumeLeft = 0,
  guestAngle = 0
let talker=p
function nextLine() {
  if (j.truce === 'drawn' && lineIndex === 1) {
    j.truce = 'waiting'
    sound.cue('ceramic')
    j.slash = 0
  }
  const entry = lines[lineIndex++]
  if (!entry) {
    if (resident?.chapter && !j.memories?.[talker.ground]) {
      j.memories ||= {}
      j.memories[talker.ground] = true
      announce('B 기록 · ' + resident.chapter)
    }
    $('bye').click()
    return
  }
  $('lesson').hidden =
    !!resident || entry[0] !== '센리큐' || !j.introduced || j.truce === 'drawn' || j.truce === 'waiting'
  resumeLeft = 0
  readLeft = Math.max(2.5, 1 + entry[1].length * 0.15)
  spokenLine = { text: entry[1], speaker: entry[0], offset: 0, done: false, seconds: readLeft }
  sound.speak(spokenLine)
  $('muteTalk').textContent = sound.enabled ? '소리 끄기' : '소리 켜기'
  $('muteTalk').setAttribute('aria-pressed', String(!sound.enabled))
  $('speaker').textContent = entry[0]
  $('line').textContent = entry[1]
  actionLabel(
    $('nextLine'),
    j.truce === 'drawn' ? '칼 거두기' : lineIndex === lines.length ? '마치기' : '다음',
    ' · E',
  )
  sound.cue('book')
}
$('nextLine').onclick = nextLine
$('muteTalk').onclick = () => {
  $('sound').click()
  $('muteTalk').textContent = sound.enabled ? '소리 끄기' : '소리 켜기'
  $('muteTalk').setAttribute('aria-pressed', String(!sound.enabled))
  if (sound.enabled) sound.speak(spokenLine)
}
$('bye').onclick = () => {
  sound.silence()
  if (j.truce === 'waiting') {
    j.harvest = 0.65
    announce('화로에서 차를 한 잔 더 내세요')
  }
  mode = 'play'
  $('talk').hidden = true
  $('hud').hidden = false
  save()
}
let lesson = false
$('lesson').onclick = () => {
  if ($('lesson').hidden) return
  if (!j.water || !j.leaves) {
    $('lesson').textContent = '찻잎과 샘물을 가져오세요'
    return
  }
  $('bye').click()
  lesson = true
  j.phase = 'choose'
  warning = choose(j, 'matcha')
  showCamp()
}
function interact(q=p) {
  $('lesson').textContent = '다도 배우기 · 말차'
  lesson = false
  const kind = near(q, j)
  if (kind === 'guest' || kind === 'villager' || kind === 'witness') {
    resident =
      kind === 'witness' ? places[q.ground].witness : kind === 'villager' ? villagerSpot(q.ground) : null
    talker=q
    keys.clear()
    mode = 'talk'
    lineIndex = 0
    guestAngle = 0
    lines = resident?.lines || (resident ? questTalk(q.ground, j, p) : conversation(j))
    $('talk').hidden = false
    $('hud').hidden = true
    nextLine()
  } else if (kind === 'pick') {
    announce(gather(p, j))
    sound.cue('pick')
    save()
  } else if (kind === 'fire') {
    p.auto = false
    warning = ''
    j.phase = p.ground === 3 && j.build < 3 && p.won ? 'build' : 'choose'
    j.clock = 0
    keys.clear()
    showCamp()
    sound.cue('ceramic')
  } else if (kind === 'growing') announce('잠시 뒤 잎이 다시 돋습니다')
  else announce('돌샘의 푸른 잎과 김이 오르는 화로를 찾으세요')
}
$('use').onclick = () => interact()
for (const key of Object.keys(teas))
  $(key).onclick = () => {
    warning = choose(j, key)
    sound.cue('lid')
    showCamp()
  }
for (const [id, style] of [
  ['openHall', 'open'],
  ['quietHall', 'quiet'],
])
  $(id).onclick = () => {
    if (j.phase !== 'build' || !repair(j, style)) return
    sound.cue('build')
    save()
    if (j.build === 3) {
      j.phase = ''
      announce('등불이 켜졌다 · 화로에서 차를 우리세요')
    }
    showCamp()
  }
$('leave').onclick = () => {
  finishSip = finishPour = false
  lesson = false
  j.phase = ''
  showCamp()
}
$('serve').onclick = () => {
  if (j.phase === 'pour' && j.clock < 1.85) {
    finishPour = true
    return
  }
  finishPour = false
  if (j.phase === 'whisk' && j.clock < (lesson ? 1.88 : 0.94)) return
  if (j.phase === 'sip' && j.tea === 'matcha' && j.clock < 2.6) {
    finishSip = true
    return
  }
  const before = j.finished
  sound.cue({ heat: 'pour', steep: 'pour', whisk: 'whisk', pour: 'ceramic', sip: 'drink' }[j.phase])
  const msg = serve(j, p.ground)
  if (msg && lesson) {
    j.learnedTea = true
    lesson = false
  }
  showCamp()
  if (msg) {
    if (p.ground === 3 && j.truce === 'waiting') j.truce = 'peace'
    if (p.ground === 3 && j.promise !== undefined) j.sharedTea = true
    announce(msg)
    save()
  }
  if (!before && j.finished) {
    mode = 'end'
    $('hud').hidden = true
    $('end').hidden = false
    $('ending').textContent = j.style === 'quiet' ? '둘을 위한 다실' : '문이 없는 다실'
    $('result').textContent = ending(j)
    sound.cue('end')
  }
}
for (const [id, kind] of [
  ['cut', 'slash'],
  ['heavy', 'heavy'],
  ['roll', 'dodge'],
])
  $(id).onclick = () => {
    if (kind !== 'dodge' && near(p, j) === 'guest' && j.style === 'open') {
      j.truce = 'drawn'
      sound.cue('parry')
      interact()
      return
    }
    if (chop(p, kind)) return
    const msg = fight(p, j, kind)
    if (msg) {
      sound.cue(
        msg.startsWith('받아치기')
          ? 'parry'
          : msg.includes('물러남')
            ? 'kill'
            : kind === 'dodge'
              ? 'dodge'
              : 'hit',
      )
      announce(msg)
    }
  }
// status() stages the objective and the G prompt for the end of the frame.
// Several branches refine each one, and bond.update may claim #pet after it.
let goal = null,
  petHint = null
function showPet(bonded) {
  if (petHint === null) return
  const b = bond.state(),
    owned = bonded && b.name && bond.domestic(),
    hiddenByBond = bonded && b.name && b.kind && !bond.domestic()
  if (!owned && !hiddenByBond) $('pet').hidden = !petHint
  if (petHint && !owned) actionLabel($('pet'), '', 'G ', petHint)
  petHint = null
}
function status() {
  const region = near(p, j),
    f = j.foes[p.ground]
  const useAction =
    region === 'villager' || region === 'witness'
      ? '이야기'
      : region === 'guest'
        ? j.truce === 'drawn'
          ? '칼 거두기'
          : '이야기'
        : region === 'fire'
          ? p.ground === 3 && p.won && j.build < 3
            ? '재건'
            : '차 우리기'
          : region === 'pick'
            ? '채집'
            : region === 'growing'
              ? '다시 자라는 중'
              : '살피기'
  actionLabel($('use'), '', region === 'growing' ? '' : 'E  ', useAction)
  const ready = canParry(p, j, f)
  let cut = ready ? '지금! 받아치기' : '베기'
  $('cut').classList.toggle('gold', ready)
  text('heavy', f?.block > 0 ? '균형 깨기' : '강공')
  for (const key of ['cut', 'roll', 'use']) $(key).hidden = p.ground < 0
  const health = '기력 ' + '●'.repeat(j.hp / 2) + '○'.repeat(3 - j.hp / 2)
  text('health', health)
  let bag = health +
    '   찻잎 ' +
    j.leaves +
    '  물 ' +
    j.water +
    (j.timber ? '  목재 ' + j.timber : '') +
    (j.armor ? '  보호 ' + j.armor : '') +
    (j.clear ? '\n녹차 · 바람 감지 ' + Math.ceil(j.clear) + '초' : '') +
    (j.roast ? '\n청차 · 받아치기 ' + Math.ceil(j.roast) + '초' : '')
  if (j.strong) bag += '  검력 ' + Math.ceil(j.strong) + '초'
  if (j.bright) bag += '  회피 ' + Math.ceil(j.bright) + '초'
  text('bag', bag)
  if (p.ground >= 0 && !p.auto) {
    const touch = document.documentElement.classList.contains('touchInput')
    const eKey = touch ? '' : 'E '
    if (f?.active && f.hp)
      goal =
        (f.type || '야생동물') +
        ' ' +
        f.hp +
        '  ·  ' +
        (f.wind > 0
          ? ready
            ? (touch ? '지금 받아치기' : '지금 J · 받아치기')
            : f.style === 'rush'
              ? '돌진 · 옆으로 회피'
              : f.style === 'slam'
                ? '내려찍기 · 밖으로 회피'
                : '앞발 휘두르기 · 금빛을 기다리세요'
          : f.block > 0
            ? (touch ? '경계 · 강공' : '경계 · L 강공')
            : f.broken > 0
              ? (touch ? '빈틈 · 연격' : '빈틈 · J 연격')
              : touch ? '베기 · 회피' : 'J 베기 · K 회피')
    else if (region === 'witness')
      goal =
        places[p.ground].witness.name + ' · ' + places[p.ground].witness.chapter
    else if (region === 'villager') goal = questHint(p.ground, j, p)
    else if (region === 'guest')
      goal =
        j.style === 'open' ? (j.introduced ? '센리큐' : '평상의 손님') : '연이'
    else if (region === 'fire')
      goal =
        p.ground === 3 && p.won && j.build < 3
          ? eKey + '재건 · ' + repairNames[j.build]
          : '화로 곁 · ' + eKey + '차 우리기'
    else if (region === 'pick') goal = '샘물과 찻잎 · ' + eKey + '채집'
    else if (homes[p.ground] && !p.auto && (porch(homes[p.ground],p) ||
      (homes[p.ground].role==='witness' ? !j.memories?.[p.ground] : !j.questDone?.[p.ground]))) {
      const site=homes[p.ground]
      const aim=visitAim(site,p,true)
      const a=Math.atan2(aim.x-p.x,p.z-aim.z)+yaw
      const arrow=['↑','↗','→','↘','↓','↙','←','↖'][(Math.round(a*4/Math.PI)+16)%8]
      goal=porch(site,p) ? site.title+' · 안쪽으로 걸어가세요' :
        arrow+' '+site.title+' · '+Math.ceil(distance(p,site.spot))+'m'
    }
    else if (distance(p, islands[p.ground]) > islands[p.ground].r + .4) {
      const district = ['차 상인 마을', '이슬 고개', '가을 가마골', '북쪽 누각길', '약초 찻길', '겨울 돌샘 고개']
      goal = district[p.ground] + (gapToCoast(islands[p.ground], p.x, p.z) > -1.7
        ? ' · 점프하면 백합이 펼쳐집니다' : ' · 화면을 아래로 끌어 길 보기')
    } else if (p.ground === 3)
      goal = !p.won
        ? '금빛 꽃을 찾으세요'
        : j.build < 3
          ? '북쪽 화로로 가서 ' + (eKey ? 'E · ' : '') + '다실 재건'
          : '다실 앞 화로에서 차 한 잔'
    else if (
      places[p.ground].witness &&
      !j.memories?.[p.ground] &&
      (!places[p.ground].resident || j.questDone?.[p.ground])
    )
      goal = '남쪽 · ' + places[p.ground].witness.name + '의 기억'
    else if (places[p.ground].resident)
      goal = j.questStarted?.[p.ground]
        ? questHint(p.ground, j, p)
        : '찻물 곁 · ' + questHint(p.ground, j, p)
    else if (p.ground === 4) goal = '약초섬 · 한 번에 세 묶음'
    else if (p.ground === 5) goal = '돌샘 · 샘물 네 병을 채우세요'
  }
  for (const id of ['pet', 'pet2']) {
    const q = id === 'pet' ? p : coop.p2,
      key = id === 'pet' ? 'G' : 'U'
    const hint = (id === 'pet' || coop.enabled) && !j.foes[q.ground]?.active &&
      (wildlife.calledBy === q ? '다가오는 중 · 멈춰 주세요' :
        wildlife.hint(q, j) || (wildlife.canCall(q, j) && '여우 부르기'))
    if (id === 'pet') petHint = hint
    else {
      setHidden($(id), !hint)
      if (hint) actionLabel($(id), '', key + ' ', '지우 · ' + hint)
    }
  }
  const tree = pineNear(p)
  if (tree) {
    cut = '나무 베기'
    goal =
      '소나무 · J ' + (j.treeCuts[tree.id] ? '한 번 더' : '두 번') + ' 또는 L 강공'
  }
  text('cut', cut)
  const q = coop.p2
  $('hud').classList.toggle('dual', coop.enabled && split)
  setHidden($('secondHint'), !coop.enabled || !split)
  text('secondHint',
    '지우　' +
    (q.swim
      ? '8·4·5·6 수영　0 길게 잠수　3 복귀'
      : q.climb
        ? '벽 쪽으로 등반　0 벽 점프　3 복귀'
        : q.ground < 0
          ? '0 백합　3 복귀'
          : ['villager','witness'].includes(near(q,j)) ? '7 이야기' : pineNear(q)
            ? '9 나무 베기'
            : '8·4·5·6 이동　0 점프　9 베기　7 채집'))
  if (p.swim || p.climb) {
    const a = waterTarget(p)
    goal = p.climb
      ? '등반 · 벽 쪽으로 계속 이동  ' + Math.max(0, Math.ceil(height(islands[p.wall], p.x, p.z) - p.y)) + ' m'
      : names[a.index] + ' 절벽 ' + Math.ceil(a.distance) + ' m · 벽으로 수영해 오르기'
  }
  if (p.lifting && p.auto)
    goal = '고도 회복 · ' + Math.round(p.y - islands[p.dest].y) + ' m'
}
window.onkeydown = (e) => {
  if (restart.open || mode === 'intro') {
    if (e.code !== 'Enter' && e.code !== 'Space' && e.code !== 'NumpadEnter') return
    if (e.repeat || e.metaKey || e.ctrlKey || e.altKey || e.isComposing || e.timeStamp < readyAt) return e.preventDefault()
    if (e.target instanceof HTMLButtonElement) return
    e.preventDefault()
    if (!restart.open && $('resume').hidden) $('start').click()
    return
  }
  if (
    e.defaultPrevented ||
    e.metaKey ||
    e.altKey ||
    e.ctrlKey ||
    e.isComposing ||
    e.target instanceof HTMLInputElement
  )
    return
  if (e.code === 'KeyZ' && !e.repeat) {
    $('animals').click()
    return
  }
  if (guidebook.state().open) return
  if (e.code === 'KeyI' && !e.repeat && mode === 'play' && !j.phase) {
    $('labOpen').click()
    return
  }
  if (lab.state().open) {
    if (e.code === 'KeyO' && !e.repeat) lab.cast()
    return
  }
  if (e.code === 'Enter' && e.target instanceof HTMLButtonElement && e.target.closest('#hud,#stopTrip')) return
  if (e.code === 'Space' || e.code === 'Enter') e.preventDefault()
  if (mode === 'water') return
  if (mode === 'talk') {
    if (e.repeat) return
    if (e.code === 'KeyT' && !$('lesson').hidden) $('lesson').click()
    if (e.code === 'Escape') $('bye').click()
    if (['Enter', 'Space', 'KeyE'].includes(e.code)) nextLine()
    if (e.code === 'ArrowLeft' || e.code === 'ArrowRight')
      guestAngle = e.code === 'ArrowLeft' ? -0.8 : 1.1
    return
  }
  if (mode === 'closet') {
    if (e.repeat) return
    if (['Escape', 'KeyC', 'Enter'].includes(e.code)) $('wear').click()
    if (robes[Number(e.key) - 1]) $(robes[Number(e.key) - 1]).click()
    if (e.code === 'ArrowLeft' || e.code === 'ArrowRight') $('turn').click()
    return
  }
  if (mode === 'book') {
    if (e.code === 'ArrowLeft') $('prevPage').click()
    if (e.code === 'ArrowRight') $('nextPage').click()
    if (['Escape', 'KeyB'].includes(e.code)) $('closeBook').click()
    return
  }
  if (j.phase) {
    if (e.repeat) return
    if (e.code === 'Escape') $('leave').click()
    else if (j.phase === 'choose') {
      if (e.code === 'KeyA') $('autoTea').click()
      const id = Object.keys(teas)[Number(e.key) - 1]
      if (id) $(id).click()
    } else if (j.phase === 'build') {
      if (['KeyE', 'Digit1', 'Space'].includes(e.code)) $('openHall').click()
      if (e.code === 'Digit2' && j.build === 2) $('quietHall').click()
    } else if (!autoTea && (e.code === 'KeyE' || e.code === 'Space')) $('serve').click()
    return
  }
  if (e.repeat) return
  if (mode !== 'play') {
    if (['Enter', 'Space'].includes(e.code)) {
      e.preventDefault()
      if (mode === 'end') $('continue').click()
    }
    return
  }
  if (e.code === 'KeyT') {
    $('hour').click()
    return
  }
  if (e.code === 'KeyC') {
    $('change').click()
    return
  }
  if (e.code === 'KeyB') {
    $('journal').click()
    return
  }
  if (e.code === 'Comma' && !$('belly').hidden) $('belly').click()
  if (e.code === 'Period' && !$('playFox').hidden) $('playFox').click()
  if (e.code === 'KeyY') $('earth').click()
  if (e.code === 'KeyN') $('team').click()
  if (e.code === 'KeyX') $('observe').click()
  if (e.code === 'KeyM') $('trail').click()
  if (trail.state()?.choice && e.code === 'Digit1') $('cash').click()
  if (trail.state()?.choice && e.code === 'Digit2') $('bet').click()
  keys.add(e.code)
  if (e.code === 'KeyG') greet()
  if (!trail.state()?.choice) {
    if (e.code === 'Digit1' && !$('bond').hidden) $('bond').click()
    if (e.code === 'Digit2' && !$('bondPlay').hidden) $('bondPlay').click()
  }
  if (e.code === 'Escape') bond.stop(true)
  if (e.code === 'KeyU' && coop.enabled) pet(coop.p2)
  if (e.code === 'KeyH') pair.start('hug')
  if (e.code === 'KeyV') pair.start('kiss')
  if (e.code === 'KeyL') $('heavy').click()
  if (e.code === 'KeyJ') $('cut').click()
  if (e.code === 'KeyK') $('roll').click()
  if (e.code === 'KeyE') interact()
  if (e.code === 'Space') {
    e.preventDefault()
    $('jump').click()
  }
  if (e.code === 'KeyF') $('guide').click()
  if (e.code === 'KeyQ') $('route').click()
  if (e.code === 'KeyR') $('back').click()
}
window.onkeyup = (e) => keys.delete(e.code)
window.onblur = () => {
  keys.clear()
  stickX = stickZ = 0
}
canvas.onwheel = (e) => {
  e.preventDefault()
  if (onRight(e.clientX)) {
    rightZoom = T.MathUtils.clamp(rightZoom * Math.exp(e.deltaY * 0.001), 0.33, 1.55)
    return
  }
  zoom = T.MathUtils.clamp(zoom * Math.exp(e.deltaY * 0.001), 0.33, 1.55)
}
let strokeX = 0
canvas.onpointerdown = (e) => {
  if (onRight(e.clientX)) rightPointers.add(e.pointerId)
  strokeX = e.clientX
  canvas.setPointerCapture(e.pointerId)
}
canvas.onpointermove = (e) => {
  if (!canvas.hasPointerCapture(e.pointerId)) return
  if (rightPointers.has(e.pointerId)) {
    rightYaw -= e.movementX * 0.006
    rightPitch = T.MathUtils.clamp(rightPitch + e.movementY * 0.005, -0.16, 1.28)
    return
  }
  if (petting.state().kind && !observing) {
    petAngle -= e.movementX * 0.008
    return
  }
  if (observing) {
    angleOffset -= e.movementX * 0.008
    tiltFox = T.MathUtils.clamp(tiltFox + e.movementY * 0.005, -0.09, 1)
    return
  }
  if (mode === 'talk') {
    guestAngle = T.MathUtils.clamp(guestAngle + e.movementX * 0.007, -1.3, 1.3)
    return
  }
  if (j.phase || mode === 'book') {
    if (!autoTea && j.phase === 'whisk' && Math.abs(e.clientX - strokeX) > 24) {
      strokeX = e.clientX
      $('serve').click()
    }
    return
  }
  if (mode === 'intro' || mode === 'closet') spin += e.movementX * 0.01
  else {
    yaw -= e.movementX * 0.006
    pitch = T.MathUtils.clamp(pitch + e.movementY * 0.005, -0.16, 1.28)
  }
}
const stick = $('stick')
function moveStick(e) {
  const b = stick.getBoundingClientRect()
  const x = e.clientX - b.left - b.width / 2,
    z = e.clientY - b.top - b.height / 2,
    n = Math.max(35, Math.hypot(x, z))
  stickX = x / n
  stickZ = z / n
  $('knob').style.transform = `translate(${stickX * 35}px,${stickZ * 35}px)`
}
stick.onpointerdown = (e) => {
  stick.setPointerCapture(e.pointerId)
  moveStick(e)
}
stick.onpointermove = (e) => {
  if (stick.hasPointerCapture(e.pointerId)) moveStick(e)
}
stick.onlostpointercapture = () => {
  stickX = stickZ = 0
  $('knob').style.transform = ''
}
const v = new T.Vector3()
function announce(text) {
  $('toast').textContent = text
  noticeUntil = t + 2
}
function marker() {
  const a = p.ground === p.stage + 1 && p.stage < 3 ? seals[p.stage] : islands[p.dest],
    m = $('marker')
  if (!a) return
  v.set(a.x, a.y + 3.5, a.z).project(camera)
  const behind = v.z > 1 || v.z < 0
  m.hidden = porch(homes[p.ground],p) || p.swim || p.climb || distance(p, a) < 2
  if (behind) {
    v.x = v.x > 0 ? -0.84 : 0.84
    v.y = 0
  } else if (Math.abs(v.x) < 0.28 && v.y < 0.64) v.y = 0.64
  m.style.left = T.MathUtils.clamp((v.x + 1) * 50, 8, 92) + '%'
  m.style.top = T.MathUtils.clamp((1 - v.y) * 50, camera.aspect < 0.8 ? 30 : 18, 78) + '%'
  text('marker',
    (behind ? '뒤쪽 · ' : '') +
    (names[a === islands[p.dest] ? p.dest : p.ground] + '  ' + Math.round(distance(p, a)) + ' m'))
}
// Chrome suspends animation frames for hidden tabs. Run the same simulation
// in bounded substeps between timer wakes without rendering intermediate frames.
function catchUp(now) {
  if (tour.running && now - last > 180) {
    last = Math.max(last, now - 5000)
    while (tour.running && now - last > 80) advance(last + 65, true)
  }
}
setInterval(() => {
  const now = performance.now()
  if (tour.running && now - last > 230) catchUp(now)
}, 250)
document.addEventListener('visibilitychange', () => {
  if (!document.hidden) catchUp(performance.now())
})
function draw(now) {
  now = Math.max(now, last)
  catchUp(now)
  advance(now, false)
  if (readyAt === Infinity && document.readyState === 'complete') {
    showLaunch()
    readyAt = new Event('ready').timeStamp
  }
  requestAnimationFrame(draw)
}
function advance(now, background) {
  const dt =
    Math.max(0, Math.min(0.1, (now - last) / 1000)) * (j.impact > 0.17 && mode === 'play' ? 0.55 : 1)
  last = now
  if (lily.open) return
  if (windCourse(dt, now / 1000)) return
  if (guidebook.state().open) {
    guidebook.update(now / 1000, dt)
    Object.assign(window, { fieldState: guidebook.state() })
    return
  }
  Object.assign(window, { fieldState: null })
  if (lab.state().open) {
    lab.update(t, dt, p, j, true)
    Object.assign(window, { labState: lab.state() })
    return
  }
  Object.assign(window, { labState: null })
  t += dt
  if (mode === 'prologue') {
    $('stopTrip').hidden = true
    if (!background) Object.assign(window, { gameState: {
      mode, ...prologue.checkpoint(), tour: tour.running, journey: j,
    } })
    prologue.update(dt, t, background)
    if (mode === 'prologue' && !background) speakPrologue()
    return
  }
  const settle = mode === 'play' && !j.phase && !pair.kind ? combatStep(foxSpace, p, coop.enabled ? coop.p2 : null, j, dt) : null
  if (mode === 'talk') {
    readLeft -= dt
    resumeLeft -= dt
    if (!document.hidden && sound.enabled && !spokenLine.done && !sound.dialogueBusy)
      sound.speak(spokenLine)
  }
  const reading = mode === 'talk' && (sound.dialogueBusy || resumeLeft > 0 || (!spokenLine.finished && readLeft > 0))
  const travel = reading ? null : tour.update(dt, p, j, mode, sound.dialogueBusy || narrative.pendingSpeech, coop.enabled ? coop.p2 : null) || null
  if (tour.running) actionLabel($('tour'), 'Ⅱ ' + tour.label + ' · ', 'P ', '멈춤')
  const wasSwimming = coop.p2.swim
  coop.update(dt, split ? rightYaw : yaw, mode === 'play' && !j.phase)
  if (coop.enabled) {
    if (!wasSwimming && coop.p2.swim) sound.cue('splash')
    boundaries(coop.p2)
    coop.p2.rest = Math.max(0, (coop.p2.rest || 0) - dt)
  }
  if (mode === 'talk') updateExits(p, j, dt, coop.enabled ? coop.p2 : null)
  if (mode === 'play') {
    if (!j.slash) p.woodYaw = undefined
    if (!coop.p2.slash) coop.p2.woodYaw = undefined
    elapsed += dt
    const partner = coop.enabled ? coop.p2 : null
    const msg = tick(p, j, dt, partner, (i, den, type) =>
      waveSite(foxSpace, i, den, type, [p, partner], wildlife.spot(j)))
    if (msg) {
      announce(msg)
      sound.cue(msg.startsWith('피했다') ? 'dodge' : 'hit')
    }
    if (t > saveAt && p.ground >= 0 && !j.phase) {
      saveAt = t + 3
      save()
    }
    if (j.phase) brew()
    if (p.swim && (keys.has('Space') || bond.diving()) && p.dive > 0) p.dive = Math.max(0.58, p.dive)
    const x =
        stickX +
        coop.movement().x +
        Number(keys.has('KeyD') || keys.has('ArrowRight')) -
        Number(keys.has('KeyA') || keys.has('ArrowLeft')),
      z =
        stickZ +
        coop.movement().z +
        Number(keys.has('KeyS') || keys.has('ArrowDown')) -
        Number(keys.has('KeyW') || keys.has('ArrowUp'))
    if ((x || z) && !p.swim && !p.climb) p.auto = false
    const n = Math.max(1, Math.hypot(x, z)),
      direction=porch(homes[p.ground],p)?homes[p.ground].angle:yaw,
      c = Math.cos(direction),
      s = Math.sin(direction)
    for (let d = j.phase ? 0 : dt; d > 0; d -= 1 / 120) {
      const open = p.glide
      const event = step(
        p,
        Math.min(d, 1 / 120),
        travel?.x ?? (x * c + z * s) / n,
        travel?.z ?? (z * c - x * s) / n,
      )
      boundaries(p)
      if (!open && p.glide) p.openAt = t
      if (event === 'splash') {
        waterAge = 0
        announce('수영 · 벽을 향해 나아가면 등반')
        sound.cue('splash')
        break
      }
      if (event) {
        sound.cue(event)
        if (event === 'summit') {
          save()
          announce(names[p.ground] + ' · 정상에 올랐습니다')
        } else if (event === 'seal') {
          j.timber++
          save()
          announce(
            [
              '',
              '나룻배의 널빤지 · 일흔세 명의 이름이 있다',
              '그을린 문짝 · 두 군의 이름이 한 줄에 있다',
              '다리의 마지막 들보를 찾았다',
            ][p.stage] + '  ·  기록 B',
          )
          noticeUntil = t + 4
        } else announce('마지막 섬으로 돌아왔습니다')
        break
      }
    }
    if (t > noticeUntil)
      text('toast',
        p.swim || p.climb
          ? ''
          : p.glide && p.vy > 1
            ? '↑  상승기류'
            : p.ground < 0 && !p.glide && p.vy < 0
              ? '백합을 펼치세요'
              : '')
    if (p.won && !p.courseSeen) {
      p.courseSeen = true
      $('ending').textContent = '다리의 끝에 남은 집'
      mode = 'end'
      $('hud').hidden = true
      $('end').hidden = false
      $('result').textContent =
        '다리의 나무는 피란선이 되었고, 그 배는 다실이 되었다.\n“저녁에 불빛이 보이면 차를 마시러 갈게.”  ─ 연이\n여행 계속을 눌러 북쪽 화로에서 다실을 고치세요.'
    }
    text('count', '바람의 봉인　' + p.stage + ' / 3')
    goal =
      p.ground === p.stage + 1
        ? '금빛 꽃의 중심으로 걸어가세요'
        : ['첫 섬에 착지하기', '상승기류를 타고 두 번째 섬으로', '마지막 누각에 닿기'][p.stage] || '완료'
    text('route', '행선지 · ' + names[p.dest] + ' ↻')
    if (p.ground < 0) {
      const a = islands[p.dest]
      const over = gapToCoast(a, p.x, p.z) < -1
      const above = p.y - (over ? height(a, p.x, p.z) : a.y)
      goal =
        '높이 ' +
        Math.round(above) +
        ' m  ·  ' +
        (over && above > 0
          ? '착지권 · 백합 접기'
          : p.lifting
            ? '상승기류로 고도 회복'
            : p.glide
              ? '바람결을 따라가세요'
              : '지금 백합 펼치기')
    } else if (p.won || p.ground > 3) goal = names[p.ground] + ' · 자유 여행'
    text('guide', p.swim || p.climb ? '섬 복귀' : p.auto ? '안내 중지' : '안내 비행')
    text('jump', p.swim ? '잠수' : p.climb ? '벽 점프' : porch(homes[p.ground],p) ? '나가기' :
      p.ground >= 0 ? '점프' : p.glide ? '백합 접기' : '백합 펼치기')
  }
  if (mode === 'play' && !j.phase && coop.enabled) coop.separate()
  if (mode === 'play') status()
  const active = mode === 'play' && !j.phase && !pair.kind,
    other = coop.enabled ? coop.p2 : null
  for (const msg of [
    team.update(t, dt, p, other, j, active),
    earth.update(t, dt, p, other, j, active),
  ]) {
    if (msg) {
      announce(msg)
      save()
    }
  }
  if (active) settle?.()
  for (const [key, hint] of [
    ['team', team.hint(p, other, j)],
    ['earth', earth.hint(p, j)],
  ]) {
    setHidden($(key), !active || !hint || !!observing)
    if (hint) text(key, hint)
  }
  narrative.update(dt, p, j, mode, tour.running)
  const trailMessage = trail.update(t, dt, p, other, j, active)
  if (trailMessage) {
    announce(trailMessage)
    save()
  }
  const path = trail.state()
  setHidden($('risk'), !active || !path?.choice)
  text('trail', path ? 'M　도전 취소' : 'M　바람길 도전')
  if (!active) $('morePanel').hidden = true
  if (active && path && !path.choice) {
    const a = Math.atan2(path.x - p.x, p.z - path.z) + yaw
    goal =
      '바람길  ' +
      ['↑', '↗', '→', '↘', '↓', '↙', '←', '↖'][(Math.round((a * 4) / Math.PI) + 16) % 8] +
      ' ' +
      Math.ceil(distance(p, path)) +
      'm   ·   ' +
      Math.ceil(path.clock) +
      '초'
  }
  if (active && p.trickTime > 0) text('toast', p.trick + '  × ' + p.trickChain)
  if (goal !== null) {
    text('objective', goal)
    goal = null
  }
  if (background) {
    showPet(false)
    wildlife(t, p, other, j)
    petting.update(t, dt, p, other, hero, companion, j, active)
    return
  }
  for (const view of [camera,secondCamera]) if(view.fov!==48) {
    view.fov=48
    view.updateProjectionMatrix()
  }
  hero.root.position.set(p.x, p.y, p.z)
  const speed = Math.hypot(p.vx, p.vz)
  if (mode === 'intro' || mode === 'closet') {
    hero.root.position.copy(islands[0])
    hero.root.rotation.y = spin - 0.24 + Math.sin(t * 0.5) * 0.09
    const portrait = camera.aspect < 0.8
    if (dressing) {
      hero.root.rotation.y = spin - 0.05
      camera.position.set(0, islands[0].y + 1.18, portrait ? 3.48 : 2.62)
      camera.lookAt(portrait ? 0 : -0.49 * camera.aspect, islands[0].y + (portrait ? 0.83 : 0.94), 0)
    } else {
      camera.position.set(0, islands[0].y + 1.54, portrait ? 1.74 : 1.33)
      camera.lookAt(portrait ? 0 : -0.27 * camera.aspect, islands[0].y + (portrait ? 1.26 : 1.45), 0)
    }
  } else {
    if (mode === 'end') heading = yaw
    else if (j.slash && Number.isFinite(p.woodYaw)) heading = p.woodYaw
    else if (j.slash > 0 && j.foes[p.ground]) {
      const f = j.foes[p.ground]
      heading = Math.atan2(f.x - p.x, f.z - p.z)
    } else if (speed > 0.1) heading = Math.atan2(p.vx, p.vz)
    const angle = heading
    hero.root.rotation.y +=
      Math.atan2(Math.sin(angle - hero.root.rotation.y), Math.cos(angle - hero.root.rotation.y)) *
      (1 - Math.exp(-14 * dt))
    range += ((p.ground >= 0 ? 5.3 : 7.4) - range) * (1 - Math.exp(-4 * dt))
    orbit(camera, p, yaw, pitch, zoom, range)
  }
  if (j.phase === 'build' || (mode === 'end' && p.ground === 3)) {
    const a = places[3].fire
    camera.position.set(a.x + 3, a.y + 2.6, a.z + (camera.aspect < 0.8 ? 12 : 6.6))
    camera.lookAt(a.x, a.y + 0.85, a.z - 2)
  } else if (j.phase) {
    const a = places[p.ground].fire
    const phone = camera.aspect < 0.85,
      menu = j.phase === 'choose'
    const raise =
      j.phase === 'sip'
        ? T.MathUtils.smoothstep(j.clock, 0, 1.4) * (1 - T.MathUtils.smoothstep(j.clock, 2, 2.6))
        : 0
    const size = phone ? (menu ? 2.68 : 2.52 - 0.62 * raise) : 1.54 - 0.27 * raise
    camera.position.set(
      a.x + 0.62 + size * (0.37 + raise * (j.tea === 'matcha' ? 0.65 : 0.2)),
      a.y + 0.61 + size * (0.33 - 0.14 * raise),
      a.z - 0.22 + size * (1 - (j.tea === 'matcha' ? 0.42 : 0) * raise),
    )
    camera.lookAt(
      a.x + 0.6 + (menu && !phone ? 0.29 : 0),
      a.y + (phone ? (menu ? 0.16 : 0.38) : 0.65) + raise * 0.14,
      a.z - 0.21,
    )
    if (lesson && j.phase === 'heat') {
      const w = 1 - T.MathUtils.smoothstep(j.clock, 1.1, 2.75)
      camera.position.lerp(v.set(a.x + 1.65, a.y + 1.34, a.z + (phone ? 4.25 : 2.04)), w)
      camera.lookAt(
        v
          .set(a.x + 0.6, a.y + (phone ? 0.38 : 0.65), a.z - 0.21)
          .lerp(new T.Vector3(a.x - 0.31, a.y + 0.89, a.z - 0.89), w),
      )
    }
  }
  if (mode === 'talk') {
    const a = resident ? { ...resident, y: resident.faceY } : guestSpot(j),
      r = camera.aspect < 0.8 ? 1.83 : 1.52
    const portraitAngle=resident ? (resident.angle ?? Math.PI)-guestAngle : guestAngle
    camera.position.set(
      a.x + r * Math.sin(portraitAngle),
      a.y + 0.09,
      a.z + r * Math.cos(portraitAngle),
    )
    camera.lookAt(a.x, a.y - (resident && innerHeight<520 ? .09 : .24), a.z)
  }
  const ritual = !!j.phase && j.phase !== 'build'
  hero.root.visible = j.phase !== 'build' && mode !== 'talk'
  hero.update(
    t,
    dt,
    ritual || mode === 'closet'
      ? 'idle'
      : mode === 'end'
        ? 'win'
        : j.slash
          ? 'slash'
          : j.dodge
            ? 'dodge'
            : j.harvest
              ? 'pick'
              : j.hurt
                ? 'hurt'
                : p.ground >= 0 || (p.swim && p.y >= -15.45)
                  ? speed > 0.25
                    ? 'run'
                    : 'idle'
                  : p.glide
                    ? 'glide'
                    : 'dive',
    pose(p, j),
  )
  waterAge = p.splashAge
  splash2(dt, coop.p2, coop.enabled ? coop.p2.splashAge : -1, hour)
  splash(dt, p, waterAge, hour)
  sun.position.copy(hero.root.position).add(solarOffset(hour, v))
  sun.target.position.copy(hero.root.position)
  const inset = renderParty(dt)
  pair.update(
    dt,
    p,
    coop.p2,
    hero,
    companion,
    camera,
    secondCamera,
    coop.enabled &&
      mode === 'play' &&
      !j.phase &&
      !j.slash &&
      !j.dodge &&
      !team.state().held &&
      !team.state().throwing &&
      !j.foes[p.ground]?.active,
    split,
  )
  if (j.impact > 0 && mode === 'play' && !j.phase) {
    camera.position.x += j.impact * 0.24 * Math.sin(t * 141)
    camera.position.y += j.impact * 0.17 * Math.cos(t * 117)
  }
  if (active && !observing) {
    battleView(camera, p, j.foes[p.ground], foxSpace, dt)
    if (inset) battleView(secondCamera, other, j.foes[other.ground], foxSpace, dt)
  }
  const line = mode === 'talk' ? spokenLine : mode === 'play' ? narrative.visibleLine : null
  const cue = direction(line, sound.playback(line), dt)
  const focus = mode === 'talk' ? resident?.name || (j.style === 'open' ? '센리큐' : '연이')
    : p.ground === 3 ? (j.style === 'open' ? '센리큐' : '연이') : null
  perform(faces, cue, focus, dt)
  for(const door of scene.userData.doors) door(dt,p,other)
  villagers(t, mode==='talk'?talker:p, j, camera.position)
  const props = camps(t, p, j, camera.position, lesson)
  ceremony(t, dt, ritual && !lesson ? props : null, places[p.ground]?.fire, j, outfit)
  demonstrate(t, dt, ritual && lesson ? props : null, places[p.ground]?.fire, j)
  if (ritual && lesson) hero.root.visible = false
  windFX(t, { ...p, sight: j.clear })
  const caller = wildlife.calledBy
  if (caller) {
    if (!active || t > callUntil || tour.running || (caller !== p && caller !== other) || !wildlife.canCall(caller, j)) {
      if (active && t > callUntil) announce('장애물에서 떨어진 평지에서 다시 불러 주세요')
      wildlife.calledBy = null
    } else if (distance(caller, wildlife.spot(j)) < 1.45 && Math.hypot(caller.vx, caller.vz) < 0.2) {
      wildlife.calledBy = null
      pet(caller)
    }
  }
  wildlife.observing = !!observing
  wildlife(t, p, coop.enabled ? coop.p2 : null, j,
    active && !tour.running && !coop.enabled && camera.aspect < 1 ? bond.birdSeat() : null)
  petting.update(t, dt, p, other, hero, companion, j, active)
  const petPose = petting.state()
  updateTail(t, dt, p, ritual, !!petPose.kind && petPose.player === 1)
  const petMenu = !active || !j.pet?.tamed || !wildlife.hint(j.pet?.owner === 2 && other ? other : p, j)
  setHidden($('belly'), petMenu)
  setHidden($('playFox'), petMenu)
  if (petPose.kind && petPose.player === 1) foxView = petPose.kind
  const closeup = petPose.kind && petPose.player === 1 && !split && active
  foxBlend = !active || split || p.ground < 0 || p.auto ? 0 :
    T.MathUtils.clamp(foxBlend + dt * (closeup ? 1.5 : -2.6), 0, 1)
  const observe = active && !!wildlife.hint(p, j) && !j.foes[p.ground]?.active
  setHidden($('observe'), !observe)
  if (!observe || speed > 0.45 || tour.running) observing = 0
  text('observe', ['여우 보기', '옆모습', '뒷모습', '돌아가기'][observing])
  if (observing) {
    const fox = wildlife.spot(j),
      angle = (fox.yaw || 0) + [0, 0.44, 1.57, 3.14][observing] + angleOffset
    const r = (observing === 3 ? 2.18 : 1.78) * Math.max(1, 1.27 / (camera.aspect / (split ? 2 : 1)))
    camera.position.set(
      fox.x + r * Math.sin(angle) * Math.cos(tiltFox),
      fox.y + 0.47 + r * Math.sin(tiltFox),
      fox.z + r * Math.cos(angle) * Math.cos(tiltFox),
    )
    camera.lookAt(fox.x, fox.y + 0.47, fox.z)
    if (!split && !petPose.kind) hero.root.visible = false
  }
  if (foxBlend > 0 || observing) {
    const fox = wildlife.spot(j)
    if (p.ground === fox.island && distance(p, fox) < 3)
      frameFox(camera, foxSpace, p, fox, foxView, petAngle,
        T.MathUtils.smoothstep(foxBlend, 0, 1), !!observing)
  }
  bond.update(t, dt, p, j, hero, split ? null : camera,
    active && !tour.running && !path?.choice && !observing && !wildlife.calledBy &&
    !petPose.kind && !foxBlend && !team.state().held && !team.state().throwing, !!wildlife.hint(p,j))
  showPet(true)
  fish(t, dt, p, bond.state(), hero)
  world(t, camera.position, p, hour)
  world.footsteps(p, inset ? coop.p2 : null)
  updateMeadow(t, p, inset ? coop.p2 : null, inset && split)
  sunlight()
  updateSky(hour)
  underwater(t, p, camera.position)
  effects(t, dt, p, camera)
  sound.update(t, dt, p, j, mode)
  reflectSea(camera,t,hour,active && !inset && !observing && !foxBlend && !petPose.kind && !ritual && !tour.running)
  const divided = inset && split
  const scenic = active && !observing && !petPose.kind && !foxBlend && !bond.state().kind && !lesson
  $('hud').classList.toggle('split', divided)
  if (divided) {
    const half = Math.floor(innerWidth / 2)
    renderer.setScissorTest(true)
    renderer.setViewport(0, 0, half, innerHeight)
    renderer.setScissor(0, 0, half, innerHeight)
    camera.aspect = half / innerHeight
    camera.updateProjectionMatrix()
    renderer.render(scene, camera)
    if (scenic) atmosphere(camera, p, dt)
    camera.aspect = innerWidth / innerHeight
    camera.updateProjectionMatrix()
    renderer.setViewport(half, 0, innerWidth - half, innerHeight)
    renderer.setScissor(half, 0, innerWidth - half, innerHeight)
    villagers(t, coop.p2, j, secondCamera.position)
    camps(t, coop.p2, j, secondCamera.position)
    world(t, secondCamera.position, coop.p2, hour)
    updateSky(hour)
    underwater(t, coop.p2, secondCamera.position)
    renderer.render(scene, secondCamera)
    if (scenic) atmosphere(secondCamera, coop.p2, dt)
    renderer.setScissorTest(false)
    renderer.setViewport(0, 0, innerWidth, innerHeight)
  } else glow.render(dt)
  if (!divided && scenic) atmosphere(camera, p, dt)
  if (inset && !divided) {
    villagers(t, coop.p2, j, secondCamera.position)
    camps(t, coop.p2, j, secondCamera.position)
    world(t, secondCamera.position, coop.p2, hour)
    updateSky(hour)
    underwater(t, coop.p2, secondCamera.position)
    const w = Math.min(innerWidth * 0.33, 340),
      h = w / 1.45
    renderer.setScissorTest(true)
    renderer.setViewport(14, innerHeight * 0.57 - h / 2, w, h)
    renderer.setScissor(14, innerHeight * 0.57 - h / 2, w, h)
    renderer.render(scene, secondCamera)
    if (scenic) atmosphere(secondCamera, coop.p2, dt)
    renderer.setScissorTest(false)
    renderer.setViewport(0, 0, innerWidth, innerHeight)
  }
  if (mode === 'play') marker()
  document.body.classList.toggle('petting', !!petPose.kind)
  if (petPose.kind) $('marker').hidden = true
  if (observing) $('marker').hidden = true
  document.body.classList.toggle('observing', !!observing)
  lily.update({
    active, running: tour.running, ground: p.ground, air: p.ground < 0, auto: p.auto,
    region: near(p,j), tree: pineNear(p)?.id ?? null, animal: bond.state().name,
    enemy: !!j.foes[p.ground]?.active, observing, petting: !!petPose.kind, path,
  })
  Object.assign(window, {
    gameState: {
      ...p,
      mode,
      hour,
      waterAge,
      tour: tour.running,
      task: tour.label,
      itinerary: tour.itinerary(),
      outfit,
      inset,
      divided,
      affection: pair.kind,
      gestureTime: pair.age,
      view: { yaw, pitch, zoom, rightYaw, rightPitch, rightZoom },
      speaking: sound.speaking,
      lesson,
      petting: petPose,
      bond: bond.state(),
      fish: fish.state(),
      team: team.state(),
      environment: earth.state(),
      narrative: narrative.state(),
      observing,
      trail: path,
      fox: wildlife.spot(j),
      party: {
        ...coop.save(),
        swim: coop.p2.swim,
        climb: coop.p2.climb,
        y: coop.p2.y,
        dive: coop.p2.dive,
      },
      elapsed,
      journey: structuredClone(j),
      audioLevel: sound.level,
      sound: sound.enabled,
      near: near(p, j),
      calls: renderer.info.render.calls,
    },
  })
}
requestAnimationFrame(draw)
