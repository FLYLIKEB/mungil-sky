// sea-look: the open seabed around the camera (underwater.js sand, redrawn): sand ripples,
// darker patches, caustics. The plane follows the camera in 1 m steps (sea_look.gd).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#include "res://render/sea/sea.gdshaderinc"

varying vec3 world;

float ridge(vec2 p) {
	vec2 q = p + 0.6 * vec2(sin(p.y * 0.35), cos(p.x * 0.29));
	return sin(dot(q, vec2(0.93, 0.36)) * 5.2 + 0.8 * sin(q.y * 0.9));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world.y = sea_floor_y(world.xz);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float r = ridge(p);
	vec3 n = normalize(cross(dFdx(world + vec3(0.0, 0.05 * r, 0.0)), dFdy(world + vec3(0.0, 0.05 * r, 0.0))));  // ripple relief from screen derivatives
	n *= sign(n.y);
	vec3 sand = mix(vec3(0.36, 0.27, 0.15), vec3(0.64, 0.51, 0.31), 0.5 + 0.42 * r);
	float patch = sin(p.x * 0.23 + sin(p.y * 0.31) * 2.0) * cos(p.y * 0.19 - p.x * 0.05);
	sand = mix(sand, vec3(0.36, 0.38, 0.26), smoothstep(0.55, 0.9, patch) * 0.55);  // algae film
	float grit = fract(sin(dot(floor(p * 9.0), vec2(12.9898, 78.233))) * 43758.5453);
	sand *= 0.93 + 0.12 * grit;
	vec3 lit = sea_light(sand, n, world, TIME, sea_caustic(world, TIME));
	ALBEDO = three_output(sea_fog(three_srgb_encode(max(lit, vec3(0.0))), world, CAMERA_POSITION_WORLD));
}
