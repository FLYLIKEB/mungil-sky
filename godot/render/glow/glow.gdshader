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
global uniform vec4 taste_air;  // systems/taste: colour lost (four grains), far veil, 회감 warmth, veil distance (m)
global uniform float taste_keep;  // night-gfx 08: 1 = near the fade takes colour, not light (brightness and contrast kept)
global uniform vec4 taste_clear;  // systems/taste: 맑음's dull colour, pale sky, clearing front (m), its progress (-1 = lost)
global uniform vec4 taste_warm_at;  // systems/taste: 회감's warmth, view-space centre (his body) and its spread radius (m; 0 = everywhere)
// render/glow/emitters.gd (data/emitters.json): the nearest lights, set every frame.
uniform vec4 emit_at[8];     // view-space centre (m), warm pool radius (m)
uniform vec4 emit_tint[8];   // display rgb x level (strength, hour, flicker), halo radius (m)
uniform vec4 emit_reach[8];  // bleed radius (m), bleed weight 0..1, pool weight (dark hours), body radius (m)
uniform int emit_n = 0;
uniform vec4 emit_set = vec4(0.0);  // only these bleed (0..1), pool, halo
uniform vec4 emit_sky = vec4(0.0);  // moon, stars (level, night only)
uniform vec3 emit_moon = vec3(0.0, 1.0, 0.0);  // world direction of the moon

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

	// 0. Lights of the world: where bleeding is allowed (mask), halo and warm pool.
	vec3 vdir = normalize(p.xyz);
	float mask = 0.0;
	vec3 halo = vec3(0.0);
	vec3 pool = vec3(0.0);
	float core = 0.0;  // on or right round a light: may stay bright
	float top0 = max(max(c.r, c.g), c.b);
	for (int i = 0; i < emit_n; i++) {
		vec3 e = emit_at[i].xyz;
		float t = dot(e, vdir);
		float perp = length(e - vdir * max(t, 0.0));
		// Is the light itself in view? One depth read where it sits on screen (the same texel for
		// every pixel): a wall in front hides its halo, while the glow still spreads over the
		// foreground like light in the eye, with no depth-cut edge on the ground.
		vec4 clip = PROJECTION_MATRIX * vec4(e, 1.0);
		vec2 euv = clip.xy / max(clip.w, 0.001) * 0.5 + 0.5;
		vec4 q0 = glow_view(clamp(euv, vec2(0.001), vec2(0.999)), INV_PROJECTION_MATRIX);
		float surf = q0.w > 0.5 ? 1e6 : length(q0.xyz);
		float seen = step(0.0, t) * step(0.0, clip.w) * smoothstep(-0.6, -0.15, surf - length(e));
		float rm = emit_reach[i].x;
		mask = max(mask, seen * emit_reach[i].y * (1.0 - smoothstep(0.35 * rm, rm, perp)));
		float hr = emit_tint[i].w;
		if (hr > 0.0) {
			float q = perp / hr;
			halo += emit_tint[i].rgb * seen * (exp(-q * q) * 0.7 + 0.3 / (1.0 + 6.0 * q * q));
			core = max(core, seen * exp(-q * q) * emit_reach[i].y);
		}
		if (p.w < 0.5 && emit_at[i].w > 0.0) {
			float f = max(1.0 - length(p.xyz - e) / emit_at[i].w, 0.0);
			pool += emit_tint[i].rgb * f * f * emit_reach[i].z;
			// The lamp's own paper or the fire's stones take the light's colour.
			float body = emit_reach[i].w > 0.0 ? (1.0 - smoothstep(0.5 * emit_reach[i].w, emit_reach[i].w, length(p.xyz - e))) * emit_reach[i].y : 0.0;
			vec3 tone = emit_tint[i].rgb / max(max(emit_tint[i].r, emit_tint[i].g), max(emit_tint[i].b, 0.001));
			float y = max(max(c.r, c.g), c.b);
			c = mix(c, tone * max(y, 0.55) * 1.08, body * 0.75 * emit_reach[i].z);
		}
	}
	float moon_k = dot(ray, emit_moon);
	mask = max(mask, emit_sky.x * smoothstep(0.994, 0.9993, moon_k));
	mask = max(mask, emit_sky.y * p.w * smoothstep(0.12, 0.36, ray.y));
	float keep = mix(1.0, clamp(mask, 0.0, 1.0), emit_set.x);  // emit.only: 1 = only the lights bleed
	float knee = glow.y - 0.2 * mask * emit_set.x;  // a lantern's paper need not be white to glow
	if (emit_n > 0) {
		vec3 lit = pool * emit_set.y * 0.8;
		c += (c * 0.6 + 0.025) * lit / (1.0 + lit) * (1.0 - 0.6 * clamp(dot(c, vec3(0.2126, 0.7152, 0.0722)), 0.0, 1.0));  // warm floor and walls under the lamp
	}

	// 1. Bleed: bright pixels around spread a little light (soft knee above the threshold).
	if (glow.x > 0.0) {
		vec3 sum = vec3(0.0);
		float r = max(glow.z, 0.05) * 18.0 * scale;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 2.399963 + 0.7;
			float k = sqrt((float(i) + 0.5) / 8.0);
			vec3 s = glow_display(texture(screen_tex, uv + vec2(cos(a), sin(a)) * r * k * px).rgb);
			float y = dot(s, vec3(0.2126, 0.7152, 0.0722));
			sum += s * smoothstep(knee, knee + 0.22, y) * (1.2 - 0.6 * k);
		}
		c += sum / 8.0 * glow.x * keep;
	}

	// 2. Warm air towards the sun: deeper with distance, strongest around the sun.
	if (glow_haze.a > 0.0) {
		float f = p.w > 0.5 ? 1.0 : 1.0 - exp(-0.693 * dist / max(glow_more.x, 1.0));
		float side = 0.06 + 0.94 * pow(toward, 2.0);  // light comes from the sun: the air glows on its side only
		float amount = clamp(glow_haze.a * f * side * mix(1.0, 0.6, p.w), 0.0, 0.8) * (0.35 + 0.65 * day);
		c = mix(c, haze_col * (0.85 + 0.3 * pow(toward, 8.0)), amount * 0.65);
		c += haze_col * glow_haze.a * pow(toward, 20.0) * 0.45 * day * mix(0.4, 1.0, f);  // the sun's bloom in the air
	}

	// Halo over the air in front (screen blend: never burns to white), and the moon's.
	vec3 ring = clamp(halo * emit_set.z * 0.55, 0.0, 1.0) + vec3(0.75, 0.82, 1.0) * emit_sky.x * 0.18 * pow(max(moon_k, 0.0), 900.0);
	c = 1.0 - (1.0 - c) * (1.0 - clamp(ring, 0.0, 1.0));
	if (emit_n > 0) {
		// Lit ground stays under the night finish's "this is a light" brightness (finish.gdshader keep,
		// about 0.43 here before the grade): crossing it jumps to full brightness and draws a hard-edged
		// disc. Only the light itself and its core may be brighter. Keeps the warm hue.
		float top = max(max(c.r, c.g), c.b);
		float cap = max(top0, mix(0.4, 1.0, clamp(core, 0.0, 1.0)));
		if (top > cap) {
			c *= cap / top;
		}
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
	// 4b. Taste (systems/taste): until 맑음 returns a pale veil over the far land, a whitish sky and duller
	// colour; at its cup these clear as a front from near to far (the sky last). The four other grains'
	// loss stays everywhere, and 회감's warm light lies over all.
	if (taste_air.x + taste_air.y + taste_air.z + taste_clear.x + taste_clear.y > 0.0) {
		float lk = taste_clear.w < 0.0 ? 1.0 : (p.w > 0.5 ? 1.0 - smoothstep(0.7, 1.0, taste_clear.w) : smoothstep(taste_clear.z * 0.6, taste_clear.z + 0.5, dist));
		float far = p.w > 0.5 ? 0.0 : 1.0 - exp(-0.693 * dist / max(taste_air.w, 1.0));
		float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
		float luma0 = luma;
		if (p.w > 0.5) {
			c = mix(c, vec3(0.84, 0.86, 0.88) * (0.9 + 0.12 * luma), taste_clear.y * lk);
		}
		c = mix(c, vec3(0.78, 0.8, 0.82) * (0.86 + 0.16 * c), clamp(taste_air.y * far * lk, 0.0, 0.92));
		luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
		c = mix(c, vec3(luma), clamp(taste_air.x + taste_clear.x * lk, 0.0, 1.0));
		// "바랜 것은 색이지 빛이 아니다": near, the veil and the dull colour keep the light's brightness and contrast
		float keep = p.w > 0.5 ? 0.0 : clamp(taste_keep, 0.0, 1.0) * (1.0 - far);
		c *= mix(1.0, luma0 / max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 1e-4), keep);
		// 회감: warm light spreading out of him onto the path round him (a soft edge 1.5 m wide)
		float round_him = taste_warm_at.w > 0.0 ? 1.0 - smoothstep(taste_warm_at.w - 1.5, taste_warm_at.w, p.w > 0.5 ? 1e6 : length(p.xyz - taste_warm_at.xyz)) : 1.0;
		c = mix(c, c * vec3(1.18, 0.98, 0.72) + vec3(0.15, 0.065, 0.0), taste_air.z * round_him);  // gold, not yellow-green over the grass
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
