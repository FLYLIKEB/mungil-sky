class_name GrassField
extends Node3D
## Dense meadow grass on every island: two camera-following instance grids
## (near: the original tufts at meadow.js density; middle: sparse wide clumps),
## one draw call each. Each grid cell is a fixed spot in the world with its own
## hash, so a tuft never pops: it only grows in or out with distance. Where a
## cell may grow grass, its ground height and ground colour come from the map
## tools/grass_map.py baked from the original (ground.png, height.png).
##
## The shader is the bake's own meadow program (meadow.js grassMaterial, same
## light, leaf light, moon, wind and footsteps) with its instance table swapped
## for the grid, its colour pulled towards the ground under each tuft
## (grass_match) and its normal bent towards the ground's, so grass and ground
## light alike; toon() gives it the ground's toon shading too. Its tuft is its
## own: BLADES thin tapered blades (grass.width narrows them). The baked meadow
## and clearing grass are hidden while it runs.

const MAP := "res://systems/grass/"
const NEAR_SPACING := 0.3  # m between tufts at density 1 (11 tufts/m2; meadow.js: 8.2)
const MID_SPACING := 1.0
const NEAR_WIDTH := 1.2      # tuft spread
const BLADES := 7            # thin blades per tuft
const MAX_SIDE := 256        # cap on a grid's side (instances = side²), whatever the density
const MID_WIDTH := 2.2       # clump = a tuft this much wider
const NEAR_MAX := 22.0       # m; blades give way to clumps here

var baked: BakedScene
var near: MultiMeshInstance3D
var mid: MultiMeshInstance3D
var originals: Array[GeometryInstance3D] = []
var density := -1.0
var distance := -1.0


## Builds the field from the bake's meadow program, or returns null (and leaves
## the baked grass as it is) when the bake has none or the program has changed.
## Bare boxes in the meadow (at most 4; keyed so each owner can set or clear its own): no tufts in them, a soft 0.35 m edge.
static var _bare := {}
static func bare(baked: Node, key: String, r: Rect2) -> void:
	if r.has_area():
		_bare[key] = Vector4(r.position.x, r.position.y, r.end.x, r.end.y)
	else:
		_bare.erase(key)
	var boxes := PackedVector4Array()
	for k: String in _bare:
		if boxes.size() < 4:
			boxes.append(_bare[k])
	while boxes.size() < 4:
		boxes.append(Vector4.ZERO)
	if baked and baked.has_method("set_uniform"):
		baked.call("set_uniform", &"grass_bare_boxes", boxes)


