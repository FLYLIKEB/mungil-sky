# scenery.js house()/roof()/buildRoom() palette + world.js props: hand-painted material detail (new).
class_name BuildingTex
## Wood grain, stone, roof tiles, plaster and paper on the buildings, without
## UVs: the buildings are flat vertex-coloured boxes, so each fragment's
## material comes from its exact baked colour (scenery.js/room.js constants)
## and the tile is projected on the face's own plane. install() splices the
## include into the scenery programs once, before the first frame;
## set_values() moves global uniforms only. Strength 0 = the current picture.

const INCLUDE := "\n#include \"res://systems/building_tex/building_tex.gdshaderinc\""
const THREE_INCLUDE := "#include \"res://render/three/three.gdshaderinc\""
const TILE := preload("res://systems/building_tex/building_detail.png")
# Tune keys: [description, min, max, default]. Defaults = the current picture.
const KEYS := {
	"building.texture": ["건물 질감 세기 (0 = 지금처럼 단색, 1 = 권장, 2 = 강하게)", 0.0, 2.0, 0.0],
	"building.scale": ["건물 무늬 크기 (배수, 1 = 나뭇결·돌·기와 실제 크기쯤)", 0.3, 3.0, 1.0],
	"building.far": ["건물 질감이 옅어져 사라지는 거리 (m)", 10.0, 200.0, 80.0],
}
# Baked colours (sRGB hex, scenery.js / room.js / home-details.js) -> kind (see the include).
const PALETTE := {
	1: [0x663e2d, 0xa06b45, 0xaa4931, 0x554435, 0x8f5e40, 0x9b6546, 0x493b33, 0x966843, 0xb18559,
		0x614431, 0x702e28, 0x996544, 0xc48b58, 0xb9804f, 0x584737, 0x92643f, 0xac7b48, 0x654131,
		0x563924, 0x6c4128, 0xc4955a, 0xb68048,
		0xbb7947, 0x975731, 0x593628, 0x713924, 0x996138,  # soljae.json tea-house roof frame
		0xab4030, 0xc95631, 0xd48a47],  # world.js pavilion posts, beams, eave
	2: [0x6b6761, 0x9a9180, 0x847d70, 0x8e8576, 0x777069, 0x857d71, 0x706e69, 0xa9a192, 0x8c8273, 0xb0aa95],
	3: [0x394955, 0x384653,
		0x526775, 0x435763, 0x354654, 0x394d58, 0x3b505d, 0x293948, 0x243441, 0x344451, 0x455f69,  # soljae.json
		0x253848, 0x344c57, 0x253948, 0x243443, 0x536876],  # world.js pavilion
	4: [0xead8ae, 0xd5c893, 0x933c30, 0xaa5039, 0x846046, 0xcd955e, 0x793a2c, 0x886453, 0xb26b47,
		0xc88256, 0xb57353, 0x804633, 0x99543f, 0xb76f4a, 0x6d3628],
	5: [0xffe4aa, 0xe8ca8f, 0xffe1a1, 0xe6a65a, 0xf5c374],
	6: [0x4d6169, 0x406272, 0x577c59, 0x427570, 0xe9ad58,
		0xe4a755, 0xe7ad56, 0xe1a151, 0x26645c, 0x234c49,  # soljae.json brass and green trim
		0xffbf56, 0x258376, 0x176258, 0xe3a34d],  # world.js pavilion
}
# camp.js props drawn with one colour per material (hearth, spring, deck, bamboo spout): matched on the material colour.
const MATERIALS := {1: [0x775638, 0x856343], 2: [0x929181, 0x6a725a, 0x646556, 0x464945], 7: [0x99975a, 0xa8a572]}
# Props whose source colour is not a named constant: the colour as the bake stores it (Color.to_html of the vertex colour).
const STORED := {1: [0x724526, 0x985635], 6: [0xe6bb69]}  # 봉인 울타리, 공물함: wood, brass
const LIVING := ["붉은여우", "산토끼", "山兎", "산새", "고양이", "강아지", "문길", "후루타 오리베", "요괴 다인", "떠돌이 차 상인", "황무지 다이묘"]

