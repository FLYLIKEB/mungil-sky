class_name Glow
## Soft light (render/glow): bleed of bright places, warm air towards the sun,
## backlit edges, a gentler picture. One screen pass in the 3D view, hidden when
## every value is 0 (the current picture, no extra draw). set_values() only moves
## global uniforms, so a studio change shows at once.

const SHADER := preload("res://render/glow/glow.gdshader")
# Tune keys: [description, min, max, default]. Defaults are softly on; all 0 = the current picture.
const KEYS := {
	"glow.strength": ["빛 번짐 세기 (밝은 곳이 부드럽게 번짐, 0 = 없음)", 0.0, 2.0, 0.7],
	"glow.threshold": ["얼마나 밝아야 번지는지 (화면 밝기 0~1, 낮을수록 많이 번짐)", 0.0, 1.0, 0.6],
	"glow.size": ["번짐 크기 (1 = 화면 높이 844 기준 약 18화소)", 0.1, 3.0, 1.3],
	"glow.soft": ["포근하게 (대비를 낮추고 그늘을 따뜻하게 살짝 밝힘, 0 = 그대로)", 0.0, 1.0, 0.35],
	"haze.strength": ["빛 안개 (해 쪽 먼 풍경이 따뜻한 빛에 잠김, 0 = 없음)", 0.0, 2.0, 0.8],
	"haze.color": ["빛 안개 색", 0, 0, "ffd7a6"],
	"haze.far": ["빛 안개가 절반 차는 거리 (m)", 10.0, 400.0, 70.0],
	"glow.back": ["역광 윤곽 빛 (해를 보면 풀·나무·지붕 윤곽이 빛남; 인물·동물은 rim.*, 0 = 없음)", 0.0, 2.0, 0.5],
	"vignette.strength": ["화면 가장자리 둥근 그림자 세기 (0 = 없음)", 0.0, 1.0, 0.25],
	"vignette.size": ["밝은 가운데 크기 (0 = 작게, 1 = 모서리까지)", 0.0, 1.0, 0.45],
	"vignette.soft": ["그림자 경계 부드러움", 0.05, 1.0, 0.6],
	"vignette.color": ["가장자리 그림자 색 (검정 대신 아련한 어두운 색)", 0, 0, "2b2540"],
}

static var _quad: MeshInstance3D
static var _globals := false
static var _on := false
static var _vignette := false
static var _emit := false  # render/glow/emitters.gd has lights to draw
static var _taste := false  # systems/taste: colour lost, far veil or 회감's warmth


static func install(baked: Node3D) -> void:
	var values := {
		&"glow": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO],
		&"glow_haze": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO],
		&"glow_more": [RenderingServer.GLOBAL_VAR_TYPE_VEC2, Vector2.ZERO],
		&"glow_vignette": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO],
		&"glow_vignette_shape": [RenderingServer.GLOBAL_VAR_TYPE_VEC2, Vector2(0.45, 0.6)],
		&"taste_air": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO],  # systems/taste
		&"taste_clear": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 0, -1)],
		&"taste_keep": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, float(Taste.KEYS["taste.keep"][3])],  # night-gfx 08
		&"taste_warm_at": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO],  # systems/taste: 회감's warmth round him
	}
	for k: StringName in values:
		var e: Array = values[k]
		if _globals:
			RenderingServer.global_shader_parameter_set(k, e[1])
		else:
			RenderingServer.global_shader_parameter_add(k, e[0], e[1])
	_globals = true
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.render_priority = -127  # first of the transparent pass, after the look grade (-128)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	_quad = MeshInstance3D.new()
	_quad.name = "glow pass"
	_quad.mesh = quad
	_quad.material_override = mat
	_quad.extra_cull_margin = 16384.0  # never culled: the vertex shader covers the screen
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.layers = 1
	baked.add_child(_quad)
	# Tune only sends changed keys: start from the key defaults.
	set_values(KEYS["glow.strength"][3], KEYS["glow.threshold"][3], KEYS["glow.size"][3], KEYS["glow.soft"][3],
		KEYS["haze.strength"][3], Color(KEYS["haze.color"][3]), KEYS["haze.far"][3], KEYS["glow.back"][3])
	set_vignette(KEYS["vignette.strength"][3], KEYS["vignette.size"][3], KEYS["vignette.soft"][3], Color(KEYS["vignette.color"][3]))


## Live values from the studio (Tune): uniforms only, and the pass's visibility.
static func set_values(strength: float, threshold: float, size: float, soft: float, haze: float, haze_color: Color, haze_far: float, back: float) -> void:
	RenderingServer.global_shader_parameter_set(&"glow", Vector4(strength, threshold, size, soft))
	RenderingServer.global_shader_parameter_set(&"glow_haze", Vector4(haze_color.r, haze_color.g, haze_color.b, haze))
	RenderingServer.global_shader_parameter_set(&"glow_more", Vector2(haze_far, back))
	_on = strength > 0.0 or soft > 0.0 or haze > 0.0 or back > 0.0
	_show()


static func set_vignette(strength: float, size: float, soft: float, color: Color) -> void:
	RenderingServer.global_shader_parameter_set(&"glow_vignette", Vector4(color.r, color.g, color.b, strength))
	RenderingServer.global_shader_parameter_set(&"glow_vignette_shape", Vector2(size, soft))
	_vignette = strength > 0.0
	_show()


## systems/taste: air = colour lost (the four grains), far veil, 회감 warmth, veil distance (m);
## clear = 맑음's dull colour, pale sky, the clearing front (m), its progress (-1 = not yet, 0..1).
static func taste(air: Vector4, clear: Vector4) -> void:
	if _globals:
		RenderingServer.global_shader_parameter_set(&"taste_air", air)
		RenderingServer.global_shader_parameter_set(&"taste_clear", clear)
	_taste = air.x > 0.0 or air.y > 0.0 or air.z > 0.0 or clear.x > 0.0 or clear.y > 0.0
	_show()


## systems/taste: where 회감's warmth lies: view-space centre (his body) and radius (m); radius 0 = everywhere.
static func taste_at(at: Vector4) -> void:
	if _globals:
		RenderingServer.global_shader_parameter_set(&"taste_warm_at", at)


## The pass's material, for Emitters' per-frame points.
static func material() -> ShaderMaterial:
	return _quad.material_override as ShaderMaterial if is_instance_valid(_quad) else null


static func emitting(on: bool) -> void:
	if on != _emit:
		_emit = on
		_show()


static func _show() -> void:
	if is_instance_valid(_quad):
		_quad.visible = _on or _vignette or _emit or _taste
