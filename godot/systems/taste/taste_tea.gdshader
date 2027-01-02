// systems/taste: the liquid in the cracked bowl (no original). Without 맑음 it is murky and shows nothing. The
// first water (the clear bowl) mirrors what is above it in turn: the sky (`show`), then his face (`mirror`, a
// small camera over the bowl), then the ferry (`place`, a camera at 이슬터's landing). A slow ripple moves all.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://render/three/three.gdshaderinc"

uniform sampler2D mirror_tex : filter_linear, repeat_disable;
uniform sampler2D place_tex : filter_linear, repeat_disable;
uniform vec3 murk = vec3(0.47, 0.45, 0.32);  // display colour of the clouded tea: flat, nothing in it
uniform vec3 tea = vec3(0.7, 0.72, 0.4);  // the clear liquid's tint (the first water: nearly clear, a little earth)
uniform vec3 sky = vec3(0.7, 0.82, 0.96);  // the day's sky, as the dome shows it (Taste._sky_colour)
uniform float radius = 0.0564;
uniform float show = 0.0;
uniform float mirror = 0.0;
uniform float place = 0.0;
uniform float ripple = 1.0;
varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 q = lp.xz / radius;  // -1..1 over the surface
	float r = clamp(length(q), 0.0, 1.0);
	float rim = smoothstep(0.78, 1.0, r);
	// murky: one flat clouded colour, a little lighter where the light lies, darker under the rim
	vec3 c = murk * (0.97 + 0.05 * q.y) * (1.0 - 0.14 * rim);
	float on = clamp(show * 1.4, 0.0, 1.0);
	if (on > 0.0) {
		float rings = sin(r * 24.0 - TIME * 2.0) * (1.0 - r * 0.6);
		vec2 wob = ripple * (0.006 * q * rings + 0.004 * vec2(sin(TIME * 1.3 + q.y * 5.0), cos(TIME * 1.1 + q.x * 5.0)));
		vec2 uv = q * 0.5 + 0.5 + wob;
		// the sky overhead: its colour deepening towards the middle, soft clouds drifting over it
		vec2 cp = (q + wob * 4.0) * 1.6 + vec2(TIME * 0.05, TIME * 0.02);
		float cloud = smoothstep(0.5, 0.85, noise(cp) * 0.65 + noise(cp * 2.3 + 7.0) * 0.35);
		vec3 up = mix(sky * 1.08, sky * 0.86, 1.0 - r);
		up = mix(up, vec3(0.97, 0.97, 0.95), cloud * 0.75);
		vec4 m = texture(mirror_tex, vec2(uv.x, 1.0 - uv.y));  // his face, over the sky where the picture is empty
		vec3 face = mix(up, m.rgb, m.a);
		vec4 g = texture(place_tex, vec2(uv.x, 1.0 - uv.y));  // the ferry, its sky away from him
		vec3 far = mix(up, g.rgb, g.a);
		vec3 w = mix(up, face, mirror);
		w = mix(w, far, place * (1.0 - smoothstep(0.82, 1.0, r)));
		w = mix(w, w * tea * 1.25, 0.22 + 0.18 * r);  // the liquid tints what it shows, more towards the wall
		w += vec3(0.05) * ripple * max(rings, 0.0) * smoothstep(0.2, 0.9, r) * 0.5;  // the ring's light
		c = mix(c, w * (1.0 - 0.1 * rim), on);
	}
	ALBEDO = three_output(c);
}
