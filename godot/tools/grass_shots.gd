extends Node
## Before/after grass captures in one run (systems/grass):
##   godot_quiet.sh --path . --resolution 390x844 res://tools/grass_shots.tscn -- --mode=play --grass=1
##     --tune=/tmp/grass_tune.json --spots=res://tools/grass_spots.json --out=/abs/dir [--only=a,b]
## Each shot is taken with grass.density 0 (the baked original grass) and 1 (the field).
## Views: walk (the game camera), fly (12 m up, looking down the meadow), far (30 m up,
## 45 m back), top (16 m straight down). Conditions: day, sunset, night, owner (the
## owner's studio values from templates/capture/raw-*.txt), match0 (grass.match 0).

const OWNER := {"sun.energy": 1.4, "sun.angle": 70, "sun.height": -27, "ambient.energy": 1.2, "grass.height": 1.85,
	"grade.saturation": 0.94, "grade.contrast": 0.92, "grade.brightness": 1.22, "sun.color": "#fffa6b",
	"ambient.sky": "#0030f0", "fog.near": 68, "fog.far": 436, "fog.color": "#88dcec"}
const SUNSET := {"time.warmth": 1.0, "sun.height": -30, "sun.color": "#ffb070", "sun.energy": 0.8}
const NIGHT := {"time.night": 1.0, "sun.energy": 0.15, "ambient.energy": 0.5}

var game: Node
var spots: Dictionary
var out := ""
var _cam_override := Transform3D()
var _override := false


func _ready() -> void:
	process_priority = 1000  # after the game has placed its camera
	spots = JSON.parse_string(FileAccess.get_file_as_string(Probe.value("spots")))
	out = Probe.value("out")
	game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	add_child(game)
	await _frames(20)
	var shots: Array = [
		# [name, spot, view, condition]
		["s0-walk", "0", "walk", {}], ["s0-fly", "0", "fly", {}], ["s0-far", "0", "far", {}], ["s0-top", "0", "top", {}],
		["s1-walk", "1", "walk", {}], ["s3-walk", "3", "walk", {}], ["s4-walk", "4", "walk", {}], ["s5-walk", "5", "walk", {}],
		["s2-walk", "2", "walk", {}], ["autumn-walk", "autumn", "walk", {}], ["autumn-fly", "autumn", "fly", {}],
		["autumn-far", "autumn", "far", {}], ["autumn-top", "autumn", "top", {}], ["border-walk", "border", "walk", {}],
		["border-fly", "border", "fly", {}], ["autumn-sunset", "autumn", "walk", SUNSET], ["autumn-night", "autumn", "walk", NIGHT],
		["autumn-owner", "autumn", "walk", OWNER], ["s0-owner", "0", "walk", OWNER], ["autumn-match0", "autumn", "walk", {"grass.match": 0.0}],
		["s0-sunset", "0", "walk", SUNSET], ["s0-night", "0", "walk", NIGHT],
		["s0-top-match0", "0", "top", {"grass.match": 0.0}], ["autumn-top-match0", "autumn", "top", {"grass.match": 0.0}],
		["s3-top-match0", "3", "top", {"grass.match": 0.0}],
		["start-walk", "start", "walk", {}], ["start-owner", "start", "walk", OWNER], ["start-owner-match0", "start", "walk", OWNER.merged({"grass.match": 0.0})],
		["start-owner-density2", "start", "walk", OWNER.merged({"grass.density": 2.0})],
		["s0-komorebi", "0", "walk", {"komorebi.strength": 1.0}], ["border-komorebi", "border", "walk", {"komorebi.strength": 1.0}],
		["s0-top-komorebi", "0", "top", {"komorebi.strength": 1.0}],
	]
	var only := Probe.value("only")
	var tune: Tune = game.get_node_or_null("Tune")
	for s: Array in shots:
		if only != "" and not (only.split(",") as Array).has(s[0]):
			continue
		if tune:
			tune.apply(s[3])
		for d: float in [0.0, 1.0]:
			if game.grass:
				(game.grass as GrassField).configure(d, 40.0)
			_place(spots[s[1]], s[2])
			await _frames(6)
			_save("%s/%s-%s.png" % [out, s[0], "before" if d == 0.0 else "after"])
	# walking strip: 4 frames 0.6 m apart, to look for tufts that pop
	if only == "":
		for k in 4:
			var sp: Dictionary = (spots["0"] as Dictionary).duplicate()
			sp.x = float(sp.x) + 0.6 * k * sin(float(sp.look))
			sp.z = float(sp.z) + 0.6 * k * cos(float(sp.look))
			_place(sp, "walk")
			await _frames(3)
			_save("%s/s0-strip-%d.png" % [out, k])
	if Probe.value("perf", "1") == "1":
		await _perf()
	print("GRASS SHOTS DONE")
	get_tree().quit()


## Frame time at spot 0 (walk), density 0 (baked grass) and 1, alternating: CPU frame interval
## and the 3D viewport's GPU time.
func _perf() -> void:
	if tune_node():
		tune_node().apply({})
	var vp: RID = (game.view as ThreeView).viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var res := {0.0: [], 1.0: []}
	for d: float in [0.0, 1.0, 0.0, 1.0, 0.0, 1.0]:
		(game.grass as GrassField).configure(d, 40.0)
		_place(spots["0"], "walk")
		await _frames(30)
		var t0 := Time.get_ticks_usec()
		var gpu := 0.0
		for i in 90:
			await RenderingServer.frame_post_draw
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		(res[d] as Array).append([(Time.get_ticks_usec() - t0) / 90000.0, gpu / 90.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	print("PERF [ms frame, ms gpu, draw calls] ", JSON.stringify(res))


func tune_node() -> Tune:
	return game.get_node_or_null("Tune") as Tune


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
			_cam_override = Transform3D.IDENTITY.looking_at(ahead * 14.0 + Vector3(0, -12, 0), Vector3.UP).translated(at + Vector3(0, 12, 0) - ahead * 4.0)
		"far":
			_cam_override = Transform3D.IDENTITY.looking_at(ahead * 45.0 + Vector3(0, -30, 0), Vector3.UP).translated(at + Vector3(0, 30, 0) - ahead * 45.0)
		"top":
			_cam_override = Transform3D.IDENTITY.looking_at(Vector3(0, -1, 0), ahead).translated(at + Vector3(0, 16, 0))


func _process(_dt: float) -> void:
	if _override and game:
		(game.cam as Camera3D).global_transform = _cam_override


func _frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw


func _save(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)
	print("SHOT ", path)
