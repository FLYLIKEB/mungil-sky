extends RefCounted
## night-gfx ISSUES 12: the rolling river stone (environment.js riverStone, one per island) read as a glass
## ball (a smooth 22x14 sphere in the toon light), then as a football (v1, even facets). Same program, same
## instances and the same push and hit code (only the mesh changes): a low, lopsided boulder with a few big
## faces of different sizes, worn edges, the lower third below the ground, lit top and dark underside, moss on
## the ground line and a few lichen patches. Made in Blender (bundles/night-gfx/blender/river_stone.py ->
## data/night_river_stone.json, scene river_stone.blend).

const DATA := "res://data/night_river_stone.json"


## Call once the bake is built (before Tune: Toon patches the same program either way).
static func apply(baked: Node) -> void:
	var f := FileAccess.get_file_as_string(DATA)
	if f == "":
		return
	var d: Dictionary = JSON.parse_string(f)
	for n: Node in baked.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null or mm.mesh.get_surface_count() != 1:
			continue
		var mat := mm.mesh.surface_get_material(0) as ShaderMaterial
		if mat == null or not mat.shader.code.contains("finishInfo=vec2(8."):  # surfaces.js finish 8: the river stone
			continue
		mm.mesh = _mesh(d, mm.mesh, mat)


## The Blender triangles in the original surface's layout (its custom channels kept at their first value).
static func _mesh(d: Dictionary, old: Mesh, mat: Material) -> ArrayMesh:
	var p: Array = d.positions
	var nn: Array = d.normals
	var cc: Array = d.colors
	var count := p.size() / 3
	var src := old.surface_get_arrays(0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	pos.resize(count)
	nrm.resize(count)
	col.resize(count)
	for i in count:
		pos[i] = Vector3(p[i * 3], p[i * 3 + 1], p[i * 3 + 2])
		nrm[i] = Vector3(nn[i * 3], nn[i * 3 + 1], nn[i * 3 + 2])
		col[i] = Color(cc[i * 3], cc[i * 3 + 1], cc[i * 3 + 2])
	var idx := PackedInt32Array()
	idx.resize(count)
	for i in range(0, count - 2, 3):  # three / Blender: counter-clockwise front faces; Godot: clockwise
		idx[i] = i
		idx[i + 1] = i + 2
		idx[i + 2] = i + 1
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = idx
	var flags := 0
	for k: int in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if src[k] != null:
			var uv := PackedVector2Array()
			uv.resize(count)
			arrays[k] = uv
	for slot in 4:
		var k := Mesh.ARRAY_CUSTOM0 + slot
		if src[k] is PackedFloat32Array:
			var s: PackedFloat32Array = src[k]
			var per := s.size() / maxi((src[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 1)
			var out := PackedFloat32Array()
			out.resize(count * per)
			for i in count:
				for j in per:
					out[i * per + j] = s[j]
			arrays[k] = out
			flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + slot * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	m.surface_set_material(0, mat)
	return m
