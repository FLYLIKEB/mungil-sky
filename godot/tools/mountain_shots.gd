extends Node
## Before/after far-mountain captures (systems/mountains), side by side in one png:
##   godot_quiet.sh --rendering-method gl_compatibility --path . --resolution 390x844 res://tools/mountain_shots.tscn --
##     --mode=play --mountains=1 --trees=1 --out=/abs/dir [--only=a,b] [--tune=<json>] [--perf=1]
## Left: mountain.new 0 (the baked ridgelines). Right: mountain.new 1 (MountainRange).

const SUNSET := {"time.warmth": 1.0, "sun.height": -30, "sun.color": "#ffb070", "sun.energy": 0.8}
const NIGHT := {"time.night": 1.0, "sun.energy": 0.15, "ambient.energy": 0.5}
const S := PI
const W := -PI / 2.0
const E := PI / 2.0
const N := 0.0

var game: Node
var spots := {"start": {"x": 0.0, "y": 30.0, "z": 0.0}, "3": {"x": 0.0, "z": -143.8, "y": 32.0}, "4": {"x": 33.96, "z": 5.46, "y": 29.0}}
var out := ""
var _cam_override := Transform3D()
var _override := false


func _ready() -> void:
	process_priority = 1000  # after the game has placed its camera
	out = Probe.value("out")
	game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	add_child(game)
	await _frames(20)
	var shots: Array = [  # [name, spot, view, look, tune]
		["walk-south", "start", "walk", S, {}], ["walk-west", "start", "walk", W, {}], ["walk-east", "4", "walk", E, {}], ["walk-north", "3", "walk", N, {}],
		["fly-west", "start", "fly", W, {}], ["fly-south", "3", "fly", S, {}], ["high-west", "start", "high", W, {}],
		["sunset-walk", "start", "walk", W, SUNSET], ["sunset-fly", "start", "fly", W, SUNSET], ["night-fly", "start", "fly", W, NIGHT],
		["snow-low", "start", "fly", W, {"mountain.snow": 20.0}], ["haze-0", "start", "fly", W, {"mountain.haze": 0.0}], ["haze-2", "start", "fly", W, {"mountain.haze": 2.0}],
	]
	var only := Probe.value("only")
	var tune: Tune = game.get_node_or_null("Tune")
	var mr: MountainRange = game.get("mountains")
	for s: Array in shots:
		if only != "" and not (only.split(",") as Array).has(s[0]):
			continue
		var imgs: Array[Image] = []
		for on: float in [0.0, 1.0]:
			var d: Dictionary = (s[4] as Dictionary).duplicate()
			d["mountain.new"] = on
			if tune:
				tune.apply(d)
			elif mr:
				mr.configure(on > 0.5, float(d.get("mountain.snow", 46.0)), float(d.get("mountain.haze", 1.0)))
			var sp: Dictionary = (spots[s[1]] as Dictionary).duplicate()
			sp.look = s[3]
			sp.yaw = float(s[3]) + PI
			_place(sp, s[2])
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
	print("MOUNTAIN SHOTS DONE")
	get_tree().quit()


## Frame time at the start spot with the old and new trees, alternating.
func _perf(tune: Tune) -> void:
	var vp: RID = (game.view as ThreeView).viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var res := {"old": [], "new": []}
	for on: float in [0.0, 1.0, 0.0, 1.0, 0.0, 1.0]:
		tune.apply({"mountain.new": on})
		_place({"x": 0.0, "y": 30.0, "z": 0.0, "look": W, "yaw": W + PI}, Probe.value("perf_view", "walk"))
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
		"fly":  # gliding over the island, eyes on the horizon
			_cam_override = Transform3D.IDENTITY.looking_at(ahead * 100.0 + Vector3(0, -6, 0), Vector3.UP).translated(at + Vector3(0, 16, 0) - ahead * 8.0)
		"high":
			_cam_override = Transform3D.IDENTITY.looking_at(ahead * 200.0 + Vector3(0, -40, 0), Vector3.UP).translated(at + Vector3(0, 55, 0) - ahead * 20.0)


func _process(_dt: float) -> void:
	if _override and game:
		(game.cam as Camera3D).global_transform = _cam_override


func _frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw
