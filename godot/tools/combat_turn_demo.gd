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
## --duel=mujin (확정 대본 §6): the 군령장 meeting with 무진 in his room (use, 다음),
##   which sends him to the 고갯마루; 문길 is then set on the path below it and
##   walks up (the stick) until the duel opens. --how=held answers every blow
##   (one wrong on purpose), struck taps 베기 in the second beat (stage19: he lowers his sword and waits; 거두기 goes on to the end), auto starts
##   the tour when the duel opens and lets it play itself.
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
var _which := "oribe"
var _up := false  # mujin: walking up to the 고갯마루
var _line_was := -1
var _tour_was := false
var _tea := 0  # rikyu: 0 duel, 1 brewing again, 2 the peace talk, 3 heard
var _size_was := -1
var _line_t := 0.0  # when the shown line last changed (a reader's pause before 다음)


func _initialize() -> void:
	_game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	_hud = root.get_node("Hud")
	_hud.connect("changed", func(id: String, prop: String, value: Variant) -> void: _log.append([_frame, id, prop, value]))
	_drive = _arg("how", "touch")
	_which = _arg("duel", "oribe")
	_dir = _arg("frames_dir", "")
	if _dir != "":
		DirAccess.make_dir_recursive_absolute(_dir)


func _say(s: String) -> void:
	var line := "DUEL DEMO %6.2f %s f%d" % [_t, s, _frame]
	print(line)
	_events.append(line)


