import { bindFace } from './expression.js'
import { sculptDaimyo } from './daimyo.js'
import { sculptMonk } from './snow-monk.js'
import { sculptTeaMaster } from './tea-master.js'
import { witnessSpot, witnesses } from './witnesses.js'
import { sculptFather } from './father.js'
import { greeting, kettle } from './art/greeting/merchant.js'
import { sculptMerchant } from './merchant.js'
import { sculptPotter } from './potter.js'
import { sculptOribe } from './oribe.js'
import * as T from 'three'
import { inside } from './homes.js'
import { homes, islands, distance } from './flight.js'

const stops = [0, 1, 2, 4]
const names = ['떠돌이 차 상인', '후루타 오리베', '산악 도공', '', '찻물에 비친 아버지의 잔영']

const eyeHeight = [1.59, 1.6, 1.64, 0, 1.15]

export function villagerSpot(i) {
  if (!stops.includes(i)) return null
  const a = islands[i]
  const spot=homes[i]?.role==='villager'?homes[i].spot:{x:a.x+4.5,y:a.y,z:a.z+2.8,angle:Math.PI}
  return { name:names[i],...spot,faceY:spot.y+eyeHeight[i] }
}

// All coordinates are in metres in a local frame facing +Z. Flatten every
// resident and their belongings into a single static, vertex-coloured mesh.
function sculpt() {
  const xyz = [],
    normals = [],
    rgb = [],
    indices = []
  const vertex = new T.Vector3(),
    transform = new T.Matrix4(),
    normalMatrix = new T.Matrix3()
  const rotation = new T.Quaternion(),
    tint = new T.Color()
  function add(geo, color, pos, size = [1, 1, 1], angles = [0, 0, 0]) {
    const { position, normal } = geo.attributes,
      offset = xyz.length / 3
    rotation.setFromEuler(new T.Euler(...angles))
    transform.compose(new T.Vector3(...pos), rotation, new T.Vector3(...size))
    normalMatrix.getNormalMatrix(transform)
    tint.setHex(color)
    for (let n = 0; n < position.count; n++) {
      vertex.fromBufferAttribute(position, n).applyMatrix4(transform)
      xyz.push(vertex.x, vertex.y, vertex.z)
      vertex.fromBufferAttribute(normal, n).applyNormalMatrix(normalMatrix)
      normals.push(vertex.x, vertex.y, vertex.z)
      rgb.push(tint.r, tint.g, tint.b)
    }
    for (let n = 0; n < (geo.index?.count ?? position.count); n++)
      indices.push(offset + (geo.index ? geo.index.getX(n) : n))
    geo.dispose()
  }
  const oval = (color, pos, size, angles = [0, 0, 0]) =>
    add(new T.SphereGeometry(1, 16, 12), color, pos, size, angles)
  const box = (color, pos, size, angles = [0, 0, 0]) =>
    add(new T.BoxGeometry(), color, pos, size, angles)
  const lathe = (color, pos, rings, depth = 1, angles = [0, 0, 0]) =>
    add(
      new T.LatheGeometry(
        rings.map(([r, y]) => new T.Vector2(r, y)),
        32,
      ),
      color,
      pos,
      [1, 1, depth],
      angles,
    )
  const cord = (color, radius, path) => {
    const curve = new T.CatmullRomCurve3(path.map((p) => new T.Vector3(...p)))
    add(new T.TubeGeometry(curve, Math.max(8, path.length * 3), radius, 6), color, [0, 0, 0])
  }
  function mesh() {
    const geo = new T.BufferGeometry()
    geo.setAttribute('position', new T.Float32BufferAttribute(xyz, 3))
    geo.setAttribute('normal', new T.Float32BufferAttribute(normals, 3))
    geo.setAttribute('color', new T.Float32BufferAttribute(rgb, 3))
    geo.setIndex(indices)
    const model = new T.Mesh(geo, new T.MeshLambertMaterial({ vertexColors: true, side: T.DoubleSide }))
    model.castShadow = model.receiveShadow = true
    return model
  }
  // Scale the figure and held objects about the soles before adding furniture.
  function fitHeight(eye) {
    const scale = eye / 1.42
    for (let k = 0; k < xyz.length; k++) xyz[k] *= scale
  }
  return { add, oval, box, lathe, cord, mesh, fitHeight }
}

