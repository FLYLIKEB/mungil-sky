// sea-look: how a sea thing moves (shared by its body and its ink hull).
// COLOR.a = bend weight from the Blender model. mode 0: plants sway in the swell
// around their root; mode 1: fish beat their tail (seed: a per-fish hash of INSTANCE_ID).
uniform int mode = 0;
uniform float sway_amp = 1.0;  // per kind: seagrass and kelp bend more than coral

float sea_hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

vec3 sea_bend(vec3 v, float w, vec3 root, float seed, float t) {
	if (mode == 1) {
		float beat = t * (7.0 + 4.0 * sea_hash(seed + 3.7)) + sea_hash(seed) * 6.2831;
		v.z += 0.35 * w * w * 0.09 * sin(beat - v.x * 14.0) + 0.012 * sin(beat) * (1.0 - w);
		return v;
	}
	float s = sea_more.x * sway_amp;
	float surge = sin(t * 0.55 + root.x * 0.11 + root.z * 0.07);  // the slow swell pushes everything the same way
	float flick = sin(t * 1.7 + root.x * 0.9 + root.z * 0.6 + v.y * 2.3);
	vec2 push = vec2(0.8, 0.45) * (0.16 * surge + 0.05) + vec2(0.06, 0.09) * flick;
	v.xz += push * w * s;
	v.y -= 0.05 * w * w * s * abs(surge);
	return v;
}
