import { height } from './terrain.js'
import * as T from 'three'
import { distance } from './flight.js'

const { sin, cos, PI, hypot, atan2 } = Math
const { lerp, smoothstep, clamp } = T.MathUtils
const turn = (from, to, w) => from + atan2(sin(to - from), cos(to - from)) * w

// Run after wildlife and the normal character animators. Their resting poses
// are the source for the blend, so clothing and character proportions survive.
export function kneelLegs(limb, weight) {
  const {leg, knee, pleats, s} = limb
  // Fold the trailing cloth toward the shin as the raised knee bends.
  leg.rotation.x = (s > 0 ? -.21 : -.87) * weight
  knee.rotation.x = (s > 0 ? 1.76 : 1.95) * weight
  if (s < 0 && pleats) pleats.rotation.x = lerp(pleats.rotation.x, .62, weight)
}

export function createPetting(scene, space) {
  const fox = scene.userData.wildAnimals[0]
  const { root, body, legs, head, tail } = fox
  const neck = head.position.clone()
  const pelt = body.children.find((n) => n.isMesh)
  // The standing neck is high above the spine. Fold only this fox's nape
  // forward when she lies down; the cached geometry belongs to all foxes.
  const standing = pelt.geometry
  const resting = standing.clone()
  const source = standing.attributes.position
  const bent = resting.attributes.position
  const neckWeights = Array.from(
    { length: source.count },
    (_, i) => smoothstep(source.getY(i), 235, 367.5) * smoothstep(source.getZ(i), 20, 95),
  )
  let bentAt = 0
  function foldNeck(amount) {
    pelt.geometry = amount ? resting : standing
    if (!amount || amount === bentAt) return
    bentAt = amount
    for (let i = 0; i < source.count; i++) {
      const f = amount * neckWeights[i]
      // Round the projecting ruff inward so spine and shoulders share the floor.
      const x = source.getX(i),
        y = source.getY(i) - 75.5 * f
      const excess = Math.max(0, -(x * sin(2.56) + (y - 212.5) * cos(2.56)) - 81.5)
      bent.setX(i, x + sin(2.56) * excess * amount)
      bent.setY(i, y + cos(2.56) * excess * amount)
      bent.setZ(i, source.getZ(i) + 57 * f)
    }
    bent.needsUpdate = true
    resting.computeVertexNormals()
    resting.computeBoundingSphere()
  }
  // Find the actual support point instead of a rotated bounding-box corner.
  const local = new T.Matrix4(),
    inverse = new T.Matrix4()
  function floor(node) {
    let min = Infinity
    node.traverse((m) => {
      if (!m.isMesh) return
      const a = m.geometry.attributes.position.array
      const e = local.multiplyMatrices(inverse, m.matrixWorld).elements
      for (let i = 0; i < a.length; i += 3)
        min = Math.min(min, e[1] * a[i] + e[5] * a[i + 1] + e[9] * a[i + 2] + e[13])
    })
    return min
  }
  const brushBase = tail.position.clone()
  const rotate = new T.Quaternion(),
    relative = new T.Quaternion()
  const palm = new T.Group()
  const skin = new T.MeshLambertMaterial({ color: 0xffc49c })
  const ball = new T.SphereGeometry(1, 12, 8)
  function pad(parent, x, y, z, w, h, d) {
    const part = new T.Mesh(ball, skin)
    part.position.set(x, y, z)
    part.scale.set(w, h, d)
    parent.add(part)
    return part
  }
  const wrist = pad(scene, 0, 0, 0, 0.043, 0.04, 0.042)
  pad(palm, 0, 0, 0, 0.048, 0.029, 0.046)
  pad(palm, -0.043, -0.002, 0.017, 0.017, 0.016, 0.032).rotation.y = -0.62
  const fingers = Array.from({ length: 4 }, (_, i) =>
    pad(palm, (i - 1.5) * 0.021, -0.007, 0.046, 0.012, 0.014, 0.033 - 0.004 * Math.abs(i - 1)),
  )
  scene.add(palm)
  palm.visible = wrist.visible = false
  const ray = new T.Raycaster()
  const down = new T.Vector3(0, -1, 0),
    goal = new T.Vector3(),
    joint = new T.Vector3()
  const aim = new T.Quaternion(),
    hand = new T.Vector3(),
    centre = new T.Vector3()
  let kind = '',
    age = 0,
    player = 0,
    handGap = -1,
    who,
    arm,
    heading,
    facing,
    approachTime
  let origin, foxYaw, startYaw, base, session, foxStart
  function resetPose() {
    if (arm) {
      arm.scale.set(1, 1, 1)
      for (const child of arm.children) if (child.isMesh) child.visible = true
    }
    palm.visible = wrist.visible = false
    tail.position.copy(brushBase)
    foldNeck(0)
    body.position.x = body.rotation.z = 0
    head.position.copy(neck)
    for (const leg of legs) {
      leg.rotation.z = 0
      leg.scale.y = 1
    }
    handGap = -1
  }
  function stop() {
    if (kind === 'belly' || kind === 'play') {
      body.rotation.x = 0
      body.position.y = 0
      head.rotation.set(0, 0, 0)
      tail.rotation.set(0, 0, 0)
      legs.forEach((leg) => {
        leg.rotation.x = 0
      })
    }
    resetPose()
    kind = ''
    arm = who = null
    age = player = 0
  }
  function start(q, action = 'back') {
    if (
      !q ||
      q.auto ||
      q.ground !== fox.island ||
      distance(q, root.position) > 2.55 ||
      hypot(q.vx, q.vz) > 2.7 ||
      fox.alarm ||
      !['back', 'belly', 'play'].includes(action)
    )
      return false
    const spot = space.pose(q, root.position, action)
    if (!spot) return false
    if (who === q && kind === action) {
      age = Math.min(age, approachTime + 1.55)
      return true
    }
    if (who) stop()
    who = q
    kind = action
    age = 0
    origin = new T.Vector3().copy(q)
    heading = spot.heading
    facing = spot.facing
    foxYaw = root.rotation.y
    foxStart = root.position.clone()
    base = foxStart.clone().set(spot.base.x, foxStart.y, spot.base.z)
    approachTime = 0.32 + 0.44 * distance(foxStart, base)
    startYaw = session = undefined
    return true
  }

  function update(t, dt, p, p2, hero, companion, j, active) {
    if (!who) return
    resetPose()
    const actor = who === p ? hero : who === p2 ? companion : null
    const state = who === p ? j : who
    if (
      !active ||
      !actor?.teaRig ||
      (session && session !== j) ||
      who.auto ||
      who.ground !== fox.island ||
      who.ground < 0 ||
      state.slash > 0 ||
      state.dodge > 0 ||
      state.hurt > 0 ||
      j.phase ||
      j.foes?.[who.ground]?.active ||
      hypot(who.vx, who.vz) > (age < 0.12 ? 2.9 : 1.15) ||
      distance(who, origin) > 0.22 ||
      !space.clear(who.ground, who, base) ||
      !space.clear(who.ground, root.position, base)
    ) {
      stop()
      return
    }
    session = j
    player = who === p ? 1 : 2
    const { pivot, torso, limbs, head: face } = actor.teaRig
    const avatar = actor.root
    startYaw ??= avatar.rotation.y
    age += dt
    const u = age - approachTime
    if (u > 4.15) {
      stop()
      return
    }
    const arriving = smoothstep(age, 0.08, approachTime)
    const kneel = smoothstep(u, -0.1, 0.53) * (1 - smoothstep(u, 3.54, 4.15))
    const raise = smoothstep(u, -.24, .22) * (1 - smoothstep(u, 3.73, 4.15))
    const touch = smoothstep(u, 0.23, 0.78) * (1 - smoothstep(u, 3.24, 3.73))
    const tuck = kind === 'belly' ? smoothstep(u, -0.08, 0.7) * (1 - smoothstep(u, 3.3, 4.15)) : 0
    const roll = tuck * 2.56
    const play = kind === 'play' ? touch : 0
    // The raised hand leads each jump. Front paws settle before the next offer.
    const beat = u < 3.27 ? Math.max(0, u - 0.63) % 1.32 : 0
    const cue = play * smoothstep(beat, 0, 0.32) * (1 - smoothstep(beat, 0.7, 1.08))
    const bow = play * (smoothstep(beat, 0.07, 0.23) * (1 - smoothstep(beat, 0.23, 0.32))
      + 0.63 * smoothstep(beat, 0.85, 0.96) * (1 - smoothstep(beat, 0.96, 1.16)))
    const leap = clamp((beat - 0.32) / 0.56, 0, 1)
    const hop = play * 4 * leap * (1 - leap)
    const stride = sin(age * 14) * sin(arriving * PI) * Math.min(1, distance(foxStart, base) * 2)
    avatar.rotation.y = turn(startYaw, heading, smoothstep(age, 0, 0.36))
    pivot.position.y = lerp(0.83, 0.47, kneel)
    pivot.rotation.x = 0
    torso.rotation.set(kneel * (0.51 + (0.16 * roll) / PI - 0.23 * play - 0.09 * cue), 0.07 * kneel, -0.04 * kneel)
    face.rotation.set(kneel * (0.24 + 0.11 * play - hop * 0.24), kneel * (0.18 + 0.06 * sin(u * 5)), -0.04 * kneel)
    for (const limb of limbs) {
      kneelLegs(limb, kneel)
      limb.arm.rotation.x = limb.s > 0 ? -2.05 * raise : -.48 * kneel
      if (limb.s > 0) arm = limb.arm
      else if (kind === 'play') limb.arm.rotation.x += 0.68 * kneel
    }

    root.position.lerpVectors(foxStart, base, arriving)
    if (fox.home) root.position.y = height(fox.home, root.position.x, root.position.z) + 0.015
    root.rotation.y = turn(foxYaw, facing, smoothstep(age, 0, approachTime + 0.45))
    // Roll around the spine, not the paws. Keep the muzzle clear of the ground.
    body.rotation.set(-0.08 * hop + 0.06 * bow, 0, roll)
    body.position.x = 0.425 * sin(roll)
    body.position.y = 0.425 * (1 - cos(roll)) - 0.193 * tuck + 0.19 * hop - 0.05 * bow + 0.007 * sin(t * 4)
    head.position.x += 0.11 * sin(roll)
    head.position.y -= 0.198 * tuck
    head.rotation.set(-0.15 - 0.25 * hop - 0.12 * cue, 0.4 * kneel * (1 - play), -0.59 * roll + 0.08 * sin(t * 4))
    tail.rotation.set(0.16 + 0.28 * hop, sin(t * (play ? 13 : 8)) * 0.56, 0)
    legs.forEach((leg, i) => {
      const sign = i % 2 ? 1 : -1
      leg.scale.y = 1 - 0.18 * tuck - 0.14 * bow
      leg.rotation.x = sign * (0.42 * stride + 0.75 * tuck + 0.52 * hop + 0.15 * tuck * sin(t * 8 + i))
      leg.rotation.z = (i < 2 ? -1 : 1) * (0.36 * tuck + 0.14 * hop)
    })
    if (tuck) {
      foldNeck(tuck)
      // The skull and brush rotate independently of the rib cage. The muzzle
      // faces up and the fluffed tail lies along the ground, beyond the hips.
      const inverseBody = relative.copy(body.quaternion).invert()
      rotate.setFromEuler(new T.Euler(-0.22 + 0.06 * sin(t * 4), 0.25, -0.48))
      head.quaternion.slerp(rotate.premultiply(inverseBody), tuck)
      rotate.setFromEuler(new T.Euler(0.647, 0.27 + 0.24 * sin(6 * t), -0.09))
      tail.quaternion.slerp(rotate.premultiply(inverseBody), tuck)
      head.position.copy(neck).lerp(centre.set(0.014, 0.454, 0.432), tuck)
      body.position.y = 0.425 * (1 - cos(roll))
      body.updateWorldMatrix(true, true)
      inverse.copy(root.matrixWorld).invert()
      const lift = -floor(pelt) - 0.012
      // Lower the animal as she folds her legs, keeping the near side grounded.
      body.position.y += lerp(Math.max(lift, -floor(body) - 0.012), lift, smoothstep(tuck, 0.5, 0.93))
      body.updateWorldMatrix(true, true)
      for (const part of [head, tail]) {
        const delta = -floor(part) - 0.011
        const correction = delta > 0 ? delta : delta * smoothstep(tuck, 0.37, 0.94)
        part.position.add(centre.set(0, correction, 0).applyQuaternion(inverseBody))
      }
    }
    arm.scale.x = arm.scale.z = 1 - 0.4 * raise
    if (!touch) return

    // Cast onto the real animated fur mesh, including its rolled underside.
    // Solve in torso space to account for Jiwoo's non-uniform root scale.
    body.updateWorldMatrix(true, true)
    if (play) {
      // Nose at (0, 321, 286) relative to the head pivot in fox-model.js.
      centre.set(0, -0.028, 0.242).applyMatrix4(head.matrixWorld)
      goal.set(0.143, 0.797 + 0.234 * cue, 0.597 - 0.04 * cue)
      goal.applyAxisAngle(T.Object3D.DEFAULT_UP, heading).add(avatar.position)
      // Meet the nose with fingertips only during the crest, not on the way up.
      joint.set(-0.053 * sin(heading), 0.024, -0.053 * cos(heading)).add(centre)
      goal.lerp(joint, smoothstep(hop, 0.69, 0.97))
    } else {
      centre.set(0, 0.425, 0.012 + 0.122 * sin(5.3 * u)).applyMatrix4(body.matrixWorld)
      centre.y += 0.78
      ray.set(centre, down)
      const hit = ray.intersectObject(pelt, false)[0]
      if (!hit) return
      goal.copy(hit.point)
      goal.y += 0.03
    }
    const reach = arm.position.clone()
    torso.localToWorld(reach)
    const distanceToHand = reach.distanceTo(goal)
    // Leave room below the sleeve for a bent wrist and splayed fingertips.
    const cuff = goal.clone().lerp(reach, 0.091 / Math.max(0.1, distanceToHand))
    cuff.y += 0.043
    joint.copy(cuff)
    torso.worldToLocal(joint).sub(arm.position)
    aim.setFromUnitVectors(down, hand.copy(joint).normalize())
    arm.quaternion.slerp(aim, touch)
    arm.scale.y = lerp(1, clamp(joint.length() / 0.409, 0.69, 1.57), touch)
    hand.set(0, -0.476, 0)
    arm.localToWorld(hand)
    if (touch > 0.03) {
      for (const child of arm.children) if (child.isMesh) child.visible = false
      palm.visible = wrist.visible = true
      palm.position.copy(hand).lerp(goal, touch)
      palm.rotation.set(0.025, heading + 0.13 * sin(u * 5.3), -0.07)
      for (const [i, finger] of fingers.entries())
        finger.rotation.x = 0.14 + 0.105 * sin(u * 13 + i * 0.51)
      const end = arm.localToWorld(hand.set(0, -0.39, 0))
      wrist.position.lerpVectors(end, palm.position, 0.5)
      wrist.scale.y = end.distanceTo(palm.position) * 0.5 + 0.018
      wrist.quaternion.setFromUnitVectors(down, hand.sub(palm.position).normalize())
      handGap = play
        ? palm.localToWorld(joint.set(0, -0.024, 0.053)).distanceTo(centre)
        : palm.position.distanceTo(goal)
    }
  }
  return {
    start,
    stop,
    update,
    state: () => ({ kind, age, player, contact: handGap >= 0 && handGap < 0.025, handGap }),
  }
}
