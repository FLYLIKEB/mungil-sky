import * as T from 'three'
import { scatter } from './sky-light.js'

// One tile of overlapping, soft-edged leaves. Mipmaps let the small openings
// merge into a quiet penumbra as the camera rises above the trail.
function foliage() {
  const n = 256, data = new Uint8Array(n*n)
  let seed = 141
  const random = () => ((seed = Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296
  for (let i=0; i<430; i++) {
    const x = Math.floor(random()*n), z = Math.floor(random()*n)
    const angle = random()*Math.PI, c = Math.cos(angle), s = Math.sin(angle)
    const w = 5 + random()*9, h = w*(.43 + random()*.35)
    for (let j=-14; j<=14; j++) for (let k=-14; k<=14; k++) {
      const d = ((k*c+j*s)/w)**2 + ((j*c-k*s)/h)**2
      if (d >= 1) continue
      const index = ((z+j+n)%n)*n + (x+k+n)%n
      data[index] = Math.min(255, data[index] + 190*(1-d))
    }
  }
  const tile = new T.DataTexture(data,n,n,T.RedFormat)
  tile.wrapS = tile.wrapT = T.RepeatWrapping
  tile.generateMipmaps = true
  tile.minFilter = T.LinearMipMapLinearFilter
  tile.magFilter = T.LinearFilter
  tile.needsUpdate = true
  return tile
}

// Project crowns and receiving surfaces onto the same plane along the sun
// vector, so the pools of light bend over slopes and shift at sunset.
export function createSunlight(scene, trees) {
  const day = scene.userData.daylight
  const size = 1024, data = new Uint8Array(size*size)
  const canopy = new T.DataTexture(data,size,size,T.RedFormat)
  canopy.minFilter = canopy.magFilter = T.LinearFilter
  const slope = new T.Vector2(), leaves = foliage()
  const uniforms = {
    leafCanopy: { value: canopy }, leafTile: { value: leaves }, leafSlope: { value: slope },
    leafTime: day.time, leafDusk: day.night, leafWarmth: day.warmth,
    leafNoon: day.midsummer, leafCloud: day.vapour, leafDrift: day.drift,
  }
  // The existing meadow material is shared with distant props. Patch only
  // the flagged copies, preserving the cloud shadow and blade wind shaders.
  const patched = new Map()
  for (const mesh of scene.children) {
    if (!mesh.userData.leafLight) continue
    const source = mesh.material
    const path = mesh.userData.pathVertices, snow = mesh.userData.snow
    if (path) {
      const mask = new Uint8Array(mesh.geometry.attributes.position.count)
      mask.fill(1,0,path)
      mesh.geometry.setAttribute('onTrail',new T.BufferAttribute(mask,1))
    }
    if (!patched.has(source)) {
      const mat = source.clone()
      mat.emissive = source.emissive // The meadow tint changes with the hour.
      mat.customProgramCacheKey = () => source.customProgramCacheKey() + (path ? '/trailLight' : snow ? '/snowLight' : '/groundLight')
      mat.onBeforeCompile = (shader,renderer) => {
        source.onBeforeCompile(shader,renderer)
        Object.assign(shader.uniforms,uniforms)
        shader.vertexShader = `
          uniform vec2 leafSlope;
          varying vec3 leafUV;
          ${path ? 'attribute float onTrail, canopy; varying vec4 crownSite;' : ''}
        ` + shader.vertexShader.replace('#include <project_vertex>', `
          #include <project_vertex>
          vec3 leafPoint=(modelMatrix*vec4(transformed,1.)).xyz;
          ${path ? 'crownSite=vec4(position,canopy);' : ''}
          leafUV=vec3(leafPoint.xz-(leafPoint.y-30.)*leafSlope,${path ? 'onTrail' : '1.'});
        `)
        shader.fragmentShader = `
          ${path ? 'varying vec4 crownSite;' : ''}
          uniform sampler2D leafCanopy,leafTile,leafCloud;
          uniform vec2 leafDrift,leafSlope;
          uniform float leafTime,leafDusk,leafWarmth,leafNoon;
          varying vec3 leafUV;
        ` + shader.fragmentShader.replace('#include <opaque_fragment>', `
          vec2 qLeaf=leafUV.xy;
          float cover=texture2D(leafCanopy,(qLeaf+vec2(128.,198.))/256.).r * leafUV.z * (1.-leafDusk);
          float summer=leafNoon*leafUV.z;
          if (summer>.0) {
            // Keep the moving cloud bands continuous across the road shoulders.
            vec2 cloudPos=(qLeaf+leafSlope*105.)*.0031-leafDrift;
            float cloud=smoothstep(.495,.65,texture2D(leafCloud,cloudPos).r);
            outgoingLight+=summer*reflectedLight.directDiffuse*mix(vec3(.29,.25,.09),vec3(-.38,-.30,-.16),cloud);
          }
          if (cover>.005) {
            float sway=sin(dot(qLeaf,vec2(1.2,.59))-leafTime*2.7);
            float gustLeaf=sin(dot(qLeaf,vec2(.32,.17))-leafTime*1.6);
            vec2 breeze=vec2(.049*sway+.023*sin(leafTime*1.3+qLeaf.y),.025*sway);
            breeze=mix(breeze,-vec2(1.,.41)*(.083*gustLeaf+.035*sway),summer);
            float layers=texture2D(leafTile,(qLeaf+breeze)*.19).r
                       + texture2D(leafTile,(qLeaf-.65*breeze)*.33).r*.6;
            float glint=1.-smoothstep(.15+.08*summer,.69-.09*summer,layers);
            vec3 tint=mix(vec3(.78,.82,.88),vec3(1.34,1.24,1.08),glint);
            tint+=summer*mix(vec3(-.12,-.095,-.045),vec3(.16,.115,.04),glint);
            outgoingLight*=mix(vec3(1.),tint,cover);
            outgoingLight+=vec3(.12,.083,.035)*glint*cover*(1.-.38*leafWarmth);
          }
          ${path ? `
          if(crownSite.w>.5) {
            ${scatter('leaf')}
            vec2 uv=crownSite.xz+vec2(.36,-.57)*crownSite.y;
            // Fine leaf grain, no large blotches, and a warm sunlit crown top.
            float speck=texture2D(leafTile,uv*.85).r;
            float sunlit=smoothstep(-.1,.75,dot(normal,directionalLights[0].direction));
            outgoingLight*=mix(.96,1.04,smoothstep(.25,.75,speck));
            outgoingLight+=vec3(.07,.065,.022)*sunlit*sunlit*(1.-leafDusk);
          }
          ` : ''}
          ${snow ? scatter('snow') : ''}
          // A soft shoulder on snow, pale trails and flowers retains their hue.
          float peak=max(outgoingLight.r,max(outgoingLight.g,outgoingLight.b));
          float excess=max(0.,peak-.82);
          outgoingLight*=1.-summer*excess*excess/((.18+excess)*max(.82,peak));
          #include <opaque_fragment>
        `)
      }
      patched.set(source,mat)
    }
    mesh.material = patched.get(source)
  }

  function crown(x,y,z,r) {
    const cx = (x-(y-30)*slope.x+128)*4, cz = (z-(y-30)*slope.y+198)*4
    const w = r*4.8
    for (let j=Math.max(0,Math.floor(cz-w)); j<=Math.min(size-1,cz+w); j++) {
      for (let i=Math.max(0,Math.floor(cx-w)); i<=Math.min(size-1,cx+w); i++) {
        const d = ((i+.5-cx)**2+(j+.5-cz)**2)/(w*w)
        if (d>=1) continue
        const k = i+j*size
        data[k] = Math.max(data[k],Math.round(255*(1-T.MathUtils.smoothstep(d,.18,1))))
      }
    }
  }
  // A time-of-day change or felling a pine rebuilds this mask once.
  // Wind animation otherwise needs no CPU updates or extra draw calls.
  let previous = -1
  return () => {
    const sun = day.sunDir.value
    let cuts = 0
    for (const tree of trees) if (tree.felled) cuts |= 1 << tree.id
    const x = sun.x/Math.max(.32,sun.y), z = sun.z/Math.max(.32,sun.y)
    if (cuts === previous && slope.x === x && slope.y === z) return
    slope.set(x,z)
    previous = cuts
    data.fill(0)
    for (const c of scene.userData.crowns) crown(c.x,c.y,c.z,c.r)
    for (const t of trees) if (!t.felled) {
      const w = t.scale
      crown(t.x-t.side*.73*w,t.y+1.56*w,t.z+.11*w,w)
      crown(t.x+t.side*1.67*w,t.y+1.97*w,t.z+.12*w,1.18*w)
      crown(t.x+t.side*.09*w,t.y+2.25*w,t.z-.52*w,1.04*w)
      crown(t.x+t.side*.94*w,t.y+2.9*w,t.z+.1*w,1.08*w)
    }
    canopy.needsUpdate = true
  }
}
