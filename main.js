import { createWind } from './wind.js'
import * as T from 'three'
import { createHero } from './character.js'
import { createWorld } from './world.js'
import { createEffects } from './effects.js'
import { islands, seals, reset, action, step, distance } from './flight.js'
const $ = (id) => document.getElementById(id)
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
  effects = createEffects(scene, islands)
// Keep the sculpted facial shading while adding warm rim light and stepped highlights.
hero.root.traverse((part) => {
  if (!(part instanceof T.Mesh)) return
  part.material.onBeforeCompile = (shader) => {
    shader.fragmentShader = shader.fragmentShader.replace(
      '#include <opaque_fragment>',
      `
    float rim=1.-max(0.,dot(normal,normalize(vViewPosition)));
    float key=max(0.,dot(normal,directionalLights[0].direction));
    outgoingLight*=.97+.08*smoothstep(.48,.52,key);
    outgoingLight+=vec3(1.,.78,.46)*(.032+.07*key)*pow(rim,3.);
    #include <opaque_fragment>
  `,
    )
  }
})
scene.add(hero.root)
const windFX = createWind(scene)
const p = {}
reset(p)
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
}
resize()
window.onresize = resize
function begin() {
  zoom = 1
  mode = 'play'
  reset(p)
  yaw = 0
  pitch = 0.28
  elapsed = 0
  range = 5.3
  heading = Math.PI
  noticeUntil = 0
  $('intro').hidden = $('shade').hidden = $('end').hidden = true
  $('hud').hidden = false
}
$('start').onclick = $('retry').onclick = begin
$('guide').onclick = () => {
  p.auto = !p.auto
  if (p.auto) {
    yaw = 0
    pitch = 0.32
  }
}
$('jump').onclick = () => {
  p.auto = false
  action(p)
}
$('back').onclick = () => reset(p, p.stage)
$('home').onclick = () => {
  mode = 'intro'
  reset(p)
  spin = 0
  $('intro').hidden = $('shade').hidden = false
  $('hud').hidden = true
}
const keys = new Set()
window.onkeydown = (e) => {
  if (e.repeat) return
  if (mode !== 'play') {
    if (['Enter', 'Space'].includes(e.code)) {
      e.preventDefault()
      begin()
    }
    return
  }
  keys.add(e.code)
  if (e.code === 'Space') {
    e.preventDefault()
    $('jump').click()
  }
  if (e.code === 'KeyF') $('guide').click()
  if (e.code === 'KeyR') $('back').click()
}
window.onkeyup = (e) => keys.delete(e.code)
window.onblur = () => keys.clear()
canvas.onwheel = (e) => {
  e.preventDefault()
  zoom = T.MathUtils.clamp(zoom * Math.exp(e.deltaY * 0.001), 0.33, 1.55)
}
canvas.onpointerdown = (e) => canvas.setPointerCapture(e.pointerId)
canvas.onpointermove = (e) => {
  if (!canvas.hasPointerCapture(e.pointerId)) return
  if (mode === 'intro') spin += e.movementX * 0.01
  else {
    yaw -= e.movementX * 0.006
    pitch = T.MathUtils.clamp(pitch + e.movementY * 0.005, -0.16, 1)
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
  const a = seals[p.stage],
    m = $('marker')
  if (!a) return
  v.set(a.x, a.y + 3.5, a.z).project(camera)
  const behind = v.z > 1 || v.z < 0
  m.hidden = distance(p, a) < 2
  if (behind) {
    v.x = v.x > 0 ? -0.84 : 0.84
    v.y = 0
  } else if (Math.abs(v.x) < 0.28 && v.y < 0.64) v.y = 0.64
  m.style.left = T.MathUtils.clamp((v.x + 1) * 50, 8, 92) + '%'
  m.style.top = T.MathUtils.clamp((1 - v.y) * 50, 18, 78) + '%'
  m.textContent =
    (behind ? '뒤쪽 · ' : '') +
    (['이슬터', '솔바람뜰', '구름정'][p.stage] + '  ' + Math.round(distance(p, a)) + ' m')
}
function draw(now) {
  const dt = Math.max(0, Math.min(0.1, (now - last) / 1000))
  last = now
  t += dt
  if (mode === 'play') {
    elapsed += dt
    const x =
        stickX +
        Number(keys.has('KeyD') || keys.has('ArrowRight')) -
        Number(keys.has('KeyA') || keys.has('ArrowLeft')),
      z =
        stickZ +
        Number(keys.has('KeyS') || keys.has('ArrowDown')) -
        Number(keys.has('KeyW') || keys.has('ArrowUp'))
    if (x || z) p.auto = false
    const n = Math.max(1, Math.hypot(x, z)),
      c = Math.cos(yaw),
      s = Math.sin(yaw)
    for (let d = dt; d > 0; d -= 1 / 120) {
      const event = step(p, Math.min(d, 1 / 120), (x * c + z * s) / n, (z * c - x * s) / n)
      if (event) {
        announce(event === 'seal' ? '✧  바람의 봉인이 풀렸습니다' : '마지막 섬으로 돌아왔습니다')
        break
      }
    }
    if (t > noticeUntil)
      $('toast').textContent =
        p.glide && p.vy > 1
          ? '↑  상승기류'
          : p.ground < 0 && !p.glide && p.vy < 0
            ? '백합을 펼치세요'
            : ''
    if (p.won) {
      mode = 'end'
      $('hud').hidden = true
      $('end').hidden = false
      $('result').textContent = '세 섬을 이은 시간　' + elapsed.toFixed(1) + '초'
    }
    $('count').textContent = '바람의 봉인　' + p.stage + ' / 3'
    $('objective').textContent =
      p.ground === p.stage + 1
        ? '금빛 꽃의 중심으로 걸어가세요'
        : ['첫 섬에 착지하기', '상승기류를 타고 두 번째 섬으로', '마지막 누각에 닿기'][p.stage] || '완료'
    $('guide').textContent = p.auto ? '안내 중지' : '안내 비행'
    $('jump').textContent = p.ground >= 0 ? '점프' : p.glide ? '백합 접기' : '백합 펼치기'
  }
  hero.root.position.set(p.x, p.y, p.z)
  const speed = Math.hypot(p.vx, p.vz)
  if (mode === 'intro') {
    hero.root.rotation.y = spin - 0.24 + Math.sin(t * 0.5) * 0.09
    const portrait = camera.aspect < 0.8
    camera.position.set(0, p.y + 1.54, portrait ? 1.74 : 1.33)
    camera.lookAt(portrait ? 0 : -0.27 * camera.aspect, p.y + (portrait ? 1.26 : 1.45), 0)
  } else {
    if (p.won) heading = yaw
    else if (speed > 0.1) heading = Math.atan2(p.vx, p.vz)
    const angle = heading
    hero.root.rotation.y +=
      Math.atan2(Math.sin(angle - hero.root.rotation.y), Math.cos(angle - hero.root.rotation.y)) *
      (1 - Math.exp(-14 * dt))
    range += ((p.ground >= 0 ? 5.3 : 7.4) - range) * (1 - Math.exp(-4 * dt))
    const r = range * (camera.aspect < 0.8 ? 1.38 : 1) * zoom
    const focus = p.y + 1.15 + Math.max(0, 1 - zoom) * 0.48
    camera.position.set(
      p.x + r * Math.sin(yaw) * Math.cos(pitch),
      focus + r * Math.sin(pitch),
      p.z + r * Math.cos(yaw) * Math.cos(pitch),
    )
    camera.lookAt(p.x, focus, p.z)
  }
  hero.update(
    t,
    dt,
    p.won ? 'win' : p.ground >= 0 ? (speed > 0.25 ? 'run' : 'idle') : p.glide ? 'glide' : 'dive',
  )
  sun.position.copy(hero.root.position).add(v.set(-32, 48, 20))
  sun.target.position.copy(hero.root.position)
  windFX(t, p)
  world(t)
  effects(t, dt, p, camera)
  renderer.render(scene, camera)
  if (mode === 'play') marker()
  Object.assign(window, { gameState: { ...p, mode, elapsed, calls: renderer.info.render.calls } })
  requestAnimationFrame(draw)
}
requestAnimationFrame(draw)
