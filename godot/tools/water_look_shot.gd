# water-look: the same spot and moment with the old water and the new (water.caustic / water.clear 0 vs the tune file)
extends SceneTree
## timeout 300 godot_quiet.sh --rendering-method gl_compatibility --resolution 390x844 --path . --script res://tools/water_look_shot.gd --
##   --tune=<tune.json> --spots=<spots.json> --out=<dir> [--only=a,b] [--perf=240] [--video=<spot>:<frames>]
## spots.json: {name: {ground, x, z, y?, yaw, pitch, zoom, hour?, warmth?, swim?: [island, bearing, off, body y]}}
## Saves <out>/<name>-old.png and -new.png (--perf: also the mean / p90 frame ms of each),
## or with --video every frame of the new look as <out>/<spot>/f0000.png.

var _game: Node
var _player: Player
var _out := ""
var _tune := {}
var _spots := {}
var _names: PackedStringArray = []
var _perf := 0
var _video := ""
var _video_n := 0
var _frame := 0
var _pin := {}
var _ms: Array[float] = []
var _last := 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--tune="):
			_tune = JSON.parse_string(FileAccess.get_file_as_string(a.substr(7)))
		elif a.begins_with("--spots="):
			_spots = JSON.parse_string(FileAccess.get_file_as_string(a.substr(8)))
		elif a.begins_with("--only="):
			_names = a.substr(7).split(",")
		elif a.begins_with("--perf="):
			_perf = int(a.substr(7))
		elif a.begins_with("--video="):
			_video = a.substr(8).get_slice(":", 0)
			_video_n = int(a.substr(8).get_slice(":", 1))
	if _names.is_empty():
		_names = PackedStringArray(_spots.keys())
	DirAccess.make_dir_recursive_absolute(_out)
	_game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	_player = _game.get("player")
	process_frame.connect(_hold)


func _apply(spot: Dictionary, on: bool) -> void:
	var data := _tune.duplicate()
	if spot.has("warmth"):
		data["time.warmth"] = spot.warmth
	if not on:
		data["water.caustic"] = 0
		data["water.clear"] = 0
	var tune: Node = _game.get_node_or_null("Tune")
	if tune:
		tune.call("apply", data)
	root.get_node("Daylight").call("set_hour", float(spot.get("hour", 12.0)))


func _place(spot: Dictionary) -> void:
	var p := _player
	if spot.has("swim"):
		var s: Array = spot.swim
		var at := SeaItems.spot(int(s[0]), float(s[1]), float(s[2]))
		_pin = {"x": at.x, "y": float(s[3]), "z": at.z, "swim": true}
	else:
		Flight.reset(p, p.stage, int(spot.ground))
		_pin = {"x": float(spot.x), "z": float(spot.z)}
		p.x = float(spot.x)
		p.z = float(spot.z)
		if spot.has("y"):
			p.y = float(spot.y)
	p.yaw = float(spot.yaw)
	p.pitch = float(spot.pitch)
	p.zoom = float(spot.get("zoom", 1.0))
	p.heading = float(spot.get("heading", p.heading))


func _hold() -> void:
	if _player == null or _pin.is_empty():
		return
	_player.x = _pin.x
	_player.z = _pin.z
	_player.vx = 0.0
	_player.vz = 0.0
	if _pin.has("swim"):
		_player.y = _pin.y
		_player.vy = 0.0
		_player.swim = true
		_player.climb = false
		_player.ground = -1


func _save(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(path)


func _process(_dt: float) -> bool:
	_frame += 1
	if _frame < 60:
		return false
	var k := _frame - 60
	if _video != "":
		if k == 0:
			_place(_spots[_video])
			_apply(_spots[_video], true)
			DirAccess.make_dir_recursive_absolute(_out + "/" + _video)
		elif k >= 120:
			var n := k - 120
			if n >= _video_n:
				return true
			_save("%s/%s/f%04d.png" % [_out, _video, n])
		return false
	var per := 120 + _perf
	var shot := k / per
	var i := k % per
	if shot / 2 >= _names.size():
		return true
	var name := _names[shot / 2]
	var on := shot % 2 == 1
	var spot: Dictionary = _spots[name]
	if i == 0:
		_place(spot)
		_apply(spot, on)
		_ms.clear()
	if i >= 110:
		var now := Time.get_ticks_usec()
		if i > 110:
			_ms.append((now - _last) / 1000.0)
		_last = now
	if i == per - 1:
		var path := "%s/%s-%s.png" % [_out, name, "new" if on else "old"]
		_save(path)
		var line := "WATER LOOK SHOT %s" % path
		if _ms.size() > 10:
			_ms.sort()
			var sum := 0.0
			for m: float in _ms:
				sum += m
			line += " frame mean %.2f ms p50 %.2f p90 %.2f (n %d)" % [sum / _ms.size(), _ms[_ms.size() / 2], _ms[int(_ms.size() * 0.9)], _ms.size()]
		line += " player %.1f %.1f %.1f" % [_player.x, _player.y, _player.z]
		print(line)
	return false
