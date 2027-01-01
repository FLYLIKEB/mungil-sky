// sea-look: the common ink line (render/toon outline.width / .far / .color) around
// rocks, corals, shells and fish: the part again, back faces only, pushed out in
// screen pixels like render/toon/toon_hull.gdshader, moving with the part.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, fog_disabled, shadows_disabled, skip_vertex_transform;
#include "res://render/sea/sea.gdshaderinc"
#include "res://render/sea/sea_bend.gdshaderinc"

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 v = sea_bend(VERTEX, COLOR.a, root, float(INSTANCE_ID), TIME);
	vec4 view = MODELVIEW_MATRIX * vec4(v, 1.0);
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float dist = -view.z;
	float far = max(toon_line.y, 1.0) * 0.8;  // water eats the line a little sooner
	float px = toon_line.x > 0.0 ? (1.0 + 2.6 * toon_line.x) * (VIEWPORT_SIZE.y / 844.0) * (1.0 - smoothstep(0.55 * far, far, dist)) : 0.0;
	vec4 clip = PROJECTION_MATRIX * vec4(view.xyz + normalize(view.xyz) * 0.04, 1.0);
	vec2 dir = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	float len = length(dir);
	// Off only for the whole part at once (a single vertex sent away would smear a sliver across the view):
	// when the line is off, or the part is near the camera (sea_life.gdshader shrinks it away there).
	if (toon_line.x <= 0.0 || length(root - CAMERA_POSITION_WORLD) < 1.3) {
		POSITION = vec4(0.0, 0.0, 2.0, 1.0);
	} else {
		if (len > 1e-5)
			clip.xy += dir / len * px * 2.0 / VIEWPORT_SIZE * clip.w;
		POSITION = clip;
	}
	VERTEX = view.xyz;
}

void fragment() {
	vec3 ink = toon_ink;
	ink = three_srgb_encode(ink);
	ALBEDO = three_output(mix(ink, sea_deep * 0.5, 0.35));  // ink seen through water: a little blue
}
