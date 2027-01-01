// Toon shading and ink line, spliced into the baked three programs by Toon
// (render/toon/toon.gd) before the first frame. Values are globals only, so the
// studio moves them live without a recompile. toon.x = 0 and toon_line.x = 0
// give back exactly the current picture.
global uniform vec4 toon;         // strength (0 = now, 1 = full toon), steps, edge softness 0..1, share on the world (scenery)
global uniform vec4 toon_shade;   // rgb: shade colour (linear multiplier of the unlit side), a: rim light
global uniform vec4 toon_line;    // width (0 = off), far (m: thins out and fades by here), unused, unused
global uniform vec3 toon_ink;     // line colour (linear)
global uniform vec4 toon_face;    // x: how much toon shade a face keeps (0 = flat bright), yzw: warm shade on skin (multiplier)

// TOON_K (defined per program by Toon): how much toon this material takes.
#ifndef TOON_K
#define TOON_K (toon.x * toon.w)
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

// Shade colour on the unlit side and a soft rim of light at the silhouette.
vec3 toon_light(vec3 direct, vec3 indirect, vec3 emissive, vec3 albedo, vec3 n_view, vec3 to_camera, float k) {
	if (k <= 0.0)
		return direct + indirect + emissive;
	float kk = clamp(k, 0.0, 1.0);
	float d = dot(direct, vec3(0.299, 0.587, 0.114));
	float lit = d / max(d + dot(indirect, vec3(0.299, 0.587, 0.114)), 1e-4);
	float skin = toon_skin(albedo);
	// On skin the shade is warm and only where the light really does not reach (under the chin, the hair).
	vec3 tint = mix(toon_shade.rgb, toon_face.yzw, skin);
	float dark = 1.0 - smoothstep(mix(0.15, 0.02, skin), mix(0.65, 0.2, skin), lit);
	vec3 shade = mix(vec3(1.0), tint, kk * dark);
	float rim = pow(1.0 - clamp(abs(dot(normalize(n_view), normalize(to_camera))), 0.0, 1.0), 3.0);
	vec3 rim_light = toon_shade.a * kk * rim * (0.35 + 0.65 * lit) * (direct + indirect) * 0.9;
	return direct + indirect * shade + emissive + rim_light;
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
