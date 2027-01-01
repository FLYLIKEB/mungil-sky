# face and back hair checks for tune.gd hero.face / hero.cheek / hero.backhair, toon on
extends Node
##   godot --path . res://systems/hero_parts/hero_face_shots.tscn -- --bake=<dir> --out=<dir> --tag=<name>
##     [--face=0.96] [--cheeks=0,1] [--backhair=k] [--views=a,b] [--toon=0|1]
## --face multiplies the baked head squash like tune.gd (1 = the web 문길). Toon = the owner's
## studio values (strength 1, 1 step, line 0.45, face shade 0.15) and the rim.* defaults.
## Writes <out>/<tag>-<view>.png: front, q34, side, walk, run, blink, talk, smile, back, back34, walkback.

const Parts := preload("res://systems/hero_parts/hero_parts.gd")

var view := ThreeView.new()
var cam := Camera3D.new()


func _ready() -> void:
	add_child(view)
	var baked := BakedScene.open(Probe.value("bake"))
	view.viewport.add_child(baked)
	view.viewport.add_child(cam)
	baked.apply_view(cam)
	cam.current = true
	var f: Variant = baked.manifest.get("finish")
	if f is Dictionary:
		for k: String in ["motion", "tint", "focal", "hero", "strength"]:
			view.set_finish(StringName(k), baked.value(f[k]))
	view.set_finish(&"strength", 0.0)  # no speed blur on close-ups
	var rig := HeroRig.new(baked)
	var parts: RefCounted = Parts.new(rig, baked)
	if Probe.args.has("backhair") and parts.has_method(&"set_backhair"):
		parts.call(&"set_backhair", float(Probe.value("backhair")))
	rig.head.scale.y *= float(Probe.value("face", "0.96"))
	rig.head.scale *= float(Probe.value("head", "1"))  # tune.gd hero.head
	if Probe.args.has("cheek"):  # tune.gd hero.cheek for every pass
		parts.call(&"set_cheek", float(Probe.value("cheek")))
	if Probe.value("toon", "1") == "1":
		Toon.install(baked)
		Toon.set_values(1.0, 1.0, 0.0, 1.0, Color("ffe0e9"), 0.0, 0.45, 14.26, Color("1b1918"))
		Toon.set_rim(1.3, 0.2, 0.8, Color.WHITE, 0.6, 0.0)  # render/toon rim.* defaults
		Toon.set_face(float(Probe.value("shade", "0.15")), Color("f6d0c4"))  # --shade: toon.face
	var out := Probe.value("out")
	if Probe.args.has("look"):
		parts.call(&"set_look", float(Probe.value("look")))  # tune.gd hero.look
	if Probe.args.has("dump"):
		parts.call(&"set_outfit", float(Probe.value("outfit", "0")))
		_dump(rig, Probe.value("dump"))
		get_tree().quit()
		return
	for turn: String in Probe.value("turns", "0").split(","):  # turn the hero: side light on the face
		rig.root.rotation.y = deg_to_rad(float(turn))
		var tag := Probe.value("tag", "shot") + ("" if turn == "0" else "-t" + turn)
		for k: String in Probe.value("cheeks", "").split(",", false):  # one pass per hero.cheek value
			parts.call(&"set_cheek", float(k))
			await _shoot(rig, parts, baked, out, "%s-c%s" % [tag, k])
		for k: String in Probe.value("outfits", "").split(",", false):  # one pass per hero.outfit value
			parts.call(&"set_outfit", float(k))
			var o: Variant = parts.get("outfit")
			if o != null and Probe.args.has("oldhakama"):  # the Tripo outfit with today's hakama
				(o as Object).set("tripo_hakama", false)
				parts.call(&"set_outfit", float(k))
			if o != null:
				print("OUTFIT missing ", (o as Object).get("missing"))
			await _shoot(rig, parts, baked, out, "%s-o%s" % [tag, k])
		if not Probe.args.has("cheeks") and not Probe.args.has("outfits"):
			await _shoot(rig, parts, baked, out, tag)
	get_tree().quit()


