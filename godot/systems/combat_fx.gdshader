// camp.js encounter() glow(): MeshBasicMaterial({color, opacity, transparent, side: DoubleSide, depthWrite: false}).
// The colour is three's hex (output/sRGB); fog is mixed in output space as three does.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
#include "res://render/three/three.gdshaderinc"

uniform vec3 color = vec3(1.0);
uniform float opacity = 1.0;
varying float view_depth;

void vertex() {
	view_depth = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	vec3 c = mix(color, three_fog_color, smoothstep(three_fog_range.x, three_fog_range.y, view_depth));
	ALBEDO = three_output(c);
	ALPHA = opacity;
}
