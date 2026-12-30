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
  const ocean = new THREE.Mesh(
    new THREE.PlaneGeometry(1200, 1200),
    new THREE.ShaderMaterial({
      uniforms: { t: clock, a: { value: falls[0].impact }, b: { value: falls[1].impact } },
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
      void main(){
        vec3 ray = normalize(world-cameraPosition);
        vec2 p = world.xz;
        // Wide bands of submerged turquoise, broken by narrow sunlit wavelets.
        float swell = sin(.135*p.x+.5*sin(.3*p.y)+.25*t)+sin(.23*p.y-.11*p.x+.21*t);
        float bank = smoothstep(-1.5,1.8,swell);
        vec3 c = mix(vec3(.025,.315,.52),vec3(.063,.63,.72),bank);
        float ripple = sin(p.y*3.5+1.6*t+sin(.84*p.x+.73*t))
                     + sin(p.y*2.7+.59*p.x-.93*t)+cos(p.x*.92-.68*t);
        float sun = max(0.,dot(ray,normalize(vec3(-.57,-.37,-1.))));
        float light = pow(sun,37.);
        c += vec3(.39,.32,.14)*light;
        c += smoothstep(2.86-light*1.3,3.,ripple)*vec3(.95,.94,.7);
        float d = min(distance(p,a),distance(p,b))+.23*ripple;
        float ring = sin(4.*d-t*4.);
        float foam = 1.-smoothstep(.85,2.25,d);
        foam += (1.-smoothstep(1.6,7.,d))*smoothstep(.74,.94,ring);
        c = mix(c,vec3(.83,1.,.97),clamp(foam,0.,1.));
        c = mix(c,vec3(.86,.92,.79),1.-smoothstep(.075,.46,-ray.y));
        gl_FragColor = vec4(c,1.);
        ${output}
      }`,
    }),
  )
  ocean.rotation.x = -Math.PI / 2
  ocean.position.set(0, sea, -65)
  scene.add(ocean)

  const sheet = new THREE.ShaderMaterial({
    uniforms: { t: clock },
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
      uniform float t;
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
