import * as T from 'three'

// Reflect the eye and both view axes. The oblique near plane keeps only
// geometry above sea level, including when the camera looks across the horizon.
export function reflectView(camera, mirror, sea) {
  const forward = camera.getWorldDirection(new T.Vector3())
  mirror.position.copy(camera.position)
  mirror.position.y = 2*sea-camera.position.y
  mirror.up.set(0,1,0).applyQuaternion(camera.quaternion)
  mirror.up.y *= -1
  forward.y *= -1
  mirror.lookAt(forward.add(mirror.position))
  mirror.updateMatrixWorld()
  const plane = new T.Plane(new T.Vector3(0,1,0),-sea-.015).applyMatrix4(mirror.matrixWorldInverse)
  const clip = new T.Vector4(...plane.normal.toArray(),plane.constant)
  const m = mirror.projectionMatrix.copy(camera.projectionMatrix)
  const corner = new T.Vector4(Math.sign(clip.x),Math.sign(clip.y),1,1)
    .applyMatrix4(camera.projectionMatrixInverse)
  const denom = clip.dot(corner)
  if (denom < .001) return false
  clip.multiplyScalar(2/denom)
  m.elements[2] = clip.x
  m.elements[6] = clip.y
  m.elements[10] = clip.z+1
  m.elements[14] = clip.w
  mirror.projectionMatrixInverse.copy(m).invert()
  return true
}

export function seaMirror(renderer,scene,compact) {
  const ocean = scene.userData.ocean, sea = ocean.position.y
  const u = ocean.material.uniforms, mirror = new T.PerspectiveCamera()
  // Only the sky and opaque landscape participate. No ocean, particles,
  // postprocessing, secondary actors or recursive mirror renders.
  mirror.layers.set(7)
  for (const obj of scene.children) {
    if (obj.isLight || obj.userData.reflectSea || obj.userData.grove) obj.layers.enable(7)
  }
  let target, last = -Infinity, previousHour, busy = false, primary
  // The wind course can render this same scene before the world update.
  ocean.onBeforeRender = (_renderer,_scene,eye) => {
    if (eye !== primary) u.mirrorMix.value = 0
  }
  return (camera,t,hour,enabled) => {
    primary = camera
    u.mirrorMix.value = 0
    const h = camera.position.y-sea
    if (!enabled || compact || busy || h<.12 || h>22 || !ocean.visible || !renderer.domElement.width) {
      last = -Infinity
      return
    }
    // Reject views whose lowest ray misses the usable patch of ocean.
    camera.updateMatrixWorld()
    const e = camera.matrixWorld.elements
    const low = -e[9]-Math.abs(e[5])/camera.projectionMatrix.elements[5]-Math.abs(e[1])/camera.projectionMatrix.elements[0]
    if (low >= -h/180) { last = -Infinity; return }
    if (t-last>=.1 || hour!==previousHour || mirror.aspect!==camera.aspect) {
      if (!reflectView(camera,mirror,sea)) return
      mirror.aspect = camera.aspect
      const width = Math.min(384,Math.ceil(renderer.domElement.width/3))
      const height = Math.max(1,Math.min(288,Math.round(width/camera.aspect)))
      target ??= new T.WebGLRenderTarget(width,height)
      target.setSize(width,height)
      const saved = renderer.getRenderTarget(), auto = renderer.shadowMap.autoUpdate
      busy = true
      try {
        renderer.shadowMap.autoUpdate = false
        renderer.setRenderTarget(target)
        if (!renderer.autoClear) renderer.clear()
        renderer.render(scene,mirror)
        u.mirrorVP.value.multiplyMatrices(mirror.projectionMatrix,mirror.matrixWorldInverse)
        u.mirrorMap.value = target.texture
        last = t
        previousHour = hour
      } finally {
        renderer.setRenderTarget(saved)
        renderer.shadowMap.autoUpdate = auto
        busy = false
      }
    }
    u.mirrorMix.value = T.MathUtils.smoothstep(h,.12,.7)*(1-T.MathUtils.smoothstep(h,12,22))
  }
}
