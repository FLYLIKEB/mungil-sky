// 안개산 다원: 굴뚝과 가마솥에서 오르는 김 (dawon_inn.gd). 한 장의 엇갈린 판, UV.y 0 아래 → 1 위.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;

uniform vec3 tint : source_color = vec3(0.95, 0.94, 0.92);
uniform float strength = 0.42;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	vec2 q = vec2(UV.x * 2.0, UV.y * 1.5 - TIME * 0.35);
	float n = noise(q * 2.2) * 0.6 + noise(q * 5.0 + 3.1) * 0.4;
	float side = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);
	float up = smoothstep(0.0, 0.15, UV.y) * (1.0 - smoothstep(0.35, 1.0, UV.y));
	ALBEDO = tint;
	ALPHA = clamp(strength * side * up * smoothstep(0.25, 0.75, n), 0.0, 1.0);
}
