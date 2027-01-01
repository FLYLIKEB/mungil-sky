// sea-look: the water every underwater part shares (render/sea/sea_look.gd sets the globals).
// Colours are in output (sRGB) space like three's fog; three_output() hands them to Godot.
#include "res://render/three/three.gdshaderinc"

global uniform vec3 sea_deep;     // water colour looking down / far below (sRGB)
global uniform vec3 sea_shallow;  // water colour just under the surface (sRGB)
global uniform vec4 sea_look;     // caustics, shafts, visibility (m), night 0..1
global uniform vec4 sea_more;     // sway, motes, surface y, unused
global uniform vec4 sea_edge;     // sea.cliff (the shelf's steep lip), sea.bedmatch (open seabed to the baked sand), unused, unused
global uniform vec4 toon;         // render/toon: strength, steps, softness, share on the world
global uniform vec4 toon_line;    // width (0 = off), far (m)
global uniform vec3 toon_ink;     // line colour (linear)

const float SEA_Y = -15.0;

// The open seabed (underwater.js floorY, raised to meet the beaches' outer edge).
float sea_floor_y(vec2 p) {
	return -20.3 + 0.38 * sin(0.52 * p.x + 0.21 * p.y) + 0.25 * cos(0.76 * p.y - 0.18 * p.x);
}

// Water seen along a ray: dark blue below, teal towards the surface, a glow where the sun comes in.
vec3 sea_backdrop(vec3 d) {
	float up = smoothstep(-0.7, 0.8, d.y);
	vec3 c = mix(sea_deep * 0.5, mix(sea_deep, sea_shallow, 0.45), smoothstep(0.0, 0.62, up));
	c = mix(c, sea_shallow * 1.3, smoothstep(0.62, 1.0, up));
	vec3 sun = normalize(vec3(three_sun_dir.x * 0.45, 1.0, three_sun_dir.z * 0.45));  // refracted: steeper under water
	c += vec3(0.55, 0.62, 0.45) * pow(max(dot(d, sun), 0.0), 6.0) * 0.55;
	return c * (1.0 - 0.6 * sea_look.w);
}

// Water between the eye and a point: red goes first, then everything sinks into the backdrop.
// The baked world gets the same ramp through three_fog (0 .. visibility, sea_look.gd).
vec3 sea_fog(vec3 srgb, vec3 world, vec3 eye) {
	vec3 ray = world - eye;
	float dist = length(ray);
	float vis = max(sea_look.z, 1.0);
	float deep = smoothstep(SEA_Y, -21.0, world.y);
	float absorb = 1.0 - exp(-max(dist - 2.5 + 2.0 * deep, 0.0) / (0.75 * vis));  // the first metres stay clear: coral keeps its colour
	vec3 water = normalize(mix(sea_deep, sea_shallow, 0.4) + 0.02) * 1.5;
	srgb *= mix(vec3(1.0), clamp(water, vec3(0.3), vec3(1.0)), 0.7 * absorb);
	float f = smoothstep(0.12 * vis, vis, dist);
	f *= f * (3.0 - 2.0 * f);
	return mix(srgb, sea_backdrop(ray / max(dist, 1e-3)), f);
}

// Sunlight focused by the moving surface: a lace of bright lines (two layers so it never repeats).
float sea_lace(vec2 q, float t) {
	q += 0.27 * vec2(sin(q.y * 2.1 + t), sin(q.x * 1.94 - t * 0.77));
	float band = abs(sin(q.x * 2.4 + t * 0.81) + cos(q.y * 2.7 - t * 0.52) + 0.47 * sin(dot(q, vec2(1.3, 1.1)) - t * 0.65));
	return 1.0 - smoothstep(0.02, 0.15, band);
}
float sea_caustic(vec3 world, float t) {  // two layers: the open seabed
	vec2 q = world.xz * 0.9 + world.y * vec2(0.38, 0.27);
	float a = sea_lace(q, t);
	float b = sea_lace(q * 1.37 + vec2(3.1, 1.7), t * 1.13 + 2.0);
	float depth = smoothstep(-23.0, -15.5, world.y);
	return (0.8 * a + 0.65 * b + 1.2 * a * b) * (0.45 + 0.55 * depth) * sea_look.x;
}
float sea_caustic_lite(vec3 world, float t) {  // one layer: small things and the beach overlay
	vec2 q = world.xz * 0.9 + world.y * vec2(0.38, 0.27);
	float depth = smoothstep(-23.0, -15.5, world.y);
	return 1.3 * sea_lace(q, t) * (0.45 + 0.55 * depth) * sea_look.x;
}

// Light under water: soft sun from above cut into the toon bands, a cool fill, caustics (given) on what faces up.
vec3 sea_light(vec3 albedo, vec3 n, vec3 world, float t, float caustic) {
	vec3 sun = normalize(vec3(three_sun_dir.x * 0.45, 1.0, three_sun_dir.z * 0.45));
	float nl = max(dot(n, sun), 0.0);
	float k = clamp(toon.x, 0.0, 1.0);
	float steps = max(toon.y, 1.0);
	float cel = floor(nl * steps + 0.5 + 0.0001) / steps;
	nl = mix(nl, mix(nl, cel, 0.85), k);
	float up = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 fill = mix(vec3(0.4, 0.52, 0.7), vec3(0.78, 0.88, 0.92), up);
	vec3 light = fill * 0.58 + vec3(1.0, 0.96, 0.84) * nl * 0.95;
	light += vec3(1.0, 0.97, 0.8) * caustic * smoothstep(-0.1, 0.8, n.y) * 1.5;
	return albedo * light * (1.0 - 0.55 * sea_look.w);
}
