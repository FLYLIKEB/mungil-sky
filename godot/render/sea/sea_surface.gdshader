// sea-look: the water surface seen from below: a bright window where the sky shows through
// (Snell's window, about 48° around straight up), the mirror of the deep outside it,
// and moving ripple lines.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#include "res://render/sea/sea.gdshaderinc"

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 d = normalize(world - eye);
	vec2 q = world.xz * 1.6;
	q += 0.43 * vec2(sin(q.y * 1.7 - TIME), cos(q.x * 1.25 + TIME * 0.7));
	float waves = abs(cos(q.x * 2.1 + q.y + TIME * 0.77) + sin(q.y * 2.9 + TIME * 0.78));
	float w2 = abs(sin(q.x * 3.3 - q.y * 1.4 + TIME * 1.1) + cos(q.y * 3.7 + q.x * 0.6 - TIME * 0.9));
	float lines = (1.0 - smoothstep(0.05, 0.45, waves)) * 0.6 + (1.0 - smoothstep(0.05, 0.4, w2)) * 0.3;
	float window = smoothstep(0.5, 0.8, d.y);  // cos 48.6° ≈ 0.66
	vec3 sky = mix(sea_shallow * 1.6, vec3(0.86, 0.96, 0.92), 0.55);
	vec3 sun = normalize(vec3(three_sun_dir.x * 0.45, 1.0, three_sun_dir.z * 0.45));
	sky += vec3(1.0, 0.95, 0.7) * pow(max(dot(d, sun), 0.0), 24.0) * 0.8;
	vec3 mirror = mix(sea_deep, sea_shallow, 0.66) * (0.96 + 0.2 * smoothstep(0.0, 0.5, d.y));
	vec3 c = mix(mirror, sky, window) + vec3(0.45, 0.55, 0.42) * lines * (0.1 + 0.35 * window);
	float dist = length(world - eye);
	c = mix(c, sea_backdrop(d), smoothstep(0.3 * sea_look.z, 1.2 * sea_look.z, dist));
	ALBEDO = three_output(c * (1.0 - 0.6 * sea_look.w));
}
