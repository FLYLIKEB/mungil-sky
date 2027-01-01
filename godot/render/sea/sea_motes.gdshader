// sea-look: specks drifting in the water and small air beads rising (underwater.js plankton,
// redrawn as camera-facing quads wrapped in a 16 m box round the camera).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;
#include "res://render/sea/sea.gdshaderinc"

varying float alpha;
varying float bead;
varying vec2 uv;

uniform bool placed = false;  // the swimmer's breath: one bead per instance, placed by sea_look.gd

float h(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	float id = float(INSTANCE_ID);
	vec3 seed = vec3(h(id), h(id + 17.1), h(id + 41.7));
	bead = step(0.88, h(id + 73.3));
	float speed = bead > 0.5 ? 0.35 + 0.4 * h(id + 5.0) : 0.03 + 0.06 * h(id + 5.0);
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = seed * 16.0;
	p.y += TIME * speed;
	p.x += 0.25 * sin(TIME * 0.6 + id);
	p.z += 0.2 * cos(TIME * 0.45 + id * 1.3);
	vec3 local = mod(p - eye + 8.0, 16.0) - 8.0;
	vec3 site = eye + local;
	float dist = length(local);
	alpha = smoothstep(0.35, 1.2, dist) * (1.0 - smoothstep(4.0, 8.0, dist)) * step(site.y, SEA_Y - 0.05) * step(sea_floor_y(site.xz), site.y) * sea_more.y;
	float size = (bead > 0.5 ? 0.028 + 0.03 * h(id + 9.0) : 0.012 + 0.012 * h(id + 9.0));
	if (placed) {
		site = MODEL_MATRIX[3].xyz;
		size = length(MODEL_MATRIX[0].xyz);
		bead = 1.0;
		alpha = smoothstep(-15.05, -15.4, site.y);
	}
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	uv = UV;
	vec3 pos = site + (right * (UV.x - 0.5) + up * (UV.y - 0.5)) * size * 2.0;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(pos, 1.0);
}

void fragment() {
	float r = length(uv - 0.5);
	float dust = 1.0 - smoothstep(0.05, 0.5, r);
	float ring = (1.0 - smoothstep(0.36, 0.5, r)) * smoothstep(0.2, 0.4, r);
	float shine = 1.0 - smoothstep(0.03, 0.14, length(uv - vec2(0.36, 0.34)));
	vec3 c = mix(vec3(0.95, 0.93, 0.75), vec3(0.8, 1.0, 1.0), bead);
	ALBEDO = three_output(c * (1.0 - 0.5 * sea_look.w));
	ALPHA = alpha * mix(0.45 * dust, 0.55 * ring + 0.9 * shine, bead);
}
