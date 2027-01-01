# contour.js brush + meadow.js grassMaterial/createMeadow, restyled: the "새 모습" Look profile.
class_name LookLayer
extends Node
## Draws on top of a loaded BakedScene without changing render/three:
##  - every opaque object material: cel steps, cool shade, rim (spliced into a
##    copy of its generated shader) and a stencil mark meaning "ink line here";
##  - one outline pass + one grade pass inside the 3D view;
##  - a companion MultiMesh of finer extra tufts beside each grass batch.
## On Look.Profile.ORIGINAL it changes nothing; it follows Look.profile_changed,
## restoring the original shaders and hiding its nodes when switched back.

const OUTLINE_SHADER := preload("res://render/look/look_outline.gdshader")
const GRADE_SHADER := preload("res://render/look/look_grade.gdshader")
const THREE_INCLUDE := "#include \"res://render/three/three.gdshaderinc\""
const LOOK_INCLUDE := "\n#include \"res://render/look/look.gdshaderinc\""
const INK := 1        # stencil: object, gets the object line
const CLEAN := 2      # stencil: opaque but never inked (grass, sky, water, unlit)
const INK_LIVING := 3 # stencil: character or animal, gets the character line

static var _globals_added := false
var view: ThreeView
var baked: BakedScene
var cam: Camera3D
var outline := ShaderMaterial.new()         # objects (stencil INK)
var outline_living := ShaderMaterial.new()  # characters and animals (stencil INK_LIVING)
var grade := ShaderMaterial.new()
var stats: Dictionary = {"inked": 0, "living": 0, "clean": 0, "cel": 0, "grass_base": 0, "grass_extra": 0}
var _built := false
var _variants: Dictionary = {}    # [Shader, living] -> restyled Shader
var _originals: Dictionary = {}   # ShaderMaterial -> its original Shader
var _restyled: Dictionary = {}    # ShaderMaterial -> its restyled Shader
var _quads: Array[MeshInstance3D] = []  # grade, outline, outline_living
var _added: Array[Node3D] = []    # quads and extra grass nodes
var _tuft_cache: Dictionary = {}  # grass material -> fine tuft mesh
var _hidden: Array[Node3D] = []   # original nodes the new look redraws (shown again on "original")
var _spots := PackedVector3Array()  # extra tuft roots chosen for wildflowers
var _compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"  # web and phone
var _skip := PackedStringArray()    # debug --look_skip=stencil,grass,post,cel: leave that part out


## Call after the bake is in the view and the camera is placed. Reads
## --look=new|original, --quality=high|medium|low, --outline=all|characters|none.
static func apply(three_view: ThreeView, scene: BakedScene, camera: Camera3D) -> LookLayer:
	if Probe.args.has("quality"):
		Look.new_style.quality = Probe.value("quality")
	if Probe.args.has("outline"):
		Look.new_style.outline_level = Probe.value("outline")
	if Probe.args.has("look"):
		Look.set_profile(Look.Profile.NEW if Probe.value("look") == "new" else Look.Profile.ORIGINAL)
	var layer := LookLayer.new()
	if Probe.args.has("look_skip"):
		layer._skip = Probe.value("look_skip").split(",")
	layer.name = "LookLayer"
	layer.view = three_view
	layer.baked = scene
	layer.cam = camera
	three_view.add_child(layer)
	return layer


func _ready() -> void:
	Look.profile_changed.connect(_follow)
	_follow()


func _follow() -> void:
	var on := Look.profile == Look.Profile.NEW
	if on and not _built:
		_build()
	elif _built:
		for m: ShaderMaterial in _originals:
			m.shader = _restyled[m] if on else _originals[m]
		for n: Node3D in _added:
			n.visible = on
		for n: Node3D in _hidden:
			n.visible = not on
		if on:
			set_outline_level(str(Look.style("outline_level")))


