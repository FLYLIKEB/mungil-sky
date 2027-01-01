// atmosphere.js finishFragment, drawn over the 3D view: speed blur at the
// edges while moving, then the noon colour grade on mid tones. The view
// texture holds display (sRGB) values, as three's canvas copy does.
shader_type canvas_item;
uniform vec3 motion;
uniform vec3 tint;
uniform vec2 pixel;
uniform vec2 focal;
uniform vec3 hero;
uniform float strength;
uniform vec3 grade = vec3(1.0); // tune.py: saturation, contrast, brightness
uniform float moon = 0.0; // tune night.dark × night: moonlit dark blue; lanterns and fires (bright) stay
uniform float keep_soft = 0.0; // render/glow/emitters.gd while lights are on: warm counts by degrees (no hard rim round lamp-lit ground)

void fragment() {
	vec2 screen = vec2(UV.x, 1.0 - UV.y); // three: uv from the bottom-left
	vec2 ndc = screen * 2.0 - 1.0;
	vec3 c = texture(TEXTURE, UV).rgb;
	float k = strength * smoothstep(0.66, 1.27, length(ndc));
	vec2 delta = (ndc - hero.xy) * vec2(pixel.y / pixel.x, 1.0);
	k *= smoothstep(hero.z, hero.z + 0.14, length(delta));
	if (k > 0.001) {
		vec2 flow = -motion.xy * focal - motion.z * ndc;
		flow.x *= pixel.y / pixel.x;
		vec2 d = flow / max(1.0, length(flow)) * pixel * k * 3.8;
		d.y = -d.y;
		c = 0.62 * c + 0.19 * (texture(TEXTURE, UV + d).rgb + texture(TEXTURE, UV - d).rgb);
	}
	float y = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float mid = smoothstep(0.06, 0.46, y) * (1.0 - smoothstep(0.56, 0.98, y));
	c += mid * (tint + abs(tint.r) * 1.4 * (c - y));
	c = mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, grade.x);
	c = ((c - 0.5) * grade.y + 0.5) * grade.z;
	if (moon > 0.0) {
		float keep = smoothstep(0.5, 0.85, max(c.r, max(c.g, c.b)) * mix(c.r > c.b ? 1.0 : 0.6, mix(0.6, 1.0, smoothstep(0.0, 0.25, c.r - c.b)), keep_soft));  // warm highlights: flames, lit paper
		c = mix(c * (1.0 - moon) * mix(vec3(1.0), vec3(0.78, 0.9, 1.25), min(moon * 1.6, 1.0)), c, keep);
	}
	COLOR = vec4(c, 1.0);
}
