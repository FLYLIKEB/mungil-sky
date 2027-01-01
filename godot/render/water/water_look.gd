class_name WaterLook
## 물빛 그물: the clear teal water of owner-water-ref.jpg in the streams and the
## sea's shallows. A moving net of soft sunlight lines over a teal that shades
## cell by cell; the bed shows through where it is shallow. install() adds one
## call to the baked stream and sea programs before the first frame (call it
## before WaterReflect.install, so the mirror lies over it); set_values() only
## moves two global uniforms. water.caustic 0 and water.clear 0 = the picture before.

const INCLUDE := "\n#include \"res://render/water/water_look.gdshaderinc\""
const THREE_INCLUDE := "#include \"res://render/three/three.gdshaderinc\""
# Tune keys: [description, min, max, default].
const KEYS := {
	"water.caustic": ["물빛 그물 (햇빛이 만든 흰 물빛 선의 세기, 0 = 없음)", 0.0, 2.0, 0.8],
	"water.caustic.size": ["물빛 그물 크기 (그물 한 칸의 폭, m)", 0.2, 4.0, 0.6],
	"water.caustic.speed": ["일렁임 속도 (그물이 움직이는 빠르기, 0 = 멈춤)", 0.0, 3.0, 1.0],
	"water.teal": ["물 색 (청록, 맑기만큼 물빛이 이 색으로)", 0.0, 0.0, "26806e"],
	"water.clear": ["맑기 (0 = 지금 물색, 1 = 맑은 청록에 바닥이 비침)", 0.0, 1.0, 0.85],
}

static var _globals := false

# Streams (environment.js ribbons): the flow carries the net downstream; pos is (metres along, -1..1 across 0.79 m).
const STREAM_AT := "        if(current>0.){"
const STREAM_CALL := "        vec3 wl_c=water_look_at(c, vec2(pos.x - clock * 0.3 * water_look.z * (current < 0. ? 0.15 : 1.), pos.y * 0.79), smoothstep(0.15, 0.8, w), 1.0, clock, night); c=wl_c;\n"
# Sea (effects.js): the shallows (shoal, and the turquoise lagoon of `bank`) take it, before its warmth and night; its net is 1.7x larger (seen from higher up).
const SEA_AT := "        vec2 slopes=.058*swell"
const SEA_CALL := "        float wl_s=clamp(max(shoal, 0.55 * smoothstep(0.2, 1.87, bank)) + 1. - smoothstep(0., 2.8, shore), 0., 1.); float wl_a=smoothstep(0.02, 0.45, wl_s); vec3 wl_c=water_look_at(c, q * 0.6, wl_s, wl_a, t, 0.); c=wl_c;\n"
# Then after the sky and mirror (the stream's WaterReflect call comes in the line before t3_frag's);
# a charged stream (lightning game) skips it so its sparks stay as bright as before.
const STREAM_OVER_AT := "t3_frag = linearToOutputTexel( t3_frag );"
const STREAM_OVER := "t3_frag.rgb=water_look_over(t3_frag.rgb, wl_c, normalize(t3_world-CAMERA_POSITION_WORLD).y, current > 0. ? 0. : 1., 1. - smoothstep(8., 20., distance(t3_world, CAMERA_POSITION_WORLD)));  // a charged stream keeps its sparks\n"
const SEA_OVER_AT := "        c+=glow*pow(lens,430.)"
const SEA_OVER := "        c=water_look_over(c, wl_c*mix(vec3(1.),vec3(.97,.59,.65),warmth)*(1.-.78*night)*(1.-.23*occlusion), ray.y, wl_a, 0.);\n"


static func install(baked: BakedScene) -> void:
	if _globals:
		RenderingServer.global_shader_parameter_set(&"water_look", Vector4.ZERO)
	else:
		RenderingServer.global_shader_parameter_add(&"water_look", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
		RenderingServer.global_shader_parameter_add(&"water_teal", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0.05, 0.3, 0.26))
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
	var k := KEYS
	set_values(k["water.caustic"][3], k["water.caustic.size"][3], k["water.caustic.speed"][3], Color.from_string(k["water.teal"][3], Color.WHITE), k["water.clear"][3])


static func patch_code(code: String) -> String:
	if not code.contains(THREE_INCLUDE) or code.contains("water_look_at"):
		return code
	var out := code
	if code.contains("current=charge[int(channel)]") and code.contains(STREAM_AT):
		out = out.replace(STREAM_AT, STREAM_CALL + STREAM_AT).replace(STREAM_OVER_AT, STREAM_OVER + STREAM_OVER_AT)
	elif code.contains("uniform mat4 mirrorVP;") and code.contains(SEA_AT) and code.contains(SEA_OVER_AT):
		out = out.replace(SEA_AT, SEA_CALL + SEA_AT).replace(SEA_OVER_AT, SEA_OVER + SEA_OVER_AT)
	else:
		return code
	return out.replace(THREE_INCLUDE, THREE_INCLUDE + INCLUDE)


## Live values from the studio (Tune). teal is the studio's sRGB colour.
static func set_values(strength: float, size: float, speed: float, teal: Color, clear: float) -> void:
	var l := teal.srgb_to_linear()
	RenderingServer.global_shader_parameter_set(&"water_look", Vector4(strength, size, speed, clear))
	RenderingServer.global_shader_parameter_set(&"water_teal", Vector3(l.r, l.g, l.b))
