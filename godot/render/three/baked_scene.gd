class_name BakedScene
extends Node3D
## Loads a bake made by tools/ref/bake.cjs + tools/ref/to-godot.cjs: raw
## geometry (geo/*.bin), instance tables, textures as three uploaded them, and
## one generated shader per compiled three program (programs/pN.gdshader).
## Uploads the lights, fog, environment and shadow camera of the bake.

const SHADOW_LAYER := 1 << 19  # render layer 20, see three.gdshaderinc

var manifest: Dictionary = {}
var dir := ""
var shadow: ShadowPass
var _shaders: Dictionary = {}    # program id -> Shader
var _layouts: Dictionary = {}    # program id -> {custom: [...]}
var _materials: Dictionary = {}  # material id -> ShaderMaterial
var _textures: Dictionary = {}   # uuid -> ImageTexture
var _arrays: Dictionary = {}     # "gid:program" -> Array (surface arrays without index)
var _bytes: Dictionary = {}      # gid -> PackedByteArray
var rig_nodes: Array[Node3D] = []  # manifest.nodes id -> node (character.js heroes)
var mesh_nodes: Dictionary = {}    # manifest.meshes index -> its GeometryInstance3D (props a scene animates)
var t0 := 0.0                      # the original's game clock when baked
var _moving: Array = []            # [ShaderMaterial, uniform, value at t0, rate per second]
var _all: Array[ShaderMaterial] = []
var _by_uniform: Dictionary = {}
var env_texture: ImageTexture
var env_levels := 0
var clip_data := PackedFloat32Array()


## Set a uniform on every material whose program declares it (e.g. meadowSteps).
func set_uniform(name: StringName, v: Variant) -> void:
	if not _by_uniform.has(name):
		_by_uniform[name] = _all.filter(func(m: ShaderMaterial) -> bool:
			return m.shader.get_shader_uniform_list().any(func(u: Dictionary) -> bool: return u.name == name))
	for m: ShaderMaterial in _by_uniform[name]:
		m.set_shader_parameter(name, v)


static func srgb(c: Array) -> Color:
	return Color(float(c[0]), float(c[1]), float(c[2])).linear_to_srgb()


## A bake folder (tools/ref/bake.cjs) or a packed scene (tools/pack_bake.gd).
static func open(path: String) -> BakedScene:
	var b: BakedScene
	if path.ends_with(".scn"):
		b = (load(path) as PackedScene).instantiate() as BakedScene
		b._restore()
	else:
		b = BakedScene.new()
		b._build(path)
	b._activate()
	return b


func _build(path: String) -> void:
	dir = path
	manifest = JSON.parse_string(FileAccess.get_file_as_string(dir + "/manifest.json"))
	_build_rigs()
	for i: int in manifest.meshes.size():
		_add_mesh(manifest.meshes[i], i)
	t0 = _bake_clock()
	_bytes.clear()
	_arrays.clear()
	env_texture = _make_env(dir)
	if FileAccess.file_exists(dir + "/clips.bin"):
		clip_data = FileAccess.get_file_as_bytes(dir + "/clips.bin").to_float32_array()


func _activate() -> void:
	_upload_lights()
	if env_texture:
		var env: Dictionary = manifest.env
		RenderingServer.global_shader_parameter_set(&"three_env_atlas", env_texture)
		RenderingServer.global_shader_parameter_set(&"three_env_info", Vector4(float(env.size), env_levels, float(env.intensity), 5.0))


func _ready() -> void:
	var bg: Variant = manifest.get("background")
	if bg is Array:  # scene.background = a colour (prologue ruins); the scene's Env keeps its other settings
		var world := get_viewport().find_world_3d()
		var e: Environment = world.environment.duplicate() if world.environment else Environment.new()
		e.background_mode = Environment.BG_COLOR
		e.background_color = srgb(bg)
		world.environment = e
	if shadow == null and not manifest.is_empty():
		shadow = ShadowPass.new()
		shadow.name = "ShadowPass"
		add_child(shadow)
		shadow.configure(manifest)


