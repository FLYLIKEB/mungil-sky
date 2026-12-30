import * as T from 'three'

// The same 40m patch is wrapped in world space for each eye. Nothing accumulates
// between draws, including when a submerged player shares the screen with a swimmer.
export function createUnderwater(scene) {
  const reef = new T.Group()
  reef.name = '산호 정원'
  reef.visible = false
  scene.add(reef)
  let seed = 1407
  const rand = () => ((seed = Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296
  const uniforms = {
    t: { value: 0 },
    night: scene.userData.daylight?.night ?? { value: 0 },
    sunDir: scene.userData.daylight?.sunDir ?? { value: new T.Vector3(-0.4, 0.74, -0.54) },
  }
  const output = `
    #include <tonemapping_fragment>
    #include <colorspace_fragment>
  `
  const vertex = `
    uniform float t;
    varying vec3 site, pigment;
    vec2 wrap(vec2 p){return cameraPosition.xz+mod(p-cameraPosition.xz+20.,40.)-20.;}
    float floorY(vec2 p){return -20.95+.38*sin(.52*p.x+.21*p.y)+.25*cos(.76*p.y-.18*p.x);}
    void project(vec3 p,vec3 c){
      site=p;
      pigment=c;
      gl_Position=projectionMatrix*viewMatrix*vec4(p,1.);
    }`
  const fragment = `
    uniform float t,night;
    varying vec3 site,pigment;
    void main(){
      vec2 q=site.xz+site.y*vec2(.38,.27);
      q+=.27*vec2(sin(q.y*2.1+t),sin(q.x*1.94-t*.77));
      float band=abs(sin(q.x*2.4+t*.81)+cos(q.y*2.7-t*.52)+.47*sin(dot(q,vec2(1.3,1.1))-t*.65));
      float lace=1.-smoothstep(.029,.16,band);
      float glow=.94+.16*cos(q.x*1.35+sin(q.y)+t*.45)+.1*sin(q.x-q.y*.65+t*.28);
      vec3 c=pigment*(glow+lace*.61)+vec3(.01,.095,.085)*lace;
      c=mix(c,vec3(dot(c,vec3(.24,.62,.14))),.13);
      float depth=distance(cameraPosition,site);
      vec3 mist=mix(vec3(.003,.118,.19),vec3(.008,.46,.46),smoothstep(-21.,-15.,site.y));
      c=mix(c,mist,smoothstep(4.8,19.5,depth));
      gl_FragColor=vec4(c*(1.-.56*night),1.);
      ${output}
    }`
  function add(geometry, source, fragmentShader = fragment) {
    const material = new T.ShaderMaterial({
      uniforms,
      side: T.DoubleSide,
      vertexShader: vertex + source,
      fragmentShader,
    })
    const obj = new T.Mesh(geometry, material)
    obj.frustumCulled = false
    reef.add(obj)
    return obj
  }
  const sand = new T.PlaneGeometry(76, 76, 72, 72)
  add(
    sand,
    `
    void main(){
      vec2 p=floor(cameraPosition.xz)+position.xy;
      float h=floorY(p);
      float s=.5+.5*sin(p.x*1.1+sin(p.y*1.6)+sin(.33*p.x-.75*p.y));
      vec3 sand=mix(vec3(.092,.395,.31),vec3(.72,.72,.39),s*.71+.21);
      sand*=.96+.04*cos(16.*p.x+2.2*sin(p.y*2.));
      project(vec3(p.x,h,p.y),sand);
    }`,
  )

  // Bake coral branches, boulders and tapered kelp into one animated draw.
  const xyz = [],
    rgb = [],
    anchors = []
  const color = new T.Color()
  function triangle(a, b, c, tint, ox = 0, oz = 0) {
    color.setHex(tint)
    for (const v of [a, b, c]) {
      xyz.push(...v)
      rgb.push(color.r, color.g, color.b)
      anchors.push(ox, oz)
    }
  }
  const tau = Math.PI * 2
  for (let i = 0; i < 175; i++) {
    const x = rand() * 40,
      z = rand() * 40
    const green = [0x497f70, 0x4a907b, 0x95b366, 0x3f7569][i % 4]
    const red = [0xc47860, 0xd69a6c, 0xb87174, 0xd8ae69][i % 4]
    const w = 0.29 + rand() * 0.62
    for (let j = 0; j < 7; j++) {
      const ring = (k, r, y) => [w * r * Math.cos((tau * k) / 7), y * w, w * r * Math.sin((tau * k) / 7)]
      const a = ring(j, 1, -0.18),
        b = ring(j + 1, 1, -0.18),
        c = ring(j, 0.69, 0.48),
        d = ring(j + 1, 0.69, 0.48)
      triangle(a, b, c, 0x29616c, x, z)
      triangle(c, d, b, 0x34767a, x, z)
      triangle(c, d, [0, 0.63 * w, 0], j % 2 ? 0x518881 : 0x61998b, x, z)
    }
    for (let j = 0; j < 8; j++) {
      const angle = rand() * tau,
        u = Math.cos(angle),
        v = Math.sin(angle)
      const h = 0.65 + rand() * 2.1,
        fan = rand() * 0.58
      const blade = (s, side) => {
        const d = fan + s * s * 0.44 + 0.12 * Math.sin(5 * s + j),
          width = 0.115 * (1 - s * s) * side
        return [d * u - width * v, s * h, d * v + width * u]
      }
      for (let k = 0; k < 4; k++) {
        const bottom = k / 4,
          top = bottom + 0.25
        const tone = k === 3 ? 0x94df74 : green
        triangle(blade(bottom, -1), blade(bottom, 1), blade(top, -1), tone, x, z)
        triangle(blade(top, -1), blade(top, 1), blade(bottom, 1), tone, x, z)
      }
    }
    if (i % 3 === 0) continue
    // Small fan corals with contrasting branch tips.
    const branch = (a, b, r, col) => {
      for (const [dx, dz] of [
        [r, 0],
        [0, r],
      ]) {
        const edge = (v, s) => [v[0] + s * dx, v[1], v[2] + s * dz]
        triangle(edge(a, -1), edge(a, 1), edge(b, -0.64), col, x, z)
        triangle(edge(b, -0.64), edge(b, 0.64), edge(a, 1), col, x, z)
      }
    }
    for (let k = -2; k <= 2; k++) {
      const tip = [0.27 * k, 0.87 + rand() * 0.73, 0.3 * Math.sin(i + k)]
      branch([0, 0.21, 0], tip, 0.083, red)
      for (const sign of [-1, 1]) {
        const fork = [tip[0] + sign * 0.15, tip[1] + 0.24, tip[2] + 0.09 * sign]
        branch(tip, fork, 0.052, red)
        branch(fork, [fork[0], fork[1] + 0.08, fork[2]], 0.039, 0xffdb81)
      }
    }
  }
  function geometry() {
    const g = new T.BufferGeometry()
    g.setAttribute('position', new T.Float32BufferAttribute(xyz, 3))
    g.setAttribute('tint', new T.Float32BufferAttribute(rgb, 3))
    g.setAttribute('anchor', new T.Float32BufferAttribute(anchors, 2))
    xyz.length = rgb.length = anchors.length = 0
    return g
  }
  add(
    geometry(),
    `
    attribute vec3 tint;
    attribute vec2 anchor;
    void main(){
      vec2 root=wrap(anchor);
      vec3 p=position;
      float flex=p.y*p.y;
      p.x+=flex*(.089*sin(t*1.54+root.y+.32*p.y)+.06);
      p.z+=flex*.052*cos(t*.92+root.x);
      p+=vec3(root.x,floorY(root),root.y);
      project(p,tint*(.62+.32*position.y));
    }`,
  )

  // Sculpt one striped fish with a forked tail, translucent-looking fins, dark
  // eyes and white catchlights. Instance attributes drive each school's route.
  const gill = [
    [-0.51, 0.047, 0.033],
    [-0.28, 0.19, 0.102],
    [-0.19, 0.219, 0.127],
    [0.04, 0.25, 0.14],
    [0.14, 0.23, 0.135],
    [0.35, 0.16, 0.102],
    [0.48, 0.045, 0.033],
    [0.49, 0, 0],
  ]
  const ring = (j, i) => [
    gill[j][0],
    gill[j][1] * Math.sin((i * tau) / 10),
    gill[j][2] * Math.cos((i * tau) / 10),
  ]
  for (let j = 0; j < gill.length - 1; j++)
    for (let i = 0; i < 10; i++) {
      const tint = j === 1 || j === 3 ? 0xe1d7b8 : i < 5 ? 0xff8018 : 0xffba4c
      triangle(ring(j, i), ring(j, i + 1), ring(j + 1, i), tint)
      triangle(ring(j + 1, i), ring(j, i + 1), ring(j + 1, i + 1), tint)
    }
  triangle([-0.28, 0.13, 0], [-0.16, 0.33, 0], [0.12, 0.18, 0], 0xff5712)
  for (const sign of [-1, 1]) {
    triangle([-0.46, 0.035 * sign, 0], [-0.75, 0.235 * sign, 0], [-0.68, 0, 0], 0xff8727)
    triangle([-0.46, -0.035 * sign, 0], [-0.46, 0.035 * sign, 0], [-0.68, 0, 0], 0xff8727)
    triangle(
      [0.11, 0, 0.138 * sign],
      [-0.13, -0.13, 0.244 * sign],
      [-0.1, 0.055, 0.136 * sign],
      0xff9b32,
    )
    for (const [x, y, z, r, tint] of [
      [0.322, 0.047, 0.112, 0.055, 0x142639],
      [0.337, 0.066, 0.114, 0.016, 0xffffff],
    ]) {
      const eye = (i) => [x + r * Math.cos((i * tau) / 9), y + r * Math.sin((i * tau) / 9), z * sign]
      for (let i = 0; i < 9; i++) triangle([x, y, z * sign], eye(i), eye(i + 1), tint)
    }
  }
  const prototype = geometry(),
    fish = new T.InstancedBufferGeometry()
  // A nearby visitor shares the school's geometry, pigments and caustics.
  const visitor = add(prototype, `
    attribute vec3 tint;
    void main(){
      vec3 p=position;
      p.z+=.15*sin(t*8.+position.x*5.)*max(0.,-p.x);
      project((modelMatrix*vec4(p,1.)).xyz,tint);
    }`)
  visitor.visible = false
  scene.userData.visitor = visitor
  fish.setAttribute('position', prototype.attributes.position)
  fish.setAttribute('tint', prototype.attributes.tint)
  const routes = []
  for (let i = 0; i < 24; i++)
    for (let k = 0; k < 7; k++) {
      routes.push(
        (i % 5) * 8 + rand() * 2.25,
        Math.floor(i / 5) * 8 + rand() * 2.9,
        i,
        0.53 + rand() * 0.54,
      )
    }
  fish.setAttribute('route', new T.InstancedBufferAttribute(new Float32Array(routes), 4))
  fish.instanceCount = routes.length / 4
  add(
    fish,
    `
    attribute vec3 tint;
    attribute vec4 route;
    void main(){
      float school=route.z;
      float angle=school*2.4+t*(.255+.035*mod(school,4.));
      float beat=t*6.5+route.w*17.;
      vec2 dir=vec2(cos(angle),sin(angle));
      vec2 center=wrap(route.xy+vec2(dir.y,-dir.x)*3.6);
      float depth=-17.49+1.07*sin(school*3.78)+.52*cos(route.w*20.+angle)+.1*sin(beat*.35);
      vec3 p=position*route.w*.76*smoothstep(1.8,3.7,length(center-cameraPosition.xz));
      p.z+=.16*sin(beat+position.x*4.)*max(0.,-p.x);
      vec2 pos=center+dir*p.x+vec2(-dir.y,dir.x)*p.z;
      vec3 c=tint;
      if(c.r>c.b+.28){
        if(mod(school,3.)==0.)c=vec3(.56,.155+c.g*.33,.068);
        if(mod(school,3.)==1.)c=vec3(.059+c.b,.17+c.g*.42,.26+c.r*.1);
        if(mod(school,3.)==2.)c=vec3(.46+c.g*.15,.31+c.g*.36,.12+c.b);
      }
      project(vec3(pos.x,depth+p.y,pos.y),c*(1.1+p.y));
    }`,
  )

  // Suspended specks and air beads rise at different speeds. Each wraps back
  // into fog beyond the visible radius instead of travelling with the camera.
  const plankton = new T.BufferGeometry()
  plankton.setAttribute(
    'position',
    new T.Float32BufferAttribute(
      Float32Array.from({ length: 650 * 3 }, () => rand() * 20),
      3,
    ),
  )
  const dust = new T.Points(
    plankton,
    new T.ShaderMaterial({
      uniforms,
      transparent: true,
      depthWrite: false,
      vertexShader: `
      uniform float t;
      varying float alpha,bead;
      void main(){
        float speed=.08+.27*fract(position.x);
        float phase=position.y+t*speed;
        vec2 offset=position.xz+vec2(.33*sin(phase),.18*cos(phase*.73));
        vec2 local=mod(offset-cameraPosition.xz+10.,20.)-10.;
        float y=-20.+mod(phase,5.);
        vec3 site=vec3(local.x,y-cameraPosition.y,local.y);
        float dist=length(site);
        alpha=smoothstep(.6,1.8,dist)*(1.-smoothstep(5.,10.,dist));
        bead=step(.81,fract(position.z));
        gl_Position=projectionMatrix*vec4(mat3(viewMatrix)*site,1.);
        gl_PointSize=clamp((14.+21.*bead)/max(1.,dist),1.,12.);
      }`,
      fragmentShader: `
      varying float alpha,bead;
      uniform float night;
      void main(){
        float r=length(gl_PointCoord-.5);
        float dust=1.-smoothstep(.01,.47,r);
        float ring=(1.-smoothstep(.28,.49,r))*smoothstep(.13,.38,r);
        float shine=1.-smoothstep(.04,.21,length(gl_PointCoord-vec2(.35,.28)));
        gl_FragColor=vec4(mix(vec3(1.,.96,.67),vec3(.65,1.,1.),bead)*(1.-.29*night),
          alpha*mix(.6*dust,.5*ring+.85*shine,bead));
        ${output}
      }`,
    }),
  )
  dust.frustumCulled = false
  dust.renderOrder = 22
  reef.add(dust)

  // Project sky shafts in camera space. Reconstruct rays per viewport so the
  // inset and the split view each use their own field of view and orientation.
  const beams = add(
    new T.PlaneGeometry(2, 2),
    `
    void main(){
      vec3 view=vec3(position.x/projectionMatrix[0][0],position.y/projectionMatrix[1][1],-1.);
      site=view*mat3(viewMatrix);
      pigment=position;
      gl_Position=vec4(position.xy,0.,1.);
    }`,
    `
    varying vec3 site,pigment;
    uniform float t,night;
    uniform vec3 sunDir;
    void main(){
      vec3 d=normalize(site);
      vec2 q=cameraPosition.xz+site.xz*(7.-3.*d.y)+sunDir.xz*d.y*3.;
      float a=q.x+q.y*.69+t*.29;
      float b=q.y-q.x*.5-t*.18;
      float rip=.5+.5*sin(2.35*a+sin(1.42*b)+.35*cos(t+a*3.));
      float veil=pow(rip,3.)*(.53+.47*sin(b+sin(t*.34)));
      float pool=pow(max(0.,dot(d,sunDir)),7.);
      float shade=smoothstep(-.53,.48,d.y);
      vec3 haze=mix(vec3(.004,.105,.18),vec3(.17,.84,.79),shade);
      float light=(.08+.64*veil+.32*pool)*shade;
      vec3 c=mix(haze,vec3(1.,.99,.66),light);
      vec2 surface=cameraPosition.xz+d.xz*(-15.-cameraPosition.y)/max(.08,d.y);
      surface+=.43*vec2(sin(surface.y*1.7-t),cos(surface.x*1.25+t*.7));
      float waves=abs(cos(surface.x*2.1+surface.y+t*.77)+sin(surface.y*2.9+t*.78));
      float reflection=(1.-smoothstep(.035,.31,waves))*smoothstep(.125,.51,d.y);
      c+=vec3(.54,.61,.41)*reflection;
      float strength=.035+.16*shade+.12*length(pigment.xy)+light*.43+.3*reflection;
      gl_FragColor=vec4(c*(1.-night*.59),strength);
      ${output}
    }`,
  )
  beams.material.transparent = true
  beams.material.depthTest = beams.material.depthWrite = false
  beams.material.forceSinglePass = true
  beams.renderOrder = 23
  return function underwater(t, p, eye) {
    reef.visible = eye.y < -15
    if (reef.visible) uniforms.t.value = t
  }
}
