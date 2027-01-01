// systems/biomes: terrain kinds (forest, wheat, snow, flowers, ...). Biomes.gd blends the kinds of
// biome_map.png into these four maps (2 m cells, soft edges) and moves only globals, so the studio
// changes them live with no recompile. biome_on 0 = the current picture.
global uniform float biome_on;
global uniform vec4 biome_area;
global uniform vec3 biome_hero;  // 문길's feet: tall grass (wheat) parts around him and in front of the camera  // map origin x, z, size x, z (m)
global uniform sampler2D biome_ground : filter_linear, repeat_disable;  // rgb ground colour (sRGB), a = how much
global uniform sampler2D biome_cover : filter_linear, repeat_disable;   // grass/2, length/4, heads, snow
global uniform sampler2D biome_head : filter_linear, repeat_disable;    // head colour (sRGB), a = round (1 = flowers, 0 = wheat ears)
global uniform sampler2D biome_move : filter_linear, repeat_disable;    // sway/4, wind wave, petals, -

vec4 biome_at(sampler2D t, vec2 xz) {
	return textureLod(t, (xz - biome_area.xy) / biome_area.zw, 0.0);
}

vec3 biome_lin(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// Ground: the kind's colour over the baked one, keeping a little of its light and dark patches.
vec3 biome_ground_color(vec3 c, vec2 xz) {
	if (biome_on < 0.5) return c;
	vec4 g = biome_at(biome_ground, xz);
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 k = biome_lin(g.rgb) * clamp(mix(1.0, l / 0.2, 0.3), 0.8, 1.2);
	return mix(c, k, g.a);
}

// Snow on what faces the sky (roofs, rocks, crowns) where the kind has snow.
vec3 biome_snow_top(vec3 c, vec2 xz, float up) {
	if (biome_on < 0.5) return c;
	float s = biome_at(biome_cover, xz).a;
	return mix(c, vec3(0.80, 0.85, 0.90), 0.85 * s * smoothstep(0.15, 0.7, up));
}

// Tall grass (length over 1.2) folds back to the usual height around 문길 and along the line from
// the camera to him, so wheat never hides him.
float biome_clear(vec2 xz, vec2 cam, float tall) {
	if (tall <= 1.2) return 1.0;
	vec2 hero = biome_hero.xz;
	vec2 ab = hero - cam;
	float t = clamp(dot(xz - cam, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
	float line = length(xz - cam - ab * t);
	float near = length(xz - hero);
	float open = smoothstep(0.5, 1.4, min(line, near));
	return mix(1.2 / tall, 1.0, open);
}
