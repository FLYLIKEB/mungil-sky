// sea-look: caustics and sand ripples laid over the baked beaches (썰물 모래톱) where they
// are under water. A copy of beaches.js's sheet, 3 cm higher, added on top.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, blend_add, depth_draw_never;
#include "res://render/sea/sea.gdshaderinc"

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float under = smoothstep(-15.15, -15.6, world.y);
	vec3 n = normalize(cross(dFdx(world), dFdy(world)));
	float flat_ = smoothstep(0.55, 0.85, abs(n.y));  // the sheet's steep outer lip takes none (they would streak)
	float c = sea_caustic_lite(world, TIME) * under * flat_;
	float dist = length(world - CAMERA_POSITION_WORLD);
	c *= 1.0 - smoothstep(0.5 * sea_look.z, sea_look.z, dist);
	ALBEDO = three_output(vec3(0.95, 0.92, 0.70) * c * 0.42 * (1.0 - 0.7 * sea_look.w));
}
