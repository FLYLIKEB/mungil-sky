extends Node
## Before/after tree captures in one run (systems/trees), side by side in one png:
##   godot_quiet.sh --path . --resolution 390x844 res://tools/tree_shots.tscn -- --mode=play --trees=1
##     --spots=res://tools/grass_spots.json --out=/abs/dir [--only=a,b] [--tune=<json>] [--perf=1]
## Left: trees.new 0 (the baked trees). Right: trees.new 1 (TreeGrove).

const SUNSET := {"time.warmth": 1.0, "sun.height": -30, "sun.color": "#ffb070", "sun.energy": 0.8}
const NIGHT := {"time.night": 1.0, "sun.energy": 0.15, "ambient.energy": 0.5}

var game: Node
var spots: Dictionary
var out := ""
var _cam_override := Transform3D()
var _override := false


func _ready() -> void:
	process_priority = 1000  # after the game has placed its camera
	spots = JSON.parse_string(FileAccess.get_file_as_string(Probe.value("spots", "res://tools/grass_spots.json")))
	# one spot per tree kind: 9 m from an adult tree of that kind, looking at it
	var kinds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://systems/trees/kinds.json"))
	for g: Dictionary in kinds.groves:
		var mid := Vector2.ZERO
		for t: Dictionary in g.trees:
			mid += Vector2(float(t.x), float(t.z)) / float((g.trees as Array).size())
		for t: Dictionary in g.trees:
			var k := "tree-%s" % t.kind
			if spots.has(k) or t.age == "young":
				continue
			var to := (mid - Vector2(float(t.x), float(t.z))).normalized()  # stand on the grove side, not over the cliff
			var d := 7.5 + float(t.r)
			var a := float(Probe.value("spot_angle", "0.7"))  # a fixed side: these views were checked by eye
			var x := float(t.x) + sin(a) * d
			var z := float(t.z) + cos(a) * d
			var look := atan2(float(t.x) - x, float(t.z) - z)
			spots[k] = {"x": x, "y": float(t.y) + 0.3, "z": z, "yaw": look + PI, "look": look}
			if not spots.has("behind-" + str(t.kind)):  # 문길 just past the tree: the camera looks through its crown
				var bx := float(t.x) + to.x * (float(t.r) * 0.5 + 1.0)
				var bz := float(t.z) + to.y * (float(t.r) * 0.5 + 1.0)
				var away := atan2(to.x, to.y)  # 문길 walks away from the tree: the camera behind it is in the crown
				spots["behind-" + str(t.kind)] = {"x": bx, "y": float(t.y) + 0.3, "z": bz, "yaw": away + PI, "look": away}
	out = Probe.value("out")
	game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	add_child(game)
	await _frames(20)
	var shots: Array = [
		["start-walk", "start", "walk", {}], ["s0-walk", "0", "walk", {}], ["s0-fly", "0", "fly", {}], ["s0-far", "0", "far", {}],
		["s1-walk", "1", "walk", {}], ["s4-walk", "4", "walk", {}], ["s5-walk", "5", "walk", {}], ["s3-walk", "3", "walk", {}],
		["pine-walk", "tree-pine", "walk", {}], ["maple-walk", "tree-maple", "walk", {}], ["cherry-walk", "tree-cherry", "walk", {}],
		["fir-walk", "tree-fir", "walk", {}], ["zelkova-walk", "tree-zelkova", "walk", {}], ["pine-fly", "tree-pine", "fly", {}], ["maple-fly", "tree-maple", "fly", {}],
		["crown-clear", "behind-zelkova", "walk", {}], ["crown-clear-pine", "behind-pine", "walk", {}], ["leaf-full", "start", "walk", {"trees.leaf": 1.45, "trees.cut": 0.35}], ["far-lod", "0", "far", {"trees.detail": 10.0}],
		["autumn-walk", "autumn", "walk", {}], ["autumn-fly", "autumn", "fly", {}], ["s0-sunset", "0", "walk", SUNSET], ["s0-night", "0", "walk", NIGHT],
		["cherry-sunset", "tree-cherry", "walk", SUNSET], ["maple-sunset", "tree-maple", "walk", SUNSET], ["cherry-fly", "tree-cherry", "fly", {}], ["cherry-white", "tree-cherry", "walk", {"trees.cherry": 0.0}], ["cherry-deep", "tree-cherry", "walk", {"trees.cherry": 2.0}],
	]
	var only := Probe.value("only")
	var tune: Tune = game.get_node_or_null("Tune")
	var tg: TreeGrove = game.get("trees")
	for s: Array in shots:
		if only != "" and not (only.split(",") as Array).has(s[0]):
			continue
		var imgs: Array[Image] = []
		for on: float in [0.0, 1.0]:
			var d: Dictionary = (s[3] as Dictionary).duplicate()
			d["trees.new"] = on
			if tune:
				tune.apply(d)
			elif tg:
				tg.configure(on > 0.5, 1.0, 1.0, 1.0, 0.5, 42.0)
			_place(spots[s[1]], s[2])
			await _frames(8)
			imgs.append(get_viewport().get_texture().get_image())
		var a := imgs[0]
		var w := a.get_width()
		var pair := Image.create(w * 2 + 6, a.get_height(), false, a.get_format())
		pair.fill(Color.WHITE)
		pair.blit_rect(a, Rect2i(0, 0, w, a.get_height()), Vector2i.ZERO)
		pair.blit_rect(imgs[1], Rect2i(0, 0, w, a.get_height()), Vector2i(w + 6, 0))
		DirAccess.make_dir_recursive_absolute(out)
		pair.save_png("%s/%s.png" % [out, s[0]])
		print("SHOT ", out, "/", s[0], ".png")
	if Probe.value("perf", "0") == "1":
		await _perf(tune)
	print("TREE SHOTS DONE")
	get_tree().quit()


