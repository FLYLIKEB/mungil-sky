extends SceneTree
## props-tripo: list the baked meshes round a camp offset (which parts make the stone lantern, the hook kettle...).
##   godot --headless --path . --script res://tools/props_tripo_probe.gd -- --island=3 --at=-3.3,0.6,-0.3 --r=0.9
var g: Node
var n := 0
var island := 3
var at := Vector3(-3.3, 0.6, -0.3)
var r := 0.9


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--island="):
			island = int(a.substr(9))
		if a.begins_with("--at="):
			var p := a.substr(5).split(",")
			at = Vector3(float(p[0]), float(p[1]), float(p[2]))
		if a.begins_with("--r="):
			r = float(a.substr(4))
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	n += 1
	if n < 5:
		return false
	for i: int in Tour.world.places.size():
		if island >= 0 and i != island:
			continue
		var f: Dictionary = Tour.world.places[i].fire
		var fire := Vector3(float(f.x), float(f.y), float(f.z))
		print("FIRE ", i, " ", fire, " terrain ", Terrain.height(i, fire.x, fire.z))
		for node: Node in g.baked.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			var ab := mi.global_transform * mi.get_aabb()
			var d := ab.get_center() - fire
			if d.distance_to(at) < r and ab.size.length() < 2.5:
				var m := mi.mesh.surface_get_material(0) as ShaderMaterial if mi.mesh else null
				print("MESH ", i, " ", mi.name, " c=", d, " size=", ab.size, " vis=", mi.is_visible_in_tree(), " diffuse=", m.get_shader_parameter(&"diffuse") if m else null, " emis=", m.get_shader_parameter(&"emissive") if m else null, " parent=", mi.get_parent().name)
	return true
