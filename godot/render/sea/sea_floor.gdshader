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
	vec3 sand = mix(vec3(0.5, 0.41, 0.26), vec3(0.8, 0.69, 0.47), 0.5 + 0.42 * r);
	float patch = sin(p.x * 0.23 + sin(p.y * 0.31) * 2.0) * cos(p.y * 0.19 - p.x * 0.05);
	sand = mix(sand, vec3(0.42, 0.46, 0.28), smoothstep(0.55, 0.9, patch) * 0.5);  // algae film
	vec2 cellp = floor(p * 3.0);  // broken shell bits and pebbles in the sand
	float bit = fract(sin(dot(cellp, vec2(41.3, 289.1))) * 43758.5453);
	vec2 at = fract(p * 3.0) - 0.5 - 0.3 * (vec2(bit, fract(bit * 7.3)) - 0.5);
	float shell = (1.0 - smoothstep(0.05, 0.09, length(at * vec2(1.0, 1.6)))) * step(0.78, bit);
	sand = mix(sand, mix(vec3(0.97, 0.9, 0.82), vec3(0.85, 0.55, 0.45), step(0.93, bit)), shell);
	float grit = fract(sin(dot(floor(p * 9.0), vec2(12.9898, 78.233))) * 43758.5453);
	sand *= 0.93 + 0.12 * grit;
	float caustic = sea_caustic(world, TIME);
	vec3 lit = sea_light(sand, n, world, TIME, caustic);
	vec3 own = sea_fog(three_srgb_encode(max(lit, vec3(0.0))), world, CAMERA_POSITION_WORLD);
	// sea.bedmatch: lit and fogged like the baked sand next to it (three_fog's ramp, the same
	// water colour), so the beach's outer edge does not end in a bright cut.
	float vd = length(world - CAMERA_POSITION_WORLD);
	vec3 dim = three_srgb_encode(sand * (0.42 + 0.08 * min(caustic, 1.5) * sea_look.x) * (1.0 - 0.55 * sea_look.w));
	vec3 baked = mix(dim, three_fog_color, smoothstep(three_fog_range.x, three_fog_range.y, vd));
	ALBEDO = three_output(mix(own, baked, sea_edge.y));
}
