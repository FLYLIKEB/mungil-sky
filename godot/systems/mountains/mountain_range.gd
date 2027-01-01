# world.js "Two overlapping ridgelines" (48 + 65 peaks): the far mountains, redrawn as snowy ranges.
class_name MountainRange
extends RefCounted
## New far mountains (gd-mountains). Three ranges made in Blender
## (bundles/mountains/blender/make_mountains.py) ship as half-float height grids in
## ranges.json; a flat grid per range is lifted onto the original's ring in the vertex
## shader (texelFetch), so the file stays small (~200 KB) and nothing is built per vertex in script.
## Drawn with a copy of the baked land program (light, hemisphere, cloud shade, night,
## Toon, Komorebi, Look all patch it the same) plus: snow above a live snow line by
## height and slope, rock and forest below, and an aerial haze that deepens with
## distance and toward the valleys instead of the route's 193 m fog wall.
## mountain.new 0 shows the two baked ridgelines again (no rebuild, a visibility swap).

const RANGES := "res://systems/mountains/ranges.json"
# Tune keys: [description, min, max, default].
const KEYS := {
	"mountain.new": ["새 설산 켜기 (0 = 원래 뿔 모양 산, 1 = 새 설산)", 0.0, 1.0, 1.0],
	"mountain.snow": ["눈선 높이 (m, 낮을수록 눈이 많이 덮임)", -10.0, 160.0, 26.0],
	"mountain.haze": ["먼 산 대기 안개 (0 = 맑게, 1 = 기본, 2 = 짙게)", 0.0, 2.0, 1.0],
}
const MARK := "uniform sampler2D mt_height"

var on := true
var old: Array[MeshInstance3D] = []
var nodes: Array[MeshInstance3D] = []
var mats: Array[ShaderMaterial] = []
var stats := {"ranges": 0, "verts": 0, "old": 0, "ms": 0}


## Call before Tune (Toon, Komorebi and Tune patch baked._all once, before the first frame).
static func attach(b: BakedScene) -> MountainRange:
	if not FileAccess.file_exists(RANGES):
		return null
	var t0 := Time.get_ticks_msec()
	var m := MountainRange.new()
	# the two baked ridgelines: one land mesh each, 216 vertices a peak, base on y = -18
	for n: Node in b.get_children():
		var mi := n as MeshInstance3D
		if mi == null or not mi.mesh is ArrayMesh:
			continue
		var box := mi.mesh.get_aabb()
		if absf(box.position.y + 18.0) < 0.05 and box.size.x > 300.0 and (mi.mesh as ArrayMesh).surface_get_array_len(0) % 216 == 0:
			m.old.append(mi)
	if m.old.is_empty():
		push_warning("MountainRange: the baked ridgelines were not found; the new ranges are off")
		return null
	var land := m.old[0].mesh.surface_get_material(0) as ShaderMaterial
	var sh := Shader.new()
	sh.code = _code(land.shader.code)
	if sh.code == land.shader.code:
		push_warning("MountainRange: land program layout changed")
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(RANGES))
	if not data is Dictionary:
		return null
	for L: Dictionary in data.layers:
		var cols := int(L.cols)
		var rows := int(L.rows)
		var img := Image.create_from_data(cols, rows, false, Image.FORMAT_RH, Marshalls.base64_to_raw(str(L.data)))
		var mat := land.duplicate() as ShaderMaterial
		mat.shader = sh
		mat.set_shader_parameter(&"mt_height", ImageTexture.create_from_image(img))
		mat.set_shader_parameter(&"mt_ring", Vector4(float(L.d0), float(L.hw), float(L.base), float(cols)))
		mat.set_shader_parameter(&"mt_rows", float(rows))
		for e: Array in b._moving.filter(func(x: Array) -> bool: return x[0] == land):
			b._moving.append([mat, e[1], e[2], e[3]])
		b._all.append(mat)
		var plane := PlaneMesh.new()  # vertex (i, j) has UV (i / (cols - 1), j / (rows - 1)): the grid texel
		plane.subdivide_width = cols - 2
		plane.subdivide_depth = rows - 2
		var mi := MeshInstance3D.new()
		mi.name = "먼 산 " + str(L.name)  # a direct child of the bake: Toon counts it as scenery
		mi.mesh = plane
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = m.old[0].layers
		var r := float(L.d0) + float(L.hw) + 80.0
		mi.custom_aabb = AABB(Vector3(-r, float(L.base) - 2.0, -r - 70.0), Vector3(2.0 * r, float(L.top) + 4.0, 2.0 * r))
		mi.set_instance_shader_parameter(&"receiveShadow", false)  # world.js: the ridgelines never took shadows
		b.add_child(mi)
		m.nodes.append(mi)
		m.mats.append(mat)
		m.stats.verts += cols * rows
	b._by_uniform.clear()
	m.stats.ranges = m.nodes.size()
	m.stats.old = m.old.size()
	m.configure(true, float(KEYS["mountain.snow"][3]), float(KEYS["mountain.haze"][3]))
	m.stats.ms = Time.get_ticks_msec() - t0
	print("MountainRange ", m.stats)
	return m


## mountain.new / mountain.snow / mountain.haze (uniforms only: no recompile).
func configure(new_on: bool, snow: float, haze: float) -> void:
	on = new_on
	for n in old:
		n.visible = not on
	for n in nodes:
		n.visible = on
	for mt in mats:
		mt.set_shader_parameter(&"mt_snow", snow)
		mt.set_shader_parameter(&"mt_haze", haze)