func _build() -> void:
	_built = true
	_globals()
	var q: Dictionary = (Look.style("qualities") as Dictionary)[Look.style("quality")]
	var extra := mini(int(q.grass_extra), int(Look.style("grass_density")) - 1)
	if _skip.has("grass"):
		extra = 0
	var nodes := baked.find_children("*", "GeometryInstance3D", true, false)
	var living := {}  # materials of characters and animals
	var clean := {}   # materials never inked although opaque (wildflowers belong to the meadow)
	var hero := {}    # materials of the character.js rig (문길): the new light only lightly
	var names: Array = (Look.style("outline") as Dictionary).characters
	for node: Node in nodes:
		var who := str(node.name)
		var is_rig := node.get_parent() != baked  # character.js rigs: meshes hang off joints
		var is_living := is_rig
		for n: String in names:
			is_living = is_living or who.begins_with(n)
		for m: ShaderMaterial in _materials(node as GeometryInstance3D):
			if is_living or m.shader.code.contains("widthInk"):  # contour.js brush: the original inks these
				living[m] = true
			if is_rig:
				hero[m] = true
			if who.begins_with("들꽃"):
				clean[m] = true
	for node: Node in nodes:
		for m: ShaderMaterial in _materials(node as GeometryInstance3D):
			if not _originals.has(m):
				_originals[m] = m.shader
				_restyled[m] = _patch(m.shader, living.has(m), hero.has(m), clean.has(m))
				m.shader = _restyled[m]
		if node is MultiMeshInstance3D:
			await _densify(node as MultiMeshInstance3D, extra)
	for node: Node in nodes:
		if str(node.name) == "들꽃" and node is MultiMeshInstance3D and extra > 0:
			_flowers(node as MultiMeshInstance3D)
			break
	var o: Dictionary = Look.style("outline")
	var ink: Color = Look.style("outline_color")
	var living_shader := Shader.new()
	living_shader.code = OUTLINE_SHADER.code.replace("compare_equal, %d;" % INK, "compare_equal, %d;" % INK_LIVING)
	var object_shader: Shader = OUTLINE_SHADER
	if _skip.has("stencil_read"):  # debug: ink wherever depth says so, no stencil test
		object_shader = Shader.new()
		object_shader.code = OUTLINE_SHADER.code.replace("stencil_mode read, compare_equal, %d;" % INK, "")
		living_shader.code = living_shader.code.replace("stencil_mode read, compare_equal, %d;" % INK_LIVING, "")
	for pair: Array in [[outline, object_shader, -127], [outline_living, living_shader, -126]]:
		var mat: ShaderMaterial = pair[0]
		mat.shader = pair[1]
		mat.render_priority = pair[2]
		mat.set_shader_parameter(&"ink", Vector3(ink.r, ink.g, ink.b))
		mat.set_shader_parameter(&"fade", o.fade)
		mat.set_shader_parameter(&"edge", o.edge)
		mat.set_shader_parameter(&"ridge", float(o.ridge) if q.creases else 0.0)
		mat.set_shader_parameter(&"jump", o.jump)
	var g: Dictionary = Look.style("post")
	var air: Color = g.air
	grade.shader = GRADE_SHADER
	grade.render_priority = -128
	grade.set_shader_parameter(&"air", Vector4(air.r, air.g, air.b, 0.0 if _skip.has("air") else float(g.air_amount)))
	grade.set_shader_parameter(&"air_range", g.air_range)
	grade.set_shader_parameter(&"air_tint", g.air_tint)
	grade.set_shader_parameter(&"saturation", g.saturation)
	grade.set_shader_parameter(&"taps", q.bloom_taps)
	var lift: Color = g.lift
	var gain: Color = g.gain
	grade.set_shader_parameter(&"lift", Vector3(lift.r, lift.g, lift.b))
	grade.set_shader_parameter(&"gain", Vector3(gain.r, gain.g, gain.b))
	grade.set_shader_parameter(&"contrast", g.contrast)
	for mat: ShaderMaterial in [grade, outline, outline_living]:
		var quad := _screen_quad(mat)
		quad.visible = not (_skip.has("post") if mat == grade else _skip.has("stencil") or _compat)
		cam.add_child(quad)
		_added.append(quad)
		_quads.append(quad)
	view.viewport.size_changed.connect(_resize)
	_resize()
	set_outline_level(str(Look.style("outline_level")))
	print("LOOK ", Look.style("quality"), " ", stats)


