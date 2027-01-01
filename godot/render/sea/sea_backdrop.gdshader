// sea-look: open water behind everything (inside-out sphere round the camera).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_front, shadows_disabled;
#include "res://render/sea/sea.gdshaderinc"

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = three_output(sea_backdrop(normalize(world - CAMERA_POSITION_WORLD)));
}
