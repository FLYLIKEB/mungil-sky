# grove.js plantGrove() + world.js pine()/oldPine(): the trees, redrawn with the Blender models in trees.glb.
class_name TreeGrove
extends Node3D
## New trees (gd-trees). Every grove tree and the 12 harvestable pines keep their
## place, height and crown radius from the bake; only the look changes:
##  - trees.glb (bundles/trees/blender/make_trees.py): bent trunks, branches, roots,
##    leaf-cluster cards cut out of tree_atlas.png around soft inner leaf masses;
##    a _lod twin of each model for far away.
##  - drawn with a copy of the grove's own baked program (light, shadow, fog, night,
##    wind, leaf glow, clearCrowns) plus four lines: the atlas cut-out and detail,
##    leaf fullness, leaf flutter and a sway multiplier.
##  - the old grove trees are dropped in the island program by a per-triangle mask
##    (VERTEX_ID), so trees.new 0 brings them back at once with no rebuild.
## Cells of ~18 m: one draw each (detail near, _lod far), shadows from the _lod mesh.

const GLB := "res://systems/trees/trees.glb"
const ATLAS := "res://systems/trees/tree_atlas.png"
const KINDS := "res://systems/trees/kinds.json"
const CELL := 24.0
const MASK_W := 2048
const BUDGET_US := 6000
# Tune keys: [description, min, max, default].
const KEYS := {
	"trees.new": ["새 나무 켜기 (0 = 원래 나무, 1 = 새 나무)", 0.0, 1.0, 1.0],
	"trees.sway": ["나무 바람 흔들림 (배수)", 0.0, 4.0, 1.0],
	"trees.flutter": ["잎 파르르 떨림 (배수)", 0.0, 4.0, 1.0],
	"trees.leaf": ["잎 풍성함 (잎 뭉치 크기 배수)", 0.5, 1.8, 1.0],
	"trees.cut": ["잎 가장자리 깎기 (낮을수록 잎이 빽빽)", 0.15, 0.8, 0.5],
	"trees.detail": ["자세한 나무가 보이는 거리 (m, 그 밖은 단순 모델)", 10.0, 150.0, 42.0],
	"trees.cherry": ["벚꽃 분홍기 (0 = 흰 꽃, 1 = 옅은 분홍, 2 = 진한 분홍)", 0.0, 2.0, 1.0],
}
# grove.js palettes (sRGB), dark -> light. Cherry is calmed (the owner: no loud pink).
const LEAVES := {
	"zelkova": ["1d4a3f", "2f6f48", "6f9c3e", "b3cc5a"],
	"pine": ["173f3d", "265a45", "4d7d45", "7e9d4f"],
	"willow": ["2f4f3c", "4f7a47", "86a848", "adc66a"],
	"cherry": ["c86a5e", "e99d90", "f7cdc4", "fff0ec"],
	"fir": ["123b41", "205754", "a6ced3", "f5fbff"],
	"maple0": ["5a2a22", "8a3424", "bf5228", "e4853a"],
	"maple1": ["7a4122", "ad6422", "d9952f", "f1c25a"],
	"maple2": ["62302a", "94462b", "c66c2b", "e6a544"],
}
const BARK := {
	"zelkova": ["2e221c", "4d3a2e", "6e5645"],
	"pine": ["2c2320", "5a3b2c", "9a5a3a"],
	"willow": ["2c2621", "4a4033", "6c5e4a"],
	"cherry": ["2c2020", "4f3733", "6f5149"],
	"fir": ["2a2220", "4d3832", "6b5046"],
	"maple": ["2e201b", "59342b", "7a4c3c"],
}

var baked: BakedScene
var on := true
var stats := {"trees": 0, "cells": 0, "tris_detail": 0, "tris_lod": 0, "pines": 0, "build_ms": 0}
var _mat: ShaderMaterial          # bark, leaf masses and leaf cards share one program
var _island: ShaderMaterial       # the grove program (old trees masked out)
var _models := {}                 # name -> {"d": model, "l": lod model, "H", "R"}
var _cells: Array[Node3D] = []
var _detail: Array[GeometryInstance3D] = []
var _lod: Array[GeometryInstance3D] = []
var _pines := []                  # [node, original mesh, new mesh]
var _todo: Array = []             # cells still to build: [grove index, cell key, trees]
var _bytes := PackedByteArray()
var _mask := Image.new()          # R8, a texel per island triangle: 1 = an old tree's (dropped)
var _mask_tex: ImageTexture
var _rows: Array[int] = []        # mask row of each grove mesh
var _detail_range := 0.0
var _lut := {}                    # palette -> 64 linear colours


