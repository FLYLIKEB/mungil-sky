# main.js camera (compare.gd), moved: close-up captures for the Look profiles.
class_name LookShots
extends Node
## Same as game/compare.gd plus a camera override, for face/animal/grass cuts.
##   godot --path . res://render/look/look_shots.tscn -- --bake=<dir> --shot=<png> [--look=new]
##     [--eye=x,y,z --at=x,y,z] [--fov=deg] [--ratio=2] [--list] [--toggle] [--perf=frames]   (--list prints rig and named mesh positions)

var view := ThreeView.new()
var cam := Camera3D.new()
var baked_ref: BakedScene


func _ready() -> void:
	if Probe.args.has("ratio"):  # css size × ratio, as the phone renders (window --size is in device pixels)
		get_window().content_scale_factor = float(Probe.value("ratio"))
		view.pixel_ratio = float(Probe.value("ratio"))
	add_child(view)
	var baked := BakedScene.open(Probe.value("bake", "res://baked/soljae.scn"))
	baked_ref = baked
	view.viewport.add_child(baked)
	view.viewport.add_child(cam)
	baked.apply_view(cam)
	cam.current = true
	var f: Variant = baked.manifest.get("finish")
	if f is Dictionary:
		for k: String in ["motion", "tint", "focal", "hero", "strength"]:
			view.set_finish(StringName(k), baked.value(f[k]))
	if Probe.args.has("eye"):
		var e := _vec(Probe.value("eye"))
		var at := _vec(Probe.value("at"))
		cam.global_transform = Transform3D.IDENTITY.looking_at(at - e, Vector3.UP)
		cam.global_position = e
		cam.near = 0.03
		if Probe.args.has("fov"):
			cam.fov = float(Probe.value("fov"))
		view.set_finish(&"strength", 0.0)  # no speed blur on a still close-up
	else:
		var layer := CanvasLayer.new()  # compare.gd's HUD shade on the full view
		layer.layer = 1
		layer.add_child(HudShade.new())
		add_child(layer)
	if Probe.args.has("list"):
		for n: Node in baked.find_children("*", "Node3D", true, false):
			var s := str(n.name)
			if not s.begins_with("@") and not s.begins_with("n") and s != "mesh":
				print("NODE ", s, " ", (n as Node3D).global_position)
	if Probe.args.has("toon"):  # --toon=strength,steps,soft,world,shade,rim,width,far,ink (render/toon)
		Toon.install(baked)
		var t := Probe.value("toon").split(",")
		Toon.set_values(float(t[0]), float(t[1]), float(t[2]), float(t[3]), Color(t[4]), float(t[5]), float(t[6]), float(t[7]), Color(t[8]))
		print("TOON ", Toon.stats)
	if Probe.args.has("komorebi"):  # --komorebi=strength,size,soft,glow (render/komorebi)
		Komorebi.install(baked)
		var k := Probe.value("komorebi").split(",")
		Komorebi.set_values(float(k[0]), float(k[1]), float(k[2]), float(k[3]))
		if k.size() > 4:
			Komorebi.debug_pools()
	LookLayer.apply(view, baked, cam)
	if Probe.args.has("toggle"):  # build the new look, then switch back: must equal the original
		await RenderingServer.frame_post_draw
		Look.set_profile(Look.Profile.ORIGINAL)
	if Probe.args.has("perf"):  # frame time with vsync off: --perf=<frames>
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		for i in 120:
			await RenderingServer.frame_post_draw
		var n := int(Probe.value("perf"))
		var times := PackedFloat64Array()
		var last := Time.get_ticks_usec()
		for i in n:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
		times.sort()
		var sum := 0.0
		for t in times:
			sum += t
		print("PERF ", Probe.value("look", "original"), " ", Probe.value("quality", "high"), " mean=%.2f p50=%.2f p90=%.2f p99=%.2f ms" % [sum / n, times[n / 2], times[n * 9 / 10], times[n * 99 / 100]])
		get_tree().quit()
	if Probe.args.has("series"):  # one window, many captures: --series=<dir> --cuts=name@eye@at@fov;... --sets=name@kom@toon;...
		await _series(Probe.value("series"))
		get_tree().quit()
		return
	if Probe.args.has("shot"):
		Probe.shoot(Probe.value("shot"), int(Probe.value("frames", "10")))


static func _vec(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


## Every cut × every set in one run. A set is name@komorebi(s,size,soft,glow or -)@toon(9 values or -).
func _series(dir: String) -> void:
	Komorebi.install(baked_ref)
	Toon.install(baked_ref)
	print("TOON ", Toon.stats)
	if Probe.args.has("hull_list"):
		for n: Node in baked_ref.find_children("*", "MeshInstance3D", true, false):
			if str(n.name).contains(Probe.value("hull_list")):
				print("HULL? ", n.name, " ", n.get_node_or_null("toon hull") != null, " ", (n as MeshInstance3D).mesh, " vis=", (n as Node3D).is_visible_in_tree())
	DirAccess.make_dir_recursive_absolute(dir)
	for cut: String in Probe.value("cuts").split(";"):
		var c := cut.split("@")
		var e := _vec(c[1])
		cam.global_transform = Transform3D.IDENTITY.looking_at(_vec(c[2]) - e, Vector3.UP)
		cam.global_position = e
		cam.fov = float(c[3])
		cam.near = 0.03
		for set_text: String in Probe.value("sets").split(";"):
			var st := set_text.split("@")
			var k := (st[1] if st[1] != "-" else "0,0.55,0.45,0").split(",")
			Komorebi.set_values(float(k[0]), float(k[1]), float(k[2]), float(k[3]))
			var t := (st[2] if st.size() > 2 and st[2] != "-" else "0,2,0.5,0,ffffff,0,0,24,826659").split(",")
			Toon.set_values(float(t[0]), float(t[1]), float(t[2]), float(t[3]), Color(t[4]), float(t[5]), float(t[6]), float(t[7]), Color(t[8]))
			if t.size() > 10:
				Toon.set_face(float(t[9]), Color(t[10]))
			for i in 12:
				await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png("%s/%s-%s.png" % [dir, c[0], st[0]])
			print("SHOT ", c[0], "-", st[0])