static func attach(b: BakedScene) -> GrassField:
	var tuft: MultiMeshInstance3D = null
	var grass: Array[GeometryInstance3D] = []
	for i: int in b.mesh_nodes:
		var n: GeometryInstance3D = b.mesh_nodes[i]
		if not n is MultiMeshInstance3D:
			continue
		var mm := (n as MultiMeshInstance3D).multimesh
		var mat := mm.mesh.surface_get_material(0) as ShaderMaterial
		if mat == null or not mat.shader.code.contains("float tall=abs(root.w)*farFade"):
			continue
		grass.append(n)
		if str(b.manifest.meshes[i].name).begins_with("산들풀") and (tuft == null or mm.instance_count > tuft.multimesh.instance_count):
			tuft = n
	if tuft == null:
		return null
	var src := tuft.multimesh.mesh.surface_get_material(0) as ShaderMaterial
	var code := _code(src.shader.code)
	if code == "":
		return null
	var ground := load(MAP + "ground.png") as Texture2D
	var height := load(MAP + "height.png") as Texture2D
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP + "ground.json"))
	var terrain: ShaderMaterial = null
	for m in b._all:
		if m.shader.code.contains("uniform sampler2D contactTile") and m.shader.code.contains("finishInfo=vec2(1.,0.);"):
			terrain = m
			break
	var f := GrassField.new()
	f.name = "GrassField"
	f.baked = b
	f.originals = grass
	var shader := Shader.new()
	shader.code = code
	var mats: Array[ShaderMaterial] = []
	for k in 2:
		var m := src.duplicate() as ShaderMaterial
		m.shader = shader
		m.set_shader_parameter(&"grass_ground", ground)
		m.set_shader_parameter(&"grass_height", height)
		m.set_shader_parameter(&"grass_map", Vector4(float(info.origin[0]), float(info.origin[1]), float(info.cell), 0.0))
		m.set_shader_parameter(&"grass_height_range", Vector2(float(info.height[0]), float(info.height[1])))
		m.set_shader_parameter(&"grass_pool", tuft.multimesh.instance_count)
		if terrain:
			m.set_shader_parameter(&"grainTile", terrain.get_shader_parameter(&"grainTile"))
			m.set_shader_parameter(&"contactTile", terrain.get_shader_parameter(&"contactTile"))
		for e: Array in b._moving.filter(func(x: Array) -> bool: return x[0] == src):
			b._moving.append([m, e[1], e[2], e[3]])
		b._all.append(m)
		mats.append(m)
	b._by_uniform.clear()  # set_uniform (meadowSteps, tune, Daylight) now reaches the field too
	mats[0].set_shader_parameter(&"grass_width", NEAR_WIDTH)
	CameraClear.watch(mats[0])
	CameraClear.watch(mats[1])
	mats[1].set_shader_parameter(&"grass_width", MID_WIDTH)
	var mesh := _tuft()
	f.near = f._grid(mesh, mats[0])
	f.mid = f._grid(mesh, mats[1])
	f.configure(0.0, 40.0)  # default off until the owner approves (tune grass.density default must match)
	b.add_child(f)
	return f


## density 0 turns the field off and brings the original grass back.
func configure(d: float, dist: float) -> void:
	d = clampf(d, 0.0, 4.0)
	dist = clampf(dist, 10.0, 120.0)
	if is_equal_approx(d, density) and is_equal_approx(dist, distance):
		return
	density = d
	distance = dist
	visible = d > 0.0
	for n in originals:
		n.visible = d <= 0.0
	if d <= 0.0:
		return
	var near_to := minf(NEAR_MAX, dist * 0.6)
	# near tufts fade out over the last 5 m, clumps fade in over them and out over the last quarter
	_ring(near, NEAR_SPACING / sqrt(d), near_to, Vector4(-2.0, -1.0, near_to - 5.0, near_to))
	_ring(mid, MID_SPACING / sqrt(d), dist, Vector4(near_to - 6.0, near_to - 1.0, dist * 0.75, dist))


## The ground's toon shading (render/toon) on the grass too. Toon leaves meadow programs
## alone, so the uniform name is hidden while it patches; the ink line is left out (thin blades).
func toon() -> void:
	var sh := (near.material_override as ShaderMaterial).shader
	var code := Toon.patch_code(sh.code.replace("meadowSteps", "grassSteps_"), false)
	code = code.replace("grassSteps_", "meadowSteps").replace("outgoingLight = toon_ink_line( outgoingLight, normal, vViewPosition, 1.0 );\n", "")
	if code != sh.code:
		sh.code = code


## BLADES thin blades around the tuft root: y = height fraction h (the shader's
## blade curve), xz = spread at height 1. UV = the blade's centre line at that
## height, so the shader narrows blades (grass_blade) without moving them. CUSTOM0 = ear (none).
static func _tuft() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var pos := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var levels := [[0.0, 1.0], [0.38, 0.86], [0.72, 0.52], [0.9, 0.24]]  # [h, half width share]
	for b in BLADES:
		var a := TAU * (float(b) + rng.randf() * 0.6) / float(BLADES)
		var base := Vector2(cos(a), sin(a)) * rng.randf_range(0.02, 0.2)
		var lean := Vector2(cos(a + rng.randf_range(-0.6, 0.6)), sin(a + rng.randf_range(-0.6, 0.6))) * rng.randf_range(0.12, 0.34)
		var tall := rng.randf_range(0.7, 1.08)
		var half := 0.034 * rng.randf_range(0.8, 1.15)
		var side := Vector2(-lean.y, lean.x).normalized()
		var first := pos.size()
		for lv: Array in levels:
			var h: float = lv[0]
			var c := base + lean * pow(h, 1.6)
			for sgn: float in [-1.0, 1.0]:
				var p := c + side * sgn * half * float(lv[1])
				pos.append(Vector3(p.x, h * tall, p.y))
				uv.append(c)
		var tip := base + lean
		pos.append(Vector3(tip.x, tall, tip.y))
		uv.append(tip)
		for k in 3:
			var i := first + k * 2
			idx.append_array([i, i + 1, i + 2, i + 1, i + 3, i + 2])
		idx.append_array([first + 6, first + 7, first + 8])
	var custom := PackedFloat32Array()
	custom.resize(pos.size() * 4)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


