// G2 props (assets/garden/*.glb) lit like the baked world: three.js Lambert with the same global lights,
// shadow map and fog as the generated programs (render/three/three.gdshaderinc), so they are not black.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://render/three/three.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
uniform vec3 emissive : source_color = vec3(0.0);
uniform bool use_color = false;  // MultiMesh instance colour (leaves)
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (three_is_shadow_pass(CAMERA_VISIBLE_LAYERS)) {
		ALBEDO = three_shadow_depth(world);
	} else {
		vec3 base = albedo.rgb * (use_color ? COLOR.rgb : vec3(1.0));
		vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
		vec3 outgoing = three_lambert(base, emissive, n, world, INV_VIEW_MATRIX, FRAGCOORD.xy, true, true);
		vec3 srgb = three_srgb_encode(max(outgoing, vec3(0.0)));
		srgb = mix(srgb, three_fog_color, smoothstep(three_fog_range.x, three_fog_range.y, -VERTEX.z));
		ALBEDO = three_output(srgb);
	}
}
