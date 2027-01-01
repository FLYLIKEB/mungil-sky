// render/water: the clear teal water of owner-water-ref.jpg (water_look.gd).
// Sunlight focused by the ripples draws a moving net of soft white lines on the
// bed; every cell of the net has its own shade of teal, a few hold a bright ring.
// Streams and the sea's shallows call water_look(); all 0 = the picture before.

global uniform vec4 water_look;  // caustic strength, net cell size (m), speed, clear (0 = old colour)
global uniform vec3 water_teal;  // linear rgb: the water's own teal

vec2 wl_hash(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// One layer of the net. x = line (0..1), y = this cell's shade (0..1), z = ring (0..1).
// fw = how much net one pixel covers: lines widen and fade with it (no shimmer far away).
vec3 wl_net(vec2 p, float t, float fw) {
	p += 0.45 * vec2(sin(p.y * 1.7 + t * 0.9), sin(p.x * 1.45 - t * 0.75));
	p += 0.18 * vec2(sin(p.y * 3.9 - t * 1.3), sin(p.x * 3.3 + t * 1.1));  // a finer wobble: round blobs, not polygons
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float d3 = 8.0;
	vec2 id = i;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 h = wl_hash(i + g);
			vec2 r = g + 0.5 + 0.4 * sin(t * (0.55 + 0.6 * h) + 6.2831 * h) - f;
			float d = dot(r, r);
			if (d < d1) {
				d3 = d2;
				d2 = d1;
				d1 = d;
				id = i + g;
			} else if (d < d2) {
				d3 = d2;
				d2 = d;
			} else if (d < d3) {
				d3 = d;
			}
		}
	}
	float e = sqrt(d2) - sqrt(d1);  // ~ distance to the cell's edge
	vec2 h = wl_hash(id + 17.0);
	// Width changes along each line (not per cell): hair-thin stretches and fat white bands, as in the photo.
	float along = 0.5 + 0.5 * sin(p.x * 2.3 + p.y * 1.7 + 1.3 * sin(p.y * 3.1 - p.x * 0.9) + t * 0.4);
	float width = mix(0.012, 0.15, along * along) + fw;
	float line = 1.0 - smoothstep(width * 0.35, width, e);
	float knot = 1.0 - smoothstep(0.04, 0.2, sqrt(d3) - sqrt(d1));  // where three cells meet: a white lump
	line = max(line, knot * (0.55 + 0.45 * along));
	line = line * 0.92 + 0.08 * (1.0 - smoothstep(0.0, width * 2.5, e));  // a soft glow beside each line
	float ring = step(0.84, h.y) * (1.0 - smoothstep(0.02 + fw, 0.055 + fw, abs(sqrt(d1) - 0.1 - 0.05 * h.x)));
	return vec3(line, h.y, ring);
}

// c: the water's old colour (linear). p: metres on the surface. shallow 0..1 (1 = the bed is close).
// amount 0..1: where this look applies at all. night 0..1.
vec3 water_look_at(vec3 c, vec2 p, float shallow, float amount, float tm, float nt) {
	float strength = water_look.x;
	float clear = water_look.w;
	if (amount <= 0.0 || (strength <= 0.0 && clear <= 0.0)) {
		return c;
	}
	vec2 q = p / max(water_look.y, 0.05);
	float fw = min(length(fwidth(q)), 1.0);
	float ts = tm * water_look.z;
	vec3 na = wl_net(q, ts, fw * 0.6);
	vec3 nb = wl_net(q * 1.83 + vec2(5.2, 1.3), ts * 1.21 + 3.0, fw * 1.1);
	float far = 1.0 - smoothstep(0.18, 0.6, fw);  // past this the net is sub-pixel: the mean shade only
	// The water itself: teal, darker where deep, lighter over the bed, each cell a little different.
	float shade = mix(0.5, na.y, far);
	vec3 deep = water_teal * 0.42;
	vec3 bed = mix(water_teal * 1.05, vec3(0.42, 0.40, 0.30), 0.18);  // pale sand seen through the teal
	vec3 w = mix(deep, bed, 0.45 * shallow) * (0.5 + 1.0 * shade * shade);
	w *= 1.0 - 0.82 * nt;
	vec3 col = mix(c, w, min(clear * 1.15, 1.0));
	// Sunlight lines: soft white tinted by the sun's colour (warm at dusk), never brighter than `lit`.
	vec3 sun = three_sun_color / max(max(three_sun_color.r, max(three_sun_color.g, three_sun_color.b)), 1e-3);
	vec3 lit = mix(vec3(0.78, 0.88, 0.84), sun * 0.86, 0.55) * (1.0 - 0.9 * nt);
	float net = (na.x * 0.9 + nb.x * 0.14 + na.z * 0.6) * far + 0.07 * (1.0 - far);
	net = clamp(net, 0.0, 1.0) * (0.45 + 0.55 * shallow);
	col = mix(col, lit, clamp(net * strength * 0.8, 0.0, 0.85));
	return mix(c, col, amount);
}

// After the sky and mirror are laid over the water: looking down into clear water
// shows the bed (wl, from water_look_at) more than the reflection; grazing keeps the mirror.
// near (0..1): close water shows its bed even at a low angle (the streams, seen from the bank).
vec3 water_look_over(vec3 c, vec3 wl, float ray_y, float amount, float near) {
	return mix(c, wl, min(amount * water_look.w * 1.1, 0.95) * max(smoothstep(0.0, 0.3, -ray_y), near));
}
