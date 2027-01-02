class_name Toon
## Toon shading and a common ink line for people, animals and objects (never
## grass, water or sky). install() splices toon.gdshaderinc into the baked
## programs once, before the first frame; set_values() only moves global
## uniforms, so the studio shows a change at once with no recompile. The
## defaults (strength 0, line width 0) are the current picture. The 3D shapes
## are untouched: only light bands, shade colour, rim and line change.

const INCLUDE := "\n#include \"res://render/toon/toon.gdshaderinc\""
const THREE_INCLUDE := "#include \"res://render/three/three.gdshaderinc\""
const TYPES := ["MeshLambertMaterial", "MeshStandardMaterial", "MeshPhongMaterial", "MeshPhysicalMaterial", "MeshToonMaterial"]
# Names of the people and animals outside the character.js rigs (wildlife.js, NPCs).
const LIVING := ["붉은여우", "산토끼", "山兎", "산새", "고양이", "강아지", "문길", "후루타 오리베", "요괴 다인", "떠돌이 차 상인", "황무지 다이묘"]
# Tune keys: [description, min, max, default]. Defaults = the current picture.
const KEYS := {
	"outline.width": ["외곽선 굵기 (0 = 없음, 0.45 = 화면 높이 844 기준 약 2.2화소, 1 = 약 3.6화소)", 0.0, 4.0, 0.0],
	"outline.color": ["외곽선 색", 0, 0, "3a2419"],
	"outline.far": ["외곽선이 사라지는 거리 (m, 이 거리의 65%까지는 같은 굵기)", 2.0, 80.0, 24.0],
	"toon.strength": ["툰 명암 세기 (0 = 지금, 1 = 완전 툰)", 0.0, 1.0, 0.0],
	"toon.steps": ["명암 단 수", 1.0, 4.0, 2.0],
	"toon.soft": ["명암 경계 부드러움 (0 = 또렷, 1 = 부드럽게)", 0.0, 1.0, 0.5],
	"toon.shadow": ["그늘 색 (곱하기, ffffff = 그대로)", 0, 0, "f0d4dc"],
	"toon.world": ["풍경에 툰을 적용하는 정도 (0 = 인물·동물만, 1 = 풍경도 똑같이)", 0.0, 1.0, 0.0],
	"toon.face": ["얼굴(피부)에 남기는 툰 그늘 (0 = 평평하게 밝게, 1 = 몸과 같이)", 0.0, 1.0, 0.15],
	"toon.skin": ["피부 그늘 색 (곱하기)", 0, 0, "f6d0c4"],
	"toon.calm": ["그늘 빛 채도 상한 (주변광 색이 풀·사람을 물들이는 한도, 1 = 끔)", 0.0, 1.0, 0.6],
	"toon.calm_white": ["흰 재질 그늘 빛 채도 상한 (흰 수염·흰 옷, 1 = 끔)", 0.0, 1.0, 0.3],
	"toon.calm_tint": ["그늘 빛이 끌려가는 색 (맑은 하늘빛)", 0, 0, "a9d4ff"],
	"rim.strength": ["가장자리 빛 선 세기 (인물·동물 실루엣 안쪽의 밝은 선, 0 = 없음)", 0.0, 3.0, 1.3],
	"rim.width": ["빛 선 굵기 (0.02 = 아주 가늘게, 0.6 = 넓게)", 0.02, 0.6, 0.2],
	"rim.sharp": ["빛 선 또렷함 (0 = 부드럽게 퍼짐, 1 = 칼같이)", 0.0, 1.0, 0.8],
	"rim.color": ["빛 선 색 (곱하기, ffffff = 햇빛·하늘빛 그대로)", 0, 0, "ffffff"],
	"rim.glow": ["빛 선 번짐 (아련한 빛무리)", 0.0, 2.0, 0.6],
	"rim.world": ["풍경(나무·집·돌)에도 빛 선을 주는 정도 (0 = 인물·동물만)", 0.0, 1.0, 0.0],
}

