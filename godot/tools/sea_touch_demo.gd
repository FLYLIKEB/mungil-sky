# design/sea.md §4 one-handed sea run, through the touch HUD (no original function)
extends SceneTree
## godot --fixed-fps 60 --path . --script res://tools/sea_touch_demo.gd -- --mode=play --size=390x844 [--bake=<dir>] [--write-movie is a Godot flag: put it before --script]
## Screen touches only: the stick walks off Soljae's north-west cliff, swims to
## each thing, one tap on the jump button dives, the stick carries it to the
## float, and pushing at the wall climbs to the top. A right-side drag keeps the
## camera behind the swimmer. Prints the sea events with times; quits after the summit.

var _game: Node
var _hud: Control  # TouchHud, untyped: autoloads load after a --script
var _player: Player
var _sea: SeaItems
var _stick_down := false
var _look_down := false
var _phase := "walk"
var _target := ""
var _dove := false
var _saw_dive := false
var _done_at := -1.0
var _log: Array[String] = []


func _initialize() -> void:
	_game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(_game)


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = pressed
	Input.parse_input_event(e)


func _drag(index: int, at: Vector2, rel: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = index
	d.position = at
	d.relative = rel
	Input.parse_input_event(d)


## Push the stick so the swimmer heads along world (wx, wz): main.js maps the
## stick through the camera yaw, so rotate back by it.
func _steer(w: Vector2, strength: float = 1.0) -> void:
	var site := Flight.home(_player.ground)
	var turn: float = site.angle if Flight.porch(site, _player) else _player.yaw  # Player.update: the porch turns the stick
	var c := cos(turn)
	var s := sin(turn)
	var stick: Vector2 = _hud.call("_stick_center")
	if w.length() < 0.001:
		if _stick_down:
			_touch(0, stick, false)
			_stick_down = false
		return
	var n := w.normalized()
	var k := Vector2(n.x * c - n.y * s, n.x * s + n.y * c) * 35.0 * clampf(strength, 0.2, 1.0)
	if not _stick_down:
		_touch(0, stick, true)
		_stick_down = true
	_drag(0, stick + k, Vector2.ZERO)


func _tap_jump() -> void:
	var j: Vector2 = _hud.call("_jump_center")
	_touch(1, j, true)
	_touch(1, j, false)


## Ease the camera behind the direction of travel with a finger on the right.
func _follow(w: Vector2) -> void:
	if w.length() < 0.1:
		return
	var want := atan2(-w.x, -w.y)
	var err := atan2(sin(want - _player.yaw), cos(want - _player.yaw))
	var dx := -err * 0.04 / 0.006
	var at := Vector2(300, 300)
	if not _look_down:
		_touch(2, at, true)
		_look_down = true
	_drag(2, at, Vector2(dx, 0))


func _say(what: String) -> void:
	var line := "%.2f %s" % [float(_game.get("elapsed")), what]
	_log.append(line)
	print(line)


func _process(_dt: float) -> bool:
	if _hud == null:
		var found := _game.find_children("*", "TouchHud", true, false)
		if found.is_empty():
			return false
		_hud = found[0] as Control
		_player = _game.get("player")
		# The game's sea is SeaQuests now (S3): open the merchant's errand so its things lie on the sand.
		var quests: SeaQuests = _game.get("sea")
		var j: Dictionary = _game.get("journey")
		if not quests.items.has("cargo"):
			if not j.get("questDone") is Dictionary:
				j.questDone = {}
			j.questDone["0"] = true
			quests.talk("cargo", _player)
		_sea = quests.items["cargo"]
		_sea.changed.connect(func(e: String, id: String) -> void: _say(e + " " + id))
	var p := _player
	var here := Vector2(p.x, p.z)
	var w := Vector2.ZERO
	match _phase:
		"walk":
			# Off the north-west lip above the sand, without opening the lily.
			var t: Vector3 = _sea.things["cargo-b"]
			w = Vector2(t.x, t.z) - here
			if p.swim:
				_say("splash")
				_phase = "fetch"
		"fetch":
			if _sea.carry != "":
				_phase = "stow"
			else:
				var left := _sea.left()
				if left.is_empty():
					_phase = "climb"
				else:
					if _target != left[0]:
						_target = left[0]
						_dove = false
					var t: Vector3 = _sea.things[_target]
					w = Vector2(t.x, t.z) - here
					if not _dove and w.length() < 0.35:
						_tap_jump()
						_dove = true
						_saw_dive = false
						_say("dive for " + _target)
					_saw_dive = _saw_dive or p.dive > 0.0
					if _dove and _saw_dive and p.dive == 0.0 and p.y > -16.0:
						_dove = false  # missed: line up again
					w = w if w.length() > 0.08 else Vector2.ZERO
		"stow":
			var f := _sea.buoy.position
			w = Vector2(f.x, f.z) - here
			if _sea.carry == "":
				_phase = "climb" if _sea.full() else "fetch"
		"climb":
			if p.swim:
				var wt := Flight.water_target(p.x, p.z)
				w = Vector2(float(wt.dx), float(wt.dz))
			elif p.climb:
				var a := Terrain.island(p.wall)
				w = Vector2(a.x - p.x, a.z - p.z)
			else:
				if _done_at < 0.0:
					_say("summit")
					_done_at = float(_game.get("elapsed"))
				w = Vector2.ZERO
	if OS.get_cmdline_user_args().has("--debug") and Engine.get_process_frames() % 60 == 0:
		print(_phase, " p=", Vector3(p.x, p.y, p.z), " w=", w, " yaw=", p.yaw, " float=", _sea.buoy.position)
	_steer(w, w.length() if _phase == "fetch" else 1.0)
	if p.swim and _phase != "climb":
		_follow(w)
	if _done_at >= 0.0 and float(_game.get("elapsed")) > _done_at + 2.5:
		print("SEA DEMO ", " | ".join(_log))
		return true
	return float(_game.get("elapsed")) > 150.0
