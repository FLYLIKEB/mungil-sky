// Look "new": full-screen grade inside the 3D view, drawn first among the
// transparent pass (so it sees the finished opaque world). Blue air on far
// land, gentle saturation, soft bloom. Values: core/look.gd GRADE.
shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, skip_vertex_transform, shadows_disabled;
#include "res://render/three/three.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 air;          // rgb display colour (day), a: most it covers
uniform float air_tint;    // share of that colour vs. the hour's own fog colour, by day
uniform vec2 air_range;    // metres
uniform float saturation;
uniform vec3 bloom;        // threshold, strength, radius (pixels)
uniform int taps;          // 0: no bloom
uniform vec2 pixel;        // 1 / viewport size
uniform vec3 lift;         // added to dark tones
uniform vec3 gain;         // added to bright tones
uniform float contrast;    // around mid grey: < 1 is softer, painted

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

vec3 look_display(vec3 c) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return c;
#else
	return three_srgb_encode(max(c, vec3(0.0)));
#endif
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = look_display(texture(screen_tex, uv).rgb);
	if (taps > 0) {
		vec3 glow = vec3(0.0);
		for (int i = 0; i < taps; i++) {
			float a = float(i) * 2.399963 + 0.4;
			float r = bloom.z * sqrt((float(i) + 0.5) / float(taps)) * 1.6;
			vec3 s = look_display(texture(screen_tex, uv + vec2(cos(a), sin(a)) * r * pixel).rgb);
			glow += max(s - vec3(bloom.x), vec3(0.0));
		}
		c += glow / float(taps) * bloom.y;
	}
	float y = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(y), c, saturation);
	c += lift * (1.0 - y) * (1.0 - y) + gain * y * y;
	c = vec3(0.5) + (c - vec3(0.5)) * contrast;
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
	bool sky = d >= 0.999999;
#else
	vec4 v = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, d, 1.0);
	bool sky = d <= 0.000001;
#endif
	if (!sky) {
		float z = -v.z / v.w;
		// Daylight air is sky blue; at dusk and night it is the hour's fog colour.
		float day = clamp(dot(three_hemi_sky, vec3(0.3333)) / 1.8, 0.0, 1.0);
		vec3 tone = mix(three_fog_color, air.rgb, air_tint * day * day);
		c = mix(c, tone, air.a * smoothstep(air_range.x, air_range.y, z));
	}
	ALBEDO = three_output(c);
}