const HULL_SHADER := preload("res://render/toon/toon_hull.gdshader")

static var _globals := false
static var stats := {"living": 0, "world": 0, "inked": 0, "hulls": 0}
static var _hull_mat: ShaderMaterial
static var _hull_flip: ShaderMaterial
static var _hull_cache := {}  # Mesh -> hull mesh with smoothed normals
static var _hulls: Array[MeshInstance3D] = []


## The toon globals at their defaults (added once, then reset). night-gfx: also before the first hull material
## (Cast and Anhaesan add hulls before Tune installs): a material made before its globals exist reads the wrong
## slot on the web ("toon_line ... was removed", 50901 console) and its line may not draw.
static func _add_globals() -> void:
	var values := {
		&"toon": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, 2.0, 0.35, 0.0)],
		&"toon_shade": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1.0, 1.0, 1.0, 0.0)],
		&"toon_line": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, 24.0, 0.0, 0.0)],
		&"toon_ink": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0.042, 0.018, 0.010)],
		&"toon_face": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.15, 0.92, 0.63, 0.55)],
		&"toon_rim": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(KEYS["rim.strength"][3], KEYS["rim.width"][3], KEYS["rim.sharp"][3], KEYS["rim.glow"][3])],
		&"toon_rim_tint": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1.0, 1.0, 1.0, 0.0)],
		&"toon_calm_cap": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(KEYS["toon.calm"][3], KEYS["toon.calm_white"][3], 0.0, 0.0)],
		&"toon_calm_tint": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, _calm_tint(Color(KEYS["toon.calm_tint"][3]))],
	}
	for k: StringName in values:
		var e: Array = values[k]
		if _globals:
			RenderingServer.global_shader_parameter_set(k, e[1])
		else:
			RenderingServer.global_shader_parameter_add(k, e[0], e[1])
	_globals = true


static func install(baked: BakedScene) -> void:
	_add_globals()
	# Which shaders draw people and animals (rig parts hang off joints; wildlife and NPCs by name).
	var living := {}
	var world := {}
	for node: Node in baked.find_children("*", "GeometryInstance3D", true, false):
		var who := str(node.name)
		var is_living := node.get_parent() != baked
		for n: String in LIVING:
			is_living = is_living or who.begins_with(n)
		for m: ShaderMaterial in _materials(node as GeometryInstance3D):
			(living if is_living else world)[m] = true
		if is_living and node is MeshInstance3D:
			_add_hull(node as MeshInstance3D)
	var variants := {}  # [source shader, living] -> patched shader
	for m: ShaderMaterial in baked._all:
		if m.shader == null:
			continue
		var is_living := living.has(m) and not world.has(m)
		var key := [m.shader, is_living]
		if not variants.has(key):
			var code := patch_code(m.shader.code, is_living)
			if code == m.shader.code:
				variants[key] = m.shader
			elif is_living and _shared(m.shader, living, world):
				var copy := Shader.new()  # the same program also draws scenery: people get their own copy
				copy.code = code
				variants[key] = copy
			else:
				m.shader.code = code
				variants[key] = m.shader
		m.shader = variants[key]


