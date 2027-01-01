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
	float lace = sea_caustic_lite(world, TIME);
	float c = lace * under * flat_;
	float dist = length(world - CAMERA_POSITION_WORLD);
	float near_ = 1.0 - smoothstep(0.5 * sea_look.z, sea_look.z, dist);
	c *= near_;
	vec3 add = vec3(0.95, 0.92, 0.70) * c * 0.6;
	// sea.cliff: the steep lip, so it is not one flat face: a faint lace (laid along the face
	// and its height, not xz, which barely changes on a steep face) and a depth ramp, sunlit sand at the top sinking into teal below.
	float steep = (1.0 - flat_) * under * sea_edge.x * 0.4;  // 0.4: sea.cliff 1 reads naturally on the web (additive lands brighter there than on desktop)
	float sink = smoothstep(-15.4, -20.0, world.y);
	float grain = 0.75 + 0.25 * sin(world.x * 1.7 + world.z * 1.3 + 2.0 * sin(world.y * 2.1));
	vec3 ramp = mix(vec3(0.3, 0.27, 0.17), sea_shallow * vec3(0.0, 0.34, 0.42), sink);
	add += steep * (ramp * grain + vec3(0.6, 0.6, 0.45) * sea_lace(vec2(world.x * 0.9 + world.z * 0.7, world.y * 1.8), TIME * 0.8) * 0.3 * sea_look.x * (1.0 - 0.6 * sink)) * near_;
	ALBEDO = three_output(add * (1.0 - 0.7 * sea_look.w));
}
