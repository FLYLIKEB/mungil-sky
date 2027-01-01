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
	"outline.width": ["외곽선 굵기 (0 = 없음, 1 = 문길 얼굴선 정도)", 0.0, 4.0, 0.0],
	"outline.color": ["외곽선 색 (빛에 곱함, 826659 = 문길 얼굴선의 먹색)", 0, 0, "826659"],
	"outline.far": ["외곽선이 가늘어지며 사라지는 거리 (m)", 2.0, 80.0, 24.0],
	"toon.strength": ["툰 명암 세기 (0 = 지금, 1 = 완전 툰)", 0.0, 1.0, 0.0],
	"toon.steps": ["명암 단 수", 1.0, 4.0, 2.0],
	"toon.soft": ["명암 경계 부드러움 (0 = 또렷, 1 = 부드럽게)", 0.0, 1.0, 0.5],
	"toon.shadow": ["그늘 색 (곱하기, ffffff = 그대로)", 0, 0, "f0d4dc"],
	"toon.rim": ["가장자리 빛 (0 = 없음)", 0.0, 2.0, 0.0],
	"toon.world": ["풍경에 툰을 적용하는 정도 (0 = 인물·동물만, 1 = 풍경도 똑같이)", 0.0, 1.0, 0.0],
}

static var _globals := false
static var stats := {"living": 0, "world": 0, "inked": 0}


static func install(baked: BakedScene) -> void:
	var values := {
		&"toon": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, 2.0, 0.35, 0.0)],
		&"toon_shade": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1.0, 1.0, 1.0, 0.0)],
		&"toon_line": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, 24.0, 0.0, 0.0)],
		&"toon_ink": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0.22, 0.135, 0.10)],
	}
	for k: StringName in values:
		var e: Array = values[k]
		if _globals:
			RenderingServer.global_shader_parameter_set(k, e[1])
		else:
			RenderingServer.global_shader_parameter_add(k, e[0], e[1])
	_globals = true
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
		"float dotNL = toon_nl( dot( geometryNormal, directLight.direction ), TOON_K );")
	out = out.replace("vec3 outgoingLight = reflectedLight.directDiffuse + reflectedLight.indirectDiffuse + totalEmissiveRadiance;",
		"vec3 outgoingLight = toon_light( reflectedLight.directDiffuse, reflectedLight.indirectDiffuse, totalEmissiveRadiance, diffuseColor.rgb, normal, vViewPosition, TOON_K );")
	out = out.replace("vec3 totalDiffuse = reflectedLight.directDiffuse + reflectedLight.indirectDiffuse;",
		"vec3 totalDiffuse = toon_light( reflectedLight.directDiffuse, reflectedLight.indirectDiffuse, vec3(0.0), diffuseColor.rgb, normal, vViewPosition, TOON_K );")
	var frag := "t3_frag = vec4( outgoingLight, diffuseColor.a );"
	if not code.contains("widthInk"):  # contour.js materials (문길) keep their own line
		out = out.replace(frag, "outgoingLight = toon_ink_line( outgoingLight, normal, vViewPosition, 1.0 );\n" + frag)
		stats.inked += 1
	if out == code:
		return code
	stats["living" if living else "world"] += 1
	var k := "\n#define TOON_K (toon.x)" if living else ""
	return out.replace(THREE_INCLUDE, THREE_INCLUDE + k + INCLUDE)


## Live values from the studio (Tune): uniforms only.
static func set_values(strength: float, steps: float, soft: float, world: float, shade: Color, rim: float, width: float, far: float, ink: Color) -> void:
	RenderingServer.global_shader_parameter_set(&"toon", Vector4(strength, steps, soft, world))
	var s := shade.srgb_to_linear()
	RenderingServer.global_shader_parameter_set(&"toon_shade", Vector4(s.r, s.g, s.b, rim))
	RenderingServer.global_shader_parameter_set(&"toon_line", Vector4(width, far, 0.0, 0.0))
	var i := ink.srgb_to_linear()
	RenderingServer.global_shader_parameter_set(&"toon_ink", Vector3(i.r, i.g, i.b))
