class_name Glow
## Soft light (render/glow): bleed of bright places, warm air towards the sun,
## backlit edges, a gentler picture. One screen pass in the 3D view, hidden when
## every value is 0 (the current picture, no extra draw). set_values() only moves
## global uniforms, so a studio change shows at once.

const SHADER := preload("res://render/glow/glow.gdshader")
# Tune keys: [description, min, max, default]. Defaults are softly on; all 0 = the current picture.
const KEYS := {
	"glow.strength": ["빛 번짐 세기 (밝은 곳이 부드럽게 번짐, 0 = 없음)", 0.0, 2.0, 0.35],
	"glow.threshold": ["얼마나 밝아야 번지는지 (화면 밝기 0~1, 낮을수록 많이 번짐)", 0.0, 1.0, 0.7],
	"glow.size": ["번짐 크기 (1 = 화면 높이 844 기준 약 18화소)", 0.1, 3.0, 1.0],
	"glow.soft": ["포근하게 (대비를 낮추고 그늘을 따뜻하게 살짝 밝힘, 0 = 그대로)", 0.0, 1.0, 0.25],
	"haze.strength": ["빛 안개 (해 쪽 먼 풍경이 따뜻한 빛에 잠김, 0 = 없음)", 0.0, 2.0, 0.4],
	"haze.color": ["빛 안개 색", 0, 0, "ffd7a6"],
	"haze.far": ["빛 안개가 절반 차는 거리 (m)", 10.0, 400.0, 90.0],
	"glow.back": ["역광 가장자리 빛 (해를 보면 인물·풀·나무 윤곽이 빛남, 0 = 없음)", 0.0, 2.0, 0.4],
}

static var _quad: MeshInstance3D
static var _globals := false


static func install(baked: Node3D) -> void:
	var values := {
		&"glow": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO],
		&"glow_haze": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO],
		&"glow_more": [RenderingServer.GLOBAL_VAR_TYPE_VEC2, Vector2.ZERO],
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


## Live values from the studio (Tune): uniforms only, and the pass's visibility.
static func set_values(strength: float, threshold: float, size: float, soft: float, haze: float, haze_color: Color, haze_far: float, back: float) -> void:
	RenderingServer.global_shader_parameter_set(&"glow", Vector4(strength, threshold, size, soft))
	RenderingServer.global_shader_parameter_set(&"glow_haze", Vector4(haze_color.r, haze_color.g, haze_color.b, haze))
	RenderingServer.global_shader_parameter_set(&"glow_more", Vector2(haze_far, back))
	if is_instance_valid(_quad):
		_quad.visible = strength > 0.0 or soft > 0.0 or haze > 0.0 or back > 0.0
