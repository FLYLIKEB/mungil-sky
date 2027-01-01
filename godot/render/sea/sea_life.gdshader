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
	if (mode >= 2) {  // white model, coloured per instance. 2: soft coral, anemones; 3: stony coral (paler)
		int i = int(tint.x * 5.999);
		vec3 hue = i == 0 ? vec3(0.95, 0.42, 0.12) : i == 1 ? vec3(0.96, 0.76, 0.16) : i == 2 ? vec3(0.86, 0.36, 0.46)
			: i == 3 ? vec3(0.52, 0.26, 0.7) : i == 4 ? vec3(0.8, 0.16, 0.12) : vec3(0.98, 0.56, 0.3);  // orange, yellow, coral pink, purple, red, peach
		if (mode == 3) {
			hue = i == 0 ? vec3(0.86, 0.7, 0.42) : i == 1 ? vec3(0.62, 0.78, 0.34) : i == 2 ? vec3(0.72, 0.56, 0.82)
				: i == 3 ? vec3(0.95, 0.82, 0.36) : i == 4 ? vec3(0.42, 0.72, 0.74) : vec3(0.92, 0.6, 0.48);  // tan, lime, lavender, yellow, teal, salmon
		}
		albedo *= mix(vec3(1.0), hue, smoothstep(0.35, 0.9, albedo.g));
	}
	albedo *= 0.8 + 0.4 * tint.y;
	vec3 lit = sea_light(albedo, n, world, TIME, sea_caustic_lite(world, TIME));
	ALBEDO = three_output(sea_fog(three_srgb_encode(max(lit, vec3(0.0))), world, CAMERA_POSITION_WORLD));
}
