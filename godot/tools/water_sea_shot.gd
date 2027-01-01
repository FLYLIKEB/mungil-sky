# water-reflect (lead check copy of sea_look_shot.gd): water.reflect 0/1 at the sea surface; was: fixed underwater captures, the same spot and moment with the old and new sea (no original function)
extends SceneTree
## timeout 200 godot_quiet.sh --rendering-method gl_compatibility --path . --script res://tools/sea_look_shot.gd --
##   --mode=play --size=390x844 --tune=<tune.json> --out=<dir> [--spots=surface,floor,fish] [--perf=120]
## Holds the swimmer at each spot (swim, still water) and saves <out>/<spot>-<old|new>.png.
## The tune file's sea.new is overridden per shot. --perf: also print the mean frame time.

const SPOTS := {
	"top": [0, 128.0, 14.0, -15.2, 2.3, 0.35],
	"top2": [0, 160.0, 26.0, -15.2, 2.9, 0.3],
	# island, bearing (deg), metres off the cliff, body y, camera yaw, pitch
	"surface": [0, 128.0, 9.0, -16.75, 2.3, 0.2],
	"floor": [0, 160.0, 16.0, -18.2, 2.9, -0.12],
	"fish": [0, 100.0, 12.0, -17.6, 1.6, 0.03],
}

var _game: Node
var _player: Player
var _out := ""
var _spots: PackedStringArray = ["top", "top2", "surface"]
var _perf := 0
var _tune := ""
var _step := 0
var _frame := 0
var _pin := Vector3.ZERO
var _ms: Array[float] = []
var _last := 0
var _hide: PackedStringArray = []  # --hide=kelp,rock_a: leave those sea-look kinds out (debug)


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--spots="):
			_spots = a.substr(8).split(",")
		elif a.begins_with("--perf="):
			_perf = int(a.substr(7))
		elif a.begins_with("--tune="):
			_tune = a.substr(7)
		elif a.begins_with("--hide="):
			_hide = a.substr(7).split(",")
	DirAccess.make_dir_recursive_absolute(_out)
	_game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	_player = _game.get("player")
	process_frame.connect(_pin_player)


func _set_new(on: bool) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_tune)) if _tune != "" else {}
	data["water.reflect"] = 1 if on else 0  # water-reflect check: sea.new stays as the tune file says
	var tune: Node = _game.get_node_or_null("Tune")
	if tune:
		tune.call("apply", data)


func _place(spot: String) -> void:
	var s: Array = SPOTS[spot]
	var p := SeaItems.spot(int(s[0]), float(s[1]), float(s[2]))
	_pin = Vector3(p.x, float(s[3]), p.z)
	_player.yaw = float(s[4])
	_player.pitch = float(s[5])


func _pin_player() -> void:
	if _player == null:
		return
	_player.x = _pin.x
	_player.y = _pin.y
	_player.z = _pin.z
	_player.vx = 0.0
	_player.vy = 0.0
	_player.vz = 0.0
	_player.swim = true
	_player.climb = false
	_player.ground = -1


func _process(_dt: float) -> bool:
	_frame += 1
	if _frame < 90:  # the first spot needs the swimmer settled under water
		return false
	# each shot: place (old), settle 90 frames, save; new, settle, save
	var per := 100 + _perf
	var k := _frame - 90
	var shot := k / per
	var i := k % per
	var spot_i := shot / 2
	if spot_i >= _spots.size():
		return true
	var spot := _spots[spot_i]
	var on := shot % 2 == 1
	if i == 0:
		_place(spot)
		_set_new(on)
		_ms.clear()
	if i >= 100:
		var now := Time.get_ticks_usec()
		if i > 100:
			_ms.append((now - _last) / 1000.0)
		_last = now
	if i == 50 and not _hide.is_empty():
		var sl: Node = _game.get("view").viewport.get_node_or_null("SeaLook")
		var mm: Dictionary = sl.get("_mm")
		for kind: String in _hide:
			for m: MultiMesh in mm.get(kind, []):
				for c: Node in sl.get_children():
					if m and c is MultiMeshInstance3D and (c as MultiMeshInstance3D).multimesh == m:
						(c as Node3D).visible = false
	if i == per - 1 and OS.get_environment("SEA_DEBUG") != "":
		var sl: Node = _game.get("view").viewport.get_node_or_null("SeaLook")
		var cam_p := (_game.get("cam") as Camera3D).global_position
		for m: MultiMesh in (sl.get("_mm") as Dictionary).get(OS.get_environment("SEA_DEBUG"), []):
			if m:
				for j in m.instance_count:
					var tr := m.get_instance_transform(j)
					if tr.origin.distance_to(cam_p) < 6.0:
						print("  near ", tr.origin, " scale ", tr.basis.get_scale(), " cam ", cam_p)
				break
	if i == per - 1:
		var img := root.get_viewport().get_texture().get_image()
		var path := "%s/%s-%s.png" % [_out, spot, "new" if on else "old"]
		img.save_png(path)
		var line := "SEA LOOK SHOT %s %s" % [path, img.get_size()]
		if not _ms.is_empty():
			_ms.sort()
			var sum := 0.0
			for m: float in _ms:
				sum += m
			line += " frame mean %.2f ms p90 %.2f ms" % [sum / _ms.size(), _ms[int(_ms.size() * 0.9)]]
		var sl: Node = _game.get("view").viewport.get_node_or_null("SeaLook")
		if sl:
			line += " " + str(sl.get("stats")) + " under=" + str(sl.get("under"))
		print(line)
	return false
