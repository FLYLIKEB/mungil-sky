extends Node
## Captures for systems/biomes, one run (window: use godot_quiet.sh):
##   godot_quiet.sh --rendering-method gl_compatibility --path . --resolution 390x844 res://tools/biome_shots.tscn --
##     --mode=play --grass=1 --trees=1 --biomes=1 --tune=/tmp/x.json --out=/abs/dir [--only=forest,wheat] [--pair=1] [--perf=1]
## Per kind (tools/biome_spots.json): walk (the game camera) and fly (12 m up); --pair=1 also takes
## the same view with biome.on 0. "map": the whole world from high above.

var game: Node
var spots: Dictionary
var out := ""
var _cam := Transform3D()
var _override := false


func _ready() -> void:
	process_priority = 1000  # after the game has placed its camera
	spots = JSON.parse_string(FileAccess.get_file_as_string("res://tools/biome_spots.json"))
	out = Probe.value("out")
	game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	add_child(game)
	await _frames(20)
	var only := Probe.value("only")
	var tune: Tune = game.get_node_or_null("Tune")
	var extra: Dictionary = {}
	if Probe.value("set") != "":
		extra = JSON.parse_string(Probe.value("set"))
	for kind: String in spots:
		if only != "" and not (only.split(",") as Array).has(kind):
			continue
		for view: String in (["walk", "fly"] if Probe.value("fly") == "1" else ["walk"]):
			for b: float in ([0.0, 1.0] if Probe.value("pair") == "1" else [1.0]):
				tune.apply(extra.merged({"biome.on": b}))
				_place(spots[kind], view)
				await _frames(12)
				_save("%s/%s-%s%s.png" % [out, kind, view, "" if b == 1.0 else "-off"])
	if Probe.value("clip") != "":  # --clip=wheat,snow: 16 frames 0.2 s apart (wind waves, falling snow)
		for kind: String in Probe.value("clip").split(","):
			tune.apply(extra.merged({"biome.on": 1.0}))
			_place(spots[kind], "walk")
			await _frames(12)
			for i in 16:
				await get_tree().create_timer(0.2).timeout
				_save("%s/clip-%s-%02d.png" % [out, kind, i])
	if only == "" or only.contains("map"):
		tune.apply(extra.merged({"biome.on": 1.0, "fog.far": 1000.0, "fog.near": 400.0}))
		_place(spots.wheat, "walk")
		_override = true
		(game.cam as Camera3D).far = 2000.0
		_cam = Transform3D.IDENTITY.looking_at(Vector3(0, -1, 0), Vector3(0, 0, -1)).translated(Vector3(-5, 330, -75))
		await _frames(20)
		_save("%s/map-top.png" % out)
	if Probe.value("perf") == "1":
		await _perf(tune, extra)
	print("BIOME SHOTS DONE")
	get_tree().quit()


func _perf(tune: Tune, extra: Dictionary) -> void:
	_override = false
	var res := {}
	for kind: String in spots:
		for b: float in [0.0, 1.0, 0.0, 1.0]:
			tune.apply(extra.merged({"biome.on": b}))
			_place(spots[kind], "walk")
			await _frames(20)
			var t0 := Time.get_ticks_usec()
			for i in 90:
				await RenderingServer.frame_post_draw
			var k := "%s-%d" % [kind, int(b)]
			if not res.has(k):
				res[k] = []
			(res[k] as Array).append(snappedf((Time.get_ticks_usec() - t0) / 90000.0, 0.01))
	print("PERF ms/frame ", JSON.stringify(res))


func _place(sp: Dictionary, view: String) -> void:
	var p: Player = game.player
	var best := 0
	for i in Terrain.ISLANDS.size():  # stand on that island (as tune goto does)
		var a := Terrain.island(i)
		if Vector2(a.x - float(sp.x), a.z - float(sp.z)).length() < Vector2(Terrain.island(best).x - float(sp.x), Terrain.island(best).z - float(sp.z)).length():
			best = i
	Flight.reset(p, p.stage, best)
	p.x = float(sp.x)
	p.z = float(sp.z)
	p.y = float(sp.y)
	p.vx = 0.0
	p.vy = 0.0
	p.vz = 0.0
	p.yaw = float(sp.yaw)
	p.pitch = 0.22
	p.zoom = 1.0
	var at := Vector3(p.x, p.y, p.z)
	var ahead := Vector3(sin(float(sp.look)), 0.0, cos(float(sp.look)))
	_override = view != "walk"
	if view == "fly":
		_cam = Transform3D.IDENTITY.looking_at(ahead * 16.0 + Vector3(0, -10, 0), Vector3.UP).translated(at + Vector3(0, 10, 0) - ahead * 6.0)


func _process(_dt: float) -> void:
	if _override and game:
		(game.cam as Camera3D).global_transform = _cam


func _frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw


func _save(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)
	print("SHOT ", path)
