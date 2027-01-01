// 木漏れ日 (komorebi): sunlight through the leaves, spliced into the baked
// three programs by Komorebi (render/komorebi/komorebi.gd) before the first
// frame. Values are globals only, so the studio moves them live without a
// recompile. komorebi.x = 0 and komorebi.w = 0 leave every pixel as it was.
global uniform vec4 komorebi;        // strength (1 = recommended, 2 = strong), spot size (m), softness 0..1, leaf glow
global uniform vec4 komorebi_base;   // baked leafSlope xy (sunlight.js), crown height above the ground (m), unused
global uniform sampler2D komorebi_canopy : filter_linear, repeat_disable;  // sunlight.js leafCanopy: crowns on the y = 30 plane

float komorebi_hash(vec2 c) {
	return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

// Under tree crowns: x = how much crown is overhead, y = round pools of sun: small
// pinhole images of the sun, stretched along its azimuth by 1 / sin(elevation),
// drifting slowly as the leaves move. House and rock shadows stay whole (the
// canopy map is zero there).
vec2 komorebi_spots(vec3 w, float t) {
	if (komorebi.x <= 0.0)
		return vec2(0.0);
	vec3 sun = normalize(three_sun_dir);
	vec2 slope = sun.xz / max(0.32, sun.y);
	// sunlight.js projects crowns with the baked sun; a moved sun shifts them by crown height × slope change.
	vec2 m = w.xz - (w.y - 30.0) * komorebi_base.xy + komorebi_base.z * (slope - komorebi_base.xy);
	vec2 uv = (m + vec2(128.0, 198.0)) / 256.0;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0))))
		return vec2(0.0);
	float cover = texture(komorebi_canopy, uv).r;
	if (cover < 0.02)
		return vec2(0.0);
	// Spot plane: across the sun ray, squeezed along the azimuth so pools lengthen as the sun drops.
	vec2 q = w.xz - w.y * slope;
	float len = length(slope);
	vec2 along = len > 1e-3 ? slope / len : vec2(1.0, 0.0);
	float lift = clamp(sun.y, 0.25, 1.0);
	vec2 p = vec2(dot(q, along) * lift, dot(q, vec2(-along.y, along.x)));
	p += 0.11 * vec2(sin(t * 0.55 + p.y * 0.7), cos(t * 0.43 + p.x * 0.6));  // leaves swaying
	float size = max(komorebi.y, 0.05);
	vec2 g = p / (1.5 * size);  // one gap per cell; a pool is about `size` across
	vec2 cell = floor(g);
	float soft = clamp(komorebi.z, 0.0, 1.0);
	float spot = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			float h = komorebi_hash(c);
			if (h < 0.5 - 0.2 * clamp(komorebi.x - 1.0, 0.0, 1.0))
				continue;  // not every gap lets the sun through; strength 2 opens more
			vec2 o = vec2(komorebi_hash(c + 17.3), komorebi_hash(c + 41.9));
			o = 0.5 + 0.32 * sin(6.2831 * o + t * (0.35 + 0.3 * h));  // each gap wanders a little
			float r = 0.17 + 0.13 * h;
			float d = length(g - c - o);
			spot = max(spot, (1.0 - smoothstep(r * (1.0 - 0.9 * soft), r * (1.0 + 0.6 * soft), d)) * (0.65 + 0.35 * sin(t * (0.8 + h) + h * 30.0)));
		}
	}
	return vec2(smoothstep(0.02, 0.5, cover) * clamp(0.75 * komorebi.x, 0.0, 1.0), spot);
}

// A pool opens the shadow map's crown shadow...
float komorebi_open(vec2 ks, float shadow) {
	return mix(shadow, 1.0, ks.x * ks.y);
}

// ...and the crown blocks the sun the shadow map missed (thin crowns, meshes without shadows).
float komorebi_block(vec2 ks) {
	return komorebi_base.w > 0.5 ? ks.y : 1.0 - ks.x * (1.0 - ks.y);  // base.w: debug, pools only
}

// Crown and bush edges lit from behind, brightest when looking towards the sun.
vec3 komorebi_glow(vec3 n_view, vec3 to_camera, vec3 sun_view, vec3 sun_color, vec3 albedo) {
	if (komorebi.w <= 0.0)
		return vec3(0.0);
	vec3 v = normalize(to_camera);
	float rim = pow(1.0 - abs(dot(n_view, v)), 2.0);
	float behind = max(0.0, dot(-sun_view, v));  // looking towards the sun through the crown
	float edge = rim * (0.35 + 0.65 * behind * behind) + 0.35 * behind * behind * max(0.0, -dot(n_view, sun_view));
	return komorebi.w * edge * normalize(sun_color + 1e-4) * length(sun_color) * 0.3183 * vec3(1.0, 0.95, 0.55) * sqrt(max(albedo, vec3(0.0))) * 0.9;
}