func _shoot(rig: HeroRig, parts: RefCounted, baked: BakedScene, out: String, tag: String) -> void:
	var t := baked.t0
	for v: String in Probe.value("views", "front,q34,side,walk").split(","):
		var state := "idle"
		var j := {"speed": 0.0}
		var steps := 1
		match v:
			"walk", "walkback", "bwalk":
				state = "run"
			"brun":
				state = "run"
				j = {"speed": 5.0}
				steps = 20
			"bdrink":
				state = "drink"
				steps = 40
				j = {"speed": 1.6}
				steps = 20
			"run":
				state = "run"
				j = {"speed": 5.0}
				steps = 20
		for k in steps:
			t += 1.0 / 60.0
			rig.update(t, 1.0 / 60.0, state, j)
			parts.call(&"update", state)
		if v == "bkneel":  # petting.gd's kneel and offered hand (the seated pose family)
			rig.pivot.position.y = 0.47
			rig.torso.rotation = Vector3(0.51, 0.07, -0.04)
			for l: Dictionary in rig.limbs:
				Petting.kneel_legs(l, 1.0)
				(l.arm as Node3D).rotation.x = -0.48
		match v:
			"talk":
				rig.express("calm", 0.85, 1.0)
			"smile":
				rig.express("joy", 0.25, 1.0)
			_:
				rig.express("", 0.0, 1.0)
		if v == "blink":
			for e in rig.eyes:
				e.scale.y = 0.12
		if v in ["front", "q34", "side", "blink", "talk", "smile", "back", "back34", "bfront", "bq34", "bside", "bback"]:
			rig.head.rotation = Vector3.ZERO
		var head := rig.head.global_position + Vector3(0, -0.02, 0)
		var o := rig.root.global_position
		cam.fov = 30.0
		match v:
			"front", "blink", "talk", "smile":
				cam.look_at_from_position(head + rig.root.basis * Vector3(0, 0.02, 1.9), head, Vector3.UP)
			"q34":
				cam.look_at_from_position(head + rig.root.basis * Vector3(1.3, 0.06, 1.4), head, Vector3.UP)
			"side":
				cam.look_at_from_position(head + rig.root.basis * Vector3(1.9, 0.02, 0.0), head, Vector3.UP)
			"back":
				cam.look_at_from_position(head + rig.root.basis * Vector3(0, 0.0, -1.5), head + rig.root.basis * Vector3(0, -0.1, 0), Vector3.UP)
			"back34":
				cam.look_at_from_position(head + rig.root.basis * Vector3(-1.0, 0.05, -1.1), head + rig.root.basis * Vector3(0, -0.1, 0), Vector3.UP)
			"walk":
				cam.look_at_from_position(head + rig.root.basis * Vector3(0.9, 0.05, 1.5), head + rig.root.basis * Vector3(0, -0.2, 0), Vector3.UP)
			"walkback":
				cam.look_at_from_position(head + rig.root.basis * Vector3(-0.9, 0.05, -1.5), head + rig.root.basis * Vector3(0, -0.2, 0), Vector3.UP)
			"bfront", "bq34", "bside", "bback", "bwalk", "brun", "bdrink", "bkneel":  # full body, same spot and light
				var dir: Vector3 = {"bfront": Vector3(0, 0, 1), "bq34": Vector3(-0.72, 0, 0.7), "bside": Vector3(1, 0, 0),
					"bback": Vector3(0, 0, -1), "bwalk": Vector3(1, 0, -0.25), "brun": Vector3(1, 0, 0.15),
					"bdrink": Vector3(-0.72, 0, 0.7), "bkneel": Vector3(1, 0, -0.1)}[v]
				var mid := o + Vector3(0, (head.y - o.y) * 0.5 + 0.02, 0)
				cam.look_at_from_position(mid + rig.root.basis * (dir * 4.6) + Vector3(0, 0.25, 0), mid, Vector3.UP)
			_:
				cam.look_at_from_position(o + rig.root.basis * Vector3(-2.2, 1.2, 3.8), o + rig.root.basis * Vector3(0, 0.95, 0), Vector3.UP)
		for i in 6:
			await RenderingServer.frame_post_draw
		var path := "%s/%s-%s.png" % [out, tag, v]
		get_viewport().get_texture().get_image().save_png(path)
		print("SHOT ", path)


## --dump=<file.json>: every visible mesh of the rest pose, as triangles in the space of the rig
## node it rides on (torso, head, arm/leg/knee per side, sheath, hilt, tail), for fitting outfits.
func _dump(rig: HeroRig, path: String) -> void:
	var groups := {"torso": rig.torso, "head": rig.head, "sheath": rig.sheath, "hilt": rig.hilt}
	for l: Dictionary in rig.limbs:
		var s := "N" if float(l.s) < 0.0 else "P"
		groups["arm" + s] = l.arm
		groups["leg" + s] = l.leg
		groups["knee" + s] = l.knee
	var tail := rig.root.find_child("문길 꼬리", true, false)
	if tail is Node3D:
		groups["tail"] = tail
	var by_node := {}
	var xf := {}
	for k: String in groups:
		by_node[groups[k]] = k
		xf[k] = _flat((groups[k] as Node3D).global_transform)
	var meshes: Array = []
	for n: Node in rig.root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name == "toon hull" or not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		var g: Node = mi.get_parent()
		while g != null and not by_node.has(g):
			g = g.get_parent()
		if g == null:
			continue
		var into := (g as Node3D).global_transform.affine_inverse() * mi.global_transform
		var tris: Array[float] = []
		for si in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				for i in v.size():
					idx.append(i)
			for i in idx:
				var p := into * v[i]
				tris.append_array([p.x, p.y, p.z])
		meshes.append({"group": by_node[g], "name": String(mi.get_path()).get_file(), "path": String(rig.root.get_path_to(mi)), "tris": tris,
			"vc": bool(mi.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR),
			"eye": rig.eyes.any(func(e: Node3D) -> bool: return e.is_ancestor_of(mi))})
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"xf": xf, "meshes": meshes}))
	print("DUMP ", meshes.size(), " meshes")


func _flat(t: Transform3D) -> Array[float]:
	return [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z,
		t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]
