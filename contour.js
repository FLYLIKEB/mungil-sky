// A soft inner contour in the existing opaque pass. View-normal change per
// pixel estimates curvature, so a small distant ear gets less ink than a coat.
const strength = 0.88
const brush = `
  float facing = abs(dot(normal, normalize(vViewPosition)));
  float bend = length(fwidth(normal));
  float widthInk = clamp(1.85 * bend, .003, .115);
  float edgeInk = 1. - smoothstep(.12 * widthInk, widthInk, facing * facing);
  edgeInk *= smoothstep(.0005,.004,bend) * (1. - smoothstep(.23,.68,bend));
  float nearInk = 1. - smoothstep(3.,14.,vViewPosition.z);
  // Preserve the light falling on fur and glazed ware, even at night.
  vec3 honey = outgoingLight * vec3(1.035,1.012,.975) + diffuseColor.rgb * .028;
  vec3 sepia = outgoingLight * vec3(.22,.135,.10) + vec3(.014,.006,.003);
  outgoingLight = mix(outgoingLight, mix(honey,sepia,edgeInk * ${strength}),nearInk);
  #include <opaque_fragment>
`

export function contour(material) {
  material.onBeforeCompile = shader => {
    if (material.transparent) return
    shader.fragmentShader = shader.fragmentShader.replace('#include <opaque_fragment>',brush)
  }
  return material
}

export function dressHero(root) {
  root.traverse(part => {
    if (!part.isMesh || !part.material.isMeshLambertMaterial || part.material.transparent) return
    part.material.onBeforeCompile = shader => {
      shader.fragmentShader = shader.fragmentShader.replace('#include <opaque_fragment>',`
        float rim = 1. - max(0.,dot(normal,normalize(vViewPosition)));
        float key = max(0.,dot(normal,directionalLights[0].direction));
        outgoingLight *= .97 + .09 * smoothstep(.25,.72,key);
        outgoingLight += vec3(1.,.81,.53) * (.021 + .061 * key) * pow(rim,3.);
        ${brush}
      `)
    }
  })
}

// Only marked beams, walls and eaves have coordinates. The diagonal shared
// by the two triangles of a quad never becomes a stroke.
export function timber(material) {
  const sway = material.onBeforeCompile
  material.onBeforeCompile = (shader,renderer) => {
    sway(shader,renderer)
    shader.vertexShader = 'attribute vec2 border; varying vec2 inkUV;\n' +
      shader.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\ninkUV = border;')
        .replace('#include <color_vertex>', `
          #include <color_vertex>
          // Lift the deep teal under a crown and warm the sunny tips.
          vColor.rgb += canopy * (vec3(.017,.025,.018) + vColor.rgb * vec3(.09,.015,-.04));
          if (abs(border.x - .5) > .4) vColor.rgb *= vec3(1.09,1.04,.98);
        `)
    shader.fragmentShader = 'varying vec2 inkUV;\n' + shader.fragmentShader.replace('#include <opaque_fragment>',`
      vec2 spanInk = max(fwidth(inkUV),vec2(.00001));
      vec2 pxInk = (.5 - abs(inkUV - .5)) / spanInk;
      float nearInk = 1. - smoothstep(5.,24.,vViewPosition.z);
      float edgeInk = 1. - smoothstep(.0,1.55 * nearInk + .01,min(pxInk.x,pxInk.y));
      edgeInk *= 1. - smoothstep(.13,.45,max(spanInk.x,spanInk.y));
      outgoingLight *= 1. - vec3(.58,.66,.72) * edgeInk * nearInk * ${strength};
      #include <opaque_fragment>
    `)
  }
}