## all | characters | none (Look outline_levels): ink on objects and on the living.
func set_outline_level(level: String) -> void:
	Look.new_style.outline_level = level
	var k: Vector2 = (Look.style("outline_levels") as Dictionary)[level]
	var a: float = (Look.style("outline_color") as Color).a
	outline.set_shader_parameter(&"strength", a * k.x)
	outline_living.set_shader_parameter(&"strength", a * k.y)
	RenderingServer.global_shader_parameter_set(&"look_ink_level", Vector2(a * k.x, a * k.y))
	_quads[1].visible = k.x > 0.0 and not _skip.has("stencil") and not _compat
	_quads[2].visible = k.y > 0.0 and not _skip.has("stencil") and not _compat


func _resize() -> void:
	var size := Vector2(view.viewport.size)
	var px := Vector2(1.0 / maxf(size.x, 1.0), 1.0 / maxf(size.y, 1.0))
	var scale := size.y / 800.0
	for mat: ShaderMaterial in [outline, outline_living]:
		mat.set_shader_parameter(&"pixel", px)
		mat.set_shader_parameter(&"width", maxf(1.0, float(Look.style("outline_width")) * scale))
	grade.set_shader_parameter(&"pixel", px)
	var g: Dictionary = Look.style("post")
	grade.set_shader_parameter(&"bloom", Vector3(g.bloom_threshold, g.bloom_strength, float(g.bloom_radius_px) * scale))


func _screen_quad(mat: ShaderMaterial) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.position = Vector3(0, 0, -1)
	mi.extra_cull_margin = 16384.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 1
	return mi


func _globals() -> void:
	var c: Dictionary = Look.style("cel")
	var gr: Dictionary = Look.style("grass")
	var shade: Color = c.shade
	var rim: Color = c.rim
	var root: Color = gr.root
	var tip: Color = gr.tip
	var edges: Vector2 = c.edges
	var ink: Color = Look.style("outline_color")
	var o: Dictionary = Look.style("outline")
	var values := {
		&"look_cel": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(edges.x, edges.y, c.soft, c.mid)],
		&"look_cel_top": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, c.top],
		&"look_shadow_band": [RenderingServer.GLOBAL_VAR_TYPE_VEC2, c.shadow_band],
		&"look_shade": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(shade.r, shade.g, shade.b, c.shade_amount)],
		&"look_rim": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(rim.r, rim.g, rim.b, c.rim_amount)],
		&"look_ambient": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, c.ambient],
		&"look_grass_root": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(root.r, root.g, root.b)],
		&"look_grass_tip": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(tip.r, tip.g, tip.b)],
		&"look_grass_wave": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, gr.wave],
		&"look_dense_fade": [RenderingServer.GLOBAL_VAR_TYPE_VEC2, gr.fade],
		&"look_grass_sat": [RenderingServer.GLOBAL_VAR_TYPE_FLOAT, gr.saturation],
		&"look_paint": [RenderingServer.GLOBAL_VAR_TYPE_VEC3, c.paint],
		&"look_ink": [RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(ink.r, ink.g, ink.b, o.brush)],
		&"look_ink_level": [RenderingServer.GLOBAL_VAR_TYPE_VEC2, Vector2.ONE],
		&"look_ink_fade": [RenderingServer.GLOBAL_VAR_TYPE_VEC2, o.fade],
	}
	for k: StringName in values:
		var e: Array = values[k]
		if _globals_added:
			RenderingServer.global_shader_parameter_set(k, e[1])
		else:
			RenderingServer.global_shader_parameter_add(k, e[0], e[1])
	_globals_added = true


static func _materials(node: GeometryInstance3D) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var mesh: Mesh = null
	if node is MeshInstance3D:
		mesh = (node as MeshInstance3D).mesh
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh:
		mesh = (node as MultiMeshInstance3D).multimesh.mesh
	if mesh:
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i) as ShaderMaterial
			if m and m.shader:
				out.append(m)
	return out