## Back-face shell for the outline. Smoothed normals (averaged over vertices at
## the same place) keep the line whole on faceted, low-poly parts.
static func _add_hull(mi: MeshInstance3D) -> void:
	if mi.mesh == null or mi.get_node_or_null("toon hull") != null:
		return
	if not _hull_cache.has(mi.mesh):
		_hull_cache[mi.mesh] = _hull_mesh(mi.mesh)
	var hull: ArrayMesh = _hull_cache[mi.mesh]
	if hull == null:
		return
	if _hull_mat == null:
		if not _globals:
			_add_globals()
		_hull_mat = ShaderMaterial.new()
		_hull_mat.shader = HULL_SHADER
		var flip := Shader.new()  # mirrored parts (ears, eyes, sleeves at scale -1) wind the other way
		flip.code = HULL_SHADER.code.replace("cull_front", "cull_back")
		_hull_flip = ShaderMaterial.new()
		_hull_flip.shader = flip
	var h := MeshInstance3D.new()
	h.name = "toon hull"
	h.mesh = hull
	h.material_override = _hull_flip if mi.global_transform.basis.determinant() < 0.0 else _hull_mat
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.layers = 1  # never in the shadow pass
	h.extra_cull_margin = 0.2
	mi.add_child(h)
	_hulls.append(h)
	stats.hulls += 1


