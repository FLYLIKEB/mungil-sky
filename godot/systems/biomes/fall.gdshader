// systems/biomes: snowflakes and petals around the camera, one draw. Every flake is a fixed hash
// wrapped into a box that follows the camera (no CPU work); where the kind has none, flakes are 0 size.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled, world_vertex_coords;
#include "res://render/three/three.gdshaderinc"
#include "res://systems/biomes/biomes.gdshaderinc"

uniform vec3 box = vec3(30.0, 18.0, 30.0);
uniform int source = 0;           // 0 = snow (biome_cover.a), 1 = petals (biome_move.b)
uniform float amount = 1.0;       // tune biome.<kind>.fall / petals: flakes shown
uniform float speed = 1.0;        // m/s falling
uniform float size = 0.05;        // m
uniform float drift = 0.5;        // m of side sway
uniform vec3 color = vec3(1.0);   // sRGB
uniform vec3 color2 = vec3(1.0);
varying float fade;
varying float depth;
varying vec3 tone;

uint fall_pcg(uint v) {
	uint st = v * 747796405u + 2891336453u;
	uint w = ((st >> ((st >> 28u) + 4u)) ^ st) * 277803737u;
	return (w >> 22u) ^ w;
}
vec4 fall_hash(int n) {
	uint a = fall_pcg(uint(n));
	uint b = fall_pcg(a);
	uint c = fall_pcg(b);
	uint d = fall_pcg(c);
	return vec4(float(a & 0xffffffu), float(b & 0xffffffu), float(c & 0xffffffu), float(d & 0xffffffu)) / 16777216.0;
}

void vertex() {
	vec4 h = fall_hash(INSTANCE_ID);
	vec4 h2 = fall_hash(INSTANCE_ID + 1000003);
	vec3 cam = CAMERA_POSITION_WORLD;
	float t = TIME * speed * mix(0.7, 1.3, h2.x);
	vec3 p = h.xyz * box + vec3(drift * sin(TIME * 0.7 + h2.y * 30.0), -t, drift * cos(TIME * 0.53 + h2.z * 30.0));
	vec3 lo = cam - box * 0.5;
	p = lo + mod(p - lo, box);
	vec2 k = source == 0 ? vec2(biome_at(biome_cover, p.xz).a, 0.0) : vec2(biome_at(biome_move, p.xz).b, 0.0);
	float show = biome_on * step(h.w, k.x * amount);
	// near the box edges the flakes fade so the wrap never shows
	vec3 e = abs(p - cam) / (box * 0.5);
	fade = show * (1.0 - smoothstep(0.75, 1.0, max(e.x, max(e.y, e.z))));
	tone = mix(color, color2, h2.w);
	float s = size * mix(0.6, 1.4, h2.z) * (source == 1 ? 1.6 : 1.0);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	if (source == 1) {  // petals tumble: the quad turns about its own axis
		float a = TIME * 2.3 + h2.y * 20.0;
		up = normalize(up * cos(a) + cross(INV_VIEW_MATRIX[2].xyz, up) * sin(a) * 0.8);
	}
	VERTEX = p + (right * VERTEX.x + up * VERTEX.y) * s * step(0.001, fade);
	depth = -(VIEW_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	vec2 q = UV - 0.5;
	float r = source == 1 ? length(q * vec2(1.0, 1.8)) : length(q);
	float a = fade * (1.0 - smoothstep(0.32, 0.5, r)) * smoothstep(1.2, 3.5, depth);
	if (a < 0.01) discard;
	vec3 c = mix(tone, three_fog_color, smoothstep(three_fog_range.x, three_fog_range.y, depth));
	ALBEDO = three_output(c);
	ALPHA = a;
}
