# 390x844 touch fight with Soljae's wolf: the touch stick and the #cut/#roll buttons (no original function)
extends SceneTree
## timeout 200 godot --fixed-fps 60 --resolution 390x844 --write-movie /tmp/b9fx/wolf.avi --path . --script res://tools/combat_touch_demo.gd -- --mode=play --size=390x844
## Screen touches walk Mungil to the den with the TouchHud stick. The buttons go
## through Hud.press(id), the path the HTML #cut/#roll buttons take on the web:
## gold (parry window) → cut, a rush about to land → roll, otherwise slash when
## close. Prints the fight events with times; quits 2.5 s after the wolf has left.

var _game: Node
var _hud: Control  # TouchHud, untyped: autoloads load after a --script
var _bus: Node     # the Hud autoload
var _combat: Combat
var _player: Player
var _stick_down := false
var _next_cut := 0.0
var _last_hp := -1.0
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


func _drag(index: int, at: Vector2) -> void:
	var d := InputEventScreenDrag.new()
	d.index = index
	d.position = at
	Input.parse_input_event(d)


## Push the stick so Mungil heads along world (wx, wz), through the camera yaw.
func _steer(w: Vector2) -> void:
	var stick: Vector2 = _hud.call("_stick_center")
	if w.length() < 0.001:
		if _stick_down:
			_touch(0, stick, false)
			_stick_down = false
		return
	var c := cos(_player.yaw)
	var s := sin(_player.yaw)
	var n := w.normalized()
	if not _stick_down:
		_touch(0, stick, true)
		_stick_down = true
	_drag(0, stick + Vector2(n.x * c - n.y * s, n.x * s + n.y * c) * 35.0)


func _say(what: String) -> void:
	var line := "%.2f %s" % [float(_game.get("elapsed")), what]
	_log.append(line)
	print(line)


func _tap(id: String) -> void:
	_bus.call("press", id)
	_say(id)


func _process(_dt: float) -> bool:
	if _hud == null:
		var found := _game.find_children("*", "TouchHud", true, false)
		_combat = _game.get("combat")
		if found.is_empty() or _combat == null:
			return false
		_hud = found[0] as Control
		_bus = root.get_node("Hud")
		_player = _game.get("player")
	var now := float(_game.get("elapsed"))
	var f := _combat.foe()
	var p := _player
	var w := Vector2.ZERO
	if not f.is_empty():
		var hp := Journey._n(f.get("hp"))
		if hp != _last_hp:
			_say("%s hp %d" % [str(f.get("type")), int(hp)])
			_last_hp = hp
		var to := Vector2(float(f.x) - p.x, float(f.z) - p.z)
		var d := to.length()
		var wind := Journey._n(f.get("wind"))
		if hp > 0.0:
			if wind > 0.0:
				if Journey.can_parry(p, _combat.j, f) and now >= _next_cut:
					_tap("cut")  # gold: parry
					_next_cut = now + 0.3
				elif f.get("style") == "rush" and wind < 0.3 and now >= _next_cut:
					_tap("roll")
					_next_cut = now + 0.6
			elif d > 1.9:
				w = to
			elif now >= _next_cut and Journey._n(_combat.j.get("rest")) <= 0.0:
				_tap("heavy" if Journey._n(f.get("block")) > 0.0 else "cut")
				_next_cut = now + 0.32
		elif _done_at < 0.0 and Journey._n(f.get("exit")) <= 0.0:
			_say("wolf gone")
			_done_at = now
	_steer(w)
	if _done_at >= 0.0 and now > _done_at + 2.5:
		print("COMBAT DEMO ", " | ".join(_log))
		return true
	return now > 40.0
