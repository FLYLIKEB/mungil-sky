import * as T from 'three'

// Equirectangular radiance in linear sRGB, with the same solar direction and
// gradients as the visible dome. The directional key already supplies the
// direct beam, so only its bounded aureole enters the indirect lighting.
export function skyMap(day, width) {
  const height = width / 2, pixels = new Float32Array(width * height * 4)
  const sun = day.sunDir.value, c = new T.Color(), average = new T.Color(0)
  let weight = 0
  for (let j = 0; j < height; j++) {
    const lat = Math.PI * ((j + .5) / height - .5)
    const y = Math.sin(lat), r = Math.cos(lat)
    for (let i = 0; i < width; i++) {
      const lon = 2 * Math.PI * ((i + .5) / width - .5)
      const mu = r * (Math.cos(lon)*sun.x + Math.sin(lon)*sun.z) + y*sun.y
      c.copy(day.horizon.value).lerp(day.zenith.value,
        T.MathUtils.smoothstep(y,-.045,.54-.105*day.midsummer.value))
      c.multiplyScalar(1 - .5*T.MathUtils.smoothstep(y,.46,1))
      if (y < 0) c.multiplyScalar(.18 + .82*Math.exp(12*y))
      else {
        const glow = day.glow.value
        const halo = (1-.86*day.night.value) * (3.6*Math.exp(360*(mu-1)) + .28*Math.exp(16*(mu-1)))
        c.r += glow.r*halo
        c.g += glow.g*halo
        c.b += glow.b*halo
        average.r += c.r*y*r
        average.g += c.g*y*r
        average.b += c.b*y*r
        weight += y*r
      }
      const k = (j*width+i)*4
      c.toArray(pixels,k)
      pixels[k+3] = 1
    }
  }
  const map = new T.DataTexture(pixels,width,height,T.RGBAFormat,T.FloatType)
  map.mapping = T.EquirectangularReflectionMapping
  map.colorSpace = T.LinearSRGBColorSpace
  map.needsUpdate = true
  return { map, average: average.multiplyScalar(1/weight) }
}

export function skyLighting(renderer,scene,compact) {
  const fill = scene.children.find(o=>o.isHemisphereLight)
  const hdr = renderer.extensions.has('EXT_color_buffer_float')
  let previous, target, tint
  return hour => {
    if (previous !== hour) {
      const { map, average } = skyMap(scene.userData.daylight,compact ? 128 : 256)
      tint = average.multiplyScalar(1/Math.max(.001,average.r,average.g,average.b))
      if (hdr) {
        const pmrem = new T.PMREMGenerator(renderer)
        target = pmrem.fromEquirectangular(map,target)
        scene.environment = target.texture
        scene.environmentIntensity = .21
        pmrem.dispose()
      }
      map.dispose()
      previous = hour
    }
    // world() resets this each frame. Tint the existing fill for Lambert
    // surfaces without adding another light or increasing its intensity.
    fill.color.lerp(tint,.13)
  }
}

// Thin-surface single scattering approximation. Backlighting travels
// through pigment, with a broader wrap on snow. No screen-space blur.
export function scatter(kind) {
  const pigment = {
    lily: 'vec3(1.,.68,.43)*.38',
    leaf: 'vec3(1.,.97,.45)*.43',
    snow: 'vec3(.48,.82,1.)*.21*smoothstep(.36,.79,diffuseColor.b)',
  }[kind]
  return `
    #if NUM_DIR_LIGHTS > 0
      vec3 sssL=directionalLights[0].direction;
      float sssBack=max(0.,-dot(normal,sssL));
      float sssForward=max(0.,dot(-sssL,normalize(vViewPosition)));
      float sssWrap=max(0.,1.-abs(dot(normal,sssL)));
      vec3 sssFlux=directionalLights[0].color*RECIPROCAL_PI*
        (sssBack*(.58+.42*sssForward*sssForward)+sssWrap*${kind==='snow'?'.78':'.24'});
      outgoingLight+=sssFlux*(${pigment})*sqrt(max(diffuseColor.rgb,vec3(0.)))*
        max(vec3(0.),1.-outgoingLight);
    #endif
  `
}

export function lightLilies(root) {
  const seen = new Set()
  root.traverse(part=>{
    const mat = part.material
    if (!mat?.userData.lily || seen.has(mat)) return
    seen.add(mat)
    const dress = mat.onBeforeCompile, key = mat.customProgramCacheKey()
    mat.customProgramCacheKey = () => key+'/lily'
    mat.onBeforeCompile = (shader,renderer) => {
      dress(shader,renderer)
      shader.fragmentShader = shader.fragmentShader.replace('#include <envmap_fragment>',
        '#include <envmap_fragment>\n'+scatter('lily'))
    }
  })
}
