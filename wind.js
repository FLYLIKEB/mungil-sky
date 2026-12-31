import * as T from 'three'
import { winds, seals } from './flight.js'

// Tapered ribbons spiral inside the same cylinders that drive flight physics.
export function createWind(scene) {
  const streams = winds.map(({ x, y, z, r }, i) => {
    const group = new T.Group()
    group.position.set(x, y - 20, z)
    scene.add(group)
    const vertices = [],
      colors = [],
      indices = []
    for (let j = 0; j < 12; j++) {
      for (let k = 0; k <= 42; k++) {
        const u = k / 42,
          a = u * 2.6 + j * 2.4,
          b = r * (0.5 + 0.32 * Math.sin(j * 7.2) + u * 0.13)
        const h = (j % 6) * 3.8 + u * 6.5 - 4
        const n = vertices.length / 3
        for (const sign of [-1, 1]) {
          vertices.push(Math.cos(a) * b, h + sign * 0.05 * Math.sin(Math.PI * u), Math.sin(a) * b)
          colors.push(0.86, 0.98, 0.95, Math.sin(Math.PI * u) * 0.82)
        }
        if (k) indices.push(n - 2, n - 1, n, n, n - 1, n + 1)
      }
    }
    const geo = new T.BufferGeometry()
    geo.setAttribute('position', new T.Float32BufferAttribute(vertices, 3))
    geo.setAttribute('color', new T.Float32BufferAttribute(colors, 4))
    geo.setIndex(indices)
    group.add(
      new T.Mesh(
        geo,
        new T.MeshBasicMaterial({
          side: T.DoubleSide,
          transparent: true,
          vertexColors: true,
          depthWrite: false,
          opacity: 0.5,
        }),
      ),
    )
    const dust = new T.BufferGeometry(),
      pts = []
    for (let j = 0; j < 90; j++)
      pts.push(Math.cos(j * 15) * r * 0.7, j * 0.26, Math.sin(j * 15) * r * 0.7)
    dust.setAttribute('position', new T.Float32BufferAttribute(pts, 3))
    group.add(new T.Points(dust, new T.PointsMaterial({ color: 0xfdffe2, size: 0.085 })))
    const a = seals[i] || winds[i],
      seal = new T.Group()
    seal.position.set(a.x, a.y + 0.12, a.z)
    scene.add(seal)
    const gold = new T.MeshBasicMaterial({ color: 0xffdb7d })
    for (let j = 0; j < 6; j++) {
      const loop = new T.Mesh(new T.TorusGeometry(0.85, 0.025, 5, 40), gold)
      const angle = (j * Math.PI) / 3
      loop.rotation.set(Math.PI / 2, 0, angle)
      loop.position.set(Math.cos(angle) * 0.86, 0, Math.sin(angle) * 0.86)
      seal.add(loop)
    }
    const jewel = new T.Mesh(new T.OctahedronGeometry(0.42), gold)
    jewel.scale.y = 1.8
    seal.add(jewel)
    return { group, seal, jewel }
  })
  // A few fireflies drift low around the player after dusk.
  const day = scene.userData.daylight
  const seeds = []
  for (let i = 1; i <= 46; i++) seeds.push((i * 7.31) % 16 - 8, (i * i * 0.37) % 1, (i * 3.77) % 16 - 8)
  const fireflyGeo = new T.BufferGeometry()
  fireflyGeo.setAttribute('position', new T.Float32BufferAttribute(seeds, 3))
  const fireflyUniforms = { clock: { value: 0 }, anchor: { value: new T.Vector3() }, glow: { value: 0 } }
  const fireflies = new T.Points(fireflyGeo, new T.ShaderMaterial({
    uniforms: fireflyUniforms, transparent: true, depthWrite: false, blending: T.AdditiveBlending,
    vertexShader: `uniform float clock; uniform vec3 anchor; varying float pulse;
      void main(){
        float s=position.y*40.;
        vec3 p=anchor+vec3(position.x+.6*sin(clock*.4+s),.25+1.1*position.y+.25*sin(clock*.9+s*1.7),position.z+.6*cos(clock*.35+s));
        vec4 eye=viewMatrix*vec4(p,1.);
        gl_Position=projectionMatrix*eye;
        pulse=pow(.5+.5*sin(clock*(1.3+position.y)+s),3.);
        gl_PointSize=clamp(120./max(1.,-eye.z),1.5,9.);
      }`,
    fragmentShader: `uniform float glow; varying float pulse;
      void main(){ float d=length(gl_PointCoord-.5)*2.;
        float a=(1.-smoothstep(.0,1.,d))*pulse*glow;
        gl_FragColor=vec4(vec3(1.,.9,.48)*a,a); }`,
  }))
  fireflies.frustumCulled = false
  scene.add(fireflies)
  const gust = new T.Group()
  scene.add(gust)
  for (let i = 0; i < 4; i++) {
    const loop = new T.Mesh(
      new T.TorusGeometry(2, 0.023, 6, 48),
      new T.MeshBasicMaterial({ color: 0xc1f5e3 }),
    )
    loop.rotation.x = Math.PI / 2
    gust.add(loop)
  }
  return (t, p) => {
    const glow = day ? day.night.value : 0
    fireflies.visible = glow > 0.05 && p.ground >= 0 && !p.swim
    fireflyUniforms.glow.value = glow * 0.9
    fireflyUniforms.clock.value = t
    fireflyUniforms.anchor.value.set(p.x, p.y, p.z)
    gust.visible = !!p.rescueWind
    gust.position.set(p.x, p.y, p.z)
    gust.children.forEach((m, i) => {
      const u = (t * 0.9 + i * 0.25) % 1
      m.position.y = u * 7 - 3
      m.scale.setScalar(0.61 + u * 0.84)
    })
    streams.forEach(({ group, seal, jewel }, i) => {
      group.rotation.y = -t * 1.45
      group.position.y = winds[i].y - 20 + Math.sin(t * 2) * 0.65
      jewel.position.y = 1.6 + Math.sin(t * 2) * 0.18
      jewel.rotation.y = t
      seal.visible = i < 3 && i === p.stage
      group.scale.setScalar(p.sight > 0 ? 1.25 : 1)
      const ribbon = group.children[0]
      // Quiet by default; the full-strength cue returns while sight is active.
      if (ribbon instanceof T.Mesh) ribbon.material.opacity = p.sight > 0 ? 1 : 0.5
      const dots = group.children[1]
      if (dots instanceof T.Points) dots.material.size = p.sight > 0 ? 0.24 : 0.085
    })
  }
}
