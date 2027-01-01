# face length check for tune.gd hero.face: the same 문길 (with HeroParts) at a given face value
extends Node
##   godot --path . res://systems/hero_parts/hero_face_shots.tscn -- --bake=<dir> --out=<dir> --face=<f> [--views=a,b]
## --face=1 is the game now (tune.gd's uniform head scale), 0.895 the web 문길.
## Writes <out>/face<f>-<view>.png: front, q34, side, walk, run, blink, talk, smile.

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
	var rig := HeroRig.new(baked)
	var parts: RefCounted = Parts.new(rig, baked)
	var face := float(Probe.value("face", "1"))
	rig.head.scale = Vector3(1.0 + (1.0 - face) * 0.24, face, 1.0)  # as tune.gd with hero.head = 1
	rig.root.rotation.y = 0.0
	var out := Probe.value("out")
	var t := baked.t0
	for v: String in Probe.value("views", "front,q34,side,walk,run,blink,talk,smile").split(","):
		var state := "idle"
		var j := {"speed": 0.0}
		var steps := 1
		match v:
			"walk":
				state = "run"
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
		rig.head.rotation = Vector3.ZERO if v in ["front", "q34", "side", "blink", "talk", "smile"] else rig.head.rotation
		var head := rig.head.global_position + Vector3(0, -0.02, 0)
		var o := rig.root.global_position
		cam.fov = 30.0
		match v:
			"front", "blink", "talk", "smile":
				cam.look_at_from_position(head + Vector3(0, 0.02, 1.15), head, Vector3.UP)
			"q34":
				cam.look_at_from_position(head + Vector3(0.78, 0.04, 0.85), head, Vector3.UP)
			"side":
				cam.look_at_from_position(head + Vector3(1.15, 0.02, 0.0), head, Vector3.UP)
			_:
				cam.look_at_from_position(o + Vector3(-2.2, 1.2, 3.8), o + Vector3(0, 0.95, 0), Vector3.UP)
		for i in 6:
			await RenderingServer.frame_post_draw
		var path := "%s/face%s-%s.png" % [out, Probe.value("face", "1"), v]
		get_viewport().get_texture().get_image().save_png(path)
		print("SHOT ", path)
	get_tree().quit()