## One restyled copy per generated program. Splices are text replacements on
## three's own chunk lines; a program without the line just keeps that part.
func _patch(src: Shader, living: bool, hero := false, clean := false) -> Shader:
	var key := [src, living, hero, clean]
	if _variants.has(key):
		return _variants[key]
	var code := src.code
	var out := src
	if code.contains(THREE_INCLUDE):
		var first := code.get_slice("\n", 0)
		var type := first.get_slice("(", 1).get_slice(")", 0)
		var opaque := not code.contains("blend_") and not code.contains("ALPHA")
		var grass := code.contains("meadowSteps")
		var skip := false
		for u: String in (Look.style("outline") as Dictionary).skip_uniforms:
			skip = skip or code.contains("uniform vec3 %s" % u) or code.contains(" %s[" % u)
		var mix_line := "\n#define LOOK_MIX %.3f" % float(Look.style("cel").hero_mix) if hero else ""
		code = code.replace(THREE_INCLUDE, THREE_INCLUDE + mix_line + LOOK_INCLUDE)
		if opaque and not _skip.has("stencil"):  # Compatibility: no stencil, the brush below inks instead
			var mark := INK if (Look.style("outline_targets") as Array).has(type) and not skip and not clean else CLEAN
			if mark == INK and living:
				mark = INK_LIVING
			stats[{INK: "inked", INK_LIVING: "living", CLEAN: "clean"}[mark]] += 1
			if not _compat:
				var rm := code.find("render_mode")
				var eol := code.find("\n", rm)
				code = code.insert(eol + 1, "stencil_mode write, compare_always, %d;\n" % mark)
			elif mark != CLEAN and not code.contains("widthInk"):  # contour.js materials keep their own brush
				code = code.replace("t3_frag = vec4( outgoingLight, diffuseColor.a );",
					"outgoingLight = look_ink_line( outgoingLight, diffuseColor.rgb, normal, vViewPosition, look_ink_level.%s );\nt3_frag = vec4( outgoingLight, diffuseColor.a );" % ("y" if mark == INK_LIVING else "x"))
		if grass:
			code = _grass_code(code)
		elif opaque and code.contains("RE_Direct_Lambert( directLight") and not _skip.has("cel"):
			stats.cel += 1
			code = code.replace("float dotNL = clamp( dot( geometryNormal, directLight.direction ), 0.0, 1.0 );",
				"float dotNL = look_cel_nl( dot( geometryNormal, directLight.direction ) );")
			code = code.replace("return mix( 1.0, shadow, shadowIntensity );",
				"return look_shadow_step( mix( 1.0, shadow, shadowIntensity ) );")
			code = code.replace("vec3 outgoingLight = reflectedLight.directDiffuse + reflectedLight.indirectDiffuse + totalEmissiveRadiance;",
				"vec3 outgoingLight = look_light( reflectedLight.directDiffuse, reflectedLight.indirectDiffuse, totalEmissiveRadiance, diffuseColor.rgb, normal, vViewPosition, t3_world );")
		out = Shader.new()
		out.code = code
	_variants[key] = out
	return out


## meadow.js grassMaterial blades: rolling wave and sheen, root→tip tones, and
## a per-node offset into the instance table so a companion MultiMesh of
## extra tufts can share the original material (clock, wind, footsteps).
static func _grass_code(code: String) -> String:
	code = code.replace("uniform sampler2D t3_instance_data", "instance uniform int look_offset = 0;\nuniform sampler2D t3_instance_data")
	code = code.replace("(INSTANCE_ID * ", "((INSTANCE_ID + look_offset) * ")
	code = code.replace("float farFade=1.-smoothstep(17.,36.,distance(root.xyz,cameraPosition));",
		"float farFade=1.-smoothstep(17.,36.,distance(root.xyz,cameraPosition));\n" +
		"      if(look_offset>0 && fract(sin(float(INSTANCE_ID)*12.9898)*43758.5453)>1.-smoothstep(look_dense_fade.x,look_dense_fade.y,distance(root.xyz,cameraPosition))) farFade=0.;")
	code = code.replace("float gust=sin(dot(field,vec2(.32,.17))-meadowTime*1.6);",
		"float roll=look_roll(field,meadowTime);\n      float gust=sin(dot(field,vec2(.32,.17))-meadowTime*1.6)+look_grass_wave.x*roll;")
	code = code.replace("vec3(.32,.56,.73),vec3(1.48,1.39,.99),h)", "look_grass_root,look_grass_tip,h*h)")  # only the sunlit tip goes bright
	code = code.replace("bladeTone=mix(pigment*", "bladeTone=mix(pigment*")
	code = code.replace(",vec3(.95,.78,.36),ear);", ",vec3(.95,.78,.36),ear);\n      bladeTone=mix(vec3(dot(bladeTone,vec3(.3,.59,.11))),bladeTone,look_grass_sat);")
	if (Look.style("grass") as Dictionary).terrain_light:
		# Light every blade with the ground normal meadow.js already builds from the slope.
		code = code.replace("instance uniform int look_offset = 0;", "instance uniform int look_offset = 0;\nvarying vec3 look_ground;")
		code = code.replace("transformedNormal = normalMatrix * transformedNormal;", "transformedNormal = normalMatrix * transformedNormal;\nlook_ground = transformedNormal;")
		code = code.replace("vec3 normal = normalize( cross( fdx, fdy ) );", "vec3 normal = normalize( look_ground );")
		code = code.replace("      normal*=faceDirection;\n", "")
	code = code.replace("bladeMoon=meadowNight*(.35+.65*h);",
		"bladeMoon=meadowNight*(.35+.65*h);\n      bladeLight+=h*h*look_grass_wave.w*roll*(1.-meadowNight);")
	return code