## Call after GrassField.attach and before Tune (Toon, Komorebi and Tune patch baked._all).
static func attach(b: BakedScene) -> TreeGrove:
	if not FileAccess.file_exists(KINDS) or not FileAccess.file_exists(GLB):
		return null
	var kinds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KINDS))
	var groves: Array = (b.manifest.get("obstacles", {}) as Dictionary).get("groves", [])
	if groves.is_empty() or (kinds.groves as Array).size() != groves.size():
		push_warning("TreeGrove: kinds.json does not match this bake; run tools/tree_kinds.gd")
		return null
	for i in groves.size():  # the same trees in the same vertex ranges (a re-bake: run tools/tree_kinds.gd)
		var mt: Array = groves[i].trees
		var kt: Array = kinds.groves[i].trees
		if mt.size() != kt.size() or int(mt[-1].end) != int(kt[-1].end) or absf(float(mt[0].x) - float(kt[0].x)) > 0.01:
			push_warning("TreeGrove: kinds.json does not match this bake; run tools/tree_kinds.gd")
			return null
	var t0 := Time.get_ticks_msec()
	var g := TreeGrove.new()
	g.name = "TreeGrove"
	g.baked = b
	var island_node := b.mesh_nodes.get(int(groves[0].mesh)) as MeshInstance3D
	if island_node == null:
		return null
	g._island = island_node.mesh.surface_get_material(0) as ShaderMaterial
	g._make_material()
	g._load_models()
	if not g._patch_island(kinds):
		return null
	b.add_child(g)
	g._queue(kinds)
	g._replace_pines()
	g.stats.build_ms = Time.get_ticks_msec() - t0
	if _probe().get("active"):  # captures and checks want every tree in the first frame
		while not g._todo.is_empty():
			g._build_next()
		g._upload_mask()
	print("TreeGrove ", g.stats)
	return g


## A few cells a frame (nearest first, ~BUDGET ms): the old trees stay until their cell is built.
func _process(_dt: float) -> void:
	if _todo.is_empty():
		set_process(false)
		print("TreeGrove built ", stats)
		return
	var t0 := Time.get_ticks_usec()
	while not _todo.is_empty() and Time.get_ticks_usec() - t0 < BUDGET_US:
		_build_next()
	_upload_mask()


func _upload_mask() -> void:
	_mask.set_data(MASK_W, _bytes.size() / MASK_W, false, Image.FORMAT_R8, _bytes)
	_mask_tex.update(_mask)


## trees.new / trees.sway / trees.flutter / trees.leaf / trees.cut / trees.detail
func configure(new_on: bool, sway: float, flutter: float, leaf: float, cut: float, detail: float, cherry: float = 1.0) -> void:
	on = new_on
	visible = on
	_island.set_shader_parameter(&"tree_gone_on", 1.0 if on else 0.0)
	_mat.set_shader_parameter(&"tree_sway", sway)
	_mat.set_shader_parameter(&"tree_flutter", flutter)
	_mat.set_shader_parameter(&"tree_leaf", leaf)
	_mat.set_shader_parameter(&"tree_cut", cut)
	_mat.set_shader_parameter(&"tree_cherry", cherry)
	_detail_range = detail
	for n in _detail:
		n.visibility_range_end = detail
	for n in _lod:
		n.visibility_range_begin = detail
	for p: Array in _pines:
		(p[0] as MeshInstance3D).mesh = p[2] if on else p[1]


# ------------------------------------------------------------------ shaders

