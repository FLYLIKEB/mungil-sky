# main.js #stick/#jump touch path on the "flight" timeline (tools/ref/drives.json)
extends SceneTree
## godot --fixed-fps 60 --path . --script res://tools/touch_flight_check.gd -- --size=390x844 --track=<out.json> --track_for=8
## Plays soljae.tscn with screen touches on the touch HUD instead of keys:
## stick full forward/right and taps on the jump button, at the drive's times.

const PLAN := [[0.3, "stick", Vector2(0, -60)], [1.2, "tap", Vector2.ZERO], [1.7, "tap", Vector2.ZERO], [3.6, "tap", Vector2.ZERO], [4.3, "tap", Vector2.ZERO], [4.6, "stick", Vector2(60, 0)], [4.9, "stick", Vector2(0, -60)]]

var _game: Node
var _hud: Control  # TouchHud, untyped: autoloads load after a --script
var _plan: Array = PLAN.duplicate()
var _down := false


func _initialize() -> void:
	_game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(_game)


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = pressed
	Input.parse_input_event(e)


func _process(_dt: float) -> bool:
	if _hud == null:
		var found := _game.find_children("*", "TouchHud", true, false)
		if found.is_empty():
			return false
		_hud = found[0] as Control
	# Events parsed now reach the HUD before the game's next step, like a key held from that tick.
	var at: float = float(_game.get("elapsed")) + 1.0 / 60.0
	while not _plan.is_empty() and float(_plan[0][0]) <= at + 1e-6:
		var ev: Array = _plan.pop_front()
		var stick: Vector2 = _hud.call("_stick_center")
		if ev[1] == "tap":
			var jump: Vector2 = _hud.call("_jump_center")
			_touch(1, jump, true)
			_touch(1, jump, false)
		else:
			if not _down:
				_touch(0, stick, true)
				_down = true
			var d := InputEventScreenDrag.new()
			d.index = 0
			d.position = stick + (ev[2] as Vector2)
			Input.parse_input_event(d)
	return false