## The float table of a data texture. Desktop GL and Forward+ read it back as is; WebGL
## (GLES3 without glGetTexImage) reads textures back as 8-bit RGBA, which clamped every
## tuft root into 0..1 and wiped the meadow on the web. There, one ONCE-drawn viewport
## writes each float's bits as four bytes, which RGBA8 reads back exactly.
func _floats(tex: Texture2D) -> PackedFloat32Array:
	if not (OS.has_feature("web") or _skip.has("readback")):  # --look_skip=readback: test the web path
		return tex.get_image().get_data().to_float32_array()
	var w := tex.get_width()
	var h := tex.get_height()
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
render_mode blend_disabled, unshaded;
uniform sampler2D src : filter_nearest;
void fragment() {
	ivec2 p = ivec2(floor(FRAGCOORD.xy));
	int f = p.y * %d + p.x;  // output pixel f = float f of the table
	int t = f / 4;
	int c = f - t * 4;
	vec4 v = texelFetch(src, ivec2(t %% %d, t / %d), 0);
	uint u = floatBitsToUint(c == 0 ? v.x : c == 1 ? v.y : c == 2 ? v.z : v.w);
	COLOR = vec4(uvec4(u & 255u, (u >> 8u) & 255u, (u >> 16u) & 255u, u >> 24u)) / 255.0;
}""" % [w, w, w]
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter(&"src", tex)
	var vp := SubViewport.new()
	vp.size = Vector2i(w, h * 4)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var rect := ColorRect.new()
	rect.material = mat
	rect.size = Vector2(vp.size)
	vp.add_child(rect)
	add_child(vp)
	await RenderingServer.frame_post_draw  # one real frame: forced draws skip a new viewport
	var img := vp.get_texture().get_image()
	vp.queue_free()
	var out := img.get_data().to_float32_array()  # RGBA8 bytes in table order
	if _skip.has("readback"):  # native check of the web path against the direct read
		var ref := tex.get_image().get_data().to_float32_array()
		var bad := 0
		for i in ref.size():
			bad += 0 if ref[i] == out[i] or (is_nan(ref[i]) and is_nan(out[i])) else 1
		print("LOOK readback %dx%d floats %d/%d mismatched %d" % [w, h, out.size(), ref.size(), bad])
	return out


## Extra tufts beside the original ones (meadow.js createMeadow on the hills,
## world.js blades on the village tops), drawn by a companion MultiMesh with a
## finer tuft. A new root is kept only where the 3×3 occupancy cells around it
## all hold original roots, so routes, plots, hearths and the stream stay clear
## (and the meadow.js stream gap test passes). The original node, its instance
## count and order are untouched; the extras are appended to its table.
func _densify(mmi: MultiMeshInstance3D, extra: int) -> void:
	var mm := mmi.multimesh
	if extra <= 0 or mm == null or mm.mesh == null or mm.mesh.get_surface_count() == 0:
		return
	var mat := mm.mesh.surface_get_material(0) as ShaderMaterial
	if mat == null or not mat.shader.code.contains("look_offset"):
		return
	var tex := mat.get_shader_parameter(&"t3_instance_data") as Texture2D
	if tex == null:
		return
	var hill := str(mmi.name).begins_with("산들풀 ")  # meadow.js names each island's batch '산들풀 '+i
	var island := str(mmi.name).get_slice(" ", 1).to_int() if hill else -1
	var src: PackedFloat32Array = await _floats(tex)
	var n := mm.instance_count
	var slots := 3  # root, shoot, pigment (to-godot.cjs perInstance order)
	var gr: Dictionary = Look.style("grass")
	var cell: float = gr.cell
	var jitter: float = gr.jitter
	var occupied: Dictionary = {}
	for i in n:
		var b := i * slots * 4
		occupied[Vector2i(floori(src[b] / cell), floori(src[b + 2] / cell))] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 80743 + n
	var add := PackedFloat32Array()
	for round in extra:
		for i in n:
			var b := i * slots * 4
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * jitter
			var x := src[b] + cos(a) * r
			var z := src[b + 2] + sin(a) * r
			var c := Vector2i(floori(x / cell), floori(z / cell))
			var inside := 0
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					inside += 1 if occupied.has(c + Vector2i(dx, dz)) else 0
			var edge := inside < 9
			if edge:
				# Border: short tufts close to their source blend the original edge (no leak onto routes).
				r = sqrt(rng.randf()) * float(gr.edge_jitter)
				x = src[b] + cos(a) * r
				z = src[b + 2] + sin(a) * r
			if not occupied.has(Vector2i(floori(x / cell), floori(z / cell))) or (hill and Terrain.gap(island, x, z) > -0.55):
				continue
			var y := Terrain.height(island, x, z) if hill else src[b + 1]
			var sx := (Terrain.height(island, x + 0.095, z) - y) / 0.095 if hill else 0.0
			var sz := (Terrain.height(island, x, z + 0.095) - y) / 0.095 if hill else 0.0
			var facing := rng.randf() * TAU
			# Height and tone vary per tuft; the size keeps the source's sign (meadow.js reeds).
			var size := src[b + 3] * float(gr.size) * (0.62 + 0.62 * rng.randf()) * (float(gr.edge_size) if edge else 1.0)
			var tone := 0.84 + 0.3 * rng.randf()
			var dry := rng.randf() * float(gr.dry)
			if not edge and rng.randf() < float(gr.flowers):
				_spots.append(Vector3(x, y, z))
			add.append_array([x, y, z, size, cos(facing), sin(facing), sx, sz,
				(src[b + 8] + dry * 0.25) * tone, (src[b + 9] + dry * 0.12) * tone, src[b + 10] * tone * (1.0 - dry * 0.4), 0.0])
	var added := add.size() / (slots * 4)
	if added == 0:
		return
	# Spatial chunks: one companion node per `chunk` metres, each with its own bounds, so the
	# renderer culls what is off screen and no single draw carries a whole hill (WebGL lost its
	# context on one huge draw). A chunk's tufts sit together in the table after the originals.
	var size := float(gr.get("chunk", 12.0))
	var groups := {}
	for i in added:
		var b := i * slots * 4
		var key := Vector2i(floori(add[b] / size), floori(add[b + 2] / size))
		if not groups.has(key):
			groups[key] = []  # Array, not PackedInt32Array: packed arrays are copied on read
		(groups[key] as Array).append(i)
	var data := src.slice(0, n * slots * 4)
	var stride := slots * 4
	var tuft := _fine_tuft(mat)
	var start := n
	for key: Vector2i in groups:
		var ids: Array = groups[key]
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for i: int in ids:
			data.append_array(add.slice(i * stride, (i + 1) * stride))
			var p := Vector3(add[i * stride], add[i * stride + 1], add[i * stride + 2])
			lo = lo.min(p)
			hi = hi.max(p)
		var mm_chunk := MultiMesh.new()
		mm_chunk.transform_format = MultiMesh.TRANSFORM_3D
		mm_chunk.mesh = tuft
		mm_chunk.instance_count = ids.size()
		var buf := PackedFloat32Array()
		buf.resize(ids.size() * 12)
		for i in ids.size():
			buf[i * 12] = 1.0
			buf[i * 12 + 5] = 1.0
			buf[i * 12 + 10] = 1.0
		mm_chunk.buffer = buf
		var node := MultiMeshInstance3D.new()
		node.name = "%s look %d,%d" % [mmi.name, key.x, key.y]
		node.multimesh = mm_chunk
		# Tufts are drawn at their table position (identity instances, world space).
		var parent := mmi.get_parent() as Node3D  # the chunk is mmi's sibling: bounds in the parent's space
		var inv := parent.global_transform.affine_inverse() if parent else Transform3D.IDENTITY
		node.custom_aabb = AABB(inv * lo - Vector3(0.8, 0.2, 0.8), Vector3.ZERO).expand(inv * hi + Vector3(0.8, 1.6, 0.8))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.layers = mmi.layers & 1  # never in the shadow pass
		node.set_instance_shader_parameter(&"look_offset", start)
		node.set_instance_shader_parameter(&"receiveShadow", true)
		mmi.add_sibling(node)
		_added.append(node)
		start += ids.size()
	var total := start
	var h := ceili(total * slots / 2048.0)
	data.resize(2048 * h * 4)
	mat.set_shader_parameter(&"t3_instance_data", ImageTexture.create_from_image(Image.create_from_data(2048, h, false, Image.FORMAT_RGBAF, data.to_byte_array())))
	stats.grass_base += n
	stats.grass_extra += added
	stats["grass_chunks"] = int(stats.get("grass_chunks", 0)) + groups.size()


## meadow.js tuft(), finer: more blades, each about 60% as wide, heights
## spread wider. Same vertex layout (position + `ear` in CUSTOM0).
func _fine_tuft(mat: ShaderMaterial) -> ArrayMesh:
	if _tuft_cache.has(mat):
		return _tuft_cache[mat]
	var gr: Dictionary = Look.style("grass")
	var blades: int = gr.blades
	var w: float = gr.blade_width
	var pos := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in blades:
		var a := j * 2.4
		var c := cos(a)
		var s := sin(a)
		var h := 0.5 + 0.5 * fposmod(j * 0.618, 1.0)
		var r0 := 0.04 + 0.16 * fposmod(j * 0.37, 1.0)
		var k := pos.size()
		for e: Vector3 in [Vector3(r0, 0.0, 0.056 * w), Vector3(r0 + 0.094, 0.56, 0.042 * w)]:
			pos.append(Vector3(e.x * c - e.z * s, h * e.y, e.x * s + e.z * c))
			pos.append(Vector3(e.x * c + e.z * s, h * e.y, e.x * s - e.z * c))
		pos.append(Vector3((r0 + 0.32) * c, h, (r0 + 0.32) * s))
		# three's counter-clockwise triangles, wound clockwise for Godot.
		idx.append_array([k, k + 2, k + 1, k + 2, k + 3, k + 1, k + 2, k + 4, k + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_INDEX] = idx
	var ear := PackedFloat32Array()
	ear.resize(pos.size() * 4)
	arrays[Mesh.ARRAY_CUSTOM0] = ear
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0, mat)
	_tuft_cache[mat] = mesh
	return mesh

## Wildflowers: meadow.js 들꽃 is five flat triangles hanging in the air, which
## reads as cut paper up close. The new look gives every head (the original
## ones and the extra clumps) cupped, rounded petals shading into a warm heart,
## and hangs it on a thin stem that sinks into the grass. Same material, so the
## light, shadows and fog match the rest of the meadow.
func _flowers(template: MultiMeshInstance3D) -> void:
	var src := template.multimesh
	if src == null:
		return
	var gr: Dictionary = Look.style("grass")
	var tones: Array = gr.flower_tones
	var size := float(gr.flower_size)
	var head := _flower_head(gr.flower_heart)
	var stem := _flower_stem()
	var mat := src.mesh.surface_get_material(0)
	head.surface_set_material(0, mat)
	stem.surface_set_material(0, mat)
	var heads: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i in src.instance_count:  # the original heads keep their place and tone
		heads.append(src.get_instance_transform(i))
		colors.append(src.get_instance_color(i) if src.use_colors else Color.WHITE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 271
	for p: Vector3 in _spots:
		var h := rng.randf()
		var tone: Color = tones[rng.randi() % tones.size()]
		for f in 5:
			var a := f * 2.4 + h * 9.0
			var d := 0.12 + 0.3 * fposmod(f * 0.618 + h, 1.0)
			var basis := Basis.from_euler(Vector3(0.25 * sin(a), a, 0.25 * cos(a)), EULER_ORDER_XYZ).scaled(Vector3.ONE * (0.8 + 0.5 * fposmod(f * 0.71 + h, 1.0)))
			heads.append(Transform3D(basis, p + Vector3(d * cos(a), 0.16 + 0.13 * fposmod(f * 0.37 + h, 1.0), d * sin(a))))
			colors.append(tone)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = head
	mm.instance_count = heads.size()
	var stems := MultiMesh.new()
	stems.transform_format = MultiMesh.TRANSFORM_3D
	stems.use_colors = true
	stems.mesh = stem
	stems.instance_count = heads.size()
	var stem_tone: Color = gr.flower_stem
	for i in heads.size():
		var t := heads[i]
		var s := t.basis.get_scale().x * size
		var tilt := t.basis.orthonormalized()
		mm.set_instance_transform(i, Transform3D(tilt.scaled(Vector3.ONE * s), t.origin - Vector3(0, 0.04, 0)))
		mm.set_instance_color(i, colors[i])
		var e := tilt.get_euler()
		var lean := Basis.from_euler(Vector3(e.x * 0.5, e.y, e.z * 0.5)).scaled(Vector3(1, 0.3, 1))  # into the grass
		stems.set_instance_transform(i, Transform3D(lean, t.origin - Vector3(0, 0.04, 0)))
		stems.set_instance_color(i, stem_tone)
	for pair: Array in [["들꽃 look", mm], ["들꽃 stems look", stems]]:
		var node := MultiMeshInstance3D.new()
		node.name = pair[0]
		node.multimesh = pair[1]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.layers = template.layers & 1
		node.set_instance_shader_parameter(&"receiveShadow", true)
		template.add_sibling(node)
		_added.append(node)
	_hidden.append(template)  # its heads are drawn again, reshaped, by 들꽃 look
	template.visible = false
	stats["flowers"] = mm.instance_count


## Five rounded petals cupped upward around a raised heart. Vertex colours
## multiply the instance tone (to-godot.cjs: instanceColor = COLOR.rgb): petals
## shade from a soft base to a bright rim, the heart takes flower_heart.
static func _flower_head(heart: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := Color(0.80, 0.82, 0.76)
	for k in 5:
		var a := k * TAU / 5.0
		var prev := Vector3.ZERO
		for j in 7:  # petal outline: a fan of 6 triangles, widest near the tip
			var u := (j / 6.0) * 2.0 - 1.0
			var r := 0.060 * (1.0 - 0.38 * u * u) * (1.0 - 0.1 * absf(u))
			var b := a + u * 0.52
			var p := Vector3(r * cos(b), 0.022 * r / 0.06, r * sin(b))
			if j > 0:
				for v: Array in [[Vector3(0, 0.004, 0), base], [prev, Color.WHITE], [p, Color.WHITE]]:
					var q: Vector3 = v[0]
					st.set_color(v[1])
					st.set_normal((Vector3(q.x, 0, q.z) * 4.0 + Vector3.UP).normalized())
					st.add_vertex(q)
			prev = p
	for k in 6:  # heart: a low dome
		var a := k * TAU / 6.0
		var b := (k + 1) * TAU / 6.0
		for q: Vector3 in [Vector3(0, 0.016, 0), Vector3(0.013 * cos(a), 0.008, 0.013 * sin(a)), Vector3(0.013 * cos(b), 0.008, 0.013 * sin(b))]:
			st.set_color(heart)
			st.set_normal((Vector3(q.x, 0, q.z) * 30.0 + Vector3.UP).normalized())
			st.add_vertex(q)
	return st.commit()


## A stem one unit long hanging down from the head: two crossed thin strips.
static func _flower_stem() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.0035
	for side: Vector3 in [Vector3(w, 0, 0), Vector3(0, 0, w)]:
		var n := Vector3(side.z, 0, side.x).normalized()
		for q: Vector3 in [-side, side, side + Vector3(0, -1, 0), -side, side + Vector3(0, -1, 0), -side + Vector3(0, -1, 0)]:
			st.set_color(Color(0.75, 0.75, 0.75) if q.y < -0.5 else Color.WHITE)
			st.set_normal((n + Vector3.UP * 0.5).normalized())
			st.add_vertex(q)
	return st.commit()