## Frame time at the start spot with the old and new trees, alternating.
func _perf(tune: Tune) -> void:
	var vp: RID = (game.view as ThreeView).viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var res := {"old": [], "new": []}
	for on: float in [0.0, 1.0, 0.0, 1.0, 0.0, 1.0]:
		tune.apply({"trees.new": on})
		_place(spots[Probe.value("perf_spot", "0")], "walk")
		await _frames(30)
		var t0 := Time.get_ticks_usec()
		var gpu := 0.0
		for i in 90:
			await RenderingServer.frame_post_draw
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		(res["new" if on > 0.5 else "old"] as Array).append([snappedf((Time.get_ticks_usec() - t0) / 90000.0, 0.01), snappedf(gpu / 90.0, 0.01),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	print("PERF [ms frame, ms gpu, draws, primitives] ", JSON.stringify(res))


func _place(sp: Dictionary, view: String) -> void:
	var p: Player = game.player
	p.x = float(sp.x)
	p.z = float(sp.z)
	p.y = float(sp.y)
	p.vx = 0.0
	p.vy = 0.0
	p.vz = 0.0
	p.yaw = float(sp.yaw)
	p.pitch = 0.28
	p.zoom = 1.0
	var at := Vector3(p.x, p.y, p.z)
	var ahead := Vector3(sin(float(sp.look)), 0.0, cos(float(sp.look)))
	_override = view != "walk"
	match view:
		"fly":
			_cam_override = Transform3D.IDENTITY.looking_at(ahead * 14.0 + Vector3(0, -8, 0), Vector3.UP).translated(at + Vector3(0, 9, 0) - ahead * 6.0)
		"far":
			_cam_override = Transform3D.IDENTITY.looking_at(ahead * 45.0 + Vector3(0, -30, 0), Vector3.UP).translated(at + Vector3(0, 30, 0) - ahead * 45.0)


func _process(_dt: float) -> void:
	if _override and game:
		(game.cam as Camera3D).global_transform = _cam_override


func _frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw
