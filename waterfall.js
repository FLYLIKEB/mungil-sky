import * as T from 'three'

// Same datum as the plane in effects.js. The entire effect uses four draws while
// active and no draws otherwise. Its simulation is a function of impact age.
const sea = -15
export function createSplash(scene,viewLayer=1) {
  const event = new T.Group()
  event.visible = false
  scene.add(event)
  const uniforms = { age: { value: 0 }, daylight: { value: 1 } }
  function layer(geometry, vertex, fragment, order) {
    const mat = new T.ShaderMaterial({
      uniforms,
      transparent: true,
      depthWrite: false,
      depthTest: order !== 4,
      side: T.DoubleSide,
      forceSinglePass: true,
      vertexShader: `uniform float age; varying vec2 v;
        void main(){
          v=uv;
          ${vertex}
        }`,
      fragmentShader: `uniform float age, daylight; varying vec2 v;
        void main(){
          ${fragment}
          #include <colorspace_fragment>
        }`,
    })
    const m = new T.Mesh(geometry, mat)
    m.frustumCulled = false
    if(order===4)m.layers.set(viewLayer)
    m.renderOrder = 26 + order
    event.add(m)
    return m
  }

  // The turbulent white centre falls away as three broken rings travel out.
  layer(
    new T.PlaneGeometry(15, 15),
    'gl_Position=projectionMatrix*modelViewMatrix*vec4(position.x,.036,-position.y,1.);',
    `vec2 xy=(v-.5)*15.;
     float a=atan(xy.y,xy.x), d=length(xy);
     float r=d+.036*sin(13.*a+age*7.)+.02*sin(31.*a-age*9.);
     float foam=0.;
     for(int i=0;i<3;i++){
       float t=max(0.,age-float(i)*.19);
       float wave=abs(r-(.24+2.8*sqrt(t+.01)+.48*t));
       foam+=smoothstep(0.,.09,t)*(1.-smoothstep(.014,.13+.04*t,wave))*
         (.72+.28*sin(9.*a+t*6.+float(i)));
     }
     float dust=.63+.2*cos(xy.x*18.+age*4.)+.17*sin(xy.y*15.-age*7.);
     float core=(1.-smoothstep(.15,1.9,r))*(1.-smoothstep(.06,1.35,age))*dust;
     float brightness=clamp(foam+core,0.,1.);
     gl_FragColor=vec4(mix(vec3(.33,.83,.94),vec3(.91,1.,.98),brightness)*(.65+.35*daylight),
      brightness*(1.-smoothstep(1.13,2.35,age))); `,
    1,
  )

  // A continuous crown erupts around the point of impact. Its rim separates
  // into points before the main sheet collapses back onto the water.
  const crown = layer(
    new T.PlaneGeometry(1, 1, 112, 12),
    `float a=uv.x*6.2831853, h=uv.y;
     float peak=.9+.48*sin(11.*a)+.32*sin(17.*a+1.)+.17*sin(29.*a);
     float reach=max(0.,age*(7.8-8.9*age));
     float r=.31+1.74*age+h*h*(.24+.38*peak)*reach;
     vec3 p=vec3(r*cos(a),.025+reach*h*(.49+.62*peak),r*sin(a));
     gl_Position=projectionMatrix*modelViewMatrix*vec4(p,1.);`,
    `float edge=smoothstep(.71,.95,v.y+.07*sin(v.x*113.));
     float alpha=(.42+.45*edge)*(1.-smoothstep(.43,.88,age));
     gl_FragColor=vec4(mix(vec3(.055,.54,.77),vec3(.9,1.,1.),edge)*(.65+.35*daylight),alpha);`,
    2,
  )

  // Droplets use a common low-poly mesh and individual ballistic trajectories.
  const count = 148
  const beads = new T.InstancedMesh(
    new T.IcosahedronGeometry(1, 0),
    new T.MeshBasicMaterial({ color: 0xdafaff, transparent: true, depthWrite: false }),
    count,
  )
  beads.instanceMatrix.setUsage(T.DynamicDrawUsage)
  beads.frustumCulled = false
  beads.renderOrder = 29
  event.add(beads)
  const dummy = new T.Object3D()
  const drops = Array.from({ length: count }, (_, i) => {
    const a = i * 2.39996,
      k = (i * 0.73919) % 1
    return {
      x: Math.cos(a),
      z: Math.sin(a),
      speed: 1.33 + ((i * 0.82973) % 1) * 4.3,
      delay: 0.21 * ((i * 0.357) % 1),
      lift: 2.7 + k * 8.2,
      r: 0.023 + 0.058 * ((i * 0.43) % 1),
    }
  })

  // A light, translucent veil turns the horizon blue as the camera dips below
  // the surface. A warm opening in the middle accompanies the return to land.
  layer(
    new T.PlaneGeometry(2, 2),
    'gl_Position=vec4(position.xy,0.,1.);',
    `float deep=smoothstep(.23,.65,age)*(1.-smoothstep(1.25,1.97,age));
     float rise=smoothstep(1.43,1.92,age)*(1.-smoothstep(1.93,2.39,age));
     vec2 q=v-.5;
     float ray=sin(32.*v.x+2.1*v.y+age*2.)*.5+.5;
     float light=pow(ray,5.)*v.y*.22;
     vec3 blue=mix(vec3(.006,.11,.23),vec3(.07,.53,.61),v.y)+light;
     float rim=smoothstep(.1,.68,length(q));
     vec2 cells=v*vec2(16.,11.);
     float seed=fract(sin(dot(floor(cells.x),1.731))*283.13);
     cells.y-=age*(2.3+seed*1.56);
     cells.x+=.12*sin(age*5.+seed*8.);
     float bubble=1.-smoothstep(.008,.035,abs(length(fract(cells)-.5)-.09*seed));
     blue+=bubble*.43;
     vec3 sun=mix(vec3(.43,.76,.82),vec3(1.,.96,.75),daylight);
     float opacity=deep*(.06+.16*rim+.12*bubble)+rise*(.085-.04*rim);
     gl_FragColor=vec4(mix(blue,sun,rise),clamp(opacity,0.,.88));`,
    4,
  )

  let lastAge = -1
  return function update(_dt, playerPosition, age, hour = 12) {
    event.visible = age >= 0 && age < 2.4
    if (!event.visible) {
      lastAge = -1
      return
    }
    if (lastAge < 0 || age < lastAge) event.position.set(playerPosition.x, sea, playerPosition.z)
    lastAge = age
    uniforms.age.value = age
    uniforms.daylight.value = T.MathUtils.clamp(Math.sin(((hour - 6) * Math.PI) / 12) * 1.5, 0, 1)
    crown.visible = age < 0.88
    beads.visible = age < 1.64
    if (!beads.visible) return
    beads.material.opacity = 1 - T.MathUtils.smoothstep(age, 1.13, 1.64)
    for (let i = 0; i < count; i++) {
      const b = drops[i],
        t = age - b.delay
      const radius = 0.36 + b.speed * t,
        y = t * (b.lift - 7.7 * t)
      const r = t > 0 && y > 0.015 ? b.r : 0
      dummy.position.set(b.x * radius, y, b.z * radius)
      dummy.scale.set(r, r * (1.15 + 0.12 * Math.abs(b.lift - 15.4 * t)), r)
      dummy.rotation.set(0.28 * b.z, 0, -0.28 * b.x)
      dummy.updateMatrix()
      beads.setMatrixAt(i, dummy.matrix)
    }
    beads.instanceMatrix.needsUpdate = true
  }
}