## The island program drops the triangles of the old grove trees (mask row per island).
func _patch_island(kinds: Dictionary) -> bool:
	var sh := _island.shader
	var code := sh.code
	if not code.contains("tree_gone_mask"):
		var at := code.find("\nuniform ") + 1
		var end := code.find("\nvoid fragment()")
		var close := code.rfind("}", end - 1)  # the end of vertex(), after both passes
		if at <= 0 or end < 0 or close < 0:
			push_warning("TreeGrove: grove program layout changed")
			return false
		code = code.insert(close, "\tif (tree_gone_on > 0.5 && tree_gone_row >= 0.0) {\n\t\tint t3_tri = VERTEX_ID / 3;\n\t\tif (texelFetch(tree_gone_mask, ivec2(t3_tri %% %d, int(tree_gone_row) + t3_tri / %d), 0).r > 0.5) POSITION = vec4(0.0, 0.0, 2.0, 1.0);\n\t}\n" % [MASK_W, MASK_W])
		code = code.insert(at, "uniform sampler2D tree_gone_mask : filter_nearest;\nuniform float tree_gone_on = 0.0;\ninstance uniform float tree_gone_row = -1.0;\n")
		sh.code = code
	# one R8 mask: a row block per grove mesh, texel = triangle, 1 = an old tree's
	var rows := 0
	var offsets: Array[int] = []
	for gk: Dictionary in kinds.groves:
		var node := baked.mesh_nodes.get(int(gk.mesh)) as MeshInstance3D
		var n := (node.mesh as ArrayMesh).surface_get_array_len(0) if node else 0
		offsets.append(rows)
		rows += ceili(n / 3.0 / MASK_W) + 1
	for i in (kinds.groves as Array).size():
		var node := baked.mesh_nodes.get(int(kinds.groves[i].mesh)) as MeshInstance3D
		if node:
			node.set_instance_shader_parameter(&"tree_gone_row", float(offsets[i]))
	_rows = offsets
	_bytes.resize(MASK_W * rows)
	_mask = Image.create_from_data(MASK_W, rows, false, Image.FORMAT_R8, _bytes)
	_mask_tex = ImageTexture.create_from_image(_mask)
	_island.set_shader_parameter(&"tree_gone_mask", _mask_tex)
	_island.set_shader_parameter(&"tree_gone_on", 1.0)
	return true


## A copy of the grove program: atlas cut-out, detail, fullness, flutter, sway.
func _make_material() -> void:
	var code := _island.shader.code
	var pre := "uniform sampler2D tree_atlas : filter_linear_mipmap, repeat_disable;\nuniform float tree_sway = 1.0;\nuniform float tree_flutter = 1.0;\nuniform float tree_leaf = 1.0;\nuniform float tree_cut = 0.5;\nuniform float tree_cherry = 1.0;\n"
	code = code.insert(code.find("\nuniform ") + 1, pre + CameraClear.GLSL)
	# cards: CUSTOM2 = (card centre, 1 + flutter phase); grow them about their centre and let them flutter
	code = code.replace("void vertex() {\n", "void vertex() {\n\tif (CUSTOM2.w > 0.5) {\n\t\tVERTEX = CUSTOM2.xyz + (VERTEX - CUSTOM2.xyz) * tree_leaf;\n\t\tVERTEX += NORMAL * (0.055 * tree_flutter * min(1.0, CUSTOM1.z * 6.0) * sin(groveClock * 3.3 + fract(CUSTOM2.w) * 6.2832 + VERTEX.y * 0.9));\n\t}\n")
	# cherry blossoms (COLOR.a < 1): pink toward white at the same brightness, never toward grey
	code = code.replace(" vColor.rgb *= color;\n", " vColor.rgb *= color;\n if (COLOR.a < 0.75) vColor.rgb = max(vec3(0.0), mix(vec3(max(vColor.r, max(vColor.g, vColor.b))), vColor.rgb, tree_cherry));\n")
	code = code.replace("float flex = CUSTOM1.z;", "float flex = CUSTOM1.z * tree_sway;")
	code = code.replace("void fragment() {\n", "void fragment() {\n\tvec4 t3_leaf = texture(tree_atlas, UV);\n\tif (t3_leaf.a < tree_cut) discard;\n\t" + CameraClear.DISCARD + "\n")
	code = code.replace("diffuseColor *= vColor;", "diffuseColor *= vColor;\n diffuseColor.rgb *= t3_leaf.rgb * 1.18;")
	code = code.replace("normal *= faceDirection;", "normal *= (UV.y < 0.5 ? 1.0 : faceDirection);")  # leaf cards: one soft normal both sides
	var sh := Shader.new()
	sh.code = code
	_mat = _island.duplicate() as ShaderMaterial
	_mat.shader = sh
	_mat.set_shader_parameter(&"tree_atlas", load(ATLAS) as Texture2D)
	CameraClear.watch(_mat)
	for e: Array in baked._moving.filter(func(x: Array) -> bool: return x[0] == _island):
		baked._moving.append([_mat, e[1], e[2], e[3]])
	baked._all.append(_mat)
	baked._by_uniform.clear()