static func _hull_mesh(mesh: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var a := mesh.surface_get_arrays(s)
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if pos.is_empty():
			continue
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(pos.size())
			for i in pos.size():
				idx[i] = i
		# night-gfx: grove leaf cards (CUSTOM2.w > 0.5, tree_grove.gd) are cut out by the atlas and grown and
		# fluttered in the vertex program; a plain shell of the whole card drew dark patches over the crowns.
		# The trunks and branches keep their line.
		var c2: Variant = a[Mesh.ARRAY_CUSTOM2]
		if c2 is PackedFloat32Array and (c2 as PackedFloat32Array).size() == pos.size() * 4:
			var cards := c2 as PackedFloat32Array
			var kept := PackedInt32Array()
			for t in range(0, idx.size() - 2, 3):
				if cards[idx[t] * 4 + 3] <= 0.5:
					kept.append_array([idx[t], idx[t + 1], idx[t + 2]])
			idx = kept
			if idx.is_empty():
				continue
		var sums := {}  # quantised position -> summed face normal
		var keys := PackedVector3Array()
		keys.resize(pos.size())
		for i in pos.size():
			keys[i] = (pos[i] * 2000.0).round()
		for t in range(0, idx.size() - 2, 3):
			var p0 := pos[idx[t]]
			var fn := (pos[idx[t + 1]] - p0).cross(pos[idx[t + 2]] - p0)  # area-weighted
			for j in 3:
				var k := keys[idx[t + j]]
				sums[k] = sums.get(k, Vector3.ZERO) + fn
		var nrm := PackedVector3Array()
		nrm.resize(pos.size())
		for i in pos.size():
			var v: Vector3 = sums.get(keys[i], Vector3.UP)
			nrm[i] = v.normalized() if v.length_squared() > 1e-20 else Vector3.UP
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pos
		arrays[Mesh.ARRAY_NORMAL] = nrm
		arrays[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out if out.get_surface_count() > 0 else null


static func _shared(sh: Shader, living: Dictionary, world: Dictionary) -> bool:
	for m: ShaderMaterial in world:
		if m.shader == sh:
			return true
	return false


static func _materials(node: GeometryInstance3D) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var mesh: Mesh = null
	if node is MeshInstance3D:
		mesh = (node as MeshInstance3D).mesh
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh:
		mesh = (node as MultiMeshInstance3D).multimesh.mesh
	if mesh:
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i) as ShaderMaterial
			if m and m.shader:
				out.append(m)
	if node.material_override is ShaderMaterial:
		out.append(node.material_override as ShaderMaterial)
	return out


## Bands on N·L, shade colour and rim on the light sum, the ink line before the output.
static func patch_code(code: String, living: bool) -> String:
	if not code.contains(THREE_INCLUDE) or code.contains("toon_nl("):
		return code
	var type := code.get_slice("\n", 0).get_slice("(", 1).get_slice(")", 0)
	var opaque := not code.contains("blend_") and not code.contains("ALPHA")
	if not TYPES.has(type) or not opaque or code.contains("meadowSteps"):  # grass, water, sky, glass stay as they are
		return code
	var out := code
	out = out.replace("float dotNL = clamp( dot( geometryNormal, directLight.direction ), 0.0, 1.0 );",
		"float dotNL = toon_nl( dot( geometryNormal, directLight.direction ), toon_k( TOON_K, material.diffuseColor ) );")
	out = out.replace("vec3 outgoingLight = reflectedLight.directDiffuse + reflectedLight.indirectDiffuse + totalEmissiveRadiance;",
		"vec3 outgoingLight = toon_light( reflectedLight.directDiffuse, reflectedLight.indirectDiffuse, totalEmissiveRadiance, diffuseColor.rgb, normal, vViewPosition, toon_k( TOON_K, diffuseColor.rgb ), mat3( VIEW_MATRIX ) );")
	out = out.replace("vec3 totalDiffuse = reflectedLight.directDiffuse + reflectedLight.indirectDiffuse;",
		"vec3 totalDiffuse = toon_light( reflectedLight.directDiffuse, reflectedLight.indirectDiffuse, vec3(0.0), diffuseColor.rgb, normal, vViewPosition, toon_k( TOON_K, diffuseColor.rgb ), mat3( VIEW_MATRIX ) );")
	var frag := "t3_frag = vec4( outgoingLight, diffuseColor.a );"
	if not code.contains("widthInk"):  # contour.js materials (문길) keep their own line
		out = out.replace(frag, "outgoingLight = toon_ink_line( outgoingLight, normal, vViewPosition, 1.0 );\n" + frag)
		stats.inked += 1
	if out == code:
		return code
	stats["living" if living else "world"] += 1
	var k := "\n#define TOON_K (toon.x)\n#define TOON_RIM_K (1.0)" if living else ""
	return out.replace(THREE_INCLUDE, THREE_INCLUDE + k + INCLUDE)


## Live values from the studio (Tune): uniforms only.
static func set_rim(strength: float, width: float, sharp: float, tint: Color, glow: float, world: float) -> void:
	var c := tint.srgb_to_linear()
	RenderingServer.global_shader_parameter_set(&"toon_rim", Vector4(strength, width, sharp, glow))
	RenderingServer.global_shader_parameter_set(&"toon_rim_tint", Vector4(c.r, c.g, c.b, world))


## night-gfx 08: the shade light's cap (toon_calm_indirect) and the clear sky colour it pulls towards.
static func set_calm(cap: float, white: float, tint: Color) -> void:
	RenderingServer.global_shader_parameter_set(&"toon_calm_cap", Vector4(cap, white, 0.0, 0.0))
	RenderingServer.global_shader_parameter_set(&"toon_calm_tint", _calm_tint(tint))


static func _calm_tint(tint: Color) -> Vector3:
	var c := tint.srgb_to_linear()
	var v := Vector3(c.r, c.g, c.b)
	return v / maxf(v.dot(Vector3(0.2126, 0.7152, 0.0722)), 1e-3)


static func set_face(keep: float, skin: Color) -> void:
	var c := skin.srgb_to_linear()
	RenderingServer.global_shader_parameter_set(&"toon_face", Vector4(keep, c.r, c.g, c.b))


static func set_values(strength: float, steps: float, soft: float, world: float, shade: Color, rim: float, width: float, far: float, ink: Color) -> void:
	RenderingServer.global_shader_parameter_set(&"toon", Vector4(strength, steps, soft, world))
	var s := shade.srgb_to_linear()
	RenderingServer.global_shader_parameter_set(&"toon_shade", Vector4(s.r, s.g, s.b, rim))
	RenderingServer.global_shader_parameter_set(&"toon_line", Vector4(width, far, 0.0, 0.0))
	if _hull_mat:  # no line, no extra draws
		for h: MeshInstance3D in _hulls:
			if is_instance_valid(h):
				h.visible = width > 0.0
	var i := ink.srgb_to_linear()
	RenderingServer.global_shader_parameter_set(&"toon_ink", Vector3(i.r, i.g, i.b))