static var _globals := false
static var stats := {"programs": 0, "materials": 0}


static func install(baked: BakedScene) -> void:
	var values := {
		&"building_tex": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(KEYS["building.texture"][3], KEYS["building.scale"][3], KEYS["building.far"][3], 0.0)],
		&"building_tile": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, TILE],
	}
	for k: StringName in values:
		var e: Array = values[k]
		if _globals:
			RenderingServer.global_shader_parameter_set(k, e[1])
		else:
			RenderingServer.global_shader_parameter_add(k, e[0], e[1])
	_globals = true
	var variants := {}  # [source shader, own triangles, per-material kind] -> patched copy (people and animals keep the source)
	var done := {}
	for node: Node in baked.find_children("*", "GeometryInstance3D", true, false):
		if _living(node, baked):
			continue
		var tri := _own_triangles(node as GeometryInstance3D)
		for m: ShaderMaterial in Toon._materials(node as GeometryInstance3D):
			if done.has(m):
				continue
			done[m] = true
			var kind := _material_kind(m)
			var key := [m.shader, tri, kind > 0]
			if not variants.has(key):
				var code := patch_code(m.shader.code, tri, kind > 0)
				var sh := m.shader
				if code != sh.code:
					sh = Shader.new()
					sh.code = code
					stats.programs += 1
				variants[key] = sh
			if m.shader != variants[key]:
				m.shader = variants[key]
				if kind > 0:
					m.set_shader_parameter(&"bt_mat", float(kind))
				stats.materials += 1


## A one-colour material (no vertex colours) whose colour is in MATERIALS: its kind, else 0.
static func _material_kind(m: ShaderMaterial) -> int:
	if m.shader.code.contains("vColor.rgb *= color;"):
		return 0
	var d: Variant = m.get_shader_parameter(&"diffuse")
	if not d is Vector3:
		return 0
	var v: Vector3 = d
	for kind: int in MATERIALS:
		for hex: int in MATERIALS[kind]:
			var c := Color.hex((hex << 8) | 0xff).srgb_to_linear()
			if maxf(absf(c.r - v.x), maxf(absf(c.g - v.y), absf(c.b - v.z))) < 0.002:
				return kind
	return 0


## three's non-indexed geometry: every triangle has its own 3 vertices (Godot adds a 3t..3t+2 index),
## so VERTEX_ID % 3 names the corner. Checked on the first 64 triangles.
static func _own_triangles(node: GeometryInstance3D) -> bool:
	var mi := node as MeshInstance3D
	if mi == null or mi.mesh == null or not (mi.mesh is ArrayMesh) or mi.mesh.get_surface_count() != 1:
		return false
	var m := mi.mesh as ArrayMesh
	if m.surface_get_array_index_len(0) != m.surface_get_array_len(0):  # shared vertices: no
		return false
	var got: Variant = m.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	if got == null:
		return true
	var ix: PackedInt32Array = got
	for i in mini(ix.size(), 192):
		if ix[i] / 3 != i / 3:
			return false
	return true


static func _living(node: Node, baked: BakedScene) -> bool:
	if node.get_parent() != baked:
		return true  # rig parts hang off joints (same rule as render/toon)
	var who := str(node.name)
	for n: String in LIVING:
		if who.begins_with(n):
			return true
	return false


