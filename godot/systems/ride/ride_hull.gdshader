// ride-giant copy of render/toon/toon_hull.gdshader (same globals: outline.width/far/color), one change marked below.
// Toon outline for people and animals: the part drawn again, back faces only,
// pushed out along its smoothed normals by a fixed number of screen pixels
// (outline.width), in the ink colour. Far away it thins and disappears
// (outline.far). Width 0 collapses it. Same globals as toon.gdshaderinc.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, fog_disabled, shadows_disabled, skip_vertex_transform;
#include "res://render/three/three.gdshaderinc"

global uniform vec4 toon_line;  // width (0 = off), far (m), unused, unused
global uniform vec3 toon_ink;   // line colour (linear)

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float dist = -view.z;
	float far = max(toon_line.y, 1.0);
	// A 1 px base so a thin setting still reads as a drawn line (0.45 = about 2.2 px at 844 tall);
	// full width to 0.65 far, like a hand-drawn line that stays even, then fades out.
	float px = toon_line.x > 0.0 ? (1.0 + 2.6 * toon_line.x) * (VIEWPORT_SIZE.y / 844.0) * (1.0 - smoothstep(0.65 * far, far, dist)) : 0.0;
	// Set back from the camera: the shell shows only past the silhouette, never over the part's
	// neighbours or over parts the material hides (other outfits, closed eyelids).
	vec4 clip = PROJECTION_MATRIX * vec4(view.xyz + normalize(view.xyz) * 0.12, 1.0);
	vec2 dir = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	float len = length(dir);
	if (px <= 0.01 || len < 1e-5) {
		POSITION = clip;  // ride-giant: faded out = left in place, set back behind the part (collapsing to one point stretched long triangles across big meshes)
	} else {
		clip.xy += dir / len * px * 2.0 / VIEWPORT_SIZE * clip.w;
		POSITION = clip;
	}
	VERTEX = view.xyz;
}

void fragment() {
	vec3 ink = toon_ink;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ink = pow(ink, vec3(1.0 / 2.2));
#endif
	ALBEDO = ink;
}
