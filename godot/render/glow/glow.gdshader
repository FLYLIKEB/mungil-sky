// Soft light over the finished picture (render/glow, one pass): bright places bleed
// softly, far land sinks into warm air towards the sun, edges against the sky glow
// when looking into the light, and the whole picture gets a little gentler.
// Drawn first in the transparent pass, so it sees the opaque world. Globals only:
// the studio moves them live. Glow.gd hides the pass when every value is 0.
shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, skip_vertex_transform, shadows_disabled;
#include "res://render/three/three.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
global uniform vec4 glow;        // bleed strength, threshold (display brightness), size, gentle (soft contrast)
global uniform vec4 glow_haze;   // rgb haze colour (display), haze strength
global uniform vec2 glow_more;   // haze distance (m, half full), backlit edges
global uniform vec4 glow_vignette;  // rgb dark colour (display), strength
global uniform vec2 glow_vignette_shape;  // clear centre (0..1 of the way to a corner), edge softness

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

vec3 glow_display(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return three_srgb_encode(max(c, vec3(0.0)));
#endif
}

// View-space point of the depth at uv; w = 1 for the sky.
vec4 glow_view(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = inv_proj * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
	float sky = d >= 0.999999 ? 1.0 : 0.0;
#else
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	float sky = d <= 0.000001 ? 1.0 : 0.0;
#endif
	return vec4(v.xyz / v.w, sky);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = glow_display(texture(screen_tex, uv).rgb);
	float scale = VIEWPORT_SIZE.y / 844.0;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec4 p = glow_view(uv, INV_PROJECTION_MATRIX);
	float dist = p.w > 0.5 ? 1e6 : length(p.xyz);
	vec3 ray = normalize((INV_VIEW_MATRIX * vec4(normalize(p.xyz), 0.0)).xyz);
	vec3 sun = normalize(three_sun_dir);
	float day = smoothstep(-0.04, 0.12, sun.y);
	float toward = max(dot(ray, sun), 0.0);
	vec3 haze_col = glow_haze.rgb;

	// 1. Bleed: bright pixels around spread a little light (soft knee above the threshold).
	if (glow.x > 0.0) {
		vec3 sum = vec3(0.0);
		float r = max(glow.z, 0.05) * 18.0 * scale;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 2.399963 + 0.7;
			float k = sqrt((float(i) + 0.5) / 8.0);
			vec3 s = glow_display(texture(screen_tex, uv + vec2(cos(a), sin(a)) * r * k * px).rgb);
			float y = dot(s, vec3(0.2126, 0.7152, 0.0722));
			sum += s * smoothstep(glow.y, glow.y + 0.22, y) * (1.2 - 0.6 * k);
		}
		c += sum / 8.0 * glow.x;
	}

	// 2. Warm air towards the sun: deeper with distance, strongest around the sun.
	if (glow_haze.a > 0.0) {
		float f = p.w > 0.5 ? 1.0 : 1.0 - exp(-0.693 * dist / max(glow_more.x, 1.0));
		float side = 0.06 + 0.94 * pow(toward, 2.0);  // light comes from the sun: the air glows on its side only
		float amount = clamp(glow_haze.a * f * side * mix(1.0, 0.6, p.w), 0.0, 0.8) * (0.35 + 0.65 * day);
		c = mix(c, haze_col * (0.85 + 0.3 * pow(toward, 8.0)), amount * 0.65);
		c += haze_col * glow_haze.a * pow(toward, 20.0) * 0.45 * day * mix(0.4, 1.0, f);  // the sun's bloom in the air
	}

	// 3. Backlit edges: a near surface whose neighbour is far behind (a silhouette), when
	// looking into the light: people, grass tips, crowns and roofs against the sky.
	if (glow_more.y > 0.0 && p.w < 0.5 && dist < 60.0) {
		float rr = 2.5 * scale;
		float behind = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 o = vec2(i == 0 ? rr : i == 1 ? -rr : 0.0, i == 2 ? rr : i == 3 ? -rr : 0.0) * px;
			vec4 q = glow_view(uv + o, INV_PROJECTION_MATRIX);
			float dq = q.w > 0.5 ? 1e6 : length(q.xyz);
			behind = max(behind, smoothstep(0.3, 2.5, dq - dist));
		}
		float light = glow_more.y * behind * (0.15 + 0.85 * toward * toward) * day * (1.0 - smoothstep(25.0, 60.0, dist));
		c += mix(vec3(1.0, 0.93, 0.78), haze_col, 0.5) * light * 0.55;
	}

	// 4. Gentle: a little less contrast, shadows lifted warm.
	if (glow.w > 0.0) {
		float y = dot(c, vec3(0.2126, 0.7152, 0.0722));
		c = vec3(0.5) + (c - vec3(0.5)) * (1.0 - 0.22 * glow.w);
		float lit_side = smoothstep(-0.2, 0.9, dot(ray, sun)) * day;
		c += glow.w * (1.0 - y) * mix(vec3(-0.015, -0.01, 0.0), haze_col * 0.09, lit_side);  // warm towards the sun, cooler away
	}
	// 5. Vignette: the 3D view darkens softly towards its edges (an ellipse of the screen's
	// own shape, portrait or landscape), into a dim colour rather than black. The UI is drawn
	// after the 3D view, so buttons and subtitles stay as they are.
	if (glow_vignette.a > 0.0) {
		float r = length((uv - 0.5) * 2.0) * 0.7071;  // 0 centre, 1 corner
		float v = smoothstep(glow_vignette_shape.x, glow_vignette_shape.x + max(glow_vignette_shape.y, 0.02), r);
		v *= mix(1.35, 0.35, smoothstep(-0.3, 0.8, dot(ray, sun)) * day);  // the light's side stays open
		c = mix(c, glow_vignette.rgb * (0.6 + 0.4 * c), clamp(glow_vignette.a * v, 0.0, 1.0));
	}
	ALBEDO = three_output(c);
}