function resident(i) {
  const s = sculpt(),
    { oval, lathe, box } = s
  const fox = i === 4,
    potter = i === 2,
    merchant = i === 0,
    noble = i === 1
  const h = fox ? 1.15 : 1.42,
    gold = 0xd89a49
  if (noble) sculptOribe(s, h)
  else if (fox) sculptFather(s, h)
  else if (merchant) sculptMerchant(s)
  else if (potter) {
    sculptPotter(s)
    jar(0, 0.907, 0.272, 0.116, 0xb25d37)
  }
  function jar(x, y, z, r, c, lid = false) {
    lathe(
      c,
      [x, y, z],
      [
        [0, 0],
        [0.58, 0],
        [0.6, 0.15],
        [0.94, 0.41],
        [1, 0.82],
        [0.92, 1.08],
        [0.69, 1.24],
        [0.69, 1.37],
        [0.76, 1.4],
        [0.76, 1.48],
        [0.64, 1.48],
        [0.59, 1.22],
        [0, 1.1],
      ].map(([a, b]) => [a * r, b * r]),
    )
    oval(lid ? 0x71402c : 0x382222, [x, y + r * 1.42, z], [r * 0.69, r * (lid ? 0.18 : 0.03), r * 0.69])
    if (lid) oval(gold, [x, y + r * 1.62, z], [0.026, 0.02, 0.026])
  }
  if (!fox) {
    s.fitHeight(eyeHeight[i])
    for (const x of [-1.104, -0.558])
      for (const z of [-0.179, 0.179]) box(0x543628, [x, 0.155, z], [0.062, 0.31, 0.062])
    box(0x845737, [-0.831, 0.314, 0], [0.745, 0.055, 0.477])
    box(noble ? 0x50715d : 0x454450, [-0.847, 0.346, 0], [0.394, 0.012, 0.48])
    for (const [x, z, r, c] of [
      [-1.032, -0.067, 0.129, 0x784733],
      [-0.744, -0.067, 0.108, noble ? 0x60824c : 0xb66e42],
      [-0.588, 0.074, 0.072, 0xbba37c],
    ])
      if (merchant && x === -1.032) kettle(s.add)
      else jar(x, 0.353, z, r, c, merchant)
  }
  const model = s.mesh()
  if (fox) {
    // Let the reflection dissolve into the tea, retaining the face height.
    const positions = model.geometry.attributes.position
    for (let k = 0; k < positions.count; k++) {
      const y = positions.getY(k)
      if (y >= 0.68) continue
      const taper = 0.38 + (0.62 * y) / 0.68
      positions.setXYZ(k, positions.getX(k) * taper, 0.17 + 0.75 * y, positions.getZ(k) * taper)
    }
    model.geometry.computeVertexNormals()
  }
  return model
}

export function createVillagers(scene, faces = undefined) {
  const markGeo = new T.OctahedronGeometry(0.093)
  const markMat = new T.MeshBasicMaterial({ color: 0xffdf82 })
  const cast = [
    ...stops.map((i) => ({ i, witness: false })),
    ...witnesses.map((i) => ({ i, witness: true })),
  ]
  const people = cast.map(({ i, witness }) => {
    function memoryModel() {
      const s = sculpt()
      const shape = { 1: sculptDaimyo, 4: sculptTeaMaster, 5: sculptMonk }[i]
      shape(s, 1.42)
      s.fitHeight(spot.faceY - spot.y)
      return s.mesh()
    }
    const spot = witness ? witnessSpot(i) : villagerSpot(i),
      model = witness ? memoryModel() : resident(i)
    if (!witness && i === 4) {
      // A memory suspended over a tea bowl, with no physical shadow.
      model.castShadow = model.receiveShadow = false
      Object.assign(model.material, { transparent: true, opacity: 0.74, side: T.FrontSide })
      model.material.color.setHex(0xa9edff)
      model.material.emissive.setHex(0x22545d)
      const bowl = sculpt()
      bowl.lathe(
        0x544339,
        [0, 0, 0],
        [
          [0.17, 0],
          [0.19, 0.055],
          [0.33, 0.087],
          [0.405, 0.186],
          [0.386, 0.195],
          [0.34, 0.145],
          [0, 0.055],
        ],
      )
      bowl.oval(0x387e80, [0, 0.157, 0], [0.366, 0.011, 0.366])
      for (const r of [0.26, 0.35])
        bowl.lathe(
          0x9ce6d7,
          [0, 0.168, 0],
          [
            [r - 0.005, 0],
            [r, 0.002],
            [r + 0.005, 0],
          ],
        )
      const pool = bowl.mesh()
      pool.castShadow = false
      model.add(pool)
    }
    model.name = spot.name
    model.position.set(spot.x, spot.y, spot.z)
    model.rotation.y = spot.angle ?? Math.PI
    const mark = new T.Mesh(markGeo, markMat)
    mark.scale.y = 1.5
    // Keep the lowest bob clear of Oribe’s topknot.
    const markY = spot.faceY + (!witness && i === 1 ? 0.68 : 0.58)
    mark.position.set(spot.x, markY, spot.z)
    scene.add(model, mark)
    // Express in the original head space before the merchant bows.
    const rest = !witness && i === 0 ? model.geometry.attributes.position.array.slice() : null
    const bow = rest ? greeting(model.geometry, rest) : null
    const height = spot.faceY - spot.y
    const scale = !witness && i === 4 ? 1 : height / 1.42
    const frame = new T.Matrix4().makeScale(scale, scale, scale).setPosition(0, height, 0)
    faces?.set(spot.name, bindFace(spot.name, [model], frame, [], rest))
    return { i, witness, spot, model, mark, markY, bow }
  })
  return function update(t, p, j, eye) {
    for (const { i, witness, spot, model, mark, markY, bow } of people) {
      const d = distance(p, spot)
      bow?.(t, inside(homes[0],p) && d < 1.85 && !j.phase)
      model.visible = d < 57 && !j.phase
      mark.visible =
        d < 23 && !(witness ? j.memories?.[i] : j.questDone?.[i]) && (!eye || distance(eye, spot) > 2)
      mark.position.y = markY + 0.043 * Math.sin(2 * t + i)
      mark.rotation.y = t
    }
  }
}