# ------------------------------------------------------------------ models

## trees.glb: our own export (make_trees.py), float accessors, one primitive per mesh.
func _load_models() -> void:
	var f := FileAccess.get_file_as_bytes(GLB)
	var jlen := f.decode_u32(12)
	var j: Dictionary = JSON.parse_string(f.slice(20, 20 + jlen).get_string_from_utf8())
	var bin := f.slice(20 + jlen + 8)
	var mesh_of := {}
	for node: Dictionary in j.nodes:
		if node.has("mesh"):
			mesh_of[int(node.mesh)] = node
	for mi: int in (j.meshes as Array).size():
		var me: Dictionary = j.meshes[mi]
		var prim: Dictionary = me.primitives[0]
		var at: Dictionary = prim.attributes
		var m := {
			"pos": _acc(j, bin, int(at.POSITION)), "nrm": _acc(j, bin, int(at.NORMAL)), "uv": _acc(j, bin, int(at.TEXCOORD_0)),
			"col": _acc(j, bin, int(at.COLOR_0)), "cen": _acc(j, bin, int(at._CENTER)), "idx": _acc(j, bin, int(prim.indices)),
		}
		var name: String = me.name
		var extras: Dictionary = (mesh_of.get(mi, {}) as Dictionary).get("extras", {})
		var lod := name.ends_with("_lod")
		var key := name.trim_suffix("_lod")
		if not _models.has(key):
			_models[key] = {}
		var e: Dictionary = _models[key]
		e["l" if lod else "d"] = m
		e.H = float(extras.get("H", 1.0))
		e.R = float(extras.get("R", 1.0))


static func _acc(j: Dictionary, bin: PackedByteArray, i: int) -> PackedFloat32Array:
	var a: Dictionary = j.accessors[i]
	var v: Dictionary = j.bufferViews[int(a.bufferView)]
	var off := int(v.get("byteOffset", 0)) + int(a.get("byteOffset", 0))
	var comps := {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a.type] as int
	var n := int(a.count) * comps
	var ct := int(a.componentType)
	var out := PackedFloat32Array()
	out.resize(n)
	var norm: bool = a.get("normalized", false)
	match ct:
		5126:
			out = bin.slice(off, off + n * 4).to_float32_array()
		5125:
			for k in n:
				out[k] = bin.decode_u32(off + k * 4)
		5123:
			for k in n:
				out[k] = bin.decode_u16(off + k * 2) / (65535.0 if norm else 1.0)
		5121:
			for k in n:
				out[k] = bin.decode_u8(off + k) / (255.0 if norm else 1.0)
	return out


func _model(kind: String, age: String, seed: int) -> Dictionary:
	var k := kind if kind != "harvest" else "harvest_pine"
	var names: Array = []
	for v in 2:
		var n := "%s_%d" % [k, v] if kind == "harvest" else "%s_%s_%d" % [k, age, v]
		if _models.has(n):
			names.append(n)
	return _models.get(names[seed % names.size()], {}) if not names.is_empty() else {}


# ------------------------------------------------------------------ planting

func _palette(hexes: Array) -> PackedColorArray:
	if not _lut.has(hexes):
		var out := PackedColorArray()
		for k in 64:
			var f := k / 63.0 * (hexes.size() - 1)
			var i := mini(int(f), hexes.size() - 2)
			out.append(Color.html(hexes[i]).lerp(Color.html(hexes[i + 1]), f - i).srgb_to_linear())
		_lut[hexes] = out
	return _lut[hexes]


class Buf:
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var c2 := PackedFloat32Array()
	var idx := PackedInt32Array()


