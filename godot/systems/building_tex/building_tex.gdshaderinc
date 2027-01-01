// building_tex.gd: hand-painted material detail on buildings (no original; new look).
// The building colour stays; a soft, low-contrast tile (Blender bake, building_detail.png:
// R wood, G stone, B roof tile, A plaster/paper) only varies its value. Projected on the
// face's own plane (flat low-poly faces: no UVs needed, no stretching), albedo only, so toon
// bands, ink line, rim, night and komorebi work on top unchanged. Strength 0 = as before.
global uniform vec4 building_tex;   // strength (0 = flat colour as now, 1 = recommended), pattern size (x), fade-out distance (m), unused
global uniform sampler2D building_tile : filter_linear_mipmap, repeat_enable;
varying flat float bt_kind;         // 0 none, 1 wood, 2 stone, 3 roof tile, 4 plaster/clay, 5 paper, 6 trim/metal, 7 bamboo
varying vec3 bt_p;                  // world-space position and normal (flat faces)
varying vec3 bt_n;
varying vec3 bt_bary;               // (1,0,0)/(0,1,0)/(0,0,1) per triangle corner when each triangle owns its 3 vertices (BT_TRI)

// Wood grain along the face's long side (beams across, posts up, floorboards along): the triangle's
// own edges, from screen derivatives of position and barycentrics. 1 = along b (up), 0 = along t.
float bt_grain_up(vec3 p, vec3 t, vec3 b) {
#ifdef BT_TRI
	vec3 dpx = dFdx(p), dpy = dFdy(p);
	vec2 l1 = vec2(dFdx(bt_bary.y), dFdy(bt_bary.y)), l2 = vec2(dFdx(bt_bary.z), dFdy(bt_bary.z));
	float det = l1.x * l2.y - l2.x * l1.y;
	if (abs(det) < 1e-12) return 1.0;
	vec3 e1 = (dpx * l2.y - dpy * l1.y) / det, e2 = (dpy * l1.x - dpx * l2.x) / det, e3 = e2 - e1;
	float et = max(abs(dot(e1, t)), max(abs(dot(e2, t)), abs(dot(e3, t))));
	float eb = max(abs(dot(e1, b)), max(abs(dot(e2, b)), abs(dot(e3, b))));
	return et > eb * 1.15 ? 0.0 : 1.0;
#else
	return 1.0;
#endif
}

vec3 bt_apply(vec3 col, float kind, vec3 p, vec3 n, float dist) {
	float s = building_tex.x * (1.0 - smoothstep(building_tex.z * 0.6, building_tex.z, dist));
	if (s <= 0.0 || kind < 0.5) return col;
	n = normalize(n);
	vec3 t = abs(n.y) < 0.75 ? normalize(cross(vec3(0.0, 1.0, 0.0), n)) : vec3(1.0, 0.0, 0.0);
	vec3 b = abs(n.y) < 0.75 ? normalize(cross(n, t)) : vec3(0.0, 0.0, 1.0);  // up the face / up the slope
	vec2 st = vec2(dot(p, t), dot(p, b)) / max(building_tex.y, 0.05);
	float k = floor(kind + 0.5);
	bool sloped = n.y > 0.2 && n.y < 0.95;
	if (k == 6.0 && sloped) k = 3.0;  // roof tiers in trim colour are tiles too
	if (k == 3.0 && n.y < 0.05) k = 6.0;  // eave undersides: boards, not tiles
	float d = 0.5, amt = 1.0;
	if (k == 1.0) {        // wood: broad grain along the piece (1.4 m × 4 m tile)
		vec2 g = bt_grain_up(p, t, b) > 0.5 ? st : st.yx;
		d = texture(building_tile, g * vec2(0.7, 0.25)).r;
		amt = 0.75;
	} else if (k == 2.0) { // stone: ~3 m of fieldstone per tile, broken up by a slow second sample
		d = texture(building_tile, st * 0.34).g;
		d += 0.5 * (texture(building_tile, st * 0.083 + 0.21).g - 0.5);
		amt = 0.8;
	} else if (k == 3.0) { // roof tile: 8 columns × 8 courses per 2 m
		d = texture(building_tile, st * 0.5).b;
		amt = 1.1;
	} else if (k == 4.0) { // plaster, clay: broad trowel patches
		d = texture(building_tile, st * 0.2).a;
		d += 0.5 * (texture(building_tile, st * 0.06 + 0.53).a - 0.5);
		amt = 0.5;
	} else if (k == 5.0) { // hanji paper: faint fibre
		d = texture(building_tile, st * 0.9).a;
		amt = 0.3;
	} else if (k == 7.0) { // bamboo: fine grain along the stalk
		d = texture(building_tile, st * vec2(2.2, 0.5)).r;
		amt = 0.5;
	} else {               // painted trim, brass: light patina
		d = texture(building_tile, st * 0.5).a;
		amt = 0.5;
	}
	return col * max(1.0 + (d - 0.5) * 2.0 * amt * s, 0.0);
}
