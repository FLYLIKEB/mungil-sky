import test from 'node:test'
import assert from 'node:assert/strict'
import * as T from 'three'
import { contour, dressHero } from './contour.js'
import { createHero } from './character.js'
import { addScenery } from './scenery.js'
import { createSunlight } from './sunlight.js'
import { islands } from './flight.js'

test('the opaque stroke preserves the rig, draw list and transparent effects', () => {
  const hero = createHero(), meshes = []
  hero.root.traverse(m => { if (m.isMesh) meshes.push([m, m.geometry, m.material]) })
  dressHero(hero.root)
  let count = 0
  hero.root.traverse(m => {
    if (!m.isMesh) return
    const [part, geometry, material] = meshes[count++]
    assert.equal(m, part)
    assert.equal(m.geometry, geometry)
    assert.equal(m.material, material)
  })
  assert.equal(count, meshes.length)
  const transparent = contour(new T.MeshStandardMaterial())
  transparent.transparent = true
  const shader = {...T.ShaderLib.standard}
  transparent.onBeforeCompile(shader, {})
  assert.equal(shader.fragmentShader, T.ShaderLib.standard.fragmentShader)
})

test('one mesh per island preserves wind and daylight, leaving paths and crowns unlined', () => {
  const scene = new T.Scene()
  scene.userData.daylight = {time:{value:0}}
  addScenery(scene, islands)
  createSunlight(scene, [])
  assert.equal(scene.children.length, islands.length)
  for (const mesh of scene.children) {
    const {border, canopy, position} = mesh.geometry.attributes
    assert.equal(border.count, position.count)
    assert.equal(border.normalized, true)
    assert.ok(border.array.includes(255))
    for (let i=0; i<border.count; i++) {
      if (!canopy.getX(i) && i>=mesh.userData.pathVertices) continue
      assert.equal(border.array[i*2],128)
      assert.equal(border.array[i*2+1],128)
    }
    const shader = {...T.ShaderLib.lambert, uniforms:{}}
    mesh.material.onBeforeCompile(shader,{})
    assert.match(shader.vertexShader,/groveClock/)
    assert.match(shader.fragmentShader,/leafCanopy/)
    assert.match(shader.fragmentShader,/fwidth\(inkUV\)/)
  }
})
