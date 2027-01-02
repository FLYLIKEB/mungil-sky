// Toon shading and ink line, spliced into the baked three programs by Toon
// (render/toon/toon.gd) before the first frame. Values are globals only, so the
// studio moves them live without a recompile. toon.x = 0 and toon_line.x = 0
// give back exactly the current picture.
global uniform vec4 toon;         // strength (0 = now, 1 = full toon), steps, edge softness 0..1, share on the world (scenery)
global uniform vec4 toon_shade;   // rgb: shade colour (linear multiplier of the unlit side), a: rim light
global uniform vec4 toon_line;    // width (0 = off), far (m: thins out and fades by here), unused, unused
global uniform vec3 toon_ink;     // line colour (linear)
global uniform vec4 toon_face;    // x: how much toon shade a face keeps (0 = flat bright), yzw: warm shade on skin (multiplier)
global uniform vec4 toon_rim;     // rim light: strength, width (share of the grazing range), sharpness 0..1, glow (soft halo)
global uniform vec4 toon_rim_tint; // rgb: colour multiplier on the sun and sky light (linear), a: share on the scenery
global uniform vec4 toon_calm_cap;    // x: how coloured the ambient (shade) light may be, y: the same on white, zw unused (Tune toon.calm*)
global uniform vec3 toon_calm_tint; // the light the cap pulls towards: a clear sky blue (linear, brightness 1)

// TOON_K (defined per program by Toon): how much toon this material takes.
#ifndef TOON_K
#define TOON_K (toon.x * toon.w)
#endif
// TOON_RIM_K: 1 on people and animals (set by Toon), the scenery share elsewhere.
#ifndef TOON_RIM_K
#define TOON_RIM_K (toon_rim_tint.a)
#endif

// Skin (warm, light, moderately saturated albedo: faces, hands): 1. Fur, cloth and wood: 0.
float toon_skin(vec3 albedo) {
	float r = max(albedo.r, 1e-3);
	float g = albedo.g / r;
	float b = albedo.b / r;
	return smoothstep(0.3, 0.45, albedo.r) * smoothstep(0.3, 0.42, g) * (1.0 - smoothstep(0.85, 0.95, g))
		* smoothstep(0.18, 0.28, b) * (1.0 - smoothstep(0.8, 0.92, b));
}

// A face stays almost flat and bright (2D anime): only a little of the toon cut.
float toon_k(float k, vec3 albedo) {
	return k * mix(1.0, toon_face.x, toon_skin(albedo));
}

// N·L cut into `steps` bands with soft edges.
float toon_nl(float nl, float k) {
	float x = clamp(nl, 0.0, 1.0);
	if (k <= 0.0)
		return x;
	float n = max(toon.y, 1.0);
	float s = x * n;
	float band = floor(s);
	float soft = clamp(toon.z, 0.0, 1.0) * 0.5 + 0.02;
	float cel = (band + smoothstep(0.5 - soft, 0.5 + soft, s - band)) / n;
	return mix(x, cel, clamp(k, 0.0, 1.0));
}

// night-gfx 07/08: how far a light may stray from a clear sky light, brightness kept.
// The studio's ambient sky (e.g. a deep blue) multiplies the hour's sky light per channel; on its own
// that turns green grass teal and a white beard green-blue. Past the cap (toon.calm, 1 = off) the light
// is pulled towards toon.calm_tint (a clear pale blue: shade reads fresh green and light blue, not the
// grey-brown a grey pull gave in 07). White surfaces take less (toon.calm_white) and a greyer pull.
#define TOON_CALM (toon_calm_cap.x)
#define TOON_CALM_WHITE (toon_calm_cap.y)
vec3 toon_calm_to(vec3 c, float s_max, vec3 to) {
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	if (hi <= 1e-5 || 1.0 - lo / hi <= s_max)
		return c;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	// mix(grey, c, u) with lo'/hi' = 1 - s_max exactly; the grey end is the tint at the same brightness
	float u = s_max * l / max((1.0 - s_max) * hi - lo + s_max * l, 1e-5);
	return mix(to * l, c, clamp(u, 0.0, 1.0));
}
vec3 toon_calm(vec3 c, float s_max) {
	return s_max >= 1.0 ? c : toon_calm_to(c, s_max, toon_calm_tint);
}

// White-ish albedo (beards, white clothes, paper): 1. Its light colour shows most, so it takes least.
float toon_white(vec3 albedo) {
	float hi = max(albedo.r, max(albedo.g, albedo.b));
	float lo = min(albedo.r, min(albedo.g, albedo.b));
	return smoothstep(0.45, 0.65, lo) * (1.0 - smoothstep(0.12, 0.25, 1.0 - lo / max(hi, 1e-3)));
}

// The ambient part of the light, with its colour capped (the surface's own colour untouched).
vec3 toon_calm_indirect(vec3 indirect, vec3 albedo) {
	vec3 a = max(albedo, vec3(0.02));
	float w = toon_white(albedo);
	if (mix(TOON_CALM, TOON_CALM_WHITE, w) >= 1.0)
		return indirect;
	return toon_calm_to(indirect / a, mix(TOON_CALM, TOON_CALM_WHITE, w), mix(toon_calm_tint, vec3(1.0), 0.6 * w)) * a;
}

