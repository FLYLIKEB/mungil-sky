import { flank, guardFox } from './combat-space.js'
import { height, radius as coastRadius } from './terrain.js'
import {createMeadow} from './meadow-models.js'
import * as THREE from 'three'
import { islands, distance } from './flight.js'
import { createFox } from './fox-model.js'

// All species face +Z, with independent limb pivots.
export function createWildlife(scene) {
  const animals=[]
  function joint(parent, x = 0, y = 0, z = 0) {
    const node = new THREE.Object3D()
    node.position.set(x, y, z)
    if (parent) parent.add(node)
    return node
  }
  function animal(kind, island, x, z, yaw) {
    const home = islands[island],
      fox = kind === 'fox',
      bird = kind === 'bird'
    const root = joint(null, home.x + x, home.y + 0.015, home.z + z)
    root.rotation.y = yaw
    const body = joint(root),
      head = joint(body, 0, fox ? 0.52 : bird ? 0.29 : 0.35, fox ? 0.34 : bird ? 0.09 : 0.17)
    const tail = joint(body, 0, fox ? 0.405 : bird ? 0.19 : 0.215, fox ? -0.295 : bird ? -0.105 : -0.2)
    const legs = [],
      ears = [],
      wings = []
    if (fox) createFox(root,body,head,tail,ears,legs,joint)
    else createMeadow(bird,root,body,head,tail,ears,legs,wings,joint)
    scene.add(root)
    animals.push({
      root,
      body,
      head,
      tail,
      legs,
      wings,
      ears,
      home,
      island,
      fox,
      bird,
      phase: animals.length * 2.39,
      target: yaw,
      alarm: 0,
      cooldown: 0,
      lift: 0,
      stride: 0,
    })
  }
  animal('fox', 0, -1.9, -4.5, 0.72)
  animal('hare', 0, 3.8, -4.6, -0.64)
  animal('bird', 0, -2.8, 1.4, 1.8)
  for (let i = 1; i < islands.length; i++) {
    animal(i % 2 ? 'hare' : 'fox', i, -2.7, 3.1, 2.4)
    animal('bird', i, 3.3, -3.2, -0.85)
  }
  const friend = animals[0]
  const pace = (who) => Math.hypot(who.vx || 0, who.vz || 0)
  let last = 0,
    partner = null,
    nextTouch = 0,
    mood = 'wander',
    away = 0,
    session
  function moveHome(index, x, z) {
    const home = islands[index]
    friend.home = home
    friend.island = index
    friend.root.position.set(home.x + x, home.y + 0.015, home.z + z)
    friend.alarm = friend.cooldown = 0
    away = 0
  }
  function wildlife(t, p, q, j = null, birdSeat = null) {
    if (session !== j) {
      session = j
      nextTouch = 0
      wildlife.calledBy = null
      moveHome(0, -1.9, -4.5)
    }
    partner = q
    const pet = j?.pet,
      leader = pet?.owner === 2 && q ? q : p
    const dt = Math.max(0, Math.min(0.08, t - last))
    last = t
    // Wait on the departure island until the traveller has actually landed.
    if (pet?.tamed && leader?.ground >= 0 && leader.ground !== friend.island) {
      away += dt
      if (away > 0.42) {
        const home = islands[leader.ground]
        const yaw = Math.atan2(leader.x - home.x, leader.z - home.z) + 0.68
        const arrival = wildlife.space.landing(leader.ground, leader, yaw)
        moveHome(leader.ground, arrival.x - home.x, arrival.z - home.z)
      }
    } else away = 0
    for (const a of animals) {
      const { root, home, head, body, tail, fox, bird, phase } = a
      const pos = root.position
      const dist = (who) =>
        who ? (who.x - pos.x) ** 2 + (who.y - pos.y) ** 2 + (who.z - pos.z) ** 2 : Infinity
      const dp = dist(p),
        dq = dist(q),
        nearest = dp < dq ? p : q
      root.visible = Math.min(dp, dq) < 48 ** 2
      if (!root.visible) continue
      a.cooldown -= dt
      a.alarm = Math.max(0, a.alarm - dt)
      const close = Math.sqrt(Math.min(dp, dq))
      const companion = a === friend && pet?.tamed
      // Stage the companion on the same cut as the seated host. The normal
      // follower takes over from this spot as soon as the ceremony ends.
      const tea = companion && j.phase && j.phase !== 'build' &&
        leader.ground === a.island && p.ground === a.island
      const seat = tea && wildlife.space.teaSeat(a.island, leader)
      if (tea && !seat) {
        root.visible = false
        continue
      }
      const cautious = a === friend && !companion
      const caller = cautious && wildlife.calledBy
      if (caller) a.alarm = 0
      const calm = nearest && pace(nearest) < 0.65 && nearest.ground === a.island
      const shy = !bird && !fox
      const startled = bird
        ? close < 2.25
        : cautious
          ? close < 1.65 && pace(nearest) > 6 && !pet?.trust
          : shy
            ? close < 1 || (close < 2.8 && pace(nearest) > 3)
            : close < 3.1
      if (!caller && !companion && nearest && a.cooldown <= 0 && startled) {
        a.target = Math.atan2(pos.x - nearest.x, pos.z - nearest.z)
        a.alarm = cautious ? 1.02 : 1.78
        a.cooldown = cautious ? 3.6 : 2.37
      }
      const alert = a.alarm > (cautious ? 0.77 : 1.53)
      let run = a.alarm > 0 && !alert,
        walk = !a.alarm && Math.sin(t * 0.88 + phase) > 0.08
      let followSpeed = 0,
        watching = false
      if (!a.alarm) a.target = phase + Math.sin(t * 0.59 + phase) * 1.65 + t * 0.31
      const x = pos.x - home.x,
        z = pos.z - home.z,
        radius = Math.hypot(x, z)
      if (seat) {
        pos.x = seat.x
        pos.z = seat.z
        root.rotation.y = a.target = seat.yaw
        run = walk = false
        watching = true
      } else if (caller) {
        const gap = distance(caller, pos)
        a.target = Math.atan2(caller.x - pos.x, caller.z - pos.z)
        followSpeed = Math.min(4.2, Math.max(0, gap - 1) * 4)
        run = followSpeed > 3
        walk = !run && followSpeed > 0
      } else if (companion) {
        const landed = leader?.ground === a.island
        const gap = landed ? Math.hypot(leader.x - pos.x, leader.z - pos.z) : 0
        if (landed) a.target = Math.atan2(leader.x - pos.x, leader.z - pos.z)
        followSpeed = Math.min(11, Math.max(0, gap - 1.28) * 2.55)
        if (followSpeed < 0.28) followSpeed = 0
        run = followSpeed > 3
        walk = !run && followSpeed > 0
        watching = landed && !run && !walk
      } else if (!a.alarm && ((cautious && close < 4.5) || (shy && calm && close < 5))) {
        a.target = Math.atan2(nearest.x - pos.x, nearest.z - pos.z)
        walk = calm && close > (shy ? 1.55 : 1.75) && (!shy || Math.sin(t * 2 + phase) > -0.32)
        watching = !walk
      } else if (cautious && !a.alarm && Math.hypot(x + 1.9, z + 4.5) > 2.2) {
        a.target = Math.atan2(-1.9 - x, -4.5 - z)
        walk = true
      }
      const following = caller || (!seat && companion && leader?.ground === a.island && leader)
      if (following) {
        const target = companion ? flank(wildlife.space, a.island, pos, following, j.foes[a.island]) : following
        const wait = birdSeat && companion && target === leader && !leader.auto &&
          pace(leader) < .65 && wildlife.space.clear(a.island, pos, birdSeat)
        const via = wait ? (distance(pos, birdSeat) > .08 ? birdSeat : null)
          : wildlife.space.waypoint(a.island, pos, target)
        if (!via) {
          followSpeed = 0
          run = walk = false
          watching = true
        } else if (via !== following) {
          a.target = Math.atan2(via.x - pos.x, via.z - pos.z)
          followSpeed = Math.min(4.2, distance(pos, via) * 5)
          run = followSpeed > 3
          walk = !run && followSpeed > .2
          watching = !run && !walk
        }
      }
      if (a === friend)
        mood = caller ? 'call' : alert
          ? 'alert'
          : a.alarm
            ? 'flee'
            : run
              ? 'run'
              : walk
                ? 'walk'
                : watching
                  ? 'watch'
                  : 'wait'
      // Turn along the rim before reaching it, and skirt the tea hut and fire.
      if (!caller && !companion && radius > home.r - 2.3 && Math.sin(a.target) * x + Math.cos(a.target) * z > 0)
        a.target = Math.atan2(-x, -z) + (Math.sin(phase) > 0 ? 1 : -1) * 0.92
      if (!companion && a.island === 3 && z < -2.3 && Math.abs(x) < 4.5) a.target = x > 0 ? 0.72 : -0.72
      if (!caller && !companion && a.island !== 3 && (x - 2) ** 2 + (z - 1.6) ** 2 < 1.65)
        a.target = Math.atan2(x - 2, z - 1.6)
      const delta = a.target - root.rotation.y
      root.rotation.y +=
        Math.atan2(Math.sin(delta), Math.cos(delta)) * Math.min(1, dt * (a.alarm || companion || caller ? 13 : 3))
      const speed = companion || caller
        ? followSpeed * Math.max(0, Math.cos(delta))
        : run
          ? bird
            ? 4.4
            : fox
              ? 3.64
              : 3.03
          : walk
            ? fox
              ? 0.61
              : 0.42
            : 0
      a.stride += dt * (companion || caller ? 5 + Math.min(17, speed * 2.7) : run ? 15 : 8)
      const beat = Math.sin(a.stride),
        hop = Math.max(0, beat)
      const step = speed * dt * (fox || (bird && run) ? 1 : hop * Math.PI)
      const direction = following ? a.target : root.rotation.y
      const next = { x: pos.x + Math.sin(direction) * step, z: pos.z + Math.cos(direction) * step }
      if (!seat && companion && leader.ground === a.island && (j.foes[a.island]?.active || j.foes[a.island]?.exit>0)) {
        guardFox(wildlife.space, a.island, pos, next, root.rotation.y, p, q, j.foes[a.island])
      } else if (a !== friend || wildlife.space.clear(a.island, pos, next)) {
        pos.x = next.x
        pos.z = next.z
      }
      const limit = companion || caller
        ? coastRadius(home, Math.atan2(pos.z - home.z, pos.x - home.x))
        : home.r
      const bound = Math.max(1, Math.hypot(pos.x - home.x, pos.z - home.z) / (limit - 1.06))
      pos.x = home.x + (pos.x - home.x) / bound
      pos.z = home.z + (pos.z - home.z) / bound
      pos.y = height(home, pos.x, pos.z) + 0.015
      a.lift += ((bird && run ? 1.45 + 0.23 * Math.sin(t * 4) : 0) - a.lift) * Math.min(1, dt * 4)
      body.position.y =
        a.lift +
        (speed
          ? fox
            ? (run ? 0.069 : 0.023) * beat ** 2
            : hop * (run ? 0.23 : 0.084)
          : 0.006 * Math.sin(t * 3 + phase))
      body.rotation.x = run ? -0.12 * beat : 0
      head.rotation.x = alert
        ? -0.39
        : speed
          ? -0.05 + beat * 0.066
          : 0.17 + 0.24 * Math.sin(t * 2.2 + phase)
      head.rotation.y = speed ? 0.03 * beat : 0.44 * Math.sin(t * 1.8 + phase)
      tail.rotation.y = Math.sin(t * (run ? 8 : 3) + phase) * (fox ? 0.38 : 0.1)
      tail.rotation.x = run ? 0.36 : 0.11 * Math.sin(t * 3 + phase)
      if (watching) {
        head.rotation.x = -0.28 + 0.055 * Math.sin(t * 3 + phase)
        head.rotation.y = 0.06 * Math.sin(t * 2 + phase)
      }
      head.rotation.z = watching ? Math.sin(t * 1.8 + phase) * 0.15 : 0
      if (a === friend && (companion || t < nextTouch)) {
        const happy = t < nextTouch || watching
        tail.rotation.y = Math.sin(t * (happy ? 12 : 6)) * (happy ? 0.79 : 0.4)
        tail.rotation.x = happy ? 0.53 : 0.33
        if (t < nextTouch) head.rotation.z = 0.28 * Math.sin((nextTouch - t) * 3.7)
      }
      const observing = a === friend && wildlife.observing
      if (fox) {
        // The resting brush hangs low even while the fox greets its companion.
        tail.rotation.x = run ? .25 : .045 + .032 * Math.sin(t * 2.3 + phase)
        tail.rotation.y *= .63
        head.rotation.x *= .48
        head.rotation.z *= .6
        if (observing) {
          head.rotation.set(.017 + .016 * Math.sin(t * 2), .034 * Math.sin(t * 1.6), .018 * Math.sin(t))
          tail.rotation.set(.012 + .012 * Math.sin(t * 2), .09 * Math.sin(t * 1.9), 0)
        }
      }
      a.ears.forEach((ear, i) => {
        ear.rotation.x = alert
          ? 0.04
          : run
            ? -0.91 + 0.18 * beat
            : -0.23 +
              0.09 * Math.sin(t * 3 + i + phase) -
              0.31 * Math.pow(Math.max(0, Math.sin(t * 2.38 + phase + i)), 16)
        ear.rotation.z = (i ? -1 : 1) * (alert ? 0.1 : 0.27 + 0.08 * Math.sin(t * 2.6 + i))
        if (fox && !run) {
          ear.rotation.x *= observing ? .22 : .53
          ear.rotation.z *= .78
        }
      })
      a.legs.forEach((leg, i) => {
        const sign = run || !fox ? (i % 2 ? 1 : -1) : i === 0 || i === 3 ? 1 : -1
        leg.rotation.x = speed ? sign * beat * (run ? 0.81 : 0.36) : 0
      })
      a.wings.forEach((wing, i) => {
        wing.rotation.z = (i ? 1 : -1) * (a.lift > 0.08 ? 1.39 + 1.02 * Math.sin(t * 28) : 0.04)
      })
      root.updateMatrixWorld()
    }
  }
  wildlife.observing=false
  wildlife.spot = (j) => ({
    ...friend.root.position,
    yaw: friend.root.rotation.y,
    island: friend.island,
    trust: j?.pet?.trust || 0,
    tamed: !!j?.pet?.tamed,
    owner: j?.pet?.owner || 1,
    state: mood,
  })
  // Calling is available from the spring and spawn. Keep close-only actions local.
  wildlife.space = null
  wildlife.calledBy = null
  wildlife.canCall = (who, j) =>
    who && !who.auto && !j.pet?.tamed && who.ground === 0 && friend.island === 0 &&
    distance(who, friend.root.position) <= 8 && !j.foes[0]?.active
  wildlife.hint = (who, j) => {
    const pos = friend.root.position
    if (
      !who ||
      who.ground !== friend.island ||
      friend.alarm ||
      Math.hypot(who.x - pos.x, who.z - pos.z) > 2.5
    )
      return ''
    return j?.pet?.tamed
      ? '여우 쓰다듬기'
      : ['여우에게 손 내밀기', '여우와 눈 맞추기', '여우 쓰다듬기'][j?.pet?.trust || 0]
  }
  wildlife.interact = (who, j) => {
    if (!j || !wildlife.hint(who, j)) return ''
    if (last < nextTouch && !j.pet?.tamed) {
      nextTouch = last + 0.85
      return ''
    }
    nextTouch = last + 0.85
    const trust = Math.min(3, (j.pet?.trust || 0) + 1)
    const bonded = j.pet?.tamed
    j.pet = { trust, tamed: trust === 3, owner: who === partner ? 2 : 1 }
    if (bonded) return (who === partner ? '지우' : '문길') + ' 곁으로 여우가 다가옵니다'
    return [
      '',
      '여우가 손 냄새를 맡습니다 · 1/3',
      '여우가 가만히 눈을 감습니다 · 2/3',
      '마음을 연 붉은여우가 여행을 함께합니다 · 3/3',
    ][trust]
  }
  scene.userData.wildAnimals = animals
  return wildlife
}
