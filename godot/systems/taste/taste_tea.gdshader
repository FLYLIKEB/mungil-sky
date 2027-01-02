// systems/taste: the liquid in the cracked bowl (no original). Without 맑음 it is murky and shows nothing. The
// first water (the clear bowl) mirrors what is above it in turn: the sky (`show`), then his face (`mirror`, a
// small camera over the bowl; upright to him, chin towards him), then the ferry (`place`: painted here, the far
// side of the broken bridge as an ink picture: water, one boat, the landing's posts, the far hills). A slow ripple
// moves all. Seen from his side of the bowl: +z of the surface (away from him) is the picture's top.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://render/three/three.gdshaderinc"

uniform sampler2D mirror_tex : filter_linear, repeat_disable;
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

float box(vec2 p, vec2 c, vec2 h) {  // 1 inside the box (soft 0.01 edge)
	vec2 d = abs(p - c) - h;
	return 1.0 - smoothstep(0.0, 0.012, max(d.x, d.y));
}

// The ferry across the water, as an ink picture (p: -1..1, +y up in the picture). Few shapes, strong values:
// a pale sky, two ranges of far hills, the water with its streaks, one boat with the ferryman and his pole
// by the landing's three posts, and their dark reflections broken by the water.
vec3 ferry(vec2 p, vec3 sky_c) {
	float horizon = 0.12;
	vec3 ink = vec3(0.13, 0.12, 0.12);
	vec3 c = mix(sky_c * 1.05 + 0.06, vec3(0.96, 0.93, 0.86), smoothstep(0.9, horizon, p.y));  // the sky, warm at the horizon
	float far_h = horizon + 0.2 + 0.16 * (1.0 - abs(sin(p.x * 1.7 + 0.9))) + 0.03 * sin(p.x * 6.1);
	c = mix(c, vec3(0.62, 0.68, 0.74), smoothstep(0.006, -0.006, p.y - far_h));  // the far range, thin blue
	float near_h = horizon + 0.07 + 0.11 * (1.0 - abs(sin(p.x * 2.6 - 1.2))) + 0.02 * sin(p.x * 9.0);
	c = mix(c, vec3(0.34, 0.4, 0.43), smoothstep(0.006, -0.006, p.y - near_h));  // the near hills, darker
	if (p.y < horizon) {  // the water: light, with long level streaks
		float streak = smoothstep(0.55, 0.9, noise(vec2(p.x * 2.0, p.y * 38.0 + TIME * 0.2)));
		c = mix(vec3(0.8, 0.85, 0.86), vec3(0.56, 0.66, 0.72), smoothstep(horizon, -1.0, p.y));
		c = mix(c, vec3(0.93, 0.95, 0.94), streak * 0.5);
		c = mix(c, vec3(0.3, 0.36, 0.4), smoothstep(0.004, -0.004, p.y - horizon) * smoothstep(horizon - 0.03, horizon, p.y) * 0.6);  // the far bank's line
	}
	// the boat: a long low hull, the ferryman standing at the stern with his pole into the water
	vec2 b = vec2(-0.12, -0.2);
	float hull = box(p, b, vec2(0.3, 0.035)) * step(abs(p.x - b.x) * 0.2 - 0.035, p.y - b.y + 0.035);
	float hull_ends = smoothstep(0.02, -0.01, length((p - b) * vec2(1.0, 4.5)) - 0.3);  // its ends sweep up a little
	float man = box(p, b + vec2(0.2, 0.11), vec2(0.028, 0.08)) + smoothstep(0.036, 0.03, length(p - (b + vec2(0.2, 0.22))));
	float hat = box(p, b + vec2(0.2, 0.255), vec2(0.06, 0.008));
	vec2 pa = b + vec2(0.15, 0.3);
	vec2 pb = b + vec2(0.38, -0.12);
	vec2 pv = pb - pa;
	float t = clamp(dot(p - pa, pv) / dot(pv, pv), 0.0, 1.0);
	float pole = smoothstep(0.011, 0.005, length(p - pa - pv * t));
	float boat = clamp(max(hull, hull_ends) + man + hat + pole, 0.0, 1.0);
	// the landing's posts, nearest tallest, at the right
	float posts = 0.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float h = 0.26 - 0.06 * fi;
		posts += box(p, vec2(0.46 + 0.13 * fi, -0.18 + h * 0.5 - 0.02 * fi), vec2(0.016 - 0.003 * fi, h * 0.5));
	}
	float shape = clamp(boat + posts, 0.0, 1.0);
	// their reflections: mirrored down from the waterline, broken by the streaks
	vec2 rp = vec2(p.x + 0.012 * sin(p.y * 70.0 + TIME * 1.5), 2.0 * (-0.24) - p.y);
	float rb = clamp(box(rp, b, vec2(0.3, 0.035)) + box(rp, b + vec2(0.2, 0.11), vec2(0.028, 0.08)), 0.0, 1.0);
	float rposts = 0.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float h = 0.26 - 0.06 * fi;
		rposts += box(rp, vec2(0.46 + 0.13 * fi, -0.18 + h * 0.5 - 0.02 * fi), vec2(0.016 - 0.003 * fi, h * 0.5));
	}
	float refl = clamp(rb + rposts, 0.0, 1.0) * step(p.y, -0.24) * (0.55 - 0.3 * smoothstep(0.5, 0.9, noise(vec2(p.x * 3.0, p.y * 30.0 + TIME * 0.4))));
	c = mix(c, vec3(0.32, 0.36, 0.4), refl);
	return mix(c, ink, shape);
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
		vec3 up = mix(sky * 0.98, sky * 0.72, 1.0 - r);  // the water shows the sky a little darker than it is, deeper in the middle
		up = mix(up, vec3(0.9, 0.9, 0.88), cloud * 0.7);
		vec2 fu = uv + ripple * 0.004 * vec2(sin(TIME * 1.7 + q.y * 9.0), sin(TIME * 1.3 + q.x * 8.0));  // the face trembles on the water
		vec4 m = texture(mirror_tex, vec2(fu.x, 1.0 - fu.y));  // his face, upright to him (its top away from him), over the sky
		vec3 face = mix(up, mix(m.rgb, up, 0.18), m.a * (1.0 - smoothstep(0.62, 0.95, r)));  // on the water, not over it: a little of the sky in it, fading out towards the wall
		vec3 far = ferry((q + wob * 3.0) * 1.08, sky);  // the ferry, a little larger than the round so its edge is water
		vec3 w = mix(up, face, mirror);
		w = mix(w, far, place * (1.0 - smoothstep(0.82, 1.0, r)));
		w = mix(w, w * tea * 1.25, 0.22 + 0.18 * r);  // the liquid tints what it shows, more towards the wall
		w += vec3(0.05) * ripple * max(rings, 0.0) * smoothstep(0.2, 0.9, r) * 0.5;  // the ring's light
		c = mix(c, w * (1.0 - 0.1 * rim), on);
	}
	ALBEDO = three_output(c);
}
