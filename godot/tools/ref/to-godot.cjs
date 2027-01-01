// node tools/ref/to-godot.cjs <bakedir>
// Turns each compiled three.js program (programs/pN.vert/.frag, all three's
// chunks and the game's onBeforeCompile patches already inlined) into a Godot
// spatial shader programs/pN.gdshader, so the maths stays the original's.
// three's scene uniforms (camera, lights, shadow, fog, env) come from Godot
// built-ins and the three_* globals (render/three/three.gdshaderinc).
// Custom attributes are packed into CUSTOM0..3; the layout goes to
// programs/pN.json for render/three/baked_scene.gd.
const fs = require('fs')
const { execFileSync } = require('child_process')
const dir = process.argv[2]
const manifest = JSON.parse(fs.readFileSync(dir + '/manifest.json', 'utf8'))

const pre = (src) => execFileSync('clang', ['-E', '-P', '-x', 'c', '-'], { input: src.replace(/^#(version|extension).*$/gm, ''), stdio: ['pipe', 'pipe', 'ignore'] })
  .toString().split('\n').filter((l) => !/^\s*precision\s/.test(l) && l.trim()).join('\n')

// Split a translation unit into top-level items.
function items(src) {
  const out = []; let depth = 0, start = 0
  for (let i = 0; i < src.length; i++) {
    const c = src[i]
    if (c === '{') depth++
    else if (c === '}') { depth--; if (depth === 0) { let j = i + 1; while (/\s/.test(src[j])) j++; if (src[j] === ';') i = j; out.push(src.slice(start, i + 1).trim()); start = i + 1 } }
    else if (c === ';' && depth === 0) { out.push(src.slice(start, i + 1).trim()); start = i + 1 }
  }
  return out.filter(Boolean)
}
// Balanced-paren argument split starting just after '('. Returns [args, endIndex].
function args(s, i) {
  const out = []; let depth = 0, cur = ''
  for (; i < s.length; i++) {
    const c = s[i]
    if (c === '(' || c === '[') depth++
    if (c === ')' || c === ']') { if (depth === 0) { if (cur.trim() || out.length) out.push(cur.trim()); return [out, i] } depth-- }
    if (c === ',' && depth === 0) { out.push(cur.trim()); cur = '' } else cur += c
  }
  throw new Error('unbalanced')
}
const word = (w) => new RegExp('\\b' + w.replace(/\$/g, '\\$') + '\\b', 'g')
const RESERVED = ['sample', 'instance', 'global', 'group_uniforms', 'varying', 'shader_type', 'render_mode', 'stencil_mode', 'hint', 'filter', 'repeat', 'source_color']
const TYPES = 'void|bool|int|uint|float|[biu]?vec[234]|mat[234]|sampler2D|samplerCube|sampler2DShadow|sampler3D|[A-Z]\\w*'

// three's per-camera and per-scene uniforms → stage locals filled from Godot.
const SCENE = {
  modelMatrix: 'mat4', modelViewMatrix: 'mat4', projectionMatrix: 'mat4', viewMatrix: 'mat4', normalMatrix: 'mat3',
  cameraPosition: 'vec3', isOrthographic: 'bool', t3_fragcoord: 'vec4', t3_front: 'bool', t3_pointcoord: 'vec2',
  ambientLightColor: 'vec3', lightProbe: 'vec3[9]', directionalLights: 'DirectionalLight[1]', hemisphereLights: 'HemisphereLight[1]',
  directionalLightShadows: 'DirectionalLightShadow[1]', directionalShadowMatrix: 'mat4[1]', fogColor: 'vec3', fogNear: 'float', fogFar: 'float', fogDensity: 'float', pointLights: 'PointLight[1]',
  instanceMatrix: 'mat4',
}
const SKIP_UNIFORMS = new Set([...Object.keys(SCENE), 'directionalShadowMap', 'envMap', 'toneMappingExposure'])
const ATTR_BUILTIN = { position: 'VERTEX', normal: 'NORMAL', uv: 'UV', uv1: 'UV2' }

function translate(id) {
  const gl = (src) => src.replace(/\bgl_FragColor\b|\bpc_fragColor\b/g, 't3_frag').replace(/\bgl_Position\b/g, 't3_pos').replace(/\bgl_PointSize\b/g, 't3_point_size')
    .replace(/\bgl_FragCoord\b/g, 't3_fragcoord').replace(/\bgl_FrontFacing\b/g, 't3_front').replace(/\bgl_PointCoord\b/g, 't3_pointcoord')
  const stages = { vert: gl(pre(fs.readFileSync(`${dir}/programs/${id}.vert`, 'utf8'))), frag: gl(pre(fs.readFileSync(`${dir}/programs/${id}.frag`, 'utf8'))) }
  const globals = new Map(), structs = new Map(), consts = new Map(), uniforms = new Map(), varyings = new Map(), attrs = [], funcs = { vert: [], frag: [] }, mains = {}
  for (const [stage, src] of Object.entries(stages)) {
    for (let it of items(src)) {
      it = it.replace(/\b(highp|mediump|lowp)\s+/g, '').replace(/layout\s*\([^)]*\)\s*/g, '')
      let m
      if ((m = it.match(/^struct\s+(\w+)/))) { structs.set(m[1], it.endsWith(';') ? it : it + ';'); continue }
      if (/^(uniform|in|out|flat\s+in|flat\s+out|const)\s/.test(it) && !/\)\s*\{/.test(it)) {
        const q = it.match(/^(flat\s+)?(uniform|in|out|const)\s+(\w+)\s+([\s\S]*);$/)
        if (!q) throw new Error(`${id}: ${it}`)
        const [, flat, kind, type, rest] = q
        if (kind === 'const') { consts.set(it, it); continue }
        for (const decl of rest.split(',').map((x) => x.trim())) {
          const n = decl.match(/^(\w+)\s*(\[[^\]]*\])?/), name = n[1], arr = n[2] || ''
          if (kind === 'uniform') { if (!SKIP_UNIFORMS.has(name)) uniforms.set(name, { type, arr }) }
          else if (stage === 'vert' && kind === 'in') attrs.push({ name, type })
          else if (stage === 'frag' && kind === 'out') { /* pc_fragColor */ }
          else varyings.set(name, { type, arr, flat: !!flat || /^[iu]/.test(type) })
        }
        continue
      }
      if ((m = it.match(new RegExp(`^(${TYPES})\\s+(\\w+)\\s*\\(([\\s\\S]*?)\\)\\s*\\{`)))) {
        if (m[2] === 'main') mains[stage] = it.slice(it.indexOf('{') + 1, it.lastIndexOf('}'))
        else funcs[stage].push({ name: m[2], ret: m[1], params: m[3], body: it.slice(it.indexOf('{')), stage })
        continue
      }
      if ((m = it.match(new RegExp(`^(${TYPES})\\s+(\\w+)\\s*(=[\\s\\S]*)?;$`)))) { globals.set(m[2], { type: m[1], init: m[3] ? m[3].slice(1).trim() : null, stage }); continue }
      throw new Error(`${id} ${stage}: unhandled top-level item: ${it.slice(0, 120)}`)
    }
  }
  // GLSL mutable globals (three's physical chunks) become stage locals passed inout.
  const SC = { ...SCENE }
  for (const [n, g] of globals) SC[n] = g.type
  // Godot forbids assigning varyings (and the stage's t3_pos) outside vertex():
  // a helper that writes them takes them inout from the stage (snow 'project').
  const outs = new Set()
  const written = (n) => [...funcs.vert, ...funcs.frag].some((f) => new RegExp(`\\b${n}\\s*=[^=]`).test(f.body))
  for (const [n, v] of varyings) if (written(n)) { SC[n] = v.type + (v.arr || ''); outs.add(n) }
  if (written('t3_pos')) { SC.t3_pos = 'vec4'; outs.add('t3_pos') }
  // Functions: one list, deduped by signature (vert and frag share chunks).
  const seen = new Set(), fns = []
  for (const f of [...funcs.vert, ...funcs.frag]) {
    const key = f.name + '(' + f.params.replace(/\s+/g, '') + ')'
    if (seen.has(key)) continue
    seen.add(key); fns.push(f)
  }
  // Which scene names (and varyings) each function needs, transitively.
  const needs = new Map()
  const direct = (f) => {
    const params = new Set((f.params.match(/\w+(?=\s*(\[[^\]]*\])?\s*(,|$))/g) || []))
    return new Set(Object.keys(SC).filter((k) => !params.has(k) && word(k).test(f.body)))
  }
  for (const f of fns) needs.set(f.name, new Set([...(needs.get(f.name) || []), ...direct(f)]))
  for (let changed = true; changed;) {
    changed = false
    for (const f of fns) for (const g of fns) if (g.name !== f.name && word(g.name).test(f.body)) for (const k of needs.get(g.name)) if (!needs.get(f.name).has(k)) { needs.get(f.name).add(k); changed = true }
  }
  const extraParams = (name) => [...needs.get(name)]
  const callRewrite = (code) => {
    for (const f of new Set(fns.map((x) => x.name))) {
      const extra = extraParams(f)
      if (!extra.length) continue
      let out = '', i = 0; const re = word(f); let m
      re.lastIndex = 0
      while ((m = re.exec(code))) {
        let j = m.index + f.length; while (/\s/.test(code[j])) j++
        if (code[j] !== '(') continue
        const before = code.slice(Math.max(0, m.index - 40), m.index)
        if (new RegExp(`(${TYPES})\\s+$`).test(before)) continue // a definition
        const [a, end] = args(code, j + 1)
        out += code.slice(i, m.index) + f + '(' + [...a, ...extra].join(', ') + ')'
        i = end + 1; re.lastIndex = end + 1
      }
      code = out + code.slice(i)
    }
    return code
  }
  const scenePrelude = (stage, used) => {
    const L = []
    const def = (n, v) => { if (used.has(n)) L.push(v) }
    def('modelMatrix', 'mat4 modelMatrix = MODEL_MATRIX;')
    def('viewMatrix', 'mat4 viewMatrix = VIEW_MATRIX;')
    def('projectionMatrix', 'mat4 projectionMatrix = PROJECTION_MATRIX;')
    def('modelViewMatrix', 'mat4 modelViewMatrix = MODELVIEW_MATRIX;')
    def('normalMatrix', 'mat3 normalMatrix = MODELVIEW_NORMAL_MATRIX;')
    def('cameraPosition', 'vec3 cameraPosition = CAMERA_POSITION_WORLD;')
    def('isOrthographic', 'bool isOrthographic = PROJECTION_MATRIX[3][3] == 1.0;')
    def('t3_fragcoord', 'vec4 t3_fragcoord = FRAGCOORD;')
    def('t3_front', 'bool t3_front = FRONT_FACING;')
    def('t3_pointcoord', 'vec2 t3_pointcoord = POINT_COORD;')
    def('instanceMatrix', 'mat4 instanceMatrix = mat4(1.0); // Godot folds the instance into MODEL_MATRIX')
    def('ambientLightColor', 'vec3 ambientLightColor = vec3(0.0);')
    def('lightProbe', 'vec3 lightProbe[9] = vec3[9](vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0));')
    const struct = (name, values) => {
      const body = structs.get(name); if (!body) return null
      const fields = [...body.matchAll(/(\w+)\s+(\w+)\s*;/g)].map((x) => x[2])
      return `${name}(${fields.map((f) => { if (!(f in values)) throw new Error(`${id}: ${name}.${f}`); return values[f] }).join(', ')})`
    }
    def('directionalLights', `DirectionalLight directionalLights[1]; directionalLights[0] = ${struct('DirectionalLight', { direction: 'normalize((VIEW_MATRIX * vec4(three_sun_dir, 0.0)).xyz)', color: 'three_sun_color' })};`)
    def('hemisphereLights', `HemisphereLight hemisphereLights[1]; hemisphereLights[0] = ${struct('HemisphereLight', { direction: 'normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz)', skyColor: 'three_hemi_sky', groundColor: 'three_hemi_ground' })};`)
    def('directionalLightShadows', `DirectionalLightShadow directionalLightShadows[1]; directionalLightShadows[0] = ${struct('DirectionalLightShadow', { shadowIntensity: 'three_shadow_params.w', shadowBias: 'three_shadow_params.y', shadowNormalBias: 'three_shadow_normal_bias', shadowRadius: 'three_shadow_params.z', shadowMapSize: 'vec2(three_shadow_params.x)' })};`)
    def('directionalShadowMatrix', 'mat4 directionalShadowMatrix[1] = mat4[1](three_shadow_matrix);')
    def('fogColor', 'vec3 fogColor = three_fog_color;')
    def('fogNear', 'float fogNear = three_fog_range.x;')
    def('fogFar', 'float fogFar = three_fog_range.y;')
    def('fogDensity', 'float fogDensity = three_fog_density;')
    def('pointLights', `PointLight pointLights[1]; pointLights[0] = ${struct('PointLight', { position: '(VIEW_MATRIX * vec4(three_point_pos, 1.0)).xyz', color: 'three_point_color', distance: 'three_point_params.x', decay: 'three_point_params.y' })};`)
    for (const [n, g] of globals) def(n, `${g.type} ${n} = ${g.init || g.type + (/^(int|ivec)/.test(g.type) ? '(0)' : '(0.0)')};`)
    return L.map((l) => '\t' + l).join('\n')
  }
  // Rewrites shared by functions and mains.
  const common = (code) => {
    code = code.replace(/\bsampler2DShadow\b/g, 'sampler2D').replace(/\bdirectionalShadowMap\s*\[\s*0\s*\]/g, 'three_shadow_map')
    // texture(shadowMap, vec3(uv, z)) → the emulated hardware compare
    code = code.replace(/texture\s*\(\s*shadowMap\s*,\s*vec3\s*\(/g, '__SHADOWTAP(')
    while (code.includes('__SHADOWTAP(')) {
      const i = code.indexOf('__SHADOWTAP('), [a, end] = args(code, i + 12)
      if (a.length !== 2) throw new Error(id + ': shadow tap args ' + a)
      let k = end + 1; while (/\s/.test(code[k])) k++
      if (code[k] !== ')') throw new Error(id + ': shadow tap close')
      code = code.slice(0, i) + `three_shadow_tap(${a[0]}, ${a[1]})` + code.slice(k + 1)
    }
    code = code.replace(/textureLod\s*\(\s*envMap\s*,/g, 'three_env_lod(').replace(/\btextureCube\s*\(\s*envMap\s*,/g, 'three_env_lod0(')
    if (/\benvMap\b/.test(code.replace(/\benvMap\w/g, ''))) throw new Error(id + ': envMap use not handled')
    // Godot has no scalar-list matrix constructors: mat3(9 floats) → mat3(vec3 ×3).
    code = code.replace(/\bmat([234])\s*\(/g, (m0, n, off) => m0 + '\u0001')
    while (code.includes('\u0001')) {
      const i = code.indexOf('\u0001'), n = +code[code.lastIndexOf('mat', i) + 3], [a, end] = args(code, i + 1)
      const body = a.length === n * n ? Array.from({ length: n }, (_, c) => `vec${n}(${a.slice(c * n, c * n + n).join(', ')})`).join(', ') : a.join(', ')
      code = code.slice(0, i) + body + ')' + code.slice(end + 1)
    }
    for (const r of RESERVED) code = code.replace(word(r), 't3_' + r)
    code = code.replace(/\bconst\s+in\b/g, 'in')
    return callRewrite(code)
  }
  // Per-instance attributes (InstancedBufferGeometry) come from a float texture
  // indexed by INSTANCE_ID: texel instance*slots + slot, 2048 texels a row.
  const instancedNames = new Set()
  const mids = new Set(manifest.materials.filter((x) => x.program === id).map((x) => x.id))
  for (const me of manifest.meshes) if (me.materials.some((x) => mids.has(x))) for (const a of manifest.geometries[me.geometry].attributes) if (a.instanced) instancedNames.add(a.name)
  const perInstance = []
  // Custom attributes → CUSTOM0..3 (4 floats each), in declaration order.
  const custom = [], slots = [0, 0, 0, 0]
  const size = { float: 1, vec2: 2, vec3: 3, vec4: 4 }
  const vertPrelude = []
  for (const a of attrs) {
    if (ATTR_BUILTIN[a.name]) { vertPrelude.push(`${a.type} ${a.name} = ${ATTR_BUILTIN[a.name]};`); continue }
    if (a.name === 'instanceMatrix') continue
    if (a.name === 'color') { vertPrelude.push(`${a.type} color = ${a.type === 'vec4' ? 'COLOR' : 'COLOR.rgb'};`); continue }
    if (a.name === 'instanceColor') { vertPrelude.push(attrs.some((b) => b.name === 'color') ? 'vec3 instanceColor = vec3(1.0); // already in COLOR' : 'vec3 instanceColor = COLOR.rgb;'); continue }
    const n = size[a.type]; if (!n) throw new Error(`${id}: attribute ${a.name} ${a.type}`)
    if (instancedNames.has(a.name)) {
      const k = perInstance.length; perInstance.push({ name: a.name, size: n })
      vertPrelude.push(`${a.type} ${a.name} = three_instance_fetch(t3_instance_data, ${k}).${'xyzw'.slice(0, n)};`)
      continue
    }
    const slot = slots.findIndex((u) => u + n <= 4); if (slot < 0) throw new Error(`${id}: out of CUSTOM slots`)
    const sw = 'xyzw'.slice(slots[slot], slots[slot] + n)
    custom.push({ name: a.name, size: n, slot, offset: slots[slot] }); slots[slot] += n
    vertPrelude.push(`${a.type} ${a.name} = CUSTOM${slot}.${sw};`)
  }
  const mat = manifest.materials.filter((x) => x.program === id)
  const m0 = mat[0] || {}
  const texInfo = (name) => {
    for (const x of mat) { const v = (x.live || {})[name] || (x.uniforms || {})[name]; if (v && v.texture) return manifest.textures.find((t) => t.uuid === v.texture) }
    return null
  }
  // Godot rejects locals/parameters that shadow a uniform. Such uniforms become
  // u_<name>; code that does not declare its own <name> refers to u_<name>.
  const declares = (code, n) => new RegExp(`\\b(${TYPES})\\s+${n}\\b`).test(code)
  const shadowed = [...uniforms.keys()].filter((n) => fns.some((f) => declares(f.params + f.body, n)) || Object.values(mains).some((b) => declares(b, n)))
  const rename = Object.fromEntries(shadowed.map((n) => [n, 'u_' + n]))
  for (const r of RESERVED) if (uniforms.has(r)) rename[r] = 't3_' + r
  const member = (n) => new RegExp('(?<![.\\w])' + n + '\\b', 'g')
  const unshadow = (code, params = '') => { for (const n of shadowed) if (!declares(params + code, n)) code = code.replace(member(n), 'u_' + n); return code }
  const uniformDecl = [...uniforms].map(([name, u]) => {
    let hint = ''
    if (u.type === 'sampler2D') {
      const t = texInfo(name)
      if (t) hint = ' : ' + [t.colorSpace === 'srgb' ? 'source_color' : null, t.minFilter >= 1006 ? (t.minFilter === 1006 ? 'filter_linear' : 'filter_linear_mipmap') : (t.minFilter === 1003 ? 'filter_nearest' : 'filter_nearest_mipmap'),
        t.wrapS === 1000 ? 'repeat_enable' : 'repeat_disable'].filter(Boolean).join(', ')
    }
    const nm = rename[name] || name
    if (name === 'receiveShadow') return 'instance uniform bool receiveShadow = true; // per object in three'
    return `uniform ${u.type} ${nm}${u.arr}${hint};`
  })
  const varyingDecl = [...varyings].map(([name, v]) => `varying ${v.flat ? 'flat ' : ''}${v.type} ${name}${v.arr};`)
  const fnText = fns.map((f) => {
    const extra = extraParams(f.name).map((k) => { const t = SC[k], a = t.match(/^(\w+)(\[\d+\])$/); const q = globals.has(k) || outs.has(k) ? 'inout' : 'in'; return a ? `${q} ${a[1]} ${k}${a[2]}` : `${q} ${t} ${k}` })
    // A written varying keeps its global name outside; inside, the inout param is t3o_<name>.
    const mine = extraParams(f.name).filter((k) => outs.has(k) && varyings.has(k))
    let body = f.body
    for (const k of mine) body = body.replace(new RegExp(`\\b${k}\\b`, 'g'), 't3o_' + k)
    const params = [f.params.trim(), ...extra.map((x) => { const k = mine.find((n) => new RegExp(`\\s${n}(\\[|$)`).test(x)); return k ? x.replace(new RegExp(`\\s${k}(\\[|$)`), ` t3o_${k}$1`) : x })].filter((x) => x && x !== 'void').join(', ')
    return common(unshadow(`${f.ret} ${f.name}(${params}) ${body}`, f.params))
  }).join('\n')
  const usedIn = (code) => new Set(Object.keys(SC).filter((k) => word(k).test(code)))
  // Godot's stage functions cannot 'return': run main inside a one-pass loop.
  const once = (b) => { if (/\b(for|while)\b[\s\S]*\breturn\s*;/.test(b)) console.error(id + ': return after a loop, check break target'); return /\breturn\s*;/.test(b) ? `do {\n${b.replace(/\breturn\s*;/g, 'break;')}\n} while (false);` : b }
  let vbody = once(common(unshadow(mains.vert)).replace(/\bgl_VertexID\b/g, 'int(VERTEX_ID)')), fbody = once(common(unshadow(mains.frag)))
  // three's "draw at the far plane" trick: Godot may use reversed Z.
  const farZ = /t3_pos\.z\s*=\s*t3_pos\.w\s*;/
  vbody = vbody.replace(farZ, 't3_pos.z = three_far_z(t3_pos.w);')
  // Varyings a helper writes: vertex() works on locals t3v_<name> and copies them out at the end.
  const vouts = [...outs].filter((k) => varyings.has(k))
  for (const k of vouts) vbody = vbody.replace(new RegExp(`\\b${k}\\b`, 'g'), 't3v_' + k)
  const voutDecl = vouts.map((k) => `\n\t${varyings.get(k).type} t3v_${k};`).join('')
  const voutCopy = vouts.map((k) => `\n\t${k} = t3v_${k};`).join('')
  const transparent = mat.some((x) => x.transparent)
  const blending = m0.blending === 2 ? 'blend_add' : (m0.blending === 4 ? 'blend_mul' : 'blend_mix')
  const cull = { 0: 'cull_back', 1: 'cull_front', 2: 'cull_disabled' }[m0.side ?? 0]
  const modes = ['unshaded', 'skip_vertex_transform', 'fog_disabled', cull]
  if (transparent) modes.push(blending)
  if (m0.depthWrite === false) modes.push('depth_draw_never'); else if (transparent) modes.push('depth_draw_always')
  if (m0.depthTest === false) modes.push('depth_test_disabled')
  const kind = /\bt3_point_size\b/.test(vbody) ? 'points' : null
  const src = `// Generated by tools/ref/to-godot.cjs from ${id} (${m0.type || '?'}) of the ${manifest.sha} bake. Do not edit.
// three.js r187 shader chunks are MIT licensed (c) 2010-2026 three.js authors.
shader_type spatial;
render_mode ${modes.join(', ')};
#include "res://render/three/three.gdshaderinc"

${[...structs.values()].join('\n')}
${[...consts.values()].join('\n')}
${uniformDecl.join('\n')}${perInstance.length ? `\nuniform sampler2D t3_instance_data : filter_nearest;\n#define three_instance_fetch(tex, slot) texelFetch(tex, ivec2((INSTANCE_ID * ${perInstance.length} + slot) % 2048, (INSTANCE_ID * ${perInstance.length} + slot) / 2048), 0)` : ''}
${varyingDecl.join('\n')}
varying vec3 t3_world;

${fnText}

void vertex() {
	vec3 t3_in = VERTEX;
	t3_world = (MODEL_MATRIX * vec4(t3_in, 1.0)).xyz;
	if (three_is_shadow_pass(CAMERA_VISIBLE_LAYERS)) {
		VERTEX = (MODELVIEW_MATRIX * vec4(t3_in, 1.0)).xyz;
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	} else {
	${vertPrelude.join('\n\t')}${attrs.some((a) => a.name === 'hiddenCrown') && attrs.some((a) => a.name === 'finishKind') && attrs.some((a) => a.name === 'canopy') ? `
	// tour-bond: grove.js clearCrowns(), colour pass only: soljae.gd picks up to 4 trees on the camera→문길 line.
	if (three_canopy_fade > 0.0 && (canopy > 0.5 || abs(finishKind.x - 6.0) < 0.5)) {
		vec3 t3_wp = (MODEL_MATRIX * vec4(position, 1.0)).xyz;
		vec4 t3_c[4] = vec4[4](three_crown0, three_crown1, three_crown2, three_crown3);
		for (int t3_k = 0; t3_k < 4; t3_k++)
			if (t3_c[t3_k].z > 0.0 && length(t3_wp.xz - t3_c[t3_k].xy) < t3_c[t3_k].z && t3_wp.y > t3_c[t3_k].w - 0.3) hiddenCrown = 1.0;
	}` : ''}
${scenePrelude('vert', usedIn(vbody))}
	vec4 t3_pos = vec4(0.0);${kind === 'points' ? '\n\tfloat t3_point_size = 1.0;' : ''}${voutDecl}
	{
${vbody}
	}${voutCopy}
	VERTEX = (MODELVIEW_MATRIX * vec4(t3_in, 1.0)).xyz;
	POSITION = t3_pos;${kind === 'points' ? '\n\tPOINT_SIZE = t3_point_size;' : ''}
	}
}

void fragment() {
	if (three_is_shadow_pass(CAMERA_VISIBLE_LAYERS)) {
		ALBEDO = three_shadow_depth(t3_world);
	} else {
${scenePrelude('frag', usedIn(fbody))}
	vec4 t3_frag = vec4(0.0);
	{
${fbody}
	}

	ALBEDO = three_output(t3_frag.rgb);${transparent ? '\n\tALPHA = t3_frag.a;' : ''}
	}
}
`
  fs.writeFileSync(`${dir}/programs/${id}.gdshader`, src)
  fs.writeFileSync(`${dir}/programs/${id}.json`, JSON.stringify({ custom, perInstance, uniforms: [...uniforms.keys()], rename }))
  return { id, custom: custom.length, uniforms: uniforms.size }
}

const ids = manifest.programs.map((p) => p.id)
const res = [], fail = []
for (const id of ids) { try { res.push(translate(id)) } catch (e) { fail.push(`${id}: ${e.message}`) } }
console.log(JSON.stringify({ ok: res.length, fail }, null, 1))