## One tree into buf: model space (Y up, base at 0) -> world (yaw, crown radius, height).
func _put(buf: Buf, m: Dictionary, xf: Transform3D, sxz: float, sy: float, h: float, leaves: Array, bark: Array, flex_k: float) -> int:
	var pos: PackedFloat32Array = m.pos
	var nrm: PackedFloat32Array = m.nrm
	var uv: PackedFloat32Array = m.uv
	var col: PackedFloat32Array = m.col
	var cen: PackedFloat32Array = m.cen
	var idx: PackedFloat32Array = m.idx
	var base := buf.pos.size()
	var n := pos.size() / 3
	var lb := _palette(bark)
	var ll := _palette(leaves)
	var blossom := leaves == LEAVES.cherry  # lighter shading (deep ao turned the pale pink grey) + COLOR.a for trees.cherry
	var basis := xf.basis
	var y0 := xf.origin.y
	for k in n:
		var p := xf * Vector3(pos[k * 3] * sxz, pos[k * 3 + 1] * sy, pos[k * 3 + 2] * sxz)
		var nn := (basis * Vector3(nrm[k * 3] / sxz, nrm[k * 3 + 1] / sy, nrm[k * 3 + 2] / sxz)).normalized()
		var tone := col[k * 4]
		var ao := col[k * 4 + 1]
		var flag := col[k * 4 + 2]
		var c := (lb if flag < 0.25 else ll)[clampi(int(tone * 63.0 + 0.5), 0, 63)]
		var petal := blossom and flag > 0.25
		c *= lerpf(1.0, ao, 0.5) if petal else ao
		c.a = 0.5 if petal else 1.0
		buf.pos.append(p)
		buf.nrm.append(nn)
		buf.uv.append(Vector2(uv[k * 2], uv[k * 2 + 1]))
		buf.col.append(c)
		var level := maxf(0.0, (p.y - y0) / h)
		buf.c0.append(0.0)
		buf.c0.append(1.0 if flag > 0.25 else 0.0)
		buf.c0.append(0.0)
		buf.c0.append(0.0)
		buf.c1.append(0.502)
		buf.c1.append(0.502)
		buf.c1.append(level * level * flex_k)
		buf.c1.append(0.0)
		var q := p
		var w := 0.0
		if flag > 0.75:
			q = xf * Vector3(cen[k * 3] * sxz, cen[k * 3 + 1] * sy, cen[k * 3 + 2] * sxz)
			w = 1.0 + col[k * 4 + 3] * 0.999
		buf.c2.append(q.x)
		buf.c2.append(q.y)
		buf.c2.append(q.z)
		buf.c2.append(w)
	for k in idx.size() / 3:  # glTF CCW -> Godot CW (the baked meshes swap the same way)
		buf.idx.append(base + int(idx[k * 3]))
		buf.idx.append(base + int(idx[k * 3 + 2]))
		buf.idx.append(base + int(idx[k * 3 + 1]))
	return idx.size() / 3


func _mesh(buf: Buf) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = buf.pos
	a[Mesh.ARRAY_NORMAL] = buf.nrm
	a[Mesh.ARRAY_TEX_UV] = buf.uv
	a[Mesh.ARRAY_COLOR] = buf.col
	a[Mesh.ARRAY_CUSTOM0] = buf.c0
	a[Mesh.ARRAY_CUSTOM1] = buf.c1
	a[Mesh.ARRAY_CUSTOM2] = buf.c2
	a[Mesh.ARRAY_INDEX] = buf.idx
	var flags := 0
	for s in 3:
		flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + s * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	mesh.surface_set_material(0, _mat)
	return mesh


