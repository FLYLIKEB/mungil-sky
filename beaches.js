import * as T from 'three'
import { radius, sectors } from './terrain.js'

// Narrow tidal flats at sheltered ends of the headlands. The same sand
// profile supports a swimmer's feet and determines the line of breaking surf.
function profile(a, angle, d) {
  const exposure = Math.cos(3 * angle + a.z * .12 + a.x * .31)
  const shelter = T.MathUtils.smoothstep(exposure, -.25, .85)
    * T.MathUtils.smoothstep(radius(a, angle) - a.r, 3, 13)
  if (!shelter) return -20
  const width = shelter * (4.4 + .85 * Math.sin(angle * 13 + a.y))
  return -20 + 5.33 * shelter - .11 * d - .33 * Math.max(0, d - width * .54) ** 2
}
export function beachFloor(a, x, z) {
  const angle = Math.atan2(z - a.z, x - a.x)
  return profile(a, angle, Math.hypot(x - a.x, z - a.z) - radius(a, angle))
}

export function addBeaches(scene, islands) {
  const positions = [], colors = [], indices = []
  const sand = new T.Color(0xdec08a), wet = new T.Color(0xb59868), tint = new T.Color()
  for (const a of islands) {
    let previous = -1
    for (let i = 0; i <= sectors; i++) {
      const angle = i * Math.PI * 2 / sectors, edge = radius(a, angle)
      const start = positions.length / 3
      for (let j = 0; j <= 12; j++) {
        const d = j * .5, y = profile(a, angle, d)
        positions.push(a.x + Math.cos(angle) * (edge+d), y, a.z + Math.sin(angle) * (edge+d))
        tint.copy(wet).lerp(sand, T.MathUtils.smoothstep(y, -15.25, -14.72))
        tint.multiplyScalar(.98 + .045 * Math.cos(6*i + j))
        colors.push(tint.r, tint.g, tint.b)
        if (previous >= 0 && j && Math.max(y, positions[(previous+j)*3+1]) > -19.95) {
          const u = previous + j, v = start + j
          indices.push(u-1, v-1, v, u-1, v, u)
        }
      }
      previous = start
    }
  }
  const geometry = new T.BufferGeometry()
  geometry.setAttribute('position', new T.Float32BufferAttribute(positions, 3))
  geometry.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
  geometry.setIndex(indices)
  geometry.computeVertexNormals()
  const beach = new T.Mesh(geometry, new T.MeshLambertMaterial({ vertexColors: true }))
  beach.name = '썰물 모래톱'
  beach.receiveShadow = true
  beach.userData.reflectSea = true
  scene.add(beach)
  const shelf = scene.userData.shelf
  const { data, width } = shelf.image
  for (const a of islands) {
    for (let z = a.z-54; z < a.z+54; z+=.5) for (let x = a.x-54; x < a.x+54; x+=.5) {
      const k = 2*(z+198)*width + 2*(x+128)
      if (data[k] > 160) continue
      const y = beachFloor(a, x+.25, z+.25)
      if (y > -16) data[k] = Math.min(data[k], Math.max(0, Math.round(16 + (-15-y)*72)))
    }
  }
  shelf.needsUpdate = true
}
