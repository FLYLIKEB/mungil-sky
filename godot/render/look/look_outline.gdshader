// Look "새 모습": the ink line, one pass over the screen per group (objects,
// characters). Pixels whose material set this pass's stencil value get ink
// where the depth buffer shows a silhouette or a convex ridge, on the near side
// only. The measure is the convex part of the 1/z laplacian divided by the
// local 1/z slope: zero on any plane, small across the facets of a smooth
// curved surface (no banding on lids and stones), large at real edges. Grass,
// water and sky never mark the stencil. The line multiplies what is there by
// contour.js's sepia and fades out with distance.
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, skip_vertex_transform, shadows_disabled;
stencil_mode read, compare_equal, 1;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 ink;          // linear multiplier at full ink
uniform float strength;
uniform float width;       // pixels
uniform vec2 fade;         // metres
uniform vec2 edge;         // convex / slope: no line → full line
uniform float ridge;       // weight of ridges (creases) against silhouettes
uniform float jump;        // relative 1/z step that marks the far side
uniform vec2 pixel;

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

float inv_z(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = inv_proj * vec4(vec3(uv, d) * 2.0 - 1.0, 1.0);
#else
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
#endif
	return -v.w / v.z;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 o = pixel * width;
	float c = inv_z(uv, INV_PROJECTION_MATRIX);
	float l = inv_z(uv - vec2(o.x, 0.0), INV_PROJECTION_MATRIX);
	float r = inv_z(uv + vec2(o.x, 0.0), INV_PROJECTION_MATRIX);
	float u = inv_z(uv - vec2(0.0, o.y), INV_PROJECTION_MATRIX);
	float d = inv_z(uv + vec2(0.0, o.y), INV_PROJECTION_MATRIX);
	float k = 0.0;
	if ((max(max(l, r), max(u, d)) - c) / c < jump) {
		// Per axis: how much both neighbours fall away, against the slope.
		float sx = max(0.0, 2.0 * c - l - r) / (0.5 * abs(r - l) + 0.002 * c);
		float sy = max(0.0, 2.0 * c - u - d) / (0.5 * abs(d - u) + 0.002 * c);
		float far_side = max(max(c - l, c - r), max(c - u, c - d)) / c;  // a neighbour well behind: silhouette
		float e = max(sx, sy) * (far_side > jump ? 1.0 : ridge);
		k = smoothstep(edge.x, edge.y, e);
		k *= 1.0 - smoothstep(fade.x, fade.y, 1.0 / c);
	}
	vec3 m = mix(vec3(1.0), ink, k * strength);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	m = pow(m, vec3(1.0 / 2.2));  // the target holds display values here
#endif
	ALBEDO = m;
}