## Opaque three programs: vertex-coloured ones classify per vertex, one-colour ones (per_material) get
## their kind as the uniform bt_mat. Position and normal in world space (scaled boxes do not stretch).
static func patch_code(code: String, own_triangles := false, per_material := false) -> String:
	if not code.contains(THREE_INCLUDE) or code.contains("bt_apply("):
		return code
	if code.contains("blend_") or code.contains("meadowSteps"):  # glass, water, grass stay as they are
		return code
	var coloured := code.contains("vColor.rgb *= color;")
	if coloured == per_material or not code.contains("vec3 objectNormal = vec3( normal );"):
		return code
	var frag := " diffuseColor *= vColor;" if coloured else " vec4 diffuseColor = vec4( diffuse, opacity );"
	if not code.contains(frag):
		return code
	var out := code.replace("vec3 objectNormal = vec3( normal );", "vec3 objectNormal = vec3( normal );\n bt_p = (MODEL_MATRIX * vec4(position, 1.0)).xyz; bt_n = mat3(MODEL_MATRIX) * normal; bt_bary = vec3(equal(ivec3(VERTEX_ID % 3), ivec3(0, 1, 2)));")
	if coloured:
		out = out.replace("vColor.rgb *= color;", "vColor.rgb *= color;\n bt_kind = bt_classify(color);")
	var kind := "bt_kind" if coloured else "bt_mat"
	out = out.replace(frag, frag + "\n diffuseColor.rgb = bt_apply(diffuseColor.rgb, %s, bt_p, FRONT_FACING ? bt_n : -bt_n, length(VERTEX));" % kind)
	var head := ("\n#define BT_TRI" if own_triangles else "") + INCLUDE + "\n" + (classify_code() if coloured else "uniform float bt_mat = 0.0;\n")
	return out.replace(THREE_INCLUDE, THREE_INCLUDE + head)


## Exact baked colours (three converts the hex constants to linear; the bake keeps floor(linear × 255))
## in a 256-slot hash table: one or two lookups per vertex instead of a loop over the palette.
static func classify_code() -> String:
	var keys := PackedInt32Array()
	var kinds := PackedInt32Array()
	keys.resize(SLOTS)
	keys.fill(-1)
	kinds.resize(SLOTS)
	var probe := 0
	for q: Vector4i in _entries():
		var key := q.x | (q.y << 8) | (q.z << 16)
		var h := _hash(key)
		var steps := 0
		while keys[h] != -1 and keys[h] != key:
			h = (h + 1) % SLOTS
			steps += 1
		keys[h] = key
		kinds[h] = q.w
		probe = maxi(probe, steps + 1)
	var k := PackedStringArray()
	var v := PackedStringArray()
	for i in SLOTS:
		k.append(str(keys[i]))
		v.append(str(kinds[i]))
	return ("const int BT_KEY[%d] = int[%d](%s);\nconst int BT_KIND[%d] = int[%d](%s);\n" % [SLOTS, SLOTS, ", ".join(k), SLOTS, SLOTS, ", ".join(v)]) + \
		"float bt_classify(vec3 c) {\n\tivec3 q = ivec3(round(c * 255.0));\n\tint key = q.r | (q.g << 8) | (q.b << 16);\n" + \
		"\tint h = int((uint(key) * 2654435761u) >> 24u);\n\tfor (int i = 0; i < %d; i++) {\n" % probe + \
		"\t\tint e = BT_KEY[h];\n\t\tif (e == key) return float(BT_KIND[h]);\n\t\tif (e < 0) return 0.0;\n\t\th = (h + 1) & %d;\n\t}\n\treturn 0.0;\n}\n" % (SLOTS - 1)


const SLOTS := 256


static func _hash(key: int) -> int:
	return ((key * 2654435761) & 0xFFFFFFFF) >> 24


## [r, g, b, kind] as the bake stores them (0..255).
static func _entries() -> Array[Vector4i]:
	var out: Array[Vector4i] = []
	for kind: int in PALETTE:
		for hex: int in PALETTE[kind]:
			var c := Color.hex((hex << 8) | 0xff).srgb_to_linear()
			out.append(Vector4i(int(c.r * 255.0 + 0.001), int(c.g * 255.0 + 0.001), int(c.b * 255.0 + 0.001), kind))
	for kind: int in STORED:
		for hex: int in STORED[kind]:
			var c := Color.hex((hex << 8) | 0xff).srgb_to_linear()
			out.append(Vector4i(roundi(c.r * 255.0), roundi(c.g * 255.0), roundi(c.b * 255.0), kind))
	return out


## Live values from the studio (Tune): uniforms only.
static func set_values(strength: float, size: float, far: float) -> void:
	RenderingServer.global_shader_parameter_set(&"building_tex", Vector4(strength, size, far, 0.0))
