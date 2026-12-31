import * as T from 'three'
import data from './greeting.json' with { type: 'json' }

export function kettle(add) {
  const groups = new Map()
  for (const [a, b, c, color] of data.faces) {
    if (!groups.has(color)) groups.set(color, [])
    const points = groups.get(color)
    for (const i of [a, b, c]) points.push(...data.vertices[i])
  }
  for (const [color, points] of groups) {
    const g = new T.BufferGeometry()
    g.setAttribute('position', new T.Float32BufferAttribute(points, 3))
    g.computeVertexNormals()
    add(g, color, [-1.035, .353, -.067], [.001, .001, .001], [0, Math.PI, 0])
  }
}

// Two pitch channels from the source rig. Bind the existing sculpture by
// height, leaving the feet and table stationary. Always sample from rest.
export function greeting(geometry, xyz = geometry.attributes.position.array.slice()) {
  const { position, normal } = geometry.attributes
  const normals = normal.array.slice()
  let lastNear = -Infinity, start = -Infinity, lastFrame = -1, moving = false
  return (time, near) => {
    if (near) {
      if (time - lastNear > 2) start = time
      lastNear = time
    }
    const frame = (time - start) * data.fps
    if (frame === lastFrame || (!moving && frame >= data.samples.length - 1)) return
    lastFrame = frame
    moving = frame < data.samples.length - 1
    if (!moving) {
      position.array.set(xyz)
      normal.array.set(normals)
    } else {
      const i = Math.floor(frame)
      const [body, head] = data.samples[i].map((v, k) => T.MathUtils.lerp(v, data.samples[i + 1][k], frame - i))
      const c = Math.cos(body), s = Math.sin(body), h = Math.cos(head), r = Math.sin(head)
      for (let j = 0; j < xyz.length; j += 3) {
        const y = xyz[j + 1], z = xyz[j + 2]
        if (y <= .78) continue
        const waist = T.MathUtils.smoothstep(y, .78, 1.06)
        const neck = T.MathUtils.smoothstep(y, 1.36, 1.46)
        const C = 1 + waist * (c - 1) + neck * (h - c), S = waist * s + neck * (r - s)
        position.array[j + 1] = .92 + (y - .92) * C - z * S + neck * .48 * (c - h)
        position.array[j + 2] = (y - .92) * S + z * C + neck * .48 * (s - r)
        normal.array[j + 1] = normals[j + 1] * C - normals[j + 2] * S
        normal.array[j + 2] = normals[j + 1] * S + normals[j + 2] * C
      }
    }
    position.needsUpdate = normal.needsUpdate = true
  }
}
