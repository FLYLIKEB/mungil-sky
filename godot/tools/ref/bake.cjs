// node tools/ref/bake.cjs <state: title|prologue|play> <outdir> [sha]
// env SIZE=390x844 TOUCH=1 bakes the phone view (default 1280x800, mouse).
// env HOUR=6.7|12|18.28|20.1 bakes that hour (main.js setTime, the T key's hours).
// env DUO=1 bakes with the second player (지우) on.
// Export what the original actually renders: raw geometry (geo/*.bin), instance
// tables, textures as uploaded, the final compiled GLSL of every material, the
// PMREM environment, and the lights/fog/camera/materials in manifest.json.
const fs = require('fs')
const { open, reach, BASELINE } = require('./lib.cjs')
const [state = 'play', out = '/tmp/mungil-bake', sha = BASELINE] = process.argv.slice(2)
fs.rmSync(out, { recursive: true, force: true })
fs.mkdirSync(out + '/inst', { recursive: true })
fs.mkdirSync(out + '/programs', { recursive: true })
;(async () => {
  const [width, height] = (process.env.SIZE || '1280x800').split('x').map(Number), touch = !!process.env.TOUCH
  const s = await open({ sha, width, height, touch })
  await reach(s, state)
  // env DUO=1: two players on (main.js partyToggle), so companion.js 지우 is in the scene and becomes a rig too.
  if (process.env.DUO) { await s.page.evaluate(() => document.getElementById('partyToggle').click()); await s.step(1500) }
  if (process.env.HOUR) { await s.page.evaluate((h) => window.__mg.setHour(h), Number(process.env.HOUR)); await s.step(500) }
  await s.page.screenshot({ path: `${out}/ref-${width}x${height}.png` }) // the original, same frame as the bake
  const t0 = Date.now()
  const dump = await s.page.evaluate(async (state) => {
    const mg = window.__mg, renderer = mg.renderer, gl = renderer.getContext()
    const screen = state === 'prologue' && mg.screen ? mg.screen : { scene: mg.scene, camera: mg.camera }
    const scene = screen.scene, camera = screen.camera
    // enemy-skins.js createAnimal: one template per species (rig.species), so Godot
    // can dress every later wave (systems/combat.gd _model()). Added after the
    // reference frame was taken; kept visible for compile and export, saved hidden.
    const species = new Map(), speciesWarn = []
    if (state === 'play' && window.__mgAnimal) {
      for (const type of ['호랑이', '표범', '반달가슴곰', '멧돼지', '늑대']) {
        const before = new Set(scene.children)
        window.__mgAnimal(scene)(0, { x: 0, z: 1 }, window.gameState?.journey || {}, { type, hp: 1, x: 0, z: 0, y: 0 }, 0)
        const root = scene.children.find((o) => !before.has(o))
        if (!root) { speciesWarn.push('species ' + type); continue }
        root.name ||= 'species ' + type
        species.set(root, type)
      }
    } else if (state === 'play') speciesWarn.push('no window.__mgAnimal (patch-ref.cjs): species templates missing')
    renderer.compile(scene, camera) // every material gets its program, even if culled this frame
    const lin = (c) => c ? [c.r, c.g, c.b] : null
    const programs = new Map(), materials = new Map(), inst = [], lights = [], textures = new Map()
    // Uniforms three fills from the scene (lights, shadows, fog) rather than the material.
    const LIGHTS = new Set(['ambientLightColor', 'lightProbe', 'directionalLights', 'directionalLightShadows', 'directionalShadowMap', 'directionalShadowMatrix',
      'spotLights', 'spotLightShadows', 'spotShadowMap', 'spotLightMatrix', 'spotLightMap', 'pointLights', 'pointLightShadows', 'pointShadowMap', 'pointShadowMatrix',
      'hemisphereLights', 'rectAreaLights', 'ltc_1', 'ltc_2', 'envMap', 'fogColor', 'fogNear', 'fogFar', 'fogDensity'])
    const programId = (m) => {
      const prog = renderer.properties.get(m).currentProgram
      if (!prog) return null
      if (!programs.has(prog)) {
        const src = {}
        for (const sh of gl.getAttachedShaders(prog.program)) src[gl.getShaderParameter(sh, gl.SHADER_TYPE) === gl.VERTEX_SHADER ? 'vert' : 'frag'] = gl.getShaderSource(sh)
        programs.set(prog, { id: 'p' + programs.size, name: prog.name, ...src })
      }
      return programs.get(prog).id
    }
    const uniformValue = (v) => {
      if (v == null) return null
      if (typeof v === 'number' || typeof v === 'boolean') return v
      if (v.isColor) return { color: lin(v) }
      if (v.isVector2 || v.isVector3 || v.isVector4) return { vec: v.toArray() }
      if (v.isMatrix3 || v.isMatrix4) return { mat: v.toArray() }
      if (v.isTexture) { textures.set(v.uuid, v); return { texture: v.uuid, size: v.image ? [v.image.width, v.image.height] : null } }
      if (Array.isArray(v)) return { array: v.map(uniformValue) }
      return { type: typeof v }
    }
    const materialId = (m) => {
      if (!materials.has(m)) {
        const d = { id: materials.size, type: m.type, name: m.name, program: programId(m), color: lin(m.color), emissive: lin(m.emissive),
          emissiveIntensity: m.emissiveIntensity, opacity: m.opacity, transparent: m.transparent, side: m.side, vertexColors: m.vertexColors,
          depthWrite: m.depthWrite, depthTest: m.depthTest, alphaTest: m.alphaTest, blending: m.blending, flatShading: m.flatShading,
          fog: m.fog, toneMapped: m.toneMapped, map: m.map ? (m.map.name || m.map.uuid) : null, size: m.size, sizeAttenuation: m.sizeAttenuation,
          roughness: m.roughness, metalness: m.metalness, wireframe: m.wireframe, polygonOffset: m.polygonOffset,
          envMapIntensity: m.envMapIntensity, reflectivity: m.reflectivity, shadowSide: m.shadowSide }
        // The values three actually uploaded (scene.environmentIntensity may override the material).
        const live = renderer.properties.get(m).uniforms
        if (live) d.live = Object.fromEntries(Object.entries(live).filter(([k, u]) => u && !LIGHTS.has(k)).map(([k, u]) => [k, uniformValue(u.value)]))
        if (m.uniforms) d.uniforms = Object.fromEntries(Object.entries(m.uniforms).map(([k, u]) => [k, uniformValue(u.value)]))
        materials.set(m, d)
      }
      return materials.get(m).id
    }
    scene.updateMatrixWorld(true)
    // Geometry goes out raw (every attribute, three's own names) instead of glTF:
    // Godot's glTF importer drops custom attributes and re-welds vertices.
    const geos = new Map(), meshes = [], warn = []
    const geometryId = (g) => {
      if (!geos.has(g.uuid)) {
        const attrs = [], parts = []
        let off = 0
        const push = (name, a) => {
          const n = a.count * a.itemSize
          let f = a.array instanceof Float32Array && !a.isInterleavedBufferAttribute && !a.normalized && a.array.length === n ? a.array : null
          if (!f) { f = new Float32Array(n); for (let i = 0; i < a.count; i++) for (let c = 0; c < a.itemSize; c++) f[i * a.itemSize + c] = a.getComponent(i, c) }
          attrs.push({ name, itemSize: a.itemSize, count: a.count, offset: off, instanced: !!(a.isInstancedBufferAttribute || (a.data && a.data.isInstancedInterleavedBuffer)) }); parts.push(f); off += n * 4
        }
        for (const [name, a] of Object.entries(g.attributes)) push(name, a)
        let index = null
        if (g.index) { index = { count: g.index.count, offset: off }; parts.push(Uint32Array.from(g.index.array.subarray(0, g.index.count))); off += g.index.count * 4 }
        const bytes = new Uint8Array(off); let o = 0
        for (const p of parts) { bytes.set(new Uint8Array(p.buffer, p.byteOffset, p.byteLength), o); o += p.byteLength }
        let b = ''; for (let i = 0; i < bytes.length; i += 0x8000) b += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000))
        if (Object.keys(g.morphAttributes || {}).length) warn.push('morph ' + g.uuid)
        geos.set(g.uuid, { id: geos.size, attributes: attrs, index, instanceCount: g.isInstancedBufferGeometry ? (Number.isFinite(g.instanceCount) ? g.instanceCount : null) : undefined, groups: g.groups.map((x) => ({ ...x })), drawRange: { ...g.drawRange }, bytes: btoa(b) })
      }
      return geos.get(g.uuid).id
    }
    // Heroes (character.js) keep their node tree so Godot can pose them.
    const rigs = [], rigOf = new Map(), nodes = []
    // expression.js keeps rest positions only in its closure: relax every face
    // first, so the exported vertices are the rest face HeroRig.express() binds.
    for (const h of (window.__mgHeroes || [])) h.express(null, 0, 0)
    // Animals (wildlife.js, bond.js pets) are rigs too. Far ones are hidden by
    // wildlife() at bake time; export them all and keep their visible flag.
    const wild = mg.scene.userData.wildAnimals || [], pets = mg.scene.userData.domestics || []
    const skin = mg.scene.children.filter((o) => o.isMesh && o.geometry.type === 'SphereGeometry' && o.material.color && o.material.color.getHex() === 0xffc49c)
    const hand = [...skin, ...mg.scene.children.filter((o) => o.isGroup && o.children.length === 6 && o.children.every((c) => skin.some((w) => w.geometry === c.geometry)))]
    for (const [k, o] of hand.entries()) o.name ||= k ? 'palm' : 'wrist'
    // bond.js: the visitor fish (underwater.js) that meets a swimmer's hand.
    if (mg.scene.userData.visitor) { hand.push(mg.scene.userData.visitor); mg.scene.userData.visitor.name ||= 'visitor' }
    const rigShown = new Map([...wild, ...pets, ...hand.map((o) => ({ root: o }))].map((a) => [a.root, a.root.visible]))
    for (const o of rigShown.keys()) o.visible = true
    for (const h of [...(window.__mgHeroes || []), ...[...wild, ...pets].map((a) => ({ root: a.root, animal: a })), ...hand.map((o) => ({ root: o }))]) {
      if (!h.root.parent) continue
      const rig = { index: rigs.length, name: h.root.name, root: nodes.length }
      h.root.traverse((o) => {
        rigOf.set(o, nodes.length)
        nodes.push({ id: nodes.length, rig: rig.index, parent: o === h.root ? -1 : rigOf.get(o.parent), name: o.name, type: o.type,
          matrix: (o === h.root ? o.matrixWorld : o.matrix).toArray(), visible: rigShown.has(o) ? rigShown.get(o) : o.visible })
      })
      rig.count = nodes.length - rig.root
      const id = (o) => (o && rigOf.has(o) ? rigOf.get(o) : -1)
      if (h.teaRig) { const r = h.teaRig; rig.tea = { pivot: id(r.pivot), torso: id(r.torso), head: id(r.head), limbs: r.limbs.map((l) => ({ s: l.s, arm: id(l.arm), leg: id(l.leg), knee: id(l.knee), pleats: id(l.pleats), sleeve: id(l.sleeve) })) } }
      if (h.animal) {
        const a = h.animal, pet = pets.includes(a)
        const eyes = pet ? a.head.children.find((c) => c.children.some((m) => m.isMesh && m.name.endsWith('눈'))) : null
        rig.animal = { kind: pet ? (a === pets[1] ? 'dog' : 'cat') : a.fox ? 'fox' : a.bird ? 'bird' : 'hare', island: a.island, phase: pet ? 0 : a.phase, yaw: pet ? a.root.rotation.y : a.target, alarm: a.alarm || 0, cooldown: a.cooldown || 0, lift: a.lift || 0, stride: a.stride || 0,
          body: id(a.body), head: id(a.head), tail: id(a.tail), legs: a.legs.map(id), ears: a.ears.map(id), wings: (a.wings || []).map(id), eyes: id(eyes),
          knees: pet ? a.legs.map((l) => id(l.children[0])) : [], pelt: id(a.body.children.find((n) => n.isMesh)), home: pet ? a.home.toArray() : null }
      }
      rigs.push({ ...rig, hero: h.animal ? null : h })
    }
    // Predators (enemy-skins.js createAnimal: the root above 'trunk', one per
    // camp encounter) keep their tree too, for systems/combat.gd (kind 'predator').
    warn.push(...speciesWarn)
    const predators = []
    scene.traverse((o) => { if (o.name === 'trunk' && o.parent?.parent && !rigOf.has(o)) predators.push(o.parent) })
    for (const root of predators) {
      const rig = { index: rigs.length, name: root.name, root: nodes.length, kind: 'predator', species: species.get(root) || null }
      root.traverse((o) => {
        rigOf.set(o, nodes.length)
        nodes.push({ id: nodes.length, rig: rig.index, parent: o === root ? -1 : rigOf.get(o.parent), name: o.name, type: o.type,
          matrix: (o === root ? o.matrixWorld : o.matrix).toArray(), visible: o.visible && !species.has(o) })
      })
      rig.count = nodes.length - rig.root
      rigs.push({ ...rig, hero: null })
    }
    // fish.js: one InstancedMesh of fish, one of ripple rings, one of droplets.
    for (const o of mg.scene.children) if (o.isInstancedMesh && (o.renderOrder === 2 || o.renderOrder === 3) && o.material.transparent)
      o.name ||= o.renderOrder === 2 ? 'fish' : o.geometry.type === 'RingGeometry' ? 'fishRings' : 'fishDrops'
    let pass = 0
    const meshObj = new Map()
    const visit = (o) => {
      if (o.isLight) lights.push({ type: o.type, color: lin(o.color), groundColor: lin(o.groundColor), intensity: o.intensity,
        position: o.getWorldPosition(o.position.clone()).toArray(), target: o.target ? o.target.getWorldPosition(o.position.clone()).toArray() : null,
        distance: o.distance, decay: o.decay, castShadow: o.castShadow, shadow: o.shadow ? { mapSize: o.shadow.mapSize.toArray(), bias: o.shadow.bias, normalBias: o.shadow.normalBias, radius: o.shadow.radius,
          camera: o.shadow.camera.isOrthographicCamera ? ['left', 'right', 'top', 'bottom', 'near', 'far'].map((k) => o.shadow.camera[k]) : null } : null })
      if (!o.isMesh && !o.isPoints && !o.isLine) return
      if (o.isSkinnedMesh) warn.push('skinned ' + o.name)
      const d = { name: o.name, kind: o.type, geoType: o.geometry.type, geometry: geometryId(o.geometry), materials: [].concat(o.material).map(materialId), matrix: o.matrixWorld.toArray(),
        castShadow: o.castShadow, receiveShadow: o.receiveShadow, renderOrder: o.renderOrder, frustumCulled: o.frustumCulled, pass }
      if (rigOf.has(o)) d.node = rigOf.get(o)
      meshObj.set(d, o)
      if (o.isInstancedMesh) {
        d.inst = inst.length
        const colors = o.instanceColor ? Array.from(o.instanceColor.array.slice(0, o.count * 3)) : null
        inst.push({ id: d.inst, count: o.count, matrices: Array.from(o.instanceMatrix.array.slice(0, o.count * 16)), colors })
      }
      meshes.push(d)
    }
    // prologue.js mark: hidden until step 1, but the scene animates it, so export it hidden.
    const shown = []
    if (state === 'prologue') scene.traverse((o) => { if (o.isMesh && !o.visible && o.geometry.type === 'OctahedronGeometry') { o.visible = true; shown.push(o) } })
    // camp.js: the empty tearoom island's camp (places[3]) is hidden from Soljae
    // (land.visible = distance < 54), and teaHouse() shows its stages by j.build.
    // Export the whole camp; the hall's 21 stage groups (the last children of its
    // tea group, in teaHouse() order) go out named 'hall <role>' for soljae.gd,
    // hidden unless shown at build 0. Rikyu and Yeoni (guest) stay out: cast bundle.
    const hallShown = []
    if (state === 'play') {
      const land = scene.children.find((o) => o.isGroup && o.children[0]?.position.distanceTo({ x: 0, y: 32, z: -143.8 }) < 0.01)
      if (!land) warn.push('hall: no places[3] camp')
      else {
        const tea = land.children[0], n = tea.children.length
        const roles = ['broken', 'frame', 'deck', 'roof', 'back', 'pineSteps', 'garden', 'scroll', 'open', 'quiet', 'guest',
          'rail', 'pillar', 'pillar', 'rail', 'pillar', 'pillar', 'lamps', 'curtain', 'lamps', 'curtain']
        const at0 = new Set(['broken', 'frame', 'garden'])
        land.visible = true
        land.children[2].visible = false // camp.js encounter() glow: never placed from this far; combat draws its own
        roles.forEach((role, k) => {
          const g = tea.children[n - roles.length + k]
          g.visible = true
          if (role === 'guest') for (const c of g.children) if (c.isGroup) c.visible = false
          const mark = (o) => { if (!o.visible) return; if (o.isMesh) { o.name = 'hall ' + role; if (!at0.has(role)) hallShown.push(o) } for (const c of o.children) mark(c) }
          mark(g)
        })
        renderer.compile(scene, camera)
      }
    }
    if (shown.length) renderer.compile(scene, camera)
    scene.traverseVisible(visit)
    for (const root of species.keys()) scene.remove(root)
    for (const o of shown) { o.visible = false; meshes.find((d) => meshObj.get(d) === o).hidden = true }
    for (const o of hallShown) { const d = meshes.find((x) => meshObj.get(x) === o); if (d) d.hidden = true }
    // Hero parts hidden at bake time (sword, cup, lily, blade wake) go out too:
    // character.js update() shows them per pose, so Godot needs their meshes.
    const shownChain = (o) => { for (let x = o; x; x = x.parent) if (!x.visible) return false; return true }
    for (const r of rigs) if (r.hero) r.hero.root.traverse((o) => { if (!shownChain(o)) visit(o) })
    // atmosphere.js draws an 'air' scene (light shafts, dust) over the world with
    // the same camera, then a full-screen 'finish' grade that samples the frame.
    let finish = null
    if (state !== 'prologue') for (const p of (mg.passes || []).slice(1)) {
      const quad = p.scene.children.length === 1 && p.scene.children[0].material && p.scene.children[0].material.uniforms
      if (quad && quad.frame) { finish = Object.fromEntries(Object.entries(quad).filter(([k]) => k !== 'frame').map(([k, u]) => [k, uniformValue(u.value)])); continue }
      pass++
      renderer.compile(p.scene, p.camera)
      p.scene.updateMatrixWorld(true)
      p.scene.traverseVisible(visit)
    }
    // Pose clips: the hero's own update() sampled at fixed times (poses are
    // functions of absolute time, e.g. run = sin(12t), so a 2π/3 s run loop is exact).
    const clips = { nodes: [], list: {} }, clipFloats = []
    if (rigs.length) {
      const r = rigs[0], h = r.hero, objs = []
      h.root.traverse((o) => objs.push(o))
      const j = (speed) => ({ swim: false, climb: false, speed, diveDepth: 0, wallYaw: NaN, slash: 0, dodge: 0, hurt: 0, drink: 0, harvest: 0, combo: 1, counter: 0, bright: 0 })
      const plan = [['run', 9, 1 / 60, Math.round(2 * Math.PI / 3 * 60), false], ['idle', 0, 1 / 30, 1800, false], ['dive', 0, 1 / 60, 60, true]]
      const frames = []
      const keep = h.root.rotation.y
      for (const [name, speed, dt, n, seq] of plan) {
        clips.list[name] = { dt, frames: n, first: frames.length, loop: !seq }
        if (seq) h.update(0, dt, 'run', j(9))
        for (let k = 0; k < n; k++) {
          h.update(k * dt, dt, name, j(speed))
          frames.push(objs.map((o) => [...o.position.toArray(), ...o.quaternion.toArray(), ...o.scale.toArray(), o.visible ? 1 : 0]))
        }
      }
      h.root.rotation.y = keep
      // Only nodes that move in some clip (the root is driven by the game).
      for (let i = 1; i < objs.length; i++) if (frames.some((f) => f[i].some((v, c) => Math.abs(v - frames[0][i][c]) > 1e-6))) clips.nodes.push(r.root + i)
      for (const f of frames) for (const id of clips.nodes) clipFloats.push(...f[id - r.root])
      clips.stride = 11
    }
    // prologue.js: wakePose(u) and serve(sip) are poses of one number each, so
    // sample them like clips (verbatim copies below, smoothstep = THREE's).
    let prologuePoses = null
    if (state === 'prologue' && rigs.length) {
      const h = rigs[0].hero, rig = h.teaRig, id = (o) => rigOf.get(o)
      const ss = (x, a, b) => x <= a ? 0 : x >= b ? 1 : ((x - a) / (b - a)) ** 2 * (3 - 2 * (x - a) / (b - a))
      const V3 = h.root.position.constructor, Q = h.root.quaternion.constructor
      const wakePose = (hero, u, t) => {
        const { pivot, torso, head, limbs } = hero.teaRig
        const rise = ss(u, 0, .65), stand = ss(u, .43, 1), curl = 1 - rise, crouch = rise * (1 - stand)
        pivot.position.set(.77 * curl, .372, 0)
        pivot.rotation.set(0, 0, -1.57 * curl)
        torso.position.set(0, 0, 0)
        torso.rotation.set(.29 + .45 * rise - .53 * stand + .012 * Math.sin(2 * t), 0, -.188 * curl)
        head.rotation.set(.24 - .18 * rise, 0, 0)
        for (const { s, arm, leg, knee, pleats, sleeve } of limbs) {
          sleeve.scale.x = s > 0 ? 1 - .19 * curl : 1
          arm.rotation.set(s > 0 ? -1.32 * curl : -.82 * curl - .58 * crouch, 0, s > 0 ? -.46 * curl + .7 * crouch : -.12 + .91 * curl)
          leg.rotation.set(-(.85 + .11 * s) * (1 - stand) - .49 * crouch, 0, s > 0 ? -.065 * curl : .06 * curl)
          knee.rotation.x = 1.49 * (1 - stand) + .59 * crouch
          pleats.scale.y = 1 - .31 * crouch
          pleats.rotation.x = .18 * knee.rotation.x
        }
        if (u > 0) {
          hero.root.updateMatrixWorld(true)
          let bottom = Infinity
          for (const part of [torso, ...limbs.map((l) => l.leg)]) part.traverseVisible((m) => {
            if (!m.isMesh) return
            const p = m.geometry.attributes.position, e = m.matrixWorld.elements
            for (let i = 0; i < p.count; i++) bottom = Math.min(bottom, e[1] * p.getX(i) + e[5] * p.getY(i) + e[9] * p.getZ(i) + e[13])
          })
          pivot.position.y -= bottom + .008
        }
      }
      let ceramic = null
      scene.traverse((o) => { if (o.isMesh && o.geometry.type === 'LatheGeometry') ceramic = o })
      const bowl = ceramic.parent, tea = bowl.children.find((o) => o !== ceramic)
      const serve = (hero, sip) => {
        const { torso, head, limbs } = hero.teaRig
        const lift = ss(sip, .35, 1.04) * (1 - ss(sip, 1.42, 1.97)), grip = ss(sip, 0, .35) * (1 - ss(sip, 1.97, 2.37))
        const tilt = ss(sip, .93, 1.22) * (1 - ss(sip, 1.36, 1.63)), full = 1 - ss(sip, .96, 1.39) + ss(sip, 2.2, 3.15)
        tea.visible = full > .015
        tea.position.y = .033 + .092 * full
        tea.scale.x = tea.scale.z = .059 + .069 * Math.sqrt(full)
        bowl.position.set(3.48, .31, -.27)
        bowl.rotation.set(0, 1.15, 0)
        for (const { arm } of limbs) arm.scale.y = 1
        if (!sip) return
        torso.rotation.x = .21 + .53 * grip - .61 * lift
        head.rotation.x = .18 * grip - .32 * tilt
        bowl.rotation.set(-.47 * tilt, 1.15, 0, 'YXZ')
        const mouth = head.localToWorld(new V3(0, -.123, .152))
        bowl.position.lerp(mouth.sub(new V3(0, .136, -.127).applyQuaternion(bowl.quaternion)), lift)
        bowl.position.x += .08 * Math.sin(Math.PI * lift)
        for (const { s, arm } of limbs) {
          bowl.updateMatrixWorld(true)
          const hand = bowl.localToWorld(new V3(s * .154, .073, 0))
          const reach = torso.worldToLocal(hand).sub(arm.position)
          arm.scale.y = 1 + (reach.length() / .476 - 1) * grip
          arm.quaternion.slerp(new Q().setFromUnitVectors(new V3(0, -1, 0), reach.normalize()), grip)
        }
      }
      const limbs = rig.limbs.map((l) => ({ s: l.s, arm: id(l.arm), leg: id(l.leg), knee: id(l.knee), pleats: id(l.pleats), sleeve: id(l.sleeve) }))
      const wakeIds = [rig.pivot, rig.torso, rig.head, ...rig.limbs.flatMap((l) => [l.arm, l.leg, l.knee, l.pleats, l.sleeve])]
      const sipIds = [rig.torso, rig.head, ...rig.limbs.map((l) => l.arm)]
      const trs = (o) => [...o.position.toArray(), ...o.quaternion.toArray(), ...o.scale.toArray(), o.visible ? 1 : 0]
      const keep = { p: h.root.position.clone(), r: h.root.rotation.y }
      const idle = () => { h.update(0, 1 / 60, 'idle', { swim: false, climb: false, speed: 0, diveDepth: 0, wallYaw: NaN, slash: 0, dodge: 0, hurt: 0, drink: 0, harvest: 0, combo: 1, counter: 0, bright: 0 }); for (const { pleats, sleeve } of rig.limbs) pleats.scale.y = sleeve.scale.x = 1 }
      const wake = []
      h.root.position.set(0, 0, 0)
      for (let k = 0; k <= 60; k++) {
        h.root.rotation.set(0, 1.15 * ss(k / 60, .51, 1), 0)
        idle(); wakePose(h, k / 60, 0); wake.push(wakeIds.flatMap(trs))
      }
      const sip = []
      h.root.position.set(3, 0, 0)
      h.root.rotation.set(0, 1.15, 0)
      for (let k = 0; k <= 192; k++) {
        idle(); rig.torso.rotation.x = .21
        h.root.updateMatrixWorld(true)
        serve(h, k / 60); bowl.updateMatrixWorld(true)
        sip.push([...sipIds.flatMap(trs), ...ceramic.matrixWorld.toArray(), ...tea.matrixWorld.toArray(), tea.visible ? 1 : 0])
      }
      idle(); serve(h, 0)
      h.root.position.copy(keep.p); h.root.rotation.set(0, keep.r, 0)
      prologuePoses = { rig: { pivot: id(rig.pivot), torso: id(rig.torso), head: id(rig.head), limbs }, wakeIds: wakeIds.map(id), sipIds: sipIds.map(id), dt: 1 / 60, wake, sip }
    }
    for (const r of rigs) delete r.hero
    for (const [o, v] of rigShown) o.visible = v
    const view = { fov: camera.fov, near: camera.near, far: camera.far, aspect: camera.aspect, position: camera.getWorldPosition(camera.position.clone()).toArray(),
      quaternion: camera.getWorldQuaternion(camera.quaternion.clone()).toArray() }
    const fog = scene.fog ? { color: lin(scene.fog.color), near: scene.fog.near, far: scene.fog.far, density: scene.fog.density } : null
    const background = scene.background && scene.background.isColor ? lin(scene.background) : (scene.background ? 'texture' : null)
    // Read back the PMREM environment cube (all mips) that Lambert samples at LOD 5.
    let env = null
    if (scene.environment) {
      const tex = renderer.properties.get(scene.environment).__webglTexture, size = scene.environment.renderTarget ? scene.environment.renderTarget.width : (scene.environment.image[0] && scene.environment.image[0].width)
      const fb = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, fb)
      const levels = []
      for (let lv = 0, w = size; w >= 1; lv++, w >>= 1) {
        const faces = []
        for (let f = 0; f < 6; f++) {
          gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_CUBE_MAP_POSITIVE_X + f, tex, lv)
          if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) { faces.push(null); continue }
          const px = new Float32Array(w * w * 4); gl.readPixels(0, 0, w, w, gl.RGBA, gl.FLOAT, px); faces.push(Array.from(px))
        }
        levels.push({ size: w, faces })
      }
      gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.deleteFramebuffer(fb)
      env = { size, levels, intensity: scene.environmentIntensity, rotation: scene.environmentRotation ? scene.environmentRotation.toArray() : null }
    }
    // Read every texture a material samples back from the GPU, exactly as uploaded
    // (flipY, colour space and format applied). Rows come out in texture-v order.
    const texOut = []
    {
      const fb = gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER, fb)
      for (const [uuid, t] of textures) {
        if (t.isCubeTexture || t.isRenderTargetTexture && !t.image) continue
        renderer.initTexture(t)
        const w = t.image && (t.image.width || t.image.videoWidth), h = t.image && (t.image.height || t.image.videoHeight)
        const glt = renderer.properties.get(t).__webglTexture
        if (!glt || !w || !h) { texOut.push({ uuid, missing: true }); continue }
        gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, glt, 0)
        if (gl.checkFramebufferStatus(gl.FRAMEBUFFER) !== gl.FRAMEBUFFER_COMPLETE) { texOut.push({ uuid, missing: true }); continue }
        const float = t.type === 1015 || t.type === 1016 // FloatType, HalfFloatType
        const px = float ? new Float32Array(w * h * 4) : new Uint8Array(w * h * 4)
        gl.readPixels(0, 0, w, h, gl.RGBA, float ? gl.FLOAT : gl.UNSIGNED_BYTE, px)
        if (gl.getError()) { texOut.push({ uuid, missing: true }); continue }
        const u8 = new Uint8Array(px.buffer)
        let b = ''; for (let i = 0; i < u8.length; i += 0x8000) b += String.fromCharCode.apply(null, u8.subarray(i, i + 0x8000))
        texOut.push({ uuid, name: t.name, width: w, height: h, format: t.format, float, colorSpace: t.colorSpace, wrapS: t.wrapS, wrapT: t.wrapT,
          magFilter: t.magFilter, minFilter: t.minFilter, mipmaps: t.generateMipmaps, flipY: t.flipY, repeat: t.repeat.toArray(), offset: t.offset.toArray(), rgba: btoa(b) })
      }
      gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.deleteFramebuffer(fb)
    }
    // How each material uniform moves with time: run one more frame of the game
    // and difference the uploaded values (per second). Godot advances linear
    // ones (clocks, drift) from the bake time; the rest stay at the baked value.
    {
      const flat = (v) => typeof v === 'number' ? [v] : v && (v.isVector2 || v.isVector3 || v.isVector4 || v.isColor) ? (v.isColor ? [v.r, v.g, v.b] : v.toArray()) : null
      const before = new Map()
      for (const [m] of materials) { const u = renderer.properties.get(m).uniforms || m.uniforms; if (!u) continue; const o = {}; for (const [k, x] of Object.entries(u)) { const f = x && flat(x.value); if (f) o[k] = f } before.set(m, o) }
      const step = 1000 / 60
      window.__advance(step)
      for (const [m, d] of materials) {
        const u = renderer.properties.get(m).uniforms || m.uniforms, o = before.get(m); if (!u || !o) continue
        const rate = {}
        for (const [k, f0] of Object.entries(o)) { const f1 = u[k] && flat(u[k].value); if (!f1) continue; const r = f1.map((v, i) => (v - f0[i]) * 1000 / step); if (r.some((v) => Math.abs(v) > 1e-9)) rate[k] = r.length === 1 ? r[0] : r }
        if (Object.keys(rate).length) d.rate = rate
      }
    }
    const solids = (window.__mgSolids || []).map((b) => ({ x: b.x, z: b.z, c: b.c, s: b.s, w: b.w, d: b.d, top: b.top, bottom: b.bottom, raised: !!b.raised }))
    // world.js pines (main.js boundaries() repel, environment.js stones and fires).
    const obstacles = { pines: (mg.scene.userData.pines || []).map((t) => ({ id: t.id, x: t.x, z: t.z, felled: !!t.felled })) }
    // grove.js clearCrowns(): each grove's trees and the mesh whose hiddenCrown mask they own.
    obstacles.groves = (mg.scene.userData.groves || []).map(([trees, mask]) => ({
      mesh: meshes.findIndex((d) => meshObj.get(d)?.geometry?.attributes?.hiddenCrown === mask),
      trees: trees.map(({ x, y, z, r, h, first, end }) => ({ x, y, z, r, h, first, end })) }))
    return { prologuePoses, solids, obstacles, geometries: [...geos.values()], meshes, nodes, rigs, clips, clipBytes: (() => { const u = new Uint8Array(new Float32Array(clipFloats).buffer); let b = ''; for (let i = 0; i < u.length; i += 0x8000) b += String.fromCharCode.apply(null, u.subarray(i, i + 0x8000)); return btoa(b) })(), finish, warn, env, inst, textures: texOut, programs: [...programs.values()], materials: [...materials.values()], lights, view, fog, background,
      player: mg.p ? { x: mg.p.x, y: mg.p.y, z: mg.p.z } : null, look: mg.view, hour: mg.hour, mode: mg.mode, pixelRatio: renderer.getPixelRatio(),
      clear: (() => { const c = new (renderer.getClearColor(scene.fog ? scene.fog.color.clone() : camera.position.clone()).constructor)(); renderer.getClearColor(c); return lin(c) })() }
  }, state)
  fs.mkdirSync(out + '/geo', { recursive: true })
  for (const g of dump.geometries) { fs.writeFileSync(`${out}/geo/${g.id}.bin`, Buffer.from(g.bytes, 'base64')); delete g.bytes }
  for (const i of dump.inst) {
    const n = i.count, buf = Buffer.alloc(n * (16 + 3) * 4)
    for (let k = 0; k < n * 16; k++) buf.writeFloatLE(i.matrices[k], k * 4)
    if (i.colors) for (let k = 0; k < n * 3; k++) buf.writeFloatLE(i.colors[k], (n * 16 + k) * 4)
    fs.writeFileSync(`${out}/inst/${i.id}.bin`, buf)
    i.colors = !!i.colors; delete i.matrices
  }
  fs.writeFileSync(out + '/clips.bin', Buffer.from(dump.clipBytes, 'base64')); delete dump.clipBytes
  fs.mkdirSync(out + '/textures', { recursive: true })
  for (const t of dump.textures) if (t.rgba) { fs.writeFileSync(`${out}/textures/${t.uuid}.rgba`, Buffer.from(t.rgba, 'base64')); delete t.rgba }
  if (dump.env) {
    // env.bin: per level, per face (+X -X +Y -Y +Z -Z), size*size RGBA float32, rows bottom-up as read.
    const parts = []
    for (const l of dump.env.levels) for (const f of l.faces) parts.push(Buffer.from(new Float32Array(f || new Array(l.size * l.size * 4).fill(0)).buffer))
    fs.writeFileSync(out + '/env.bin', Buffer.concat(parts))
    dump.env.levels = dump.env.levels.map((l) => ({ size: l.size, ok: l.faces.every(Boolean) }))
  }
  for (const p of dump.programs) { fs.writeFileSync(`${out}/programs/${p.id}.vert`, p.vert || ''); fs.writeFileSync(`${out}/programs/${p.id}.frag`, p.frag || ''); delete p.vert; delete p.frag }
  Object.assign(dump, { sha, state, baked: new Date().toISOString(), tool: 'tools/ref/bake.cjs' })
  fs.writeFileSync(out + '/manifest.json', JSON.stringify(dump, null, 1))
  console.log(JSON.stringify({ state, geometries: dump.geometries.length, meshes: dump.meshes.length, warn: dump.warn, inst: dump.inst.length, programs: dump.programs.length, materials: dump.materials.length, ms: Date.now() - t0 }))
  await s.browser.close()
  require('child_process').execFileSync('node', [require('path').join(__dirname, 'to-godot.cjs'), out], { stdio: 'inherit' })
})()