func _grid(mesh: Mesh, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 1  # not in BakedScene.SHADOW_LAYER: grass casts no shadow, as in the original
	n.extra_cull_margin = 16384.0  # the shader places every tuft around the camera
	n.set_instance_shader_parameter(&"receiveShadow", true)
	add_child(n)
	return n


func _ring(n: MultiMeshInstance3D, spacing: float, reach: float, fades: Vector4) -> void:
	spacing = maxf(spacing, 2.0 * reach / float(MAX_SIDE - 4))
	var side := int(ceil(2.0 * reach / spacing)) + 4
	var mm := n.multimesh
	if mm.instance_count != side * side:
		mm.instance_count = side * side
		var buf := PackedFloat32Array()  # identity per instance; the shader does the placing
		buf.resize(side * side * 12)
		for i in side * side:
			buf[i * 12] = 1.0
			buf[i * 12 + 5] = 1.0
			buf[i * 12 + 10] = 1.0
		mm.buffer = buf
	var m := n.material_override as ShaderMaterial
	m.set_shader_parameter(&"grass_grid", Vector2(spacing, float(side)))
	m.set_shader_parameter(&"grass_fade", fades)


const UNIFORMS := """uniform sampler2D grass_ground : filter_linear, repeat_disable;  // sRGB bytes, decoded below
uniform sampler2D grass_height : filter_nearest, repeat_disable;
uniform sampler2D grainTile : filter_linear_mipmap, repeat_enable;
uniform sampler2D contactTile : filter_linear_mipmap, repeat_disable;
uniform vec4 grass_map;
uniform vec2 grass_height_range;
uniform vec2 grass_grid;
uniform vec4 grass_fade;
uniform int grass_pool = 1;
uniform float grass_width = 1.0;
uniform float grass_match = 0.85;
uniform float grass_length = 1.0;  // tune grass.length: the new grass only (grass.height stays with the baked grass)
uniform float grass_blade = 1.0;  // tune grass.width: blade width
uniform float grass_pastel = 0.5;  // tune grass.pastel: softer, less saturated blade colour and variation
uniform float grass_tip = 0.25;  // tune grass.tip: warm bright tips and the rim light (1 = the original meadow)
uniform vec3 tune_grass = vec3(1.0);
uniform vec3 tune_grass_tint = vec3(1.0);
uniform vec2 tune_wind = vec2(0.0, 1.0);
uniform vec3 grass_bare = vec3(0.0);  // x, z, radius: no tufts here (issue 10: round the 돌탑, so its stones show as he walks up)
uniform vec4 grass_bare_boxes[4];  // each min x, min z, max x, max z (empty: max <= min): no tufts in these boxes (GrassField.bare: issue 11 the 평상, issue 12 the spears and the rebuilt house)
varying vec3 grassGround;
varying vec3 grassN;
varying float grassAO;
"""

const PLACE := """
float grass_y(vec2 xz) {
	ivec2 sz = textureSize(grass_height, 0);
	vec2 t = (xz - grass_map.xy) / grass_map.z - .5;
	vec2 f = fract(t);
	ivec2 c = ivec2(floor(t));
	float h[4];
	for (int k = 0; k < 4; k++) {
		vec4 p = texelFetch(grass_height, clamp(c + ivec2(k & 1, k >> 1), ivec2(0), sz - 1), 0);
		h[k] = (p.r * 65280. + p.g * 255.) / 65535.;
	}
	return grass_height_range.x + grass_height_range.y * mix(mix(h[0], h[1], f.x), mix(h[2], h[3], f.x), f.y);
}
vec4 grass_hash(vec2 c) {
	vec4 p = fract(vec4(c.xyxy) * vec4(.1031, .1030, .0973, .1099));
	p += dot(p, p.wzxy + 33.33);
	return fract((p.xxyz + p.yzzw) * p.zywx);
}
// One grid cell: the tuft's root, rotation and slope, a baked tuft's height and pigment. 0 = none here.
float grass_place(int id, vec3 cam, out vec4 root, out vec4 shoot, out vec3 pigment, out vec3 ground, out float ao) {
	int side = int(grass_grid.y);
	vec2 cell = floor(cam.xz / grass_grid.x) - float(side / 2) + vec2(float(id % side), float(id / side));
	vec4 r = grass_hash(cell);
	vec2 xz = (cell + r.xy) * grass_grid.x;
	vec2 uv = (xz - grass_map.xy) / (grass_map.z * vec2(textureSize(grass_ground, 0)));
	vec4 g = textureLod(grass_ground, uv, 0.);
	float e = grass_map.z;
	float y = grass_y(xz);
	vec2 slope = vec2(grass_y(xz + vec2(e, 0.)) - grass_y(xz - vec2(e, 0.)), grass_y(xz + vec2(0., e)) - grass_y(xz - vec2(0., e))) / (2. * e);
	int k = int(r.w * float(grass_pool)) % grass_pool;
	vec4 src = three_instance_fetch2(t3_instance_data, k, 0);
	vec4 turn = three_instance_fetch2(t3_instance_data, k, 1);
	pigment = three_instance_fetch2(t3_instance_data, k, 2).xyz;
	float a = fract(r.y * 17.3 + r.z * 5.1) * 6.2831853;
	shoot = vec4(cos(a), sin(a), slope);
	// thin out towards the mask edge: fewer tufts, and the ones left are shorter
	float keep = step(r.z * .999, g.a) * smoothstep(0., .55, g.a);
	if (grass_bare.z > 0.) keep *= smoothstep(grass_bare.z * .65, grass_bare.z, distance(xz, grass_bare.xy));
	for (int i = 0; i < 4; i++) { vec4 b = grass_bare_boxes[i]; if (b.z > b.x) { vec2 o = max(b.xy - xz, xz - b.zw); keep *= smoothstep(0., .35, max(o.x, o.y)); } }
	// knee-high (median ~0.37 m); always negative: no seed heads, they read as white shards in strong sun
	root = vec4(xz.x, y, xz.y, -abs(src.w) * .85 * keep * mix(.82, 1.08, fract(r.x * 7.31)));
	ground = sRGBTransferEOTF(vec4(g.rgb, 1.)).rgb * (1. + (1. - .7 * grass_pastel) * .14 * (fract(r.x * 13.7 + r.y * 7.1) - .5));  // a small tone step per tuft
	float lod = clamp(log2(max(1., distance(vec3(xz.x, y, xz.y), cam)) * .35), 0., 6.);
	ground *= 1. + (textureLod(grainTile, xz * .25, lod).a - .5) * .49;
	ao = textureLod(contactTile, (xz + vec2(128., 198.)) / 256., 0.).r;
	return keep > 0. ? 1. : 0.;
}
"""

## [find, replace] on the meadow program; every find must be there once.
const EDITS := [
	["#define three_instance_fetch(", "#define three_instance_fetch2(tex, i, slot) texelFetch(tex, ivec2((i * 3 + slot) % 2048, (i * 3 + slot) / 2048), 0)\n#define three_instance_fetch("],
	["\nvoid vertex() {", PLACE + "\nvoid vertex() {"],
	["vec4 root = three_instance_fetch(t3_instance_data, 0).xyzw;", "vec4 root; vec4 shoot; vec3 pigment; vec3 grassG; float grassO; float grassKeep = grass_place(INSTANCE_ID, CAMERA_POSITION_WORLD, root, shoot, pigment, grassG, grassO); grassGround = grassG; grassAO = grassO;"],
	["vec4 shoot = three_instance_fetch(t3_instance_data, 1).xyzw;", ""],
	["vec3 pigment = three_instance_fetch(t3_instance_data, 2).xyz;", ""],
	["transformedNormal = normalMatrix * transformedNormal;", "transformedNormal = normalMatrix * transformedNormal; grassN = normalize(transformedNormal);"],
	["float farFade=1.-smoothstep(17.,36.,distance(root.xyz,cameraPosition));", "float grassD=distance(root.xyz,cameraPosition); float farFade=grassKeep*smoothstep(grass_fade.x,grass_fade.y,grassD)*(1.-smoothstep(grass_fade.z,grass_fade.w,grassD));"],
	["float tall=abs(root.w)*farFade;", "float tall=abs(root.w)*farFade*grass_length*smoothstep(2.5,6.,grassD)*cam_clear_keep(root.xyz,cameraPosition);"],
	["vec2 local=position.xz;", "vec2 local=(UV+(position.xz-UV)*grass_blade)*grass_width;"],
	["-meadowTime*1.6);", "-meadowTime*1.6); gust*=tune_wind.y;"],
	["offset+=wind*h*h*", "wind=mat2(vec2(cos(tune_wind.x),sin(tune_wind.x)),vec2(-sin(tune_wind.x),cos(tune_wind.x)))*wind; offset+=wind*tune_grass.y*h*h*"],
	["vec3(.95,.78,.36),ear);", "vec3(.95,.78,.36),ear); bladeTone=mix(bladeTone,vec3(dot(bladeTone,vec3(.2126,.7152,.0722))),.45*grass_pastel); bladeTone=tune_grass_tint*mix(bladeTone,grassGround*mix(.78+.1*grass_pastel,1.,sqrt(h)),grass_match)*mix(vec3(1.),mix(vec3(1.32,1.26,1.),vec3(1.14),grass_pastel),h*grass_tip);  // soft root shade, the ground's colour above it"],
	["bladeMoon=meadowNight*(.35+.65*h);", "bladeMoon=meadowNight*(.35+.65*h); bladeLight*=grass_tip;"],
	["vec3 normal = normalize( cross( fdx, fdy ) );", "vec3 normal = normalize( cross( fdx, fdy ) )*faceDirection; normal = normalize(mix(normal, grassN, grass_match));  // the ground's normal: the same light and toon bands as the ground"],
	["      normal*=faceDirection;", ""],
	["vWorldPosition = worldPosition.xyz;", "vWorldPosition = worldPosition.xyz; t3_world = vWorldPosition;"],  # komorebi: the blade, not the tuft mesh at the origin
	[" vec3 outgoingLight = reflectedLight.directDiffuse", " reflectedLight.indirectDiffuse*=1.-.48*grassAO*grass_match;\n vec3 outgoingLight = reflectedLight.directDiffuse"],
]


static func _code(code: String) -> String:
	for e: Array in EDITS:
		if code.count(e[0]) != 1:
			push_warning("GrassField: meadow program changed (%s), keeping the baked grass" % e[0])
			return ""
		code = code.replace(e[0], e[1])
	var at := code.find("\nuniform ") + 1
	return code.insert(at, UNIFORMS + CameraClear.GLSL)  # night-ui 17: tall blades between the lens and the subject shrink away