## Save the built scene so a device only instantiates it (no per-vertex script work).
func pack(out: String) -> Error:
	for n in find_children("*", "", true, false):
		n.owner = self
	var rig_paths: Array[NodePath] = []
	for n in rig_nodes:
		rig_paths.append(get_path_to(n))
	var mesh_paths := {}
	for i: int in mesh_nodes:
		mesh_paths[i] = get_path_to(mesh_nodes[i])
	set_meta(&"bake", {"manifest": manifest, "t0": t0, "moving": _moving, "all": _all, "rigs": rig_paths, "meshes": mesh_paths,
		"env": env_texture, "env_levels": env_levels, "clips": clip_data, "dir": dir})
	var ps := PackedScene.new()
	var err := ps.pack(self)
	if err == OK:
		err = ResourceSaver.save(ps, out, ResourceSaver.FLAG_COMPRESS)
	remove_meta(&"bake")
	return err


func _restore() -> void:
	var m: Dictionary = get_meta(&"bake")
	manifest = m.manifest
	t0 = m.t0
	_moving = m.moving
	_all.assign(m.all)
	for p: NodePath in m.rigs:
		rig_nodes.append(get_node(p) as Node3D)
	var mp: Dictionary = m.get("meshes", {})
	for i: int in mp:
		mesh_nodes[i] = get_node(mp[i])
	env_texture = m.env
	env_levels = m.env_levels
	clip_data = m.clips
	dir = m.dir
	remove_meta(&"bake")


func _build_rigs() -> void:
	for n: Dictionary in manifest.get("nodes", []):
		var node := Node3D.new()
		node.name = str(n.name) if str(n.name) != "" else "n%d" % int(n.id)
		node.transform = _matrix(n.matrix)
		node.visible = bool(n.visible)
		if int(n.parent) < 0:
			add_child(node)
		else:
			rig_nodes[int(n.parent)].add_child(node)
		rig_nodes.append(node)


## The game clock at bake time (meadowTime / time uniforms advance at 1/s).
func _bake_clock() -> float:
	for m: Dictionary in manifest.materials:
		var r: Dictionary = m.get("rate", {})
		for k: String in ["meadowTime", "time", "clock", "t"]:
			if r.has(k) and absf(float(r[k]) - 1.0) < 1e-3:
				var v: Variant = (m.get("live", {}) as Dictionary).get(k, (m.get("uniforms", {}) as Dictionary).get(k))
				if v is float:
					return v
	return 0.0


## Advance every uniform that moved linearly with time in the original.
func set_clock(t: float) -> void:
	for e: Array in _moving:
		var mat: ShaderMaterial = e[0]
		mat.set_shader_parameter(e[1], e[2] + e[3] * (t - t0))


static func _matrix(a: Array, o: int = 0) -> Transform3D:
	# three's Matrix4.toArray(): column-major.
	return Transform3D(Basis(Vector3(a[o], a[o + 1], a[o + 2]), Vector3(a[o + 4], a[o + 5], a[o + 6]), Vector3(a[o + 8], a[o + 9], a[o + 10])), Vector3(a[o + 12], a[o + 13], a[o + 14]))


