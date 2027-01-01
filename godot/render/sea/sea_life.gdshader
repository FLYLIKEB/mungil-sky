// sea-look: plants, rocks, shells and fish from assets/sea/sea_life.glb (MultiMesh per kind).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#include "res://render/sea/sea.gdshaderinc"
#include "res://render/sea/sea_bend.gdshaderinc"

varying vec3 world;
varying vec3 nrm;
varying vec3 tint;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	VERTEX = sea_bend(VERTEX, COLOR.a, root, float(INSTANCE_ID), TIME);
	// Nothing blocks the camera: a part whose root is within ~1.2 m shrinks away (no per-pixel discard: keeps early depth).
	VERTEX *= smoothstep(0.7, 1.3, length(root - CAMERA_POSITION_WORLD));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	tint = vec3(sea_hash(root.x * 0.37 + root.z * 1.91), sea_hash(root.z * 0.73 - root.x * 0.29), 0.0);  // x: colour shift, y: brightness
}

void fragment() {
	vec3 n = normalize(FRONT_FACING ? nrm : -nrm);
	vec3 albedo = COLOR.rgb;
	if (mode == 2) {  // soft coral: white model, coloured per instance (orange, coral red, muted violet)
		vec3 a = vec3(0.86, 0.36, 0.16);
		vec3 b = vec3(0.62, 0.12, 0.10);
		vec3 c = vec3(0.42, 0.22, 0.46);
		vec3 hue = tint.x < 0.5 ? mix(a, b, tint.x * 2.0) : mix(b, c, tint.x * 2.0 - 1.0);
		albedo *= mix(vec3(1.0), hue, smoothstep(0.35, 0.9, albedo.g));
	}
	albedo *= 0.8 + 0.4 * tint.y;
	vec3 lit = sea_light(albedo, n, world, TIME, sea_caustic_lite(world, TIME));
	ALBEDO = three_output(sea_fog(three_srgb_encode(max(lit, vec3(0.0))), world, CAMERA_POSITION_WORLD));
}
