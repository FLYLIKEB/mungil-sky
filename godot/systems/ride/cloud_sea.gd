# New (ride-giant), no original: the 안개산 cloud sea the giant swims in (시안).
class_name CloudSea
extends Node3D
## Two soft layers of cloud around the 안개산 spur's far end, fading out before 솔재 and the other
## islands. Where the giant's body runs just under the top, the clouds part in a long furrow
## (trail uniform) and its edges brighten: the sign that something huge is coming.

const TOP := 50.0
const TRAIL := 24

var _mats: Array[ShaderMaterial] = []


func setup(centre: Vector3, radius := 260.0) -> void:
	var sh := Shader.new()
	sh.code = CODE
	for k in 2:
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter(&"centre", Vector2(centre.x, centre.z))
		m.set_shader_parameter(&"radius", radius)
		m.set_shader_parameter(&"layer", float(k))
		var plane := PlaneMesh.new()
		plane.size = Vector2(radius * 2.6, radius * 2.6)
		plane.subdivide_width = 40
		plane.subdivide_depth = 40
		var mi := MeshInstance3D.new()
		mi.name = "구름바다 %d" % k
		mi.mesh = plane
		mi.material_override = m
		mi.position = Vector3(centre.x, TOP - 3.2 * k, centre.z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 1
		mi.sorting_offset = 2.0 - k
		add_child(mi)
		_mats.append(m)


## The furrow: points along the giant's body (world) and how strongly each parts the clouds.
func part(spine: PackedVector3Array, width: float) -> void:
	var pts := PackedVector4Array()
	var n := spine.size()
	for i in TRAIL:
		var p := spine[int(float(i) / (TRAIL - 1) * (n - 1))]
		var near := 1.0 - smoothstep(4.0, 12.0, absf(p.y - (TOP - 2.0)))
		pts.append(Vector4(p.x, p.y, p.z, near))
	for m in _mats:
		m.set_shader_parameter(&"trail", pts)
		m.set_shader_parameter(&"width", width)


const CODE := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec2 centre;
uniform float radius = 260.0;
uniform float layer = 0.0;
uniform float width = 7.0;
uniform vec4 trail[24];
uniform vec3 lit : source_color = vec3(1.0, 0.99, 0.96);
uniform vec3 shade : source_color = vec3(0.82, 0.86, 0.90);
uniform vec2 spur_dir = vec2(-0.848, 0.530);
varying vec3 wp;

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float a = 0.5, s = 0.0; for (int k = 0; k < 4; k++) { s += a * n2(p); p = p * 2.03 + 7.1; a *= 0.5; } return s; }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * 0.015;
	vec2 q = wp.xz;
	float d = fbm(q * 0.018 + vec2(t, layer * 3.1)) * 0.65 + fbm(q * 0.06 - vec2(t * 1.6, 0.0)) * 0.35;
	float dens = smoothstep(0.28 + layer * 0.06, 0.62, d);
	// where: around the far spur, never over 솔재 or the southern islands
	float r = length(q - centre);
	float u = dot(q, spur_dir);
	float mask = (1.0 - smoothstep(radius * 0.7, radius, r)) * smoothstep(112.0, 140.0, u);  // only round the summit end: the 다원 shelf (u 70..104) stays clear
	// the furrow and its bright lips
	float cut = 1.0, lip = 0.0;
	for (int i = 0; i < 23; i++) {
		vec3 a = trail[i].xyz; vec3 b = trail[i + 1].xyz;
		vec2 ab = b.xz - a.xz;
		float h = clamp(dot(q - a.xz, ab) / max(dot(ab, ab), 1e-3), 0.0, 1.0);
		float dd = length(q - a.xz - ab * h);
		float s = mix(trail[i].w, trail[i + 1].w, h);
		cut = min(cut, mix(1.0, smoothstep(width * 0.45, width * 1.25, dd), s));
		lip = max(lip, s * (1.0 - smoothstep(width * 0.9, width * 2.2, abs(dd - width * 1.2))));
	}
	float shine = 0.5 + 0.5 * smoothstep(0.35, 0.8, fbm(q * 0.03 + vec2(2.0, t)));
	vec3 col = mix(shade, lit, clamp(shine * (1.0 - layer * 0.35) + lip * 0.4, 0.0, 1.0));
	float a = (0.55 + 0.4 * dens) * mask * cut * (1.0 - layer * 0.25);
	float scene = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 ndc = vec4(vec3(SCREEN_UV, scene) * 2.0 - 1.0, 1.0);
#else
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
#endif
	vec4 v = INV_PROJECTION_MATRIX * ndc;
	float behind = -v.z / v.w - (-VERTEX.z);
	a *= smoothstep(0.0, 5.0, behind);      // soft where the body and the slopes go in
	a *= smoothstep(3.0, 14.0, -VERTEX.z);   // thin right at the camera (diving under)
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 0.96);
}
"""
