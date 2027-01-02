// three.js r187 lighting, shadow and fog, translated line by line from the
// compiled programs the original game runs (tools/ref/bake.cjs → programs/).
// three.js is MIT licensed (c) 2010-2026 three.js authors.
//
// Order, as in meshlambert.glsl: diffuse × vertex colour → direct light with
// PCF shadow → hemisphere + PMREM irradiance → emissive → (patches on
// outgoingLight) → sRGB encode → fog mixed in sRGB with an sRGB fog colour.
// Materials are `unshaded`; three_finish() returns the linear value whose sRGB
// encoding Godot writes is the colour three would have written.

global uniform vec3 three_hemi_sky;      // linear rgb × intensity
global uniform vec3 three_hemi_ground;   // linear rgb × intensity
global uniform vec3 three_sun_color;     // linear rgb × intensity
global uniform vec3 three_hero_pos;      // tour-bond: 문길 chest, for thinning leaves in front of the camera
global uniform float three_canopy_fade;  // tour-bond: 0 = original picture, 1 = hide trees between camera and 문길
global uniform vec4 three_crown0;  // grove.js clearCrowns: hidden tree x, z, radius, base y (radius 0 = unused)
global uniform vec4 three_crown1;  // grove.js clearCrowns: hidden tree x, z, radius, base y (radius 0 = unused)
global uniform vec4 three_crown2;  // grove.js clearCrowns: hidden tree x, z, radius, base y (radius 0 = unused)
global uniform vec4 three_crown3;  // grove.js clearCrowns: hidden tree x, z, radius, base y (radius 0 = unused)
global uniform vec3 three_sun_dir;       // world space, towards the light
global uniform vec3 three_fog_color;     // the fog colour as three uploads it (output/sRGB space)
global uniform vec2 three_fog_range;     // near, far
global uniform float three_fog_density;  // FogExp2 (prologue ruins)
global uniform vec3 three_point_pos;     // one PointLight, world space (prologue fire)
global uniform vec3 three_point_color;   // linear rgb × intensity
global uniform vec2 three_point_params;  // distance, decay
global uniform sampler2D three_env_atlas : filter_linear, repeat_disable;
global uniform vec4 three_env_info;      // face size at level 0, levels, envMapIntensity, ENVMAP_MAX_LOD
global uniform sampler2D three_shadow_map : filter_nearest, repeat_disable;
global uniform mat4 three_shadow_matrix; // world → [0,1]³ shadow coordinates
global uniform vec4 three_shadow_params; // map size, bias, radius, intensity
global uniform float three_shadow_normal_bias;
global uniform float three_time;
global uniform vec4 three_lamp;        // systems/taste: a soft local light (xyz world, w reach in m; 0 = off)
global uniform vec3 three_lamp_color;  // linear rgb × intensity

const float THREE_PI = 3.141592653589793;
const float THREE_PI2 = 6.283185307179586;
const float THREE_COMPAT_FAR = -0.999999;
const uint THREE_SHADOW_LAYER = 524288u; // layer 20: the shadow camera only sees this

vec3 three_srgb_encode(vec3 c) {
	return mix(pow(c, vec3(0.41666)) * 1.055 - vec3(0.055), c * 12.92, vec3(lessThanEqual(c, vec3(0.0031308))));
}
vec3 three_srgb_decode(vec3 c) {
	return mix(pow(c * 0.9478672986 + vec3(0.0521327014), vec3(2.4)), c * 0.0773993808, vec3(lessThanEqual(c, vec3(0.04045))));
}