// Rim light: a thin bright line just inside the silhouette (Fresnel that rises
// steeply at the edge), brighter on the sun and sky sides and when backlit, so
// people and animals stand off the background even in shade; a soft halo around
// it feeds the glow pass. Its colour follows the sunlight and the sky light.
// `view` = mat3(VIEW_MATRIX): the sun and "up" in view space.
vec3 toon_rim_light(vec3 n_view, vec3 to_camera, mat3 view, float on) {
	float s = toon_rim.x * on;
	if (s <= 0.0)
		return vec3(0.0);
	vec3 n = normalize(n_view);
	vec3 v = normalize(to_camera);
	float f = 1.0 - clamp(abs(dot(n, v)), 0.0, 1.0);
	float w = clamp(toon_rim.y, 0.02, 0.9);
	float aa = max(fwidth(f), 1e-3);  // about one pixel of the Fresnel ramp
	float soft = mix(0.6 * w, aa, clamp(toon_rim.z, 0.0, 1.0));
	float line = smoothstep(1.0 - w - soft, 1.0 - w + soft, f);
	float halo = toon_rim.w * 0.3 * smoothstep(1.0 - 3.0 * w, 1.0, f);
	vec3 sun_v = normalize(view * normalize(three_sun_dir));
	vec3 up_v = normalize(view * vec3(0.0, 1.0, 0.0));
	float sun_side = max(dot(n, sun_v), 0.0);
	float sky_side = max(dot(n, up_v), 0.0);
	float back = max(dot(-sun_v, v), 0.0);  // the sun behind what we look at
	float side = 0.15 + 1.1 * sun_side + 0.25 * sky_side + 0.8 * back * back;  // mostly the edge facing the sun
	float ls = dot(three_sun_color, vec3(0.2126, 0.7152, 0.0722));
	float lk = dot(three_hemi_sky, vec3(0.2126, 0.7152, 0.0722));
	vec3 sun_c = three_sun_color / max(ls, 1e-3);
	vec3 sky_c = toon_calm(three_hemi_sky, TOON_CALM) / max(lk, 1e-3);
	vec3 col = mix(vec3(1.0), mix(sky_c, sun_c, clamp(0.35 + 0.65 * sun_side + 0.4 * back, 0.0, 1.0)), 0.55) * toon_rim_tint.rgb;  // light itself: half white, half the sun and sky colour
	float level = 0.35 + 0.65 * clamp((ls + 0.5 * lk) / 2.0, 0.0, 1.0);  // softer at night, never gone
	return col * s * (line + halo) * side * level * 0.9;
}

// Shade colour on the unlit side, and the rim light.
vec3 toon_light(vec3 direct, vec3 indirect, vec3 emissive, vec3 albedo, vec3 n_view, vec3 to_camera, float k, mat3 view) {
	vec3 rim = toon_rim_light(n_view, to_camera, view, TOON_RIM_K);
	indirect = toon_calm_indirect(indirect, albedo);
	if (k <= 0.0)
		return direct + indirect + emissive + rim;
	float kk = clamp(k, 0.0, 1.0);
	float d = dot(direct, vec3(0.299, 0.587, 0.114));
	float lit = d / max(d + dot(indirect, vec3(0.299, 0.587, 0.114)), 1e-4);
	float skin = toon_skin(albedo);
	// On skin the shade is warm and only where the light really does not reach (under the chin, the hair).
	vec3 tint = mix(toon_shade.rgb, toon_face.yzw, skin);
	float dark = 1.0 - smoothstep(mix(0.15, 0.02, skin), mix(0.65, 0.2, skin), lit);
	vec3 shade = mix(vec3(1.0), tint, kk * dark);
	return direct + indirect * shade + emissive + rim;
}

// Ink line in the material's own pass (contour.js's brush: view-normal bend → width,
// facing → ink), so it works on the web renderer too. Far away it thins and fades.
vec3 toon_ink_line(vec3 light, vec3 n_view, vec3 to_camera, float on) {
	if (toon_line.x <= 0.0 || on <= 0.0)
		return light;
	vec3 n = normalize(n_view);
	float facing = abs(dot(n, normalize(to_camera)));
	float bend = length(fwidth(n));
	float far = max(toon_line.y, 1.0);
	float dist = length(to_camera);
	float width = clamp(1.85 * toon_line.x * bend * (1.0 - 0.6 * smoothstep(0.0, far, dist)), 0.003, 0.2);
	float edge = 1.0 - smoothstep(0.12 * width, width, facing * facing);
	edge *= smoothstep(0.0005, 0.004, bend) * (1.0 - smoothstep(0.23, 0.68, bend));
	edge *= 1.0 - smoothstep(0.5 * far, far, dist);
	return mix(light, toon_ink, clamp(edge, 0.0, 1.0) * 0.9);
}
