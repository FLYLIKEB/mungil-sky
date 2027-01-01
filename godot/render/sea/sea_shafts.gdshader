// sea-look: light shafts from the surface, slanting with the sun. Each instance is a
// long strip turned round its own axis to face the camera; they wrap in a 28 m square
// round the camera, fade near it and in the distance, and breathe slowly.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, blend_add, depth_draw_never;
#include "res://render/sea/sea.gdshaderinc"

varying float along;
varying float across;
varying float glow;

float h(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void vertex() {
	float id = float(INSTANCE_ID);
	vec4 c = vec4(h(id + 0.3), h(id + 7.7), 0.8 + 1.8 * h(id + 3.1), h(id + 11.9));  // x, z in the tile (0..1), width, phase
	vec3 eye = CAMERA_POSITION_WORLD;
	vec2 tile = c.xy * 28.0;
	vec2 base = eye.xz + mod(tile - eye.xz + 14.0, 28.0) - 14.0;
	base += vec2(sin(TIME * 0.07 + c.w * 6.0), cos(TIME * 0.05 + c.w * 4.0)) * 0.8;
	vec3 axis = normalize(vec3(-three_sun_dir.x * 0.42, -1.0, -three_sun_dir.z * 0.42));
	vec3 top = vec3(base.x, SEA_Y, base.y);
	float len = 10.0;
	along = UV.y;
	across = UV.x * 2.0 - 1.0;
	vec3 mid = top + axis * len * along;
	vec3 side = normalize(cross(axis, mid - eye));
	float w = c.z * (0.75 + 0.5 * along);  // widen as they fall
	vec3 p = mid + side * across * w;
	float dist = length(mid - eye);
	glow = (0.55 + 0.45 * sin(TIME * (0.35 + 0.2 * c.w) + c.w * 20.0)) * smoothstep(1.2, 3.5, dist) * (1.0 - smoothstep(0.45 * sea_look.z, 0.9 * sea_look.z, dist));
	glow *= step(p.y, SEA_Y + 0.01) * smoothstep(sea_floor_y(p.xz) - 0.2, sea_floor_y(p.xz) + 1.5, p.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}

void fragment() {
	float edge = smoothstep(0.0, 1.0, 1.0 - abs(across));
	edge *= edge;
	float fall = pow(1.0 - along, 1.1) * smoothstep(0.0, 0.06, along);
	float k = edge * fall * glow * sea_look.y * 0.34 * (1.0 - 0.8 * sea_look.w);
	ALBEDO = three_output(vec3(0.92, 0.98, 0.78) * k);
}
