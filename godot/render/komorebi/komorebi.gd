class_name Komorebi
## 木漏れ日: sun pools under tree crowns (on the ground, grass, rocks, 문길 and
## the animals) and brighter backlit leaf edges. install() splices
## komorebi.gdshaderinc into the baked programs once, before the first frame;
## set_values() only moves global uniforms, so a studio change shows at once
## with no recompile. Strength 0 and glow 0 are the current picture.

const INCLUDE := "\n#include \"res://render/komorebi/komorebi.gdshaderinc\""
const THREE_INCLUDE := "#include \"res://render/three/three.gdshaderinc\""
const CROWN_HEIGHT := 2.6  # metres from the ground to sunlight.js crowns, for a moved sun
# Tune keys: [description, min, max, default]. Default = the current picture.
const KEYS := {
	"komorebi.strength": ["나뭇잎 사이 햇빛 세기 (0 = 지금, 1 = 권장, 2 = 강조)", 0.0, 3.0, 0.0],
	"komorebi.size": ["빛 얼룩 크기 (0.1 = 약 0.3m, 0.55 = 약 0.6m, 2 = 약 1.5m)", 0.1, 2.0, 0.55],
	"komorebi.soft": ["빛 얼룩 가장자리 번짐 (0 = 또렷, 1 = 부드럽게; 둥근 모양은 남음)", 0.0, 1.0, 0.45],
	"komorebi.glow": ["잎 가장자리 투과광 (0 = 지금)", 0.0, 3.0, 0.0],
}

static var _globals := false


static func install(baked: BakedScene) -> void:
	var canopy: Texture2D = null
	var slope := Vector2.ZERO
	for m: ShaderMaterial in baked._all:
		if canopy == null and m.shader.code.contains("uniform sampler2D leafCanopy"):
			canopy = m.get_shader_parameter(&"leafCanopy") as Texture2D
			var s: Variant = m.get_shader_parameter(&"leafSlope")
			if s is Vector2:
				slope = s
	if canopy == null:  # no sunlight.js in this scene: an empty map keeps every shadow whole
		var img := Image.create(1, 1, false, Image.FORMAT_R8)
		canopy = ImageTexture.create_from_image(img)
	_base = Vector4(slope.x, slope.y, CROWN_HEIGHT, 0.0)
	var values := {
		&"komorebi": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0.0, KEYS["komorebi.size"][3], KEYS["komorebi.soft"][3], 0.0)],
		&"komorebi_base": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(slope.x, slope.y, CROWN_HEIGHT, 0.0)],
		&"komorebi_canopy": [RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, canopy],
	}
	for k: StringName in values:
		var e: Array = values[k]
		if _globals:
			RenderingServer.global_shader_parameter_set(k, e[1])
		else:
			RenderingServer.global_shader_parameter_add(k, e[0], e[1])
	_globals = true
	var done := {}
	for m: ShaderMaterial in baked._all:
		var sh := m.shader
		if done.has(sh):
			continue
		done[sh] = true
		var code := patch_code(sh.code)
		if code != sh.code:
			sh.code = code


## The shadow lookup of every lit program, and sunlight.js's crown transmission.
static func patch_code(code: String) -> String:
	if not code.contains(THREE_INCLUDE) or code.contains("komorebi_spots"):
		return code
	var out := code
	var ground := code.contains("uniform sampler2D leafCanopy")  # sunlight.js grounds, grass, paths
	# Crowns and bushes (cloud shade, no leafCanopy) and world.js merged props (finishInfo) would shade
	# their own crowns: they get the leaf glow, not the pools. Rocks and houses in the merged props are
	# left out for now; grounds, grass, paths, characters and animals receive the pools.
	var crowns := not ground and code.contains("varying vec2 cloudProjection") and not code.contains("varying vec2 finishInfo")
	var props := not ground and code.contains("varying vec2 finishInfo")
	var from := 0 if not (crowns or props) else out.length()
	while true:  # every directional shadow lookup: pools open it, the crown blocks what it missed
		var at := out.find("? getShadow(three_shadow_map", from)
		if at < 0:
			break
		var start := out.rfind("\n", at) + 1
		var end := out.find("t3_fragcoord) : 1.0;", at)
		if end < 0:
			return code
		var line := out.substr(start, end + "t3_fragcoord) : 1.0;".length() - start)
		var wrapped := line.replace("? getShadow(three_shadow_map", "? komorebi_open(t3_komorebi, getShadow(three_shadow_map").replace("t3_fragcoord) : 1.0;", "t3_fragcoord)) : 1.0;")
		var block := "  vec2 t3_komorebi = komorebi_spots(t3_world, TIME);\n" + wrapped + "\n  directLight.color *= komorebi_block(t3_komorebi);"
		out = out.substr(0, start) + block + out.substr(start + line.length())
		from = start + block.length()
	if ground and out.contains("meadowSteps") and out.contains("  vWorldPosition = worldPosition.xyz;"):
		# meadow.js blades: the instance table moves each tuft, MODEL_MATRIX does not; pools follow the blade itself.
		out = out.replace("  vWorldPosition = worldPosition.xyz;", "  vWorldPosition = worldPosition.xyz;\n  t3_world = vWorldPosition;")
	var g := out.find("float glint=1.-smoothstep(")
	if ground and g >= 0:  # sunlight.js leaf glint: round pools instead of the leaf tile
		var e := out.find(";", g) + 1
		out = out.insert(e, "\n            glint=komorebi_glint(glint, t3_world, TIME);")
	var frag := "t3_frag = vec4( outgoingLight, diffuseColor.a );"
	if crowns and out.contains(frag):
		out = out.replace(frag, "outgoingLight += komorebi_glow(normal, vViewPosition, (VIEW_MATRIX * vec4(three_sun_dir, 0.0)).xyz, three_sun_color, diffuseColor.rgb);\n" + frag)
	if out == code:
		return code
	return out.replace(THREE_INCLUDE, THREE_INCLUDE + INCLUDE)


## Live values from the studio (Tune): uniforms only.
static var _base := Vector4.ZERO


static func debug_pools() -> void:  # capture check: receivers show only the pool pattern
	RenderingServer.global_shader_parameter_set(&"komorebi_base", Vector4(_base.x, _base.y, _base.z, 1.0))


static func set_values(strength: float, size: float, soft: float, glow: float) -> void:
	RenderingServer.global_shader_parameter_set(&"komorebi", Vector4(strength, size, soft, glow))
