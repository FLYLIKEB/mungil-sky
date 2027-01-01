# combat.duel demo on a 390x844 phone (no original function): 이슬터's errand done, talk to 오리베, the spar in turns, the bow
extends SceneTree
## timeout 300 godot --fixed-fps 30 --resolution 390x844 --path . --script res://tools/combat_turn_demo.gd -- --mode=play --size=390x844 [--how=touch|tour] [--hud=<log.json>] [--frames_dir=<dir>]
## touch: only what a phone gives. 문길 stands by 오리베 with the errand done, taps
##   이야기 (use) and 다음 until the talk ends, then the skill pictures and the
##   answers through Hud.press as the DOM sends them. One answer is wrong on
##   purpose (막기 on the thrown glaze) so a blow that lands is in the record.
## tour: the errand is ready but not handed in (questTea 1); the tour is started
##   and left alone: it hands the errand in, the duel opens and plays itself,
##   then the tour walks on. Checks that it won and that the walk went on.
## Prints "DUEL DEMO <t> <event> f<frame>" lines; exits 1 on a failure.

var _game: Node
var _hud: Node
var _player: Player
var _turn: CombatTurn
var _frame := 0
var _t := 0.0
var _dir := ""
var _drive := "touch"
var _log: Array = []
var _events: Array[String] = []
var _phase := ""
var _picks := 0
var _answered := -1
var _end := -1.0
var _set := false
var _won_at := Vector2.ZERO
var _talks := 0


func _initialize() -> void:
	_game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	_hud = root.get_node("Hud")
	_hud.connect("changed", func(id: String, prop: String, value: Variant) -> void: _log.append([_frame, id, prop, value]))
	_drive = _arg("how", "touch")
	_dir = _arg("frames_dir", "")
	if _dir != "":
		DirAccess.make_dir_recursive_absolute(_dir)


func _say(s: String) -> void:
	var line := "DUEL DEMO %6.2f %s f%d" % [_t, s, _frame]
	print(line)
	_events.append(line)


func _setup() -> void:
	var j: Dictionary = _game.get("journey")
	var o: Dictionary = _turn.duels.oribe
	for key: String in ["questStarted", "questDone", "questTea"]:
		if not j.get(key) is Dictionary:
			j[key] = {}
	j.questStarted["1"] = true
	if _drive == "tour":
		j.questTea["1"] = true  # the matcha was whisked: the errand waits to be handed in
		(j.questDone as Dictionary).erase("1")
	else:
		j.questDone["1"] = true
	if j.get("duels") is Dictionary:
		(j.duels as Dictionary).erase("oribe")
	var spot: Dictionary = Tour.world.places[1].resident
	var x := float(spot.x) + 1.35
	var z := float(spot.z) + 0.55
	Flight.reset(_player, _player.stage, 1)
	_player.x = x
	_player.z = z
	_player.y = Terrain.height(1, x, z) + 0.4
	_player.yaw = 1.145 + PI
	_player.heading = _player.yaw + PI
	if _drive == "tour":
		_game.call("_toggle_tour", true)
	_say("setup %s lv%d near %s" % [_drive, CombatTurn.level_of(j), str(o.name)])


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
		if _arg("hud", "") != "":
			for n: Node in _game.get_children():
				if n is CanvasLayer:
					(n as CanvasLayer).visible = false  # the DOM overlay draws the stick and buttons
		return false
	if _turn == null or str(_game.get("mode")) != "play":
		_turn = _game.get("turn")
		return false
	if not _set:
		_set = true
		_setup()
		return false
	var talk: Array = _game.get("_talk")
	if _drive == "touch" and _t > 1.0 and _turn.phase == "" and _end < 0.0:
		if talk.is_empty() and _talks == 0:
			_talks += 1
			_say("tap use (talk to 오리베)")
			_hud.call("press", "use")
		elif not talk.is_empty() and fmod(_t, 1.6) < dt:
			_say("tap nextLine")
			_hud.call("press", "nextLine")
	if _turn.phase != _phase:
		_phase = _turn.phase
		_say("phase %s lv%d hp %d/%d foe %d/%d" % [_phase if _phase != "" else "done", _turn.level, int(_turn.hp), int(_turn.hp_max), int(_turn.foe_hp), int(_turn.foe_max)])
		if _phase == "win":
			_won_at = Vector2(_player.x, _player.z)
		if _phase == "" and _end < 0.0:
			_end = _t
	if _phase == "foe" and _turn._tell != "":
		_say_once("tell " + _turn._tell + (" gold" if _turn._gold() else ""))
	if _drive == "touch":
		match _phase:
			"pick":
				if _turn._t > 1.0:
					var id := "tbCut"
					if _turn.hp < _turn.hp_max * 0.45:
						id = "tbBreath"
					elif _turn._open(CombatTurn.SKILLS[2]):
						id = "tbFire"
					_picks += 1
					_say("pick " + id)
					_hud.call("press", id)
			"foe":
				if _turn._tell != "" and _answered != _turn._turn and _turn._t > 0.4:
					var want: String = {"lane": "tbCounter", "fan": "tbDodge", "ring": "tbBlock"}[_turn._tell]
					if _turn._tell == "fan" and _turn._turn == 2:
						want = "tbBlock"  # wrong on purpose: the glaze comes round a raised sword
					if want != "tbCounter" or _turn._gold():
						_answered = _turn._turn
						_say("answer " + want)
						_hud.call("press", want)
	var done_wait := 8.0 if _drive == "tour" else 2.0
	if _end >= 0.0 and _t > _end + done_wait:
		var j: Dictionary = _game.get("journey")
		var won: bool = j.get("duels") is Dictionary and (j.duels as Dictionary).get("oribe") == true
		var moved := Vector2(_player.x, _player.z).distance_to(_won_at)
		_say("end won %s lv%d moved %.1f m after" % [str(won), _turn.level, moved])
		_write()
		if not won or (_drive == "tour" and moved < 1.0):
			_say("FAILED")
			quit(1)
		print("DUEL DEMO DONE")
		return true
	if _t > float(_arg("until", "150")):
		_say("FAILED timeout")
		_write()
		quit(1)
	return false


var _last_say := ""
func _say_once(s: String) -> void:
	if s != _last_say:
		_last_say = s
		_say(s)


func _write() -> void:
	var path := _arg("hud", "")
	if path != "":
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify({"fps": roundi(_frame / maxf(_t, 0.001)), "frames": _frame, "puts": _log, "events": _events}))
		f.close()


func _arg(k: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.get_slice("=", 1)
	return fallback