func _add_mesh(d: Dictionary, mesh_index: int) -> void:
	var g: Dictionary = manifest.geometries[int(d.geometry)]
	var mats: Array = d.materials
	var kind: String = d.kind
	var prim := Mesh.PRIMITIVE_TRIANGLES
	if kind == "Points":
		prim = Mesh.PRIMITIVE_POINTS
	elif kind == "LineSegments":
		prim = Mesh.PRIMITIVE_LINES
	elif kind == "Line" or kind == "LineLoop":
		prim = Mesh.PRIMITIVE_LINE_STRIP
	var index := _index(g, prim == Mesh.PRIMITIVE_TRIANGLES)
	var groups: Array = g.groups
	if groups.is_empty():
		var dr: Dictionary = g.drawRange
		groups = [{"start": dr.start, "count": dr.count, "materialIndex": 0}]
	var mesh := ArrayMesh.new()
	var per_instance := -1  # InstancedBufferGeometry: instance count, else -1
	for gr: Dictionary in groups:
		var mid := int(mats[min(int(gr.get("materialIndex", 0)), mats.size() - 1)])
		var mat := _material(mid)
		if int(d.get("pass", 0)) > 0:
			mat.render_priority = 100  # atmosphere.js 'air' pass: drawn after the whole world
		var program: String = manifest.materials[mid].program
		if not (_layout(program).get("perInstance", []) as Array).is_empty():
			var orig := mat
			mat = mat.duplicate() as ShaderMaterial
			for e: Array in _moving.filter(func(x: Array) -> bool: return x[0] == orig):
				_moving.append([mat, e[1], e[2], e[3]])
			_all.append(mat)
			per_instance = _instance_data(int(d.geometry), program, mat)
		var arrays: Array = _surface_arrays(int(d.geometry), program).duplicate()
		var start := int(gr.start)
		var end: int = index.size() if (gr.count == null or float(gr.count) > 1e15) else min(index.size(), start + int(gr.count))
		if end <= start:
			continue
		arrays[Mesh.ARRAY_INDEX] = index.slice(start, end)
		var flags := 0
		var layout: Array = _layout(program).custom
		for slot in 4:
			if layout.any(func(c: Dictionary) -> bool: return int(c.slot) == slot):
				flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + slot * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
		mesh.add_surface_from_arrays(prim, arrays, [], {}, flags)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	if mesh.get_surface_count() == 0:
		return
	var node: GeometryInstance3D
	if d.has("inst"):
		node = _multimesh(mesh, int(d.inst))
	elif per_instance >= 0:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = per_instance
		var buf := PackedFloat32Array()  # identity per instance (MultiMesh starts zeroed)
		buf.resize(per_instance * 12)
		for i in per_instance:
			buf[i * 12] = 1.0
			buf[i * 12 + 5] = 1.0
			buf[i * 12 + 10] = 1.0
		mm.buffer = buf
		var ic: Variant = g.get("instanceCount")
		if ic != null:
			mm.visible_instance_count = mini(int(ic), per_instance)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.extra_cull_margin = 16384.0  # the shader places each instance
		node = mmi
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		node = mi
	node.name = str(d.name) if str(d.name) != "" else "mesh"
	if d.has("node"):
		node.transform = Transform3D.IDENTITY  # the rig node carries it
	else:
		node.transform = _matrix(d.matrix)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = not d.get("hidden", false)
	node.layers = 1 | (SHADOW_LAYER if bool(d.castShadow) else 0)
	if not bool(d.frustumCulled):
		node.extra_cull_margin = 16384.0
	node.set_instance_shader_parameter(&"receiveShadow", bool(d.receiveShadow))
	if d.has("node"):
		rig_nodes[int(d.node)].add_child(node)
	else:
		add_child(node)
	mesh_nodes[mesh_index] = node


func _geo_bytes(gid: int) -> PackedByteArray:
	if not _bytes.has(gid):
		_bytes[gid] = FileAccess.get_file_as_bytes("%s/geo/%d.bin" % [dir, gid])
	return _bytes[gid]


func _attr(gid: int, name: String) -> Dictionary:
	for a: Dictionary in manifest.geometries[gid].attributes:
		if a.name == name:
			var b := _geo_bytes(gid)
			var o := int(a.offset)
			return {"size": int(a.itemSize), "count": int(a.count), "data": b.slice(o, o + int(a.count) * int(a.itemSize) * 4)}
	return {}


