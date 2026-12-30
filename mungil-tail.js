import * as T from 'three'

// A single brush, anchored under the obi between the two rear coat panels.
export function createMungilTail({ root, teaRig: { torso, pivot } }) {
  const rings = 18, sides = 10
  const geometry = new T.BufferGeometry()
  const positions = new T.BufferAttribute(new Float32Array((rings + 1) * sides * 3), 3)
  positions.setUsage(T.DynamicDrawUsage)
  const colors = [], indices = [], centers = [], radii = []
  const ash = new T.Color(0x594038), russet = new T.Color(0x9e6244), cream = new T.Color(0xe4c8a1)
  for (let i = 0; i <= rings; i++) {
    const u = i / rings
    centers.push(new T.Vector3())
    radii.push((.043 + .082 * Math.sin(u * 2.45) ** 2) * (1 - u ** 6))
    for (let k = 0; k < sides; k++) {
      const c = ash.clone().lerp(russet, T.MathUtils.smoothstep(u, 0, .55))
        .lerp(cream, T.MathUtils.smoothstep(u + .022 * (k % 2), .71, .84))
        .multiplyScalar(.86 + .14 * Math.sin(k * 2 * Math.PI / sides))
      colors.push(c.r, c.g, c.b)
      if (i === rings) continue
      const a = i * sides + k, b = i * sides + (k + 1) % sides
      indices.push(a, a + sides, b, b, a + sides, b + sides)
    }
  }
  geometry.setAttribute('position', positions)
  geometry.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
  geometry.setIndex(indices)
  geometry.boundingSphere = new T.Sphere(new T.Vector3(0, -.2, -.5), 1.2)
  const tail = new T.Mesh(geometry, new T.MeshLambertMaterial({ vertexColors: true }))
  tail.name = '문길 꼬리'
  tail.castShadow = true
  torso.add(tail)

  const tangent = new T.Vector3(), across = new T.Vector3(), up = new T.Vector3()
  const rotation = new T.Quaternion(), vertical = new T.Vector3()
  let yaw = root.rotation.y, turn = 0, lift = 0, rest = 0, bounce = 0, airborne = false
  return (t, dt, player, ritual, pet) => {
    const step = Math.max(.001, dt)
    const angle = root.rotation.y - yaw
    yaw = root.rotation.y
    const rate = Math.atan2(Math.sin(angle), Math.cos(angle)) / step
    const speed = Math.hypot(player.vx, player.vz)
    const moving = T.MathUtils.smoothstep(speed, .2, 6)
    const air = player.ground < 0 && !player.swim && !player.climb
    if (airborne && !air) bounce = -.082
    airborne = air
    const ease = 1 - Math.exp(-9 * step)
    turn += (T.MathUtils.clamp(rate * .031, -.16, .16) - turn) * ease
    rest += (Number(ritual || pet) - rest) * ease
    const target = air ? (player.glide ? .34 : .13) : .26 * moving
    lift += (target - lift) * ease
    bounce += ((target - lift) * .38 - bounce) * ease
    const sway = .047 * Math.sin(t * 1.93) + moving * .06 * Math.sin(t * 12 - 1.4)
    // Tea lowers the root through the mat. Keep the entire cross-section above it,
    // including the very first frame of sitting down or being hit mid-stride.
    rotation.multiplyQuaternions(pivot.quaternion, torso.quaternion).invert()
    vertical.set(0, 1, 0).applyQuaternion(rotation)
    const height = pivot.position.y + torso.position.y - (ritual ? .55 : 0)
    for (let i = 0; i <= rings; i++) {
      const u = i / rings, bend = u * u
      const point = centers[i].set(
        .055 * u + (.25 + turn + sway + .36 * rest) * bend,
        .036 - (.51 - lift - bounce) * bend - .138 * Math.sin(Math.PI * u)
          + (.108 + .024 * Math.sin(t * 2.4)) * bend * bend,
        -.17 - .716 * u + (.13 + .26 * rest) * bend,
      )
      point.addScaledVector(vertical, Math.max(0, radii[i] + .032 - height - point.dot(vertical)))
    }
    for (let i = 0; i <= rings; i++) {
      tangent.subVectors(centers[Math.min(i + 1, rings)], centers[Math.max(0, i - 1)]).normalize()
      across.set(-tangent.z, 0, tangent.x).normalize()
      up.crossVectors(across, tangent)
      const p = centers[i]
      for (let k = 0; k < sides; k++) {
        const a = k * 2 * Math.PI / sides
        const x = radii[i] * Math.cos(a), y = radii[i] * Math.sin(a)
        positions.setXYZ(i * sides + k, p.x + across.x*x + up.x*y, p.y + up.y*y, p.z + across.z*x + up.z*y)
      }
    }
    positions.needsUpdate = true
    geometry.computeVertexNormals()
  }
}
