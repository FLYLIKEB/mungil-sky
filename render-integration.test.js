import test from 'node:test'
import assert from 'node:assert/strict'
import * as T from 'three'
import { addTerrain } from './terrain.js'
import { addScenery } from './scenery.js'
import { createSunlight } from './sunlight.js'
import { islands } from './flight.js'
import { seaMirror } from './sea-mirror.js'

test('mirror landscape retains surface, daylight, ink and selective scattering', () => {
  const scene = new T.Scene()
  scene.userData.daylight = { time: { value: 0 } }
  scene.userData.ocean = { position: { y: -15 }, material: { uniforms: {} } }
  addTerrain(scene, islands)
  addScenery(scene, islands)
  createSunlight(scene, [])
  seaMirror({}, scene, false)
  const keys = new Set()
  for (const mesh of scene.children) {
    assert(mesh.layers.isEnabled(7))
    const shader = { ...T.ShaderLib.lambert, uniforms: {} }
    mesh.material.onBeforeCompile(shader, {})
    const fragment = shader.fragmentShader
    assert.match(fragment, /grainTile/)
    assert.match(fragment, /contactTile/)
    assert.match(fragment, /leafCanopy/)
    assert.equal(fragment.includes('sssBack'), !!(mesh.userData.snow || mesh.userData.grove))
    assert.equal(fragment.includes('edgeInk'), !!mesh.userData.grove)
    keys.add(mesh.material.customProgramCacheKey())
  }
  assert.equal(keys.size, 4)
})