func _index(g: Dictionary, triangles: bool) -> PackedInt32Array:
	var gid := int(g.id)
	var idx := PackedInt32Array()
	if g.index != null:
		var o := int(g.index.offset)
		idx = _geo_bytes(gid).slice(o, o + int(g.index.count) * 4).to_int32_array()
	else:
		var n := int(_attr(gid, "position").count)
		idx.resize(n)
		for i in n:
			idx[i] = i
	if triangles:
		# three: counter-clockwise front faces; Godot: clockwise.
		for i in range(0, idx.size() - 2, 3):
			var t := idx[i + 1]
			idx[i + 1] = idx[i + 2]
			idx[i + 2] = t
	return idx


func _surface_arrays(gid: int, program: String) -> Array:
	var key := "%d:%s" % [gid, program]
	if _arrays.has(key):
		return _arrays[key]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var pos := _attr(gid, "position")
	var n := int(pos.count)
	arrays[Mesh.ARRAY_VERTEX] = (pos.data as PackedByteArray).to_vector3_array()
	var nor := _attr(gid, "normal")
	if not nor.is_empty():
		arrays[Mesh.ARRAY_NORMAL] = (nor.data as PackedByteArray).to_vector3_array()
	var uv := _attr(gid, "uv")
	if not uv.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = (uv.data as PackedByteArray).to_vector2_array()
	var uv1 := _attr(gid, "uv1")
	if not uv1.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = (uv1.data as PackedByteArray).to_vector2_array()
	var col := _attr(gid, "color")
	if not col.is_empty():
		var f := (col.data as PackedByteArray).to_float32_array()
		var s := int(col.size)
		var c := PackedColorArray()
		c.resize(n)
		for i in n:
			c[i] = Color(f[i * s], f[i * s + 1], f[i * s + 2], f[i * s + 3] if s == 4 else 1.0)
		arrays[Mesh.ARRAY_COLOR] = c
	var layout: Array = _layout(program).custom
	for slot in 4:
		var parts := layout.filter(func(c: Dictionary) -> bool: return int(c.slot) == slot)
		if parts.is_empty():
			continue
		var out := PackedFloat32Array()
		out.resize(n * 4)
		for p: Dictionary in parts:
			var a := _attr(gid, p.name)
			if a.is_empty():
				push_warning("geometry %d has no attribute %s (program %s)" % [gid, p.name, program])
				continue
			var f := (a.data as PackedByteArray).to_float32_array()
			var s := int(a.size)
			var off := int(p.offset)
			for i in n:
				for k: int in mini(s, int(p.size)):
					out[i * 4 + off + k] = f[i * s + k]
		arrays[Mesh.ARRAY_CUSTOM0 + slot] = out
	_arrays[key] = arrays
	return arrays


## Packs the per-instance attributes into a float texture (see to-godot.cjs:
## texel instance*slots + slot, 2048 a row). Returns the instance count.
func _instance_data(gid: int, program: String, mat: ShaderMaterial) -> int:
	var parts: Array = _layout(program).perInstance
	var slots := parts.size()
	var n := 0
	var src: Array[PackedFloat32Array] = []
	var sizes: Array[int] = []
	for p: Dictionary in parts:
		var a := _attr(gid, p.name)
		n = int(a.count)
		src.append((a.data as PackedByteArray).to_float32_array())
		sizes.append(int(a.size))
	var texels := n * slots
	var h := ceili(texels / 2048.0)
	var out := PackedFloat32Array()
	out.resize(2048 * h * 4)
	for i in n:
		for k in slots:
			var s := sizes[k]
			for c in s:
				out[(i * slots + k) * 4 + c] = src[k][i * s + c]
	var img := Image.create_from_data(2048, h, false, Image.FORMAT_RGBAF, out.to_byte_array())
	mat.set_shader_parameter(&"t3_instance_data", ImageTexture.create_from_image(img))
	return n


func _layout(program: String) -> Dictionary:
	if not _layouts.has(program):
		_layouts[program] = JSON.parse_string(FileAccess.get_file_as_string("%s/programs/%s.json" % [dir, program]))
	return _layouts[program]


func _shader(program: String) -> Shader:
	if not _shaders.has(program):
		var sh := Shader.new()
		sh.code = FileAccess.get_file_as_string("%s/programs/%s.gdshader" % [dir, program])
		_shaders[program] = sh
	return _shaders[program]