## The land program with the ring lift, snow, rock and forest, and the mountain haze.
static func _code(src: String) -> String:
	var code := src
	var at := code.find("\nuniform ") + 1
	if at <= 0 or not code.contains(" vColor.rgb *= color;") or not code.contains("diffuseColor *= vColor;") \
			or not code.contains("float fogFactor = smoothstep( fogNear, fogFar, vFogDepth );"):
		return src
	code = code.insert(at, MARK + """ : filter_nearest;
// biome_on: systems/biomes skips this program (the ranges have their own snow line)
uniform vec4 mt_ring = vec4(128.0, 20.0, -18.0, 2.0); // centre distance, half width, base y, columns
uniform float mt_rows = 2.0;
uniform float mt_snow = 46.0;
uniform float mt_haze = 1.0;
varying vec3 mt_w;
varying vec3 mt_up;
float mt_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)), dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + vec2(1.0), vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}
float mt_h(ivec2 c) {
	int cols = int(mt_ring.w) - 1; // the last column repeats the first: a closed ring
	return texelFetch(mt_height, ivec2((c.x % cols + cols) % cols, clamp(c.y, 0, int(mt_rows) - 1)), 0).r;
}
vec3 mt_at(vec2 cs, float row, float h) { // cs = (cos, sin) of the column's angle
	float d = mt_ring.x + mt_ring.y * (-1.0 + 2.0 * clamp(row, 0.0, mt_rows - 1.0) / (mt_rows - 1.0));
	return vec3(d * cs.x, mt_ring.z + h, (d + 66.0) * cs.y - 70.0);
}
""")
	code = code.replace("void vertex() {\n", """void vertex() {
	{
		ivec2 mt_c = ivec2(round(UV * vec2(mt_ring.w - 1.0, mt_rows - 1.0)));
		float mt_da = 6.2831853 / (mt_ring.w - 1.0);
		float mt_a = mt_da * float(mt_c.x);
		vec2 mt_cs = vec2(cos(mt_a), sin(mt_a));
		vec2 mt_r = vec2(cos(mt_da), sin(mt_da)); // neighbours: the angle +- one column, no more trig
		vec2 mt_next = vec2(mt_cs.x * mt_r.x - mt_cs.y * mt_r.y, mt_cs.y * mt_r.x + mt_cs.x * mt_r.y);
		vec2 mt_prev = vec2(mt_cs.x * mt_r.x + mt_cs.y * mt_r.y, mt_cs.y * mt_r.x - mt_cs.x * mt_r.y);
		float mt_row = float(mt_c.y);
		vec3 mt_p = mt_at(mt_cs, mt_row, mt_h(mt_c));
		vec3 mt_n3 = cross(mt_at(mt_cs, mt_row + 1.0, mt_h(mt_c + ivec2(0, 1))) - mt_at(mt_cs, mt_row - 1.0, mt_h(mt_c - ivec2(0, 1))),
			mt_at(mt_next, mt_row, mt_h(mt_c + ivec2(1, 0))) - mt_at(mt_prev, mt_row, mt_h(mt_c - ivec2(1, 0))));
		mt_n3 = normalize(mt_n3) * sign(mt_n3.y + 1e-6);
		VERTEX = mt_p;
		NORMAL = mt_n3;
		mt_w = mt_p;
		mt_up = mt_n3;
	}
""")
	# albedo (linear): forest below, rock on steep ground and near the top, snow above the line
	code = code.replace("diffuseColor *= vColor;", """diffuseColor *= vColor;
 float mt_s = 0.0;
 {
	float up = normalize(mt_up).y;
	float y = mt_w.y;
	float n = 0.65 * mt_noise(mt_w.xz / 9.0) + 0.35 * mt_noise(mt_w.xz / 3.1 + 7.0);
	float snow = smoothstep(mt_snow - 5.0, mt_snow + 5.0, y + (n - 0.5) * 20.0 + up * 6.0) * smoothstep(0.02, 0.26, up + 0.2 * n);
	float rock = max(smoothstep(0.7, 0.9, 1.0 - up + 0.2 * n), smoothstep(mt_snow - 36.0, mt_snow - 16.0, y + n * 12.0));
	vec3 forest = mix(vec3(0.035, 0.1, 0.06), vec3(0.085, 0.17, 0.06), n);
	vec3 stone = mix(vec3(0.07, 0.085, 0.13), vec3(0.16, 0.17, 0.2), n);
	diffuseColor.rgb = mix(mix(forest, stone, rock), vec3(0.95, 0.96, 1.0), snow);
	mt_s = snow;
 }""")
	# aerial haze: deeper with distance and low in the valleys; summits stay clear against the sky
	code = code.replace("float fogFactor = smoothstep( fogNear, fogFar, vFogDepth );",
		"float fogFactor = clamp(mt_haze * (0.7 * (1.0 - 0.5 * mt_s) * (1.0 - exp(-vFogDepth / 220.0)) + 0.45 * (1.0 - smoothstep(mt_ring.z + 4.0, mt_ring.z + 46.0, mt_w.y))), 0.0, 0.9);")
	code = code.replace(" t3_frag.rgb = mix( t3_frag.rgb, fogColor, fogFactor );", " t3_frag.rgb = mix( t3_frag.rgb, fogColor * vec3(0.84, 0.93, 1.08), fogFactor );")  # a bluer air
	return code
