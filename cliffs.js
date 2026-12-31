import { finish } from './surfaces.js'
import * as T from 'three'
import { radius, height as elevation, sectors } from './terrain.js'
import { islands } from './flight.js'

const sea = -15
const tau = Math.PI * 2

// Extend the existing shoreline distance field. The ocean shader handles wave
// motion, breakers, reflected sunlight and night colour without an extra pass.
function coast(shelf, a) {
  if (!shelf) return
  const { data, width, height } = shelf.image
  const cx = 2 * (a.x + 128), cz = 2 * (a.z + 198), span = 2 * 75
  for (let z = Math.max(0, cz - span); z < Math.min(height, cz + span); z++) {
    for (let x = Math.max(0, cx - span); x < Math.min(width, cx + span); x++) {
      const d = Math.hypot(x + 0.5 - cx, z + 0.5 - cz) * 0.5 - radius(a, Math.atan2(z+.5-cz,x+.5-cx)) - 0.25
      const i = z * width + x
      data[i] = Math.min(data[i], Math.max(0, Math.round((d + 1) * 16)))
    }
  }
  shelf.needsUpdate = true
}

export function createCliffs(scene) {
  let seed = 1729
  const random = () => ((seed = Math.imul(1664525, seed) + 1013904223) >>> 0) / 4294967296
  const pos = [], colors = [], tint = new T.Color()
  function tri(a, b, c, color, light = 1) {
    pos.push(...a, ...b, ...c)
    tint.setHex(color).multiplyScalar(light)
    for (let i = 0; i < 3; i++) colors.push(tint.r, tint.g, tint.b)
  }
  const rock = [0x706e64, 0x797665, 0x646962, 0x797469, 0x66645d, 0x636867]
  for (const a of islands) {
    coast(scene.userData.shelf, a)
    const n = sectors, height = a.y - sea
    // Outward-facing fractured strata meet the original turf at its exact rim.
    // The irregularity stays inside the 55 cm climbing offset at every height.
    const columns = Array.from({ length: n }, (_, i) => {
      const angle = tau * i / n
      return {
        angle, edge: radius(a,angle),
        top: elevation(a,a.x+radius(a,angle)*Math.cos(angle),a.z+radius(a,angle)*Math.sin(angle)),
        ledge: random() * 0.13, light: 0.78 + random() * 0.33,
        strata: Math.sin(angle * 3) * 0.7 + Math.cos(angle * 5) * 0.48 + random() * 0.44,
      }
    })
    let last
    const depths = [0, 0.52, 1.4, 3.6, 7, 7.32, 12, 18, 18.45, 24, height - 6, height - 2, height - 0.48, height + 4]
    for (const [layer, depth] of depths.entries()) {
      const rim = columns.map(({ angle, edge, top, ledge, strata }) => {
        const lip = layer === 5 || layer === 8
        const r = edge + (layer ? 0.08 + ledge + random() * 0.09 - (lip ? 0.055 : 0) : 0)
        const tilt = Math.min(1, depth * 0.28, Math.max(0, (height - depth) / 6))
        return [a.x + r * Math.cos(angle), top - depth * (top-sea)/height + tilt * strata, a.z + r * Math.sin(angle)]
      })
      if (last) {
        for (let i = 0; i < n; i++) {
          const j = (i + 1) % n
          const color = layer === 1 ? 0x7a9949 : layer === 2 ? 0x637b4e :
            depth > height - 1 ? 0x3d5859 : depth > height - 5 ? 0x546969 :
            layer === 5 || layer === 8 ? 0x4e5451 : rock[Math.floor(random() * rock.length)]
          const light = columns[i].light * (1 - Math.min(1, depth / height) * 0.15)
          tri(last[i], last[j], rim[i], color, light)
          tri(rim[i], last[j], rim[j], color, light * (0.92 + random() * 0.16))
        }
      }
      last = rim
    }

    // Hanging ivy in uneven pairs. Coordinates follow the wall rather than a
    // flat billboard. The little folded leaves catch light on alternate sides.
    for (let i = 0; i < 19; i++) {
      const angle = tau * (i + random() * 0.7) / 19
      const point = (s, depth, reach = 0.335) => {
        const t = angle + s / radius(a,angle)
        const edge = radius(a,t)
        const top = elevation(a,a.x+edge*Math.cos(t),a.z+edge*Math.sin(t))
        return [a.x + Math.cos(t) * (edge + reach), top - depth, a.z + Math.sin(t) * (edge + reach)]
      }
      const length = 5 + Math.floor(random() * 15)
      let left = point(-0.035, 0.035, -0.06), right = point(0.035, 0.035, -0.06)
      for (let j = 1; j <= length; j++) {
        const x = Math.sin(j * 0.68 + i) * 0.14, y = j * 0.4
        const w = 0.037 - 0.02 * j / length
        const l = point(x - w, y), r = point(x + w, y)
        tri(left, right, l, 0x445737)
        tri(l, right, r, 0x5b6d39)
        left = l
        right = r
        const side = j % 2 ? 1 : -1, size = 0.16 + random() * 0.22
        const base = point(x, y, 0.34), tip = point(x + side * size, y + size * 1.18, 0.44)
        const mid = point(x + side * size * 0.72, y + size * 0.21, 0.49)
        const low = point(x + side * size * 0.1, y + size * 0.8, 0.4)
        tri(base, side > 0 ? mid : low, tip, 0x87a448)
        tri(base, tip, side > 0 ? low : mid, 0x506d3f)
      }
    }
  }

  const geometry = new T.BufferGeometry()
  geometry.setAttribute('position', new T.Float32BufferAttribute(pos, 3))
  geometry.setAttribute('color', new T.Float32BufferAttribute(colors, 3))
  geometry.computeVertexNormals()
  const material = new T.MeshLambertMaterial({ vertexColors: true })
  const mesh = new T.Mesh(geometry, finish(scene,material,7))
  mesh.name = '절벽과 담쟁이'
  mesh.receiveShadow = true
  mesh.userData.reflectSea = true
  scene.add(mesh)

  // The camera boom already avoids the island silhouettes. Keep faces one-sided
  // so a camera briefly inside a cliff can see out, even in split screen.
  return function updateCliffs(t, p, eye) {}
}