func _setup() -> void:
	var j: Dictionary = _game.get("journey")
	if _which == "mujin":
		var cast: Cast = _game.get("cast")
		cast.progress["mujin"] = 1  # 차가 뜨겁군 heard: the next meeting is the 군령장
		if j.get("duels") is Dictionary:
			(j.duels as Dictionary).erase("mujin")
		var q := cast.person("mujin")
		var at: Vector3 = q.at
		var n: Node3D = q.node
		Flight.reset(_player, _player.stage, 0)
		_player.x = at.x + sin(n.rotation.y) * 0.95
		_player.z = at.z + cos(n.rotation.y) * 0.95
		_player.y = at.y + 0.3
		_player.heading = n.rotation.y + PI
		_player.yaw = n.rotation.y
		_say("setup mujin %s lv%d in his room %s" % [_drive, CombatTurn.level_of(j), str(at)])
		return
	if _which == "rikyu":  # 솔재 다실: the hall open and finished, his name told (j.introduced); 문길 beside the bench
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3,
			"leaves": 12, "water": 12, "cups": 4, "phase": "", "hp": 6.0, "truce": ""}, true)
		if j.get("duels") is Dictionary:
			(j.duels as Dictionary).erase("rikyu")
		var gs := Tour.guest_spot(j)
		Flight.reset(_player, _player.stage, 3)
		_player.x = float(gs.x) + 0.2
		_player.z = float(gs.z) + 1.3
		_player.y = 32.4
		_player.heading = PI
		_player.yaw = 0.0
		_say("setup rikyu %s lv%d at the bench" % [_drive, CombatTurn.level_of(j)])
		return
	if _which == "yokai":  # 약초섬: the errand done, the 향이 나는 숲 memory not yet heard; 문길 in 숲의 다실
		for key: String in ["questStarted", "questDone", "memories", "duels"]:
			if not j.get(key) is Dictionary:
				j[key] = {}
		j.questStarted["4"] = true
		j.questDone["4"] = true
		j.finished = true
		(j.memories as Dictionary).erase("4")
		(j.duels as Dictionary).erase("yokai")
		var home: Dictionary = (Tour.world.homes as Dictionary).get(4).spot
		var a := float(home.angle)
		Flight.reset(_player, _player.stage, 4)
		_player.x = float(home.x) + sin(a) * 1.0
		_player.z = float(home.z) + cos(a) * 1.0
		_player.y = float(home.y) + 0.3
		_player.heading = a + PI
		_player.yaw = a
		if _drive == "tour":
			_game.call("_toggle_tour", true)
		_say("setup yokai %s lv%d in 숲의 다실" % [_drive, CombatTurn.level_of(j)])
		return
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
	if _arg("trace", "") == "1" and fmod(_t, 2.0) < dt:
		_say("at %.1f,%.1f phase '%s' garden %s talk %d duel %s" % [_player.x, _player.z, str((_game.get("journey") as Dictionary).get("phase", "")), str(_game.get("garden") != null), talk.size(), _turn.phase])
	var tr_on: bool = (_game.get("tour") as Object).get("running")
	if tr_on != _tour_was:
		_tour_was = tr_on
		_say("tour running %s (duel %s)" % [str(tr_on), _turn.phase])
	if (_drive in ["touch", "auto"] or _which == "mujin") and _t > 1.0 and _turn.phase == "" and _end < 0.0:
		if talk.is_empty() and _talks == 0 and _which == "rikyu":
			_talks += 1
			_say("tap cut (draw on 센리큐) near %s truce '%s'" % [Tour.near(_player, _game.get("journey")), str((_game.get("journey") as Dictionary).get("truce", ""))])
			_hud.call("press", "cut")
		elif talk.is_empty() and _talks == 0:
			_talks += 1
			if _which == "mujin":  # his 2F room: the demo opens his meeting as the use button does (the 다원 floors are the cast bundle's walk)
				var cast: Cast = _game.get("cast")
				_say("meeting 2 with 무진 (the 군령장)")
				_game.call("_duel_talk", cast.talk("mujin"), cast.spot("mujin"))
			else:
				_say("tap use (talk to %s)" % ("요괴 다인" if _which == "yokai" else "오리베"))
				_hud.call("press", "use")
		elif not talk.is_empty() and fmod(_t, 1.6) < dt:
			_say("tap nextLine")
			_hud.call("press", "nextLine")
		elif talk.is_empty() and _which == "mujin" and not _up and int((_game.get("cast") as Cast).progress.get("mujin", 0)) >= 2:
			_up = true
			var o: Dictionary = _turn.duels.mujin
			_say("군령장 heard (progress %d): 무진 at the pass %s" % [int((_game.get("cast") as Cast).progress.get("mujin", 0)), str(o.has("_home"))])
			var from := Anhaesan.world(107.0, 0.0)
			_player.x = from.x
			_player.z = from.y
			_player.y = Terrain.height(0, from.x, from.y) + 0.3
	if _up and _turn.phase == "" and _turn.id == "":  # the stick held up the path, until the duel opens
		var to := CombatTurn._xz(_turn.duels.mujin.foe_at) - Vector2(_player.x, _player.z)
		_player.yaw = atan2(to.x, to.y) + PI
		Input.action_press("move_forward")
	elif _up:
		Input.action_release("move_forward")
	if _turn.phase == "meet" and _turn._t > 0.3 and _drive == "auto" and not _game.get("tour").running:
		_game.call("_toggle_tour", true)
		_say("tour on (autoplay takes the duel)")
	if _turn.phase != _phase:
		_phase = _turn.phase
		_say("phase %s lv%d hp %d/%d foe %d/%d" % [_phase if _phase != "" else "done", _turn.level, int(_turn.hp), int(_turn.hp_max), int(_turn.foe_hp), int(_turn.foe_max)])
		if _phase == "meet":
			_say("shot %s" % str(_turn._shot))
		if _phase == "meet" and _which == "mujin":
			_say("opened %.1f m from 무진, ground %d" % [CombatTurn._xz(_turn.duels.mujin.foe_at).distance_to(Vector2(_player.x, _player.z)), _player.ground])
		if _phase == "win":
			_won_at = Vector2(_player.x, _player.z)
		if _phase == "" and _end < 0.0:
			_end = _t
	if _phase == "foe" and _turn._tell != "":
		_say_once("tell " + _turn._tell + (" gold" if _turn._gold() else ""))
	if _drive in ["touch", "held", "struck"]:
		match _phase:
			"pick" when _which == "mujin":
				pass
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
				if _turn._tell != "" and _answered != _turn._turn and _turn._t > 0.4 and _which == "mujin":
					var want := "tbDodge" if _turn._best() == "dodge" else "tbBlock"
					if _turn._turn == 3:
						want = "tbBlock" if want == "tbDodge" else "tbDodge"  # wrong on purpose: a blow that lands
					_answered = _turn._turn
					_say("answer " + want)
					_hud.call("press", want)
				elif _turn._tell != "" and _answered != _turn._turn and _turn._t > 0.4:
					var want: String = {"lane": "tbCounter", "fan": "tbDodge", "ring": "tbBlock"}[_turn._tell]
					if _turn._tell == "fan" and _turn._turn == 2:
						want = "tbBlock"  # wrong on purpose: the glaze comes round a raised sword
					if want != "tbCounter" or _turn._gold():
						_answered = _turn._turn
						_say("answer " + want)
						_hud.call("press", want)
	if _which == "mujin" and _phase == "pick" and _turn._turn == 2 and _turn._t > 0.5 and _drive == "struck" and _picks == 0:
		_picks += 1
		_say("tap tbCut (strike first)")
		_hud.call("press", "tbCut")
	if _which == "mujin" and _phase == "yield" and _turn._t > 1.6 and _picks == 1:  # stage19: he waits, the sword down; 거두기 goes on
		_picks += 1
		_say("yield: tbCut is %s, tap it (거두기)" % str(_turn._sheathe))
		_hud.call("press", "tbCut")
	var line: int = _game.get("_line")
	if line != _line_was or talk.size() != _size_was:
		_line_was = line
		_size_was = talk.size()
		_line_t = _t
	if _drive in ["touch", "held", "struck"] and not talk.is_empty() and (_turn.phase != "" or _which == "rikyu") and _t - _line_t > 2.2:
		_line_t = _t
		_say("tap nextLine")
		_hud.call("press", "nextLine")
	if _which == "rikyu" and _tea == 2 and not talk.is_empty():
		_tea = 3  # his line is up
	if _which == "rikyu" and _drive != "auto" and _end >= 0.0 and talk.is_empty():  # the shared cup: brew again at the hall's fire, then 센리큐's peace line
		var jr: Dictionary = _game.get("journey")
		if _tea == 0 and str(jr.get("truce", "")) == "waiting":
			_tea = 1
			var fire: Dictionary = Tour.world.places[3].fire
			_player.x = float(fire.x) + 1.2
			_player.z = float(fire.z) + 0.9
			var tea: Object = _game.get("tea")
			tea.set("auto_tea", true)
			_game.call("_serve_guest", "green", "")
			_say("truce waiting: brew 녹차 again at the fire (phase %s)" % str(jr.get("phase", "")))
		elif _tea == 1 and str(jr.get("phase", "")) == "":
			_tea = 2
			var gs := Tour.guest_spot(jr)
			_player.x = float(gs.x) + 0.2
			_player.z = float(gs.z) + 1.3
			_say("cup done, truce %s: talk to 센리큐 (the talk path; the touch use beside the bench opens the guests' cups first)" % str(jr.get("truce", "")))
			_game.call("_interact")
		elif _tea == 3:
			_tea = 4
			_end = _t  # the done check waits from here
			_say("shared cup heard, truce '%s'" % str(jr.get("truce", "")))
	var done_wait := float(_arg("after", "8" if _drive in ["tour", "auto"] else "2"))
	if _end >= 0.0 and _t > _end + done_wait and (_which != "rikyu" or _tea == 4 or _drive == "auto"):
		var j: Dictionary = _game.get("journey")
		var won: bool = j.get("duels") is Dictionary and (j.duels as Dictionary).get(_which) == true
		var moved := Vector2(_player.x, _player.z).distance_to(_won_at)
		var tr: Object = _game.get("tour")
		_say("tour %s label %s wait %.1f phase '%s' mode %s talk %d truce '%s'" % [str(tr.running), str(tr.label), float(tr.wait), str(j.get("phase", "")), str(_game.get("mode")), (_game.get("_talk") as Array).size(), str(j.get("truce", ""))])
		var cast: Cast = _game.get("cast")
		_say("end won %s (%s) lv%d moved %.1f m after%s" % [str(won), _turn._end, _turn.level, moved, (" mujin progress %d later %s" % [int(cast.progress.get("mujin", 0)), str(cast.person("mujin").later != null)]) if _which == "mujin" else ""])
		_write()
		if not won or (_drive in ["tour", "auto"] and moved < 1.0 and _which != "rikyu") or (_which == "rikyu" and _drive != "auto" and _tea < 4) or (_which == "rikyu" and _drive == "auto" and not str(j.get("truce", "")) in ["waiting", "peace", ""]) or (_which == "mujin" and (_turn._end != "held" or (_drive == "struck" and _picks < 2))):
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