// --- shadow (SHADOWMAP_TYPE_PCF, r187: 5 Vogel taps of a hardware 2×2 compare)
vec4 three_pack_depth(float v) {
	// Written through three_output(), so each byte lands in the target as is.
	vec4 r = vec4(fract(v * vec3(1.0, 255.0, 65025.0)), 1.0);
	r.xy -= r.yz / 255.0;
	return r;
}
float three_unpack_depth(vec4 c) {
	vec3 b = floor(c.rgb * 255.0 + 0.5) / 255.0;
	return dot(b, vec3(1.0, 1.0 / 255.0, 1.0 / 65025.0));
}
float three_shadow_tap(vec2 uv, float z) {
	// Emulates sampler2DShadow with LINEAR filtering (bilinear of 4 compares).
	float size = three_shadow_params.x;
	vec2 p = uv * size - 0.5;
	vec2 f = fract(p);
	vec2 base = (floor(p) + 0.5) / size;
	float t = 1.0 / size;
	float a = step(z, three_unpack_depth(texture(three_shadow_map, base)));
	float b = step(z, three_unpack_depth(texture(three_shadow_map, base + vec2(t, 0.0))));
	float c = step(z, three_unpack_depth(texture(three_shadow_map, base + vec2(0.0, t))));
	float d = step(z, three_unpack_depth(texture(three_shadow_map, base + vec2(t, t))));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float three_ign(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}
vec2 three_vogel(int i, int n, float phi) {
	float r = sqrt((float(i) + 0.5) / float(n));
	float th = float(i) * 2.399963229728653 + phi;
	return vec2(cos(th), sin(th)) * r;
}
float three_shadow(vec3 world_pos, vec3 world_normal, vec2 frag) {
	vec4 sc = three_shadow_matrix * vec4(world_pos + world_normal * three_shadow_normal_bias, 1.0);
	sc.xyz /= sc.w;
	sc.z += three_shadow_params.y;
	if (sc.x < 0.0 || sc.x > 1.0 || sc.y < 0.0 || sc.y > 1.0 || sc.z > 1.0) return 1.0;
	vec2 radius = three_shadow_params.z / vec2(three_shadow_params.x);
	float phi = three_ign(frag) * THREE_PI2;
	float s = 0.0;
	for (int i = 0; i < 5; i++) s += three_shadow_tap(sc.xy + three_vogel(i, 5, phi) * radius, sc.z);
	return mix(1.0, s * 0.2, three_shadow_params.w);
}

// --- PMREM environment, stored as a face atlas (tools/ref/bake.cjs env.bin)
vec3 three_env_level(vec3 d, float level) {
	float size0 = three_env_info.x;
	vec3 a = abs(d);
	float face; float sc; float tc; float ma;
	if (a.x >= a.y && a.x >= a.z) { ma = a.x; face = d.x > 0.0 ? 0.0 : 1.0; sc = d.x > 0.0 ? -d.z : d.z; tc = -d.y; }
	else if (a.y >= a.z) { ma = a.y; face = d.y > 0.0 ? 2.0 : 3.0; sc = d.x; tc = d.y > 0.0 ? d.z : -d.z; }
	else { ma = a.z; face = d.z > 0.0 ? 4.0 : 5.0; sc = d.z > 0.0 ? d.x : -d.x; tc = -d.y; }
	vec2 st = (vec2(sc, tc) / ma + 1.0) * 0.5;
	float size = size0 / exp2(level);
	float yoff = 0.0;
	for (float l = 0.0; l < level; l += 1.0) yoff += size0 / exp2(l);
	vec2 texel = clamp(st * size, vec2(0.5), vec2(size - 0.5));
	vec2 atlas = vec2(size0 * 6.0, size0 * 2.0);
	return texture(three_env_atlas, (vec2(face * size, yoff) + texel) / atlas).rgb;
}
vec3 three_env(vec3 world_dir, float lod) {
	float l0 = floor(lod);
	float l1 = min(l0 + 1.0, three_env_info.y - 1.0);
	return mix(three_env_level(world_dir, l0), three_env_level(world_dir, l1), lod - l0);
}

// --- Lambert (RE_Direct_Lambert + RE_IndirectDiffuse_Lambert)
// n_view: normalised view-space normal (already flipped for back faces).
vec3 three_lambert(vec3 albedo, vec3 emissive, vec3 n_view, vec3 world_pos, mat4 inv_view, vec2 frag, bool receive_shadow, bool use_env) {
	vec3 n_world = normalize((inv_view * vec4(n_view, 0.0)).xyz);
	float shadow = receive_shadow ? three_shadow(world_pos, n_world, frag) : 1.0;
	vec3 direct = max(dot(n_world, three_sun_dir), 0.0) * three_sun_color * shadow;
	if (three_lamp.w > 0.0) {  // systems/taste: the bowl's light (his hands and the bowl while he looks into it)
		vec3 to_lamp = three_lamp.xyz - world_pos;
		float dist = length(to_lamp);
		float fall = 1.0 - smoothstep(0.0, three_lamp.w, dist);
		direct += three_lamp_color * (0.35 + 0.65 * max(dot(n_world, to_lamp / max(dist, 1e-4)), 0.0)) * fall * fall;
	}
	vec3 irradiance = mix(three_hemi_ground, three_hemi_sky, 0.5 * n_world.y + 0.5);
	if (use_env) irradiance += THREE_PI * three_env(n_world, three_env_info.w) * three_env_info.z;
	return (direct + irradiance) * albedo / THREE_PI + emissive;
}

// sRGB encode, fog in output space, then back to the linear value Godot re-encodes.
vec3 three_finish(vec3 outgoing, float view_depth, bool use_fog) {
	vec3 c = three_srgb_encode(max(outgoing, vec3(0.0)));
	if (use_fog) c = mix(c, three_fog_color, smoothstep(three_fog_range.x, three_fog_range.y, view_depth));
	return three_srgb_decode(c);
}

// contour.js brush: soft inner contour on outgoingLight (strength .88).
vec3 three_contour(vec3 outgoing, vec3 diffuse, vec3 n_view, vec3 view_pos) {
	float facing = abs(dot(n_view, normalize(view_pos)));
	float bend = length(fwidth(n_view));
	float width_ink = clamp(1.85 * bend, 0.003, 0.115);
	float edge_ink = 1.0 - smoothstep(0.12 * width_ink, width_ink, facing * facing);
	edge_ink *= smoothstep(0.0005, 0.004, bend) * (1.0 - smoothstep(0.23, 0.68, bend));
	float near_ink = 1.0 - smoothstep(3.0, 14.0, -view_pos.z);
	vec3 honey = outgoing * vec3(1.035, 1.012, 0.975) + diffuse * 0.028;
	vec3 sepia = outgoing * vec3(0.22, 0.135, 0.10) + vec3(0.014, 0.006, 0.003);
	return mix(outgoing, mix(honey, sepia, edge_ink * 0.88), near_ink);
}

// contour.js dressHero: rim warmth before the brush (hero only).
vec3 three_dress_hero(vec3 outgoing, vec3 n_view, vec3 view_pos, mat4 view) {
	float rim = 1.0 - max(0.0, dot(n_view, normalize(-view_pos)));
	vec3 sun_view = normalize((view * vec4(three_sun_dir, 0.0)).xyz);
	float key = max(0.0, dot(n_view, sun_view));
	outgoing *= 0.97 + 0.09 * smoothstep(0.25, 0.72, key);
	outgoing += vec3(1.0, 0.81, 0.53) * (0.021 + 0.061 * key) * pow(rim, 3.0);
	return outgoing;
}

// --- glue for the generated shaders (tools/ref/to-godot.cjs)
// three's gl_Position.z = gl_Position.w ("on the far plane") in Godot's depth
// convention: reversed Z on Forward+/Mobile, OpenGL's -1..1 on Compatibility.
float three_far_z(float w) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return THREE_COMPAT_FAR * w;
#else
	return 0.0;
#endif
}
bool three_is_shadow_pass(uint layers) {
	return (layers & THREE_SHADOW_LAYER) != 0u && (layers & 1u) == 0u;
}
// three wrote sRGB (linearToOutputTexel + fog). Forward+/Mobile encode linear
// on output, so hand them linear; Compatibility (web) writes the value as is.
vec3 three_output(vec3 srgb) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return clamp(srgb, vec3(0.0), vec3(1.0));
#else
	return three_srgb_decode(clamp(srgb, vec3(0.0), vec3(1.0)));
#endif
}
vec3 three_shadow_depth(vec3 world_pos) {
	vec4 sc = three_shadow_matrix * vec4(world_pos, 1.0);
	return three_output(three_pack_depth(sc.z / sc.w).rgb);
}
vec4 three_env_lod(vec3 dir, float lod) {
	return vec4(three_env(dir, clamp(lod, 0.0, three_env_info.y - 1.0)), 1.0);
}
vec4 three_env_lod0(vec3 dir) {
	return three_env_lod(dir, 0.0);
}