func _material(id: int) -> ShaderMaterial:
	if _materials.has(id):
		return _materials[id]
	var d: Dictionary = manifest.materials[id]
	var m := ShaderMaterial.new()
	m.shader = _shader(str(d.program))
	var values: Dictionary = (d.get("uniforms", {}) as Dictionary).duplicate()
	values.merge(d.get("live", {}), true)
	# three refreshes diffuse/opacity/emissive from the material only when an object is drawn, so
	# "live" is stale (white) for anything off-screen or hidden in the bake frame. The material wins.
	if d.get("color") is Array:
		values.diffuse = {"color": d.color}
	if d.get("opacity") != null and values.has("opacity"):
		values.opacity = d.opacity
	if d.get("emissive") is Array and (d.emissive as Array) != [0, 0, 0]:
		var e: Variant = values.get("emissive")
		if not (e is Dictionary and (e as Dictionary).get("color") is Array and (e.color as Array).any(func(c: float) -> bool: return c != 0.0)):
			values.emissive = {"color": d.emissive}  # ponytail: emissiveIntensity not baked, 1 assumed when live is stale
	var layout := _layout(str(d.program))
	var declared: Array = layout.uniforms
	var rename: Dictionary = layout.get("rename", {})
	for k: String in values:
		if not declared.has(k) or k == "receiveShadow":
			continue
		var v: Variant = value(values[k])
		if v != null:
			m.set_shader_parameter(StringName(rename.get(k, k)), v)
	var rate: Dictionary = d.get("rate", {})
	for k: String in rate:
		if k == "opacity" or not declared.has(k):
			continue  # ponytail: only clocks and drifts advance; fades need their own driver
		var v0: Variant = value(values.get(k))
		var r: Variant = rate[k]
		if v0 is float:
			_moving.append([m, StringName(rename.get(k, k)), v0, float(r)])
		elif v0 is Vector2:
			_moving.append([m, StringName(rename.get(k, k)), v0, Vector2(r[0], r[1])])
		elif v0 is Vector3:
			_moving.append([m, StringName(rename.get(k, k)), v0, Vector3(r[0], r[1], r[2])])
	_materials[id] = m
	_all.append(m)
	return m


func value(v: Variant) -> Variant:
	if v == null or v is float or v is bool or v is int:
		return v
	if v is Array:
		return (v as Array).map(value)
	var d: Dictionary = v
	if d.has("color"):
		var c: Array = d.color
		return Vector3(c[0], c[1], c[2])
	if d.has("vec"):
		var a: Array = d.vec
		match a.size():
			2: return Vector2(a[0], a[1])
			3: return Vector3(a[0], a[1], a[2])
			4: return Vector4(a[0], a[1], a[2], a[3])
	if d.has("mat"):
		var a: Array = d.mat
		if a.size() == 9:
			return Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8]))
		return Projection(Vector4(a[0], a[1], a[2], a[3]), Vector4(a[4], a[5], a[6], a[7]), Vector4(a[8], a[9], a[10], a[11]), Vector4(a[12], a[13], a[14], a[15]))
	if d.has("texture"):
		return _texture(str(d.texture))
	if d.has("array"):
		return (d.array as Array).map(value)
	return null


func _texture(uuid: String) -> Texture2D:
	if _textures.has(uuid):
		return _textures[uuid]
	var tex: ImageTexture = null
	for t: Dictionary in manifest.textures:
		if t.uuid != uuid or t.get("missing", false):
			continue
		var fmt := Image.FORMAT_RGBAF if bool(t.get("float", false)) else Image.FORMAT_RGBA8
		var img := Image.create_from_data(int(t.width), int(t.height), false, fmt, FileAccess.get_file_as_bytes("%s/textures/%s.rgba" % [dir, uuid]))
		if bool(t.mipmaps):
			img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	_textures[uuid] = tex
	return tex


