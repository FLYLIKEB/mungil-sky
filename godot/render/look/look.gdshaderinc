// Look "new" profile: functions spliced into the generated three shaders by
// LookLayer (render/look/look_layer.gd). Values come from core/look.gd.
global uniform vec4 look_cel;          // first edge, second edge, softness, mid band light
global uniform float look_cel_top;     // sunny band light
global uniform vec2 look_shadow_band;  // shadow-map value → banded
global uniform vec4 look_shade;        // rgb: indirect multiplier in shade (linear), a: amount
global uniform vec4 look_rim;          // rgb: rim colour (linear), a: amount
global uniform float look_ambient;     // indirect gain
global uniform vec3 look_grass_root;   // meadow.js blade tone, root
global uniform vec3 look_grass_tip;    // meadow.js blade tone, tip
global uniform vec4 look_grass_wave;   // amplitude, spatial scale, speed, sheen
global uniform vec2 look_dense_fade;   // extra tufts: full → gone (metres)

global uniform float look_grass_sat;   // blade tone saturation
global uniform vec3 look_paint;        // painted mottling: brightness, warm/cool, world scale
global uniform vec4 look_ink;          // Compatibility line: rgb ink multiplier, a: contour.js brush width
global uniform vec2 look_ink_level;    // Compatibility line strength: objects, characters and animals
global uniform vec2 look_ink_fade;     // Compatibility line: full → gone (metres)

// How much of the new light a material takes (LookLayer defines less for the hero).
#ifndef LOOK_MIX
#define LOOK_MIX 1.0
#endif

// Two soft steps with a middle tone instead of a smooth N·L ramp.
float look_cel_nl(float nl) {
	float s = look_cel.z;
	float cel = look_cel.w * smoothstep(look_cel.x - s, look_cel.x + s, nl)
		+ (look_cel_top - look_cel.w) * smoothstep(look_cel.y - s, look_cel.y + s, nl);
	return mix(clamp(nl, 0.0, 1.0), cel, LOOK_MIX);
}

// Linear remap of three's soft PCF value (0..1 keeps the original edge).
float look_shadow_step(float s) {
	return mix(s, clamp((s - look_shadow_band.x) / (look_shadow_band.y - look_shadow_band.x), 0.0, 1.0), LOOK_MIX);
}

// Recombine three's light terms: cool sky light in the shade, a clearer
// ambient, and a warm rim that fades out with the daylight.
// Soft, low-frequency patches in world space, like a brush loaded unevenly.
float look_mottle(vec3 w) {
	vec3 p = w * look_paint.z;
	return 0.6 * sin(p.x * 1.3 + sin(p.z * 0.9)) * sin(p.z * 1.1 + sin(p.y * 1.7) + p.x * 0.4)
		+ 0.4 * sin(p.x * 3.1 - p.y * 2.3 + sin(p.z * 2.7));
}

vec3 look_light(vec3 direct, vec3 indirect, vec3 emissive, vec3 albedo, vec3 n_view, vec3 to_camera, vec3 world) {
	float d = dot(direct, vec3(0.3333));
	float lit = clamp(d / max(d + dot(indirect, vec3(0.3333)), 1e-4) * 2.0, 0.0, 1.0);
	vec3 shade = mix(vec3(1.0), look_shade.rgb, look_shade.a * (1.0 - lit) * LOOK_MIX);
	vec3 c = direct + indirect * shade * mix(1.0, look_ambient, LOOK_MIX) + emissive;
	float rim = 1.0 - clamp(dot(n_view, normalize(to_camera)), 0.0, 1.0);
	float day = clamp(dot(three_hemi_sky, vec3(0.3333)) / 1.8, 0.0, 1.0);
	c += look_rim.rgb * look_rim.a * rim * rim * rim * (0.4 + 0.6 * albedo) * (0.3 + 0.7 * lit) * day * LOOK_MIX;
	float m = look_mottle(world) * LOOK_MIX;
	c *= 1.0 + look_paint.x * m;
	c *= vec3(1.0 + look_paint.y * m, 1.0, 1.0 - look_paint.y * m);
	return c;
}

// A long, slow wave rolling over the meadow on top of meadow.js's gusts.
float look_roll(vec2 field, float t) {
	return sin(dot(field, vec2(0.83, 0.56)) * look_grass_wave.y * 6.2831 - t * look_grass_wave.z * 6.2831);
}

// Compatibility (web, phone) line: the stencil the screen-space outline reads
// does not survive there, so inked materials draw contour.js's own brush in
// their opaque pass instead (view-normal bend → width, facing → ink).
vec3 look_ink_line(vec3 light, vec3 albedo, vec3 n_view, vec3 to_camera, float level) {
	float facing = abs(dot(n_view, normalize(to_camera)));
	float bend = length(fwidth(n_view));
	float width_ink = clamp(look_ink.a * bend, .003, .115);
	float edge_ink = 1. - smoothstep(.12 * width_ink, width_ink, facing * facing);
	edge_ink *= smoothstep(.0005, .004, bend) * (1. - smoothstep(.23, .68, bend));
	float near_ink = 1. - smoothstep(look_ink_fade.x, look_ink_fade.y, to_camera.z);
	vec3 sepia = light * look_ink.rgb + vec3(.014, .006, .003);
	return mix(light, sepia, edge_ink * level * near_ink);
}
