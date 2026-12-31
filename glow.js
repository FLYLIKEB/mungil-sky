import { EffectPass, BloomEffect } from 'postprocessing'
import * as T from 'three'

// pmndrs/postprocessing (Zlib). The scene still renders straight to the
// canvas exactly as before; only a faint bloom is laid over the finished
// frame so lanterns, windows and the camp fire glow at dusk. The atmosphere
// pass keeps the colour grade and speed blur, so nothing is graded twice.
export function createGlow(renderer, scene, camera) {
  const off = new URLSearchParams(location.search).get('post') === '0'
  const bloom = new BloomEffect({ luminanceThreshold: .5, luminanceSmoothing: .2, intensity: .6, mipmapBlur: true, radius: .6, levels: 4, resolutionScale: .3 })
  const pass = new EffectPass(camera, bloom)
  pass.renderToScreen = true
  pass.initialize(renderer, false, T.UnsignedByteType)
  // The canvas already holds display-ready colour: pass it through untouched.
  const material = /** @type {any} */ (pass.fullscreenMaterial)
  material.encodeOutput = false
  let frame = null
  const input = /** @type {any} */ ({ texture: null }), size = new T.Vector2(), at = new T.Vector2()
  return {
    setSize(w, h) {
      renderer.getDrawingBufferSize(size)
      pass.setSize(size.x, size.y)
      frame?.dispose()
      frame = new T.FramebufferTexture(size.x, size.y)
      frame.minFilter = frame.magFilter = T.LinearFilter
      input.texture = frame
    },
    render(dt) {
      renderer.render(scene, camera)
      const night = scene.userData.daylight?.night.value ?? 0
      if (off || night < .02) return
      bloom.intensity = .9 * night
      renderer.copyFramebufferToTexture(frame, at)
      pass.render(renderer, input, null, dt)
    },
  }
}
