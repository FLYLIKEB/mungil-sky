# review shots for HeroParts: the original 문길 with and without the new back hair and hands
extends Node
##   godot --path . res://systems/hero_parts/hero_parts_shots.tscn -- --bake=<dir> --out=<dir> --parts=0|1 [--views=a,b]
## Writes <out>/<old|new>-<view>.png: back, back34, side, body, hand_relax, hand_cup, hand_grip, fight, hand_open.

const Parts := preload("res://systems/hero_parts/hero_parts.gd")  # works before the class cache knows HeroParts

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
	var on := Probe.value("parts", "1") == "1"
	var parts: RefCounted = Parts.new(rig, baked) if on else null
	var palm: Node3D
	for r: Dictionary in baked.manifest.get("rigs", []):
		if str(r.name) == "palm":
			palm = baked.rig_nodes[int(r.root)]
	rig.root.rotation.y = 0.0
	var out := Probe.value("out")
	var tag := "new" if on else "old"
	var t := baked.t0
	for v: String in Probe.value("views", "back,back34,side,body,hand_relax,hand_cup,hand_grip,fight,hand_open").split(","):
		var state := "idle"
		var steps := 1
		var j := {"speed": 0.0}
		match v:
			"hand_cup":
				state = "drink"
			"hand_grip", "fight":
				state = "slash"
				steps = 10
		for k in steps:
			t += 1.0 / 60.0
			if state == "slash":
				j = {"slash": maxf(0.0, 0.38 - k / 60.0), "combo": 1, "speed": 0.0}
			rig.update(t, 1.0 / 60.0, state, j)
			if parts:
				parts.call(&"update", state)
		if palm:
			palm.visible = v == "hand_open"
		var head := rig.head.global_position
		var o := rig.root.global_position
		var hand := (rig.limbs[1].arm as Node3D).global_transform * Vector3(0, -0.47, 0.02)
		cam.fov = 30.0
		match v:
			"back":
				cam.look_at_from_position(head + Vector3(0, 0.1, -1.6), head + Vector3(0, -0.05, 0), Vector3.UP)
			"back34":
				cam.look_at_from_position(head + Vector3(-1.1, 0.15, -1.15), head + Vector3(0, -0.05, 0), Vector3.UP)
			"side":
				cam.look_at_from_position(head + Vector3(1.6, 0.05, 0), head + Vector3(0, -0.05, 0), Vector3.UP)
			"fight":  # the sword hand mid-swing, whole body
				cam.look_at_from_position(o + Vector3(2.2, 1.3, 3.4), o + Vector3(0, 0.95, 0), Vector3.UP)
			"body":
				cam.look_at_from_position(o + Vector3(-2.6, 1.2, -4.6), o + Vector3(0, 0.85, 0), Vector3.UP)
			"hand_open":
				if palm:
					palm.global_position = o + Vector3(0.25, 0.9, 0.55)
					palm.rotation = Vector3.ZERO
					cam.look_at_from_position(palm.global_position + Vector3(0.25, 0.45, 0.35), palm.global_position, Vector3.UP)
			_:
				cam.look_at_from_position(hand + Vector3(0.55, 0.05, 0.35), hand, Vector3.UP)
		for i in 6:
			await RenderingServer.frame_post_draw
		var path := "%s/%s-%s.png" % [out, tag, v]
		get_viewport().get_texture().get_image().save_png(path)
		print("SHOT ", path, " hands ", parts.get(&"_pose") if parts else "-", " sword ", rig.sword.visible, " palm ", palm.global_position if palm else Vector3.ZERO)
	get_tree().quit()