func _multimesh(mesh: Mesh, id: int) -> MultiMeshInstance3D:
	var rec: Dictionary = manifest.inst[id]
	var n := int(rec.count)
	var data := FileAccess.get_file_as_bytes("%s/inst/%d.bin" % [dir, id]).to_float32_array()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = bool(rec.colors)
	mm.mesh = mesh
	mm.instance_count = n
	var arr := Array(data)
	for i in n:
		mm.set_instance_transform(i, _matrix(arr, i * 16))
		if mm.use_colors:
			var k := n * 16 + i * 3
			mm.set_instance_color(i, Color(data[k], data[k + 1], data[k + 2]))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi


func _upload_lights() -> void:
	for l: Dictionary in manifest.lights:
		var c: Array = l.color
		var col := Vector3(float(c[0]), float(c[1]), float(c[2])) * float(l.intensity)
		if l.type == "HemisphereLight":
			var g: Array = l.groundColor
			RenderingServer.global_shader_parameter_set(&"three_hemi_sky", col)
			RenderingServer.global_shader_parameter_set(&"three_hemi_ground", Vector3(float(g[0]), float(g[1]), float(g[2])) * float(l.intensity))
		elif l.type == "DirectionalLight":
			var p: Array = l.position
			var t: Array = l.target
			var dir := (Vector3(float(p[0]), float(p[1]), float(p[2])) - Vector3(float(t[0]), float(t[1]), float(t[2]))).normalized()
			RenderingServer.global_shader_parameter_set(&"three_sun_color", col)
			RenderingServer.global_shader_parameter_set(&"three_sun_dir", dir)
		elif l.type == "PointLight":
			var p: Array = l.position
			RenderingServer.global_shader_parameter_set(&"three_point_pos", Vector3(float(p[0]), float(p[1]), float(p[2])))
			RenderingServer.global_shader_parameter_set(&"three_point_color", col)
			RenderingServer.global_shader_parameter_set(&"three_point_params", Vector2(float(l.get("distance", 0.0)), float(l.get("decay", 2.0))))
	var fog: Variant = manifest.get("fog")
	if fog is Dictionary:
		var f: Color = srgb(fog.color)
		RenderingServer.global_shader_parameter_set(&"three_fog_color", Vector3(f.r, f.g, f.b))
		RenderingServer.global_shader_parameter_set(&"three_fog_range", Vector2(float(fog.get("near", 0.0)), float(fog.get("far", 0.0))))
		RenderingServer.global_shader_parameter_set(&"three_fog_density", float(fog.get("density", 0.0)))


func _make_env(dir: String) -> ImageTexture:
	var env: Variant = manifest.get("env")
	if not env is Dictionary:
		return null
	var size := int(env.size)
	var levels: Array = env.levels
	var raw := FileAccess.get_file_as_bytes(dir + "/env.bin").to_float32_array()
	var atlas := PackedFloat32Array()
	atlas.resize(size * 6 * size * 2 * 4)
	var src := 0
	var yoff := 0
	var used := 0
	for l: Dictionary in levels:
		var s := int(l.size)
		if not bool(l.ok):
			break
		for f in 6:
			for y in s:
				for x in s:
					var dst := ((yoff + y) * size * 6 + f * s + x) * 4
					for k in 4:
						atlas[dst + k] = raw[src + (y * s + x) * 4 + k]
			src += s * s * 4
		yoff += s
		used += 1
	var img := Image.create_from_data(size * 6, size * 2, false, Image.FORMAT_RGBAF, atlas.to_byte_array())
	env_levels = used
	return ImageTexture.create_from_image(img)


## Place a camera exactly where the original's was when baked.
func apply_view(cam: Camera3D) -> void:
	var v: Dictionary = manifest.view
	var p: Array = v.position
	var q: Array = v.quaternion
	cam.fov = float(v.fov)
	cam.near = float(v.near)
	cam.far = float(v.far)
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.global_transform = Transform3D(Basis(Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3]))), Vector3(float(p[0]), float(p[1]), float(p[2])))
	cam.cull_mask = 1