func _node(mesh: ArrayMesh, layers: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = layers
	mi.set_instance_shader_parameter(&"receiveShadow", true)
	return mi


static func _hash(x: float, z: float) -> int:
	return absi(int(x * 73.13) * 7919 + int(z * 91.7) * 104729)


func _queue(kinds: Dictionary) -> void:
	var start: Dictionary = baked.manifest.get("player", {})
	var eye := Vector2(float(start.get("x", 0.0)), float(start.get("z", 0.0)))
	for gi in (kinds.groves as Array).size():
		var cells := {}
		for t: Dictionary in kinds.groves[gi].trees:
			if _model(str(t.kind), str(t.age), 0).is_empty():
				continue  # no model for this kind: the old tree stays
			var key := Vector2i(floori(float(t.x) / CELL), floori(float(t.z) / CELL))
			if not cells.has(key):
				cells[key] = []
			(cells[key] as Array).append(t)
		for key: Vector2i in cells:
			_todo.append([gi, key, cells[key]])
	_todo.sort_custom(func(a: Array, b: Array) -> bool:
		return (Vector2(a[1]) * CELL - eye).length() < (Vector2(b[1]) * CELL - eye).length())


func _build_next() -> void:
	var job: Array = _todo.pop_front()
	var gi: int = job[0]
	var key: Vector2i = job[1]
	var bd := Buf.new()
	var bl := Buf.new()
	var row := _rows[gi] * MASK_W
	for t: Dictionary in job[2]:
		var kind: String = t.kind
		var age: String = t.age
		var hsh := _hash(float(t.x), float(t.z))
		var e := _model(kind, age, hsh)
		var h := float(t.h)
		var r := float(t.r)
		var xf := Transform3D(Basis(Vector3.UP, float(hsh % 628) / 100.0), Vector3(float(t.x), float(t.y), float(t.z)))
		var leaves: Array = LEAVES["maple%d" % maxi(0, int(t.maple))] if kind == "maple" else LEAVES.get(kind, LEAVES.zelkova)
		var bark: Array = BARK.get(kind, BARK.zelkova)
		var fk := 0.097 if age == "young" else 0.085 if kind == "fir" else 0.147
		var sy := h / float(e.H)
		var sxz := r / float(e.R)
		stats.tris_detail += _put(bd, e.d, xf, sxz, sy, h, leaves, bark, fk)
		stats.tris_lod += _put(bl, e.l, xf, sxz, sy, h, leaves, bark, fk)
		stats.trees += 1
		for tri in range(row + int(t.start) / 3, row + int(t.end) / 3):
			_bytes[tri] = 255
	var detail: float = KEYS["trees.detail"][3]
	var cell := Node3D.new()
	cell.name = "cell %d %d,%d" % [gi, key.x, key.y]
	(job[3] as Node if job.size() > 3 else self).add_child(cell)  # systems/biomes: its trees under their own node
	var dm := _node(_mesh(bd), 1)
	dm.visibility_range_end = _detail_range if _detail_range > 0.0 else detail
	var lm_mesh := _mesh(bl)
	var lm := _node(lm_mesh, 1)
	lm.visibility_range_begin = dm.visibility_range_end
	cell.add_child(dm)
	cell.add_child(lm)
	if _probe().call("value", "trees_shadow", "1") == "1":
		cell.add_child(_node(lm_mesh, BakedScene.SHADOW_LAYER))
	if _probe().call("value", "trees_lod_only", "0") == "1":
		dm.visible = false
		lm.visibility_range_begin = 0.0
	_detail.append(dm)
	_lod.append(lm)
	_cells.append(cell)
	stats.cells += 1


## systems/biomes: more trees (no old tree under them, start = end = 0), built like the others
## into their own node so the kinds can show and hide them. Returns that node.
func add_trees(list: Array) -> Node3D:
	var root := Node3D.new()
	root.name = "biome trees"
	add_child(root)
	var cells := {}
	for t: Dictionary in list:
		if _model(str(t.kind), str(t.age), 0).is_empty():
			continue
		var key := Vector2i(floori(float(t.x) / CELL), floori(float(t.z) / CELL))
		if not cells.has(key):
			cells[key] = []
		(cells[key] as Array).append(t)
	for key: Vector2i in cells:
		_todo.append([0, key, cells[key], root])
	set_process(true)
	return root


## world.js pine()+oldPine(): each harvestable pine keeps its node (hinge at the saw
## cut, hidden when felled); only its mesh is swapped.
func _replace_pines() -> void:
	var pines: Array = (baked.manifest.get("obstacles", {}) as Dictionary).get("pines", [])
	for i: int in baked.mesh_nodes:
		var node := baked.mesh_nodes[i] as MeshInstance3D
		if node == null:
			continue
		var mat: Array = baked.manifest.meshes[i].matrix
		for t: Dictionary in pines:
			if absf(float(mat[12]) - float(t.x)) < 0.05 and absf(float(mat[14]) - float(t.z)) < 0.05:
				var hsh := _hash(float(t.x), float(t.z))
				var e := _model("harvest", "", hsh)
				if e.is_empty():
					continue
				var aabb := node.mesh.get_aabb()
				var h := aabb.end.y  # the old crown's top above the cut
				var spread := maxf(aabb.size.x, aabb.size.z) * 0.5
				var side := 1.0 if float(t.x) > 0.0 else -1.0
				var xf := Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3.ZERO)
				var buf := Buf.new()
				_put(buf, e.d, xf, lerpf(h / float(e.H), spread / float(e.R), 0.5), h / float(e.H), h, LEAVES.pine, BARK.pine, 0.06)
				_pines.append([node, node.mesh, _mesh(buf)])
				node.mesh = _pines[-1][2]
				stats.pines += 1


## Probe by path: --script checks compile this (through Tune) before the autoloads exist.
static func _probe() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Probe")
