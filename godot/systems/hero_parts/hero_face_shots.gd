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
	if Probe.value("toon", "1") == "1":
		Toon.install(baked)
		Toon.set_values(1.0, 1.0, 0.0, 1.0, Color("ffe0e9"), 0.0, 0.45, 14.26, Color("1b1918"))
		Toon.set_rim(1.3, 0.2, 0.8, Color.WHITE, 0.6, 0.0)  # render/toon rim.* defaults
		Toon.set_face(float(Probe.value("shade", "0.15")), Color("f6d0c4"))  # --shade: toon.face
	var out := Probe.value("out")
	for turn: String in Probe.value("turns", "0").split(","):  # turn the hero: side light on the face
		rig.root.rotation.y = deg_to_rad(float(turn))
		var tag := Probe.value("tag", "shot") + ("" if turn == "0" else "-t" + turn)
		for k: String in Probe.value("cheeks", "").split(",", false):  # one pass per hero.cheek value
			parts.call(&"set_cheek", float(k))
			await _shoot(rig, parts, baked, out, "%s-c%s" % [tag, k])
		if not Probe.args.has("cheeks"):
			await _shoot(rig, parts, baked, out, tag)
	get_tree().quit()


func _shoot(rig: HeroRig, parts: RefCounted, baked: BakedScene, out: String, tag: String) -> void:
	var t := baked.t0
	for v: String in Probe.value("views", "front,q34,side,walk").split(","):
		var state := "idle"
		var j := {"speed": 0.0}
		var steps := 1
		match v:
			"walk", "walkback":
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
		if v in ["front", "q34", "side", "blink", "talk", "smile", "back", "back34"]:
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
			_:
				cam.look_at_from_position(o + rig.root.basis * Vector3(-2.2, 1.2, 3.8), o + rig.root.basis * Vector3(0, 0.95, 0), Vector3.UP)
		for i in 6:
			await RenderingServer.frame_post_draw
		var path := "%s/%s-%s.png" % [out, tag, v]
		get_viewport().get_texture().get_image().save_png(path)
		print("SHOT ", path)
