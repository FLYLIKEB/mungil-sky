// issue 2: the spout's water. Clear, moving and bright at the edges (WaterLook's teal), not a painted bar.
// surface = 0: a falling stream (streaks run down UV.y); 1: a still surface (rings spread from the centre,
// where the stream lands).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 tint : source_color = vec3(0.62, 0.84, 0.9);
uniform int surface = 0;
uniform float flow = 2.2;   // stream: streak rounds per second
uniform float rings = 55.0; // surface: rings per metre
uniform float alpha = 0.55;
uniform int by_pos = 0;  // 1: no UVs (issue 10's 물레방아): streaks run along the model's +Z and down its -Y
varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	float t = TIME;
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	float streak;
	if (surface == 0) {
		float v = (by_pos == 1 ? (lpos.z - lpos.y) * 3.0 : UV.y * 5.0) - t * flow;
		streak = smoothstep(0.55, 1.0, 0.5 + 0.5 * sin(6.2832 * v + 2.0 * sin(UV.x * 12.566 + t * 3.0)));
		streak = max(streak, 0.6 * smoothstep(0.75, 1.0, 0.5 + 0.5 * sin(6.2832 * (v * 2.3 + 0.37))));
	} else {
		float r = length(lpos.xz);
		streak = smoothstep(0.62, 1.0, 0.5 + 0.5 * sin(r * rings * 6.2832 / 6.0 - t * 7.0)) * (1.0 - smoothstep(0.02, 0.14, r)) * 0.9;
		rim = 0.15;
	}
	ALBEDO = mix(tint, vec3(1.0), clamp(0.75 * streak + 0.45 * rim, 0.0, 1.0));
	ALPHA = clamp(alpha + 0.4 * streak + 0.35 * rim, 0.0, 0.92);
	ROUGHNESS = 0.05;
	SPECULAR = 0.7;
	EMISSION = tint * 0.12 + vec3(0.25) * streak;
}
