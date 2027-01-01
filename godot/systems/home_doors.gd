class_name HomeDoors
extends RefCounted
## room.js sliding screens: two per room house, drawn from a canvas the bake cannot
## capture (they came out white and always shut). Same canvas, same slide:
## open while the player is at the house (|u| < 2.45, -2.1 <= v < 4.45), 6/s.

var _pairs: Array = []  # [{site, nodes: [Node3D, Node3D], base: [Vector3, Vector3], out: [Vector3, Vector3], slide}]


static func _canvas() -> ImageTexture:
	var img := Image.create(128, 256, false, Image.FORMAT_RGBA8)
	var lin := func(hex: String) -> Color: return Color(hex).srgb_to_linear()  # the program has no source_color hint here
	img.fill(lin.call("6a412d"))
	for k in 5:
		for j in 7:
			img.fill_rect(Rect2i(8 + k * 23, 9 + j * 28, 20, 25), lin.call("ffdf9e"))
	img.fill_rect(Rect2i(8, 208, 112, 39), lin.call("af7342"))
	img.flip_y()  # CanvasTexture flipY: uploaded bottom row first
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _init(baked: BakedScene) -> void:
	var known := {}
	for t: Dictionary in baked.manifest.textures:
		known[str(t.uuid)] = true
	var doors: Array[Node3D] = []
	var mats := {}
	for i: int in baked.mesh_nodes:
		var md: Dictionary = baked.manifest.meshes[i]
		if md.get("geoType") != "BoxGeometry" or (md.materials as Array).is_empty():
			continue
		var m: Dictionary = baked.manifest.materials[int(md.materials[0])]
		if m.get("type") == "MeshLambertMaterial" and m.get("map") is String and not known.has(str(m.map)):
			doors.append(baked.mesh_nodes[i])
			mats[int(md.materials[0])] = true
	if doors.is_empty():
		return
	var tex := _canvas()
	for d: Node3D in doors:
		var mi := d as MeshInstance3D
		if mi and mi.get_active_material(0) is ShaderMaterial:
			(mi.get_active_material(0) as ShaderMaterial).set_shader_parameter(&"map", tex)
	var used := {}
	for a: Node3D in doors:
		if used.has(a):
			continue
		for b: Node3D in doors:
			if b == a or used.has(b) or a.position.distance_to(b.position) > 1.5:
				continue
			used[a] = true
			used[b] = true
			var mid := (a.position + b.position) * 0.5
			var site := {}
			for n in 6:
				var s: Dictionary = Flight.home(n)
				if not s.is_empty() and s.room and (site.is_empty() or Vector2(mid.x - s.x, mid.z - s.z).length() < Vector2(mid.x - site.x, mid.z - site.z).length()):
					site = s
			_pairs.append({"site": site, "nodes": [a, b], "base": [a.position, b.position],
				"out": [(a.position - mid).normalized(), (b.position - mid).normalized()], "slide": 0.0})
			break


func update(dt: float, p: Player) -> void:
	for pair: Dictionary in _pairs:
		var site: Dictionary = pair.site
		var open := false
		if not site.is_empty() and p.ground == int(site.i):
			var l := Flight.site_local(site, p.x, p.z)
			open = absf(l.x) < 2.45 and l.y >= -2.1 and l.y < 4.45
		var s := clampf(float(pair.slide) + (1.0 if open else -1.0) * dt * 6.0, 0.0, 1.0)
		if s == float(pair.slide):
			continue
		pair.slide = s
		for k in 2:
			(pair.nodes[k] as Node3D).position = (pair.base[k] as Vector3) + (pair.out[k] as Vector3) * s * 1.01
