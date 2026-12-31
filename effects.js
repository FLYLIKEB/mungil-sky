import * as THREE from 'three'

// Original procedural water, foam and wind. All coordinates are in world metres.
export function createEffects(scene, islands) {
  const clock = { value: 0 }
  const sea = -15
  const falls = [1, 2].map((i) => {
    const { x, y, z, r } = islands[i]
    const sign = i === 1 ? 1 : -1
    return { x: x + sign * r, y, z, sign, impact: new THREE.Vector2(x + sign * (r + 4.4), z) }
  })
  const output = `
    #include <tonemapping_fragment>
    #include <colorspace_fragment>
  `
  const daylight = scene.userData.daylight
  const ocean = new THREE.Mesh(
    new THREE.PlaneGeometry(1200, 1200),
    new THREE.ShaderMaterial({
      side: THREE.DoubleSide,
      uniforms: { ...daylight, mirrorVP:{value:new THREE.Matrix4()}, mirrorMap:{value:null}, mirrorMix:{value:0},
        shelf:{value:scene.userData.shelf}, t: clock, a: { value: falls[0].impact }, b: { value: falls[1].impact } },
      vertexShader: `
      varying vec3 world;
      void main(){
        world=(modelMatrix*vec4(position,1.)).xyz;
        gl_Position=projectionMatrix*viewMatrix*vec4(world,1.);
      }`,
      fragmentShader: `
      varying vec3 world;
      uniform float t;
      uniform vec2 a,b;
      uniform vec3 sunDir, horizon, glow, zenith;
      uniform sampler2D vapour;
      uniform vec2 drift;
      uniform float night, warmth, midsummer;
      uniform sampler2D shelf, mirrorMap;
      uniform mat4 mirrorVP;
      uniform float mirrorMix;
      void main(){
        vec3 ray=normalize(world-cameraPosition);
        vec2 p=world.xz;
        vec2 swell=vec2(sin(.37*p.x+.55*t+.31*p.y),cos(.43*p.y-.64*t+.18*p.x));
        vec2 q=p+swell*.36;
        float wave=sin(q.y*3.4+1.59*t+sin(.92*q.x+.71*t))
                  +sin(q.y*2.7+.59*q.x-.93*t)+cos(q.x*.92-.68*t);
        vec2 uv=(q+vec2(128.,198.))/256.;
        vec2 border=abs(uv-.5);
        float shore=mix(texture2D(shelf,uv).r*15.94-1.,15.,smoothstep(.475,.5,max(border.x,border.y)));
        float bank=sin(.121*q.x+sin(.27*q.y))+.8*sin(.16*q.y-.11*q.x)+.36*sin(q.y*.39+.24*q.x);
        float shoal=1.-smoothstep(.1,13.,shore+bank*1.6);
        vec3 c=mix(vec3(.005,.107,.199),vec3(.004,.405,.391),smoothstep(-1.7,1.87,bank));
        c=mix(c,vec3(.041,.65,.488),shoal);
        c=mix(c,vec3(.24,.76,.625),1.-smoothstep(.0,2.8,shore+.34*wave));
        // Refracted light through intersecting wave trains at varying depths.
        float network=abs(sin(q.x*1.57+.55*t+swell.y)+cos(q.y*1.85-.38*t+swell.x)+.46*wave);
        c+=vec3(.22,.29,.18)*(.045+.55*shoal)*(1.-smoothstep(.02,.21,network));
        // Reconstruct a sloped wave normal and sample the sky in the reflected
        // direction. This is also the fallback outside the mirror footprint.
        vec2 slopes=.058*swell+.022*vec2(wave,sin(q.y*2.3+.71*q.x-t)*2.);
        vec3 n=normalize(vec3(slopes.x,1.,slopes.y));
        vec3 reflected=reflect(ray,n);
        float angle=clamp(-dot(ray,n),0.,1.);
        float fresnel=.035+.89*pow(1.-angle,5.);
        vec2 skyUV=(p+reflected.xz*150./max(.1,reflected.y+.085))*.0031-drift;
        float cloud=smoothstep(.46,.68,texture2D(vapour,skyUV).r);
        vec3 sky=mix(horizon,zenith,smoothstep(-.045,.54,reflected.y)*(1.-.65*cloud));
        float occlusion=smoothstep(.43,.66,texture2D(vapour,(p+sunDir.xz*150./max(.28,sunDir.y+.085))*.0031-drift).r);
        float lens=clamp(dot(reflected,sunDir),0.,1.);
        float flash=pow(max(0.,lens),32.);
        float trail=pow(max(0.,dot(normalize(ray.xz+vec2(.0001)),normalize(sunDir.xz))),64.);
        float glitter=flash+.46*trail;
        c*=mix(vec3(1.),vec3(.97,.59,.65),warmth);
        c*=1.-.78*night;
        c*=1.-.23*occlusion;
        c=mix(c,sky,max(fresnel,.54*(1.-smoothstep(.03,.42,-ray.y))));
        if(mirrorMix>0. && ray.y<-.012){
          vec4 hit=mirrorVP*vec4(world,1.);
          if(hit.w>.01){
            vec2 st=.5+.5*hit.xy/hit.w+slopes*.052;
            vec2 edge=min(st,1.-st);
            float fade=smoothstep(.005,.065,min(edge.x,edge.y))*smoothstep(.012,.08,-ray.y);
            fade*=1.-smoothstep(85.,180.,hit.w);
            c=mix(c,texture2D(mirrorMap,st).rgb,mirrorMix*fade*(.23+.52*fresnel)*(1.-.58*shoal));
          }
        }
        c+=glow*pow(lens,430.)*(1.-.62*occlusion)*1.14;
        c+=glow*(.22*glitter+.008*wave);
        // Break the reflected sun into short ripples, with fewer points of
        // light under cloud cover and at distances too far to resolve a crest.
        float clarity=1.-smoothstep(.25,1.7,fwidth(wave));
        float glints=midsummer*clarity*(1.-.82*occlusion)*smoothstep(.62,.985,lens);
        c+=glow*glints*(.045+.44*smoothstep(1.56,2.67,wave));
        c+=mix(vec3(1.,.99,.81),glow,.58)*smoothstep(2.83-1.36*glitter-.34*glints,3.,wave)*(1.-night*.62)*clarity;
        float d=min(distance(p,a),distance(p,b))+.23*wave;
        float foam=1.-smoothstep(.85,2.25,d);
        foam+=(1.-smoothstep(1.6,7.,d))*smoothstep(.74,.94,sin(4.*d-t*4.));
        foam+=(.47+.11*wave)*(1.-smoothstep(.04,.59,shore+.28*wave));
        foam+=.77*(1.-smoothstep(.3,3.25,shore))*smoothstep(.75,.96,sin(shore*5.+t*2.1+wave*.65));
        c=mix(c,vec3(.83,1.,.97)*(1.-.76*night),clamp(foam,0.,1.));
        c=mix(c,horizon,smoothstep(130.,295.,distance(cameraPosition,world)));
        if(cameraPosition.y < -15.) c=mix(vec3(.0,.20,.235),horizon*.77,smoothstep(.22,.82,ray.y+.036*wave))*(1.-.5*night);
        gl_FragColor = vec4(c,1.);
        ${output}
      }`,
    }),
  )
  ocean.rotation.x = -Math.PI / 2
  ocean.position.set(0, sea, -65)
  scene.userData.ocean = ocean
  scene.add(ocean)

  const sheet = new THREE.ShaderMaterial({
    uniforms: { t: clock, night:daylight.night, warmth:daylight.warmth },
    side: THREE.DoubleSide,
    transparent: true,
    depthWrite: false,
    forceSinglePass: true,
    vertexShader: `
      uniform float t;
      varying vec2 v;
      void main(){
        v=uv;
        vec3 p=position;
        p.z+=.11*sin(9.*v.y+t*1.4)*smoothstep(.05,.7,v.y);
        gl_Position=projectionMatrix*modelViewMatrix*vec4(p,1.);
      }`,
    fragmentShader: `
      varying vec2 v;
      uniform float t,night,warmth;
      void main(){
        float flow=v.y*28.-t*6.;
        float line=v.x*39.+.37*sin(flow*.75);
        float edge=abs(v.x*2.-1.);
        float rush=sin(line+sin(flow*.41))+sin(line*2.43+flow*.54)+sin(flow);
        vec3 c=mix(vec3(.078,.55,.76),vec3(.52,.92,.98),.5+.5*sin(line*.25));
        float froth=max(smoothstep(1.13,1.35,rush),smoothstep(.76,.91,edge));
        froth=max(froth,1.-smoothstep(.031,.085,v.y));
        froth=max(froth,smoothstep(.77,.99,v.y));
        c=mix(c,vec3(.91,1.,1.),froth);
        c*=mix(vec3(1.),vec3(1.,.62,.66),warmth)*(1.-.73*night);
        gl_FragColor=vec4(c,(.78+.22*froth)*(1.-smoothstep(.91,1.,edge+.05*sin(flow))));
        ${output}
      }`,
  })
  const drops = []
  for (const f of falls) {
    const geometry = new THREE.PlaneGeometry(1, 1, 18, 48)
    const { position, uv } = geometry.attributes
    for (let i = 0; i < position.count; i++) {
      const u = uv.getX(i) * 2 - 1,
        progress = 1 - uv.getY(i)
      // A shallow spring curves over the lip, then accelerates down the cliff.
      const d = Math.max(0, (progress - 0.1) / 0.9)
      const drift = progress < 0.1 ? -1.7 + progress * 17 : 4.4 * d
      position.setXYZ(
        i,
        f.x + f.sign * (drift - 0.43 * u * u),
        f.y + 0.055 - (f.y - sea + 0.12) * d * d,
        f.z + u * (1.63 - 0.61 * Math.sin(d * 3.14)),
      )
      uv.setY(i, progress)
    }
    scene.add(new THREE.Mesh(geometry, sheet))
    for (let i = 0; i < 115; i++) drops.push(f.impact.x, sea, f.z)
  }
  const spray = new THREE.BufferGeometry()
  spray.setAttribute('position', new THREE.Float32BufferAttribute(drops, 3))
  scene.add(
    new THREE.Points(
      spray,
      new THREE.ShaderMaterial({
        uniforms: { t: clock },
        transparent: true,
        depthWrite: false,
        vertexShader: `
      uniform float t;
      varying float fade;
      void main(){
        float i=float(gl_VertexID);
        float s=fract(i*.61803+t*(.52+.33*fract(i*.33)));
        float a=i*2.4;
        vec3 p=position+vec3(cos(a)*(s*2.5+.4),s*(1.-s)*(4.+6.*fract(i*.23)),sin(a)*(s*2.5+.4));
        vec4 mv=modelViewMatrix*vec4(p,1.);
        fade=1.-s;
        gl_PointSize=clamp(240./max(1.,-mv.z),1.,12.);
        gl_Position=projectionMatrix*mv;
      }`,
        fragmentShader: `
      varying float fade;
      void main(){
        gl_FragColor=vec4(.94,1.,1.,fade*(1.-smoothstep(.18,.5,length(gl_PointCoord-.5))));
        ${output}
      }`,
      }),
    ),
  )
  const streaks = new THREE.BufferGeometry()
  const coords = new THREE.BufferAttribute(new Float32Array(22 * 6), 3).setUsage(THREE.DynamicDrawUsage)
  streaks.setAttribute('position', coords)
  const wind = new THREE.LineSegments(
    streaks,
    new THREE.LineBasicMaterial({
      color: 0xf2fffc,
      transparent: true,
      depthWrite: false,
    }),
  )
  wind.frustumCulled = false
  scene.add(wind)
  const direction = new THREE.Vector3(),
    side = new THREE.Vector3(),
    up = new THREE.Vector3(),
    point = new THREE.Vector3()
  return function update(t, dt, p, camera) {
    clock.value = t
    direction.set(p.vx, p.vy, p.vz)
    const speed = direction.length()
    wind.visible = p.ground < 0 && speed > 6
    if (!wind.visible) return
    direction.normalize()
    side.set(1, 0, 0).applyQuaternion(camera.quaternion)
    up.set(0, 1, 0).applyQuaternion(camera.quaternion)
    wind.material.opacity = Math.min(0.53, (speed - 6) * 0.049)
    for (let i = 0; i < 22; i++) {
      const a = i * 2.4,
        r = 1.55 + (i % 7) * 0.43
      const phase = (t * speed * 0.062 + i * 0.61803) % 1
      point
        .set(p.x, p.y + 1, p.z)
        .addScaledVector(side, Math.sin(a) * r)
        .addScaledVector(up, Math.cos(a) * r)
        .addScaledVector(direction, 10 - phase * 14)
      coords.setXYZ(i * 2, point.x, point.y, point.z)
      point.addScaledVector(direction, -speed * 0.085 * Math.sin(phase * Math.PI))
      coords.setXYZ(i * 2 + 1, point.x, point.y, point.z)
    }
    coords.needsUpdate = true
  }
}
