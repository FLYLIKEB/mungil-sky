// render/water: the scene mirrored in the streams and the sea (water_reflect.gd).
// One low-resolution camera under the nearest water plane draws the landscape;
// every baked program moves its near plane onto the water in that pass only.

global uniform vec4 water_reflect;  // strength, ripple, fresnel (0 = same everywhere, 1 = grazing only), sky
global uniform vec4 water_clip;     // plane height, depth scale, mirror near, mirror far

const uint WATER_MIRROR_LAYER = 262144u;  // layer 19: only the mirror camera sees it
const uint WATER_MAIN_LAYER = 2u;         // layer 2: every camera but the mirror (default masks have both)

// Mirror pass only: the near plane becomes the water plane (oblique clip), so
// ground and stream beds under the water never cover what stands above it.
vec4 water_mirror_clip(vec4 pos, uint layers, mat4 inv_proj, mat4 inv_view, mat4 proj) {
	if ((layers & WATER_MIRROR_LAYER) == 0u || (layers & WATER_MAIN_LAYER) != 0u) {
		return pos;
	}
	vec4 v = inv_proj * pos;
	float s = (inv_view * v).y - water_clip.x * v.w;  // height above the water × w
	float n = water_clip.z;
	float f = water_clip.w;
	float zn = (proj[2][2] * -n + proj[3][2]) / n;
	float zf = (proj[2][2] * -f + proj[3][2]) / f;
	pos.z = zn * pos.w + (zf - zn) * water_clip.y * s;
	return pos;
}

// The mirror stores what the screen stores (sRGB); water mixes in linear.
vec3 water_decode(vec3 c) {
	return mix(pow(c * 0.9478672986 + vec3(0.0521327014), vec3(2.4)), c * 0.0773993808, vec3(lessThanEqual(c, vec3(0.04045))));
}

// How much a surface seen along `ray` mirrors: stylised fresnel, grazing views most.
float water_amount(vec3 ray) {
	float up = clamp(-ray.y, 0.0, 1.0);
	float grazing = 0.22 + 0.78 * pow(1.0 - up, 3.0);
	return water_reflect.x * mix(1.0, grazing, water_reflect.z);
}

// A stream (environment.js ribbons): flow-wise ripples bend the mirrored picture,
// sky colour where the mirror shows nothing (above the tree line).
vec3 water_stream(vec3 c, vec3 world, vec3 eye, vec2 pos, float t, sampler2D map, mat4 vp, float on, vec3 horizon, vec3 zenith) {
	if (water_reflect.x <= 0.0) {
		return c;
	}
	vec3 ray = normalize(world - eye);
	vec2 ripple = vec2(sin(pos.x * 5.0 - t * 6.0 + pos.y * 2.7) + 0.5 * sin(pos.x * 11.0 - t * 4.1),
		cos(pos.y * 8.0 + t * 2.3 + pos.x * 1.7)) * water_reflect.y;
	vec3 n = normalize(vec3(0.045 * ripple.x, 1.0, 0.045 * ripple.y));
	vec3 r = reflect(ray, n);
	vec3 sky = mix(horizon, zenith, smoothstep(-0.045, 0.54, r.y));
	vec3 m = sky;
	float a = water_amount(ray);
	float k = 0.0;
	if (on > 0.0) {
		vec4 hit = vp * vec4(world, 1.0);
		if (hit.w > 0.01) {
			vec2 st = 0.5 + 0.5 * hit.xy / hit.w + ripple * 0.012;
			vec2 edge = min(st, 1.0 - st);
			vec4 tex = texture(map, st);
			k = tex.a * smoothstep(0.0, 0.04, min(edge.x, edge.y));
			m = mix(sky, water_decode(tex.rgb / max(tex.a, 0.001)), k);
		}
	}
	return mix(c, m, a * mix(water_reflect.w, 1.0, k));
}
