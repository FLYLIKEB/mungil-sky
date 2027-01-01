# combat.turn draft demo on a 390x844 phone (no original function): walk to Soljae's wolf, fight it in turns, win and level up
extends SceneTree
## timeout 300 godot --fixed-fps 30 --resolution 390x844 --path . --script res://tools/combat_turn_demo.gd -- --mode=play --turn=1 --size=390x844 [--hud=<log.json>] [--frames_dir=<dir>]
## Only what a phone gives: the stick (Hud.move_stick) to walk in, then the
## skill buttons and the gold tap ring through Hud.press, as the DOM sends them.
## Skills: 베기, 받아넘기기 before the wolf's second bite, 숨 고르기 when low;
## the ring is tapped in the gold window (one bite is left untapped on purpose).
## The draft level file is reset first so the level-up is seen.
## Prints "TURN DEMO <t> <event> f<frame>" lines (the frames to cut stills from).

var _game: Node
var _hud: Node
var _player: Player
var _turn: CombatTurn
var _frame := 0
var _t := 0.0
var _dir := ""
var _log: Array = []
var _events: Array[String] = []
var _phase := ""
var _picks := 0
var _bites := 0
var _tapped := false
var _end := -1.0


func _initialize() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CombatTurn.SAVE))
	_game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	_hud = root.get_node("Hud")
	_hud.connect("changed", func(id: String, prop: String, value: Variant) -> void: _log.append([_frame, id, prop, value]))
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--frames_dir="):
			_dir = a.substr(13)
			DirAccess.make_dir_recursive_absolute(_dir)


func _say(s: String) -> void:
	var line := "TURN DEMO %6.2f %s f%d" % [_t, s, _frame]
	print(line)
	_events.append(line)


func _steer(w: Vector2) -> void:
	if w.length() < 0.001:
		_hud.call("move_stick", Vector2.ZERO, false)
		return
	var c := cos(_player.yaw)
	var s := sin(_player.yaw)
	var n := w.normalized()
	_hud.call("move_stick", Vector2(n.x * c - n.y * s, n.x * s + n.y * c) * 35.0, true)


func _process(dt: float) -> bool:
	_frame += 1
	_t += dt
	if _dir != "":
		root.get_viewport().get_texture().get_image().save_jpg("%s/f%05d.jpg" % [_dir, _frame], 0.92)
	if _player == null:
		_player = _game.get("player")
		_turn = _game.get("turn")
		var st: Dictionary = _hud.get("state")
		var pre: Array = []
		for k: String in st:
			var parts := k.split("|", true, 1)
			pre.append([0, parts[0], parts[1], st[k]])
		_log = pre + _log
		if Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--hud=")):
			for n: Node in _game.get_children():
				if n is CanvasLayer:
					(n as CanvasLayer).visible = false  # the DOM overlay draws the stick and buttons
		return false
	if _turn == null:
		_turn = _game.get("turn")
		return false
	if _turn.phase != _phase:
		_phase = _turn.phase
		_say("phase " + (_phase if _phase != "" else "done") + " lv%d hp %d/%d wolf %d" % [_turn.level, int(_turn.hp), int(_turn.hp_max), int(_turn.foe_hp)])
		_tapped = false
		if _phase == "" and _end < 0.0 and _t > 3.0:
			_end = _t
	match _phase:
		"":
			var f := Journey.foe(_game.get("journey"), _player.ground)
			if _end < 0.0 and not f.is_empty() and Journey._n(f.get("hp")) > 0.0:
				_steer(Vector2(float(f.x) - _player.x, float(f.z) - _player.z))
			else:
				_steer(Vector2.ZERO)
		"pick":
			_steer(Vector2.ZERO)
			if _turn._t > 0.9:  # a beat to see the choice
				var id := "tbCut"
				if _turn.hp < _turn.hp_max * 0.45:
					id = "tbBreath"
				elif _picks == 1:
					id = "tbParry"
				_picks += 1
				_say("pick " + id)
				_hud.call("press", id)
		"foe":
			var winding := Journey._n(_turn.stage.get("wind")) > 0.0 and _turn._act != "howl"
			if winding and not _tapped and _turn._window():
				_tapped = true
				_bites += 1
				if _bites != 2:  # the second bite lands untapped: the full blow, for the record
					_say("tap gold")
					_hud.call("press", "tbGuard")
	if _end >= 0.0 and _t > _end + 1.5:
		_write()
		print("TURN DEMO DONE lv%d" % _turn.level)
		return true
	if _t > float(_arg("until", "90")):
		_write()
		return true
	if _t > 90.0:
		_say("FAILED timeout")
		_write()
		quit(1)
	return false


func _write() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--hud="):
			var f := FileAccess.open(a.substr(6), FileAccess.WRITE)
			f.store_string(JSON.stringify({"fps": roundi(_frame / maxf(_t, 0.001)), "frames": _frame, "puts": _log, "events": _events}))
			f.close()


func _arg(k: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.get_slice("=", 1)
	return fallback
