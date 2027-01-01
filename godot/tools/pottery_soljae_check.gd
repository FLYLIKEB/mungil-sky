# New (G2 pottery in soljae): the whole loop in the real game scene, headless, with only what a phone gives.
extends SceneTree
## timeout 300 godot --headless --fixed-fps 30 --path . --script res://tools/pottery_soljae_check.gd -- --mode=play
## 1 stand at the 돌샘 white clay, interact: a bowl's worth goes to the potter (a second dig that day does nothing);
## 2 next garden day, stand at the 솔바람뜰 wheel, interact: the two bowl buttons show, 개완 is lit (clay is ready);
## 3 press 개완 and 감상 (auto); each wait (drying, cooling) closes it; walk away, next day come back and interact;
## 4 the 개완 comes out on the shelf; brew green tea at the 약초섬 fire: brewWith.ware is that 개완, ash +1;
## 5 the save (SaveStore.inspect) keeps the piece, the ware choice and the ash; every sound used is a real cue.
## Prints "POTTERY SOLJAE ..." lines, exits 1 on a failure.

var _game: Node
var _hud: Node
var _player: Player
var _t := 0.0
var _phase := "setup"
var _phase_t := 0.0
var _fails := 0
var _tap := 0  # frames left holding interact
var _visits := 0
var _cues: Array[String] = []
var j: Dictionary


func _initialize() -> void:
	_game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	_hud = root.get_node("Hud")


func ok(c: bool, s: String) -> void:
	print("POTTERY SOLJAE %6.1f %s %s" % [_t, "PASS" if c else "FAIL", s])
	if not c:
		_fails += 1


func _go(p: String) -> void:
	_phase = p
	_phase_t = 0.0


func _stand(at: Vector3, island: int) -> void:
	_player.x = at.x
	_player.z = at.z
	_player.y = Terrain.height(island, at.x, at.z) + 0.05
	_player.vy = 0.0
	_player.ground = island


func _interact() -> void:
	Input.action_press("interact")
	_tap = 2


## GardenPottery by name: naming the class here would compile it before the Hud autoload exists.
func _is_pot(n: Variant) -> bool:
	return n is Node and (n as Node).get_script() != null and ((n as Node).get_script() as Script).get_global_name() == "GardenPottery"


func _end(code: int) -> bool:
	print("POTTERY SOLJAE ", "PASS" if _fails == 0 and code == 0 else "FAIL")
	quit(1 if _fails or code else 0)
	return true


func _process(dt: float) -> bool:
	_t += dt
	_phase_t += dt
	if _tap > 0:
		_tap -= 1
		if _tap == 0:
			Input.action_release("interact")
	if _player == null:
		_player = _game.get("player")
		return false
	if _phase_t > 200.0:
		ok(false, "timeout in " + _phase)
		return _end(1)
	var garden: Variant = _game.get("garden")
	match _phase:
		"setup":
			if _t > 0.5:
				j = JSON.parse_string(FileAccess.get_file_as_string("res://data/fresh_save.json")).j
				j.water = 2
				j.leaves = 2
				_game.call("_set_journey", j)
				j = _game.get("journey")
				GardenState.fill(j)
				_go("clay")
		"clay":
			_stand(PotteryStage.white_clay_spot(), PotteryStage.WHITE_ISLAND)
			if _phase_t > 0.3 and _phase_t < 0.4:
				_interact()
			elif _phase_t > 0.8 and _phase_t < 0.9:
				_interact()  # the same day again: nothing more
			elif _phase_t > 1.3:
				var lev: Array = j.ware.levigating
				ok(lev.size() == 1 and int(lev[0].n) == 2 and int(lev[0].ready) == int(j.garden.day) + 1,
					"white clay dug once at 돌샘: %s" % str(lev))
				ok(garden == null, "digging opens no screen")
				j.garden.day = int(j.garden.day) + 1
				_go("wheel")
		"wheel":
			var w := PotteryStage.ground("wheel")
			_stand(w + Vector3(0.9, 0, 0.6), PotteryStage.ISLAND)
			if garden == null and _phase_t > 0.3 and _tap == 0 and _visits == 0:
				_interact()
				_visits = 1
			elif _is_pot(garden) and _visits == 1 and _phase_t > 1.0:
				var st: Dictionary = _hud.get("state")
				ok(st.get("potForm|hidden", true) == false, "two bowl buttons show")
				ok(st.get("potGaiwan|class:lack", true) == false, "개완 is lit: white clay %d" % int(j.ware.clay.white))
				_hud.call("press", "potGaiwan")
				_visits = 2
				_go("touch")
		"touch":  # wedge by hand: the thumb slides up the screen, again and again (no auto yet)
			var pm: Variant = (garden as Node).get("making")
			var size := root.get_visible_rect().size
			var k := int(_phase_t * 30.0) % 20
			var x := size.x * 0.5
			if k == 0:
				var e := InputEventScreenTouch.new()
				e.position = Vector2(x, size.y * 0.8)
				e.pressed = true
				Input.parse_input_event(e)
			elif k < 12:
				var e := InputEventScreenDrag.new()
				e.position = Vector2(x, size.y * (0.8 - 0.05 * k))
				e.relative = Vector2(0, -size.y * 0.05)
				Input.parse_input_event(e)
			elif k == 12:
				var e := InputEventScreenTouch.new()
				e.position = Vector2(x, size.y * 0.2)
				e.pressed = false
				Input.parse_input_event(e)
			if _phase_t > 4.0:
				ok(str(pm.kind()) == "wedge" and float(pm.progress) > 0.05, "thumb pushes wedge the clay: %.2f after 4 s" % float(pm.progress))
				_hud.call("press", "makingAuto")
				_go("making")
		"making":
			if garden == null:
				var p := PotteryMaking.active_piece(j)
				var shelf := PotteryMaking.ware_for(j, "green")
				if shelf != "":
					ok(true, "개완 %s on the shelf after %d visits" % [shelf, _visits - 1])
					_go("brew")
				elif p.is_empty():
					ok(false, "no piece and nothing on the shelf")
					return _end(1)
				else:
					print("  waits: %s ready day %d (day %d)" % [p.state, int(p.ready), int(j.garden.day)])
					j.garden.day = maxi(int(j.garden.day), int(p.ready))
					_visits += 1
					_go("again")
			elif _visits == 2 and _phase_t > 0.1:
				var pm: Variant = (garden as Node).get("making")
				ok(pm != null and str(pm.form) == "gaiwan" and str(pm.piece.clay) == "white", "a white-clay 개완 is under way")
				_visits = 3
		"again":
			_stand(PotteryStage.ground("wheel") + Vector3(0.9, 0, 0.6), PotteryStage.ISLAND)
			if _phase_t > 0.3 and _phase_t < 0.4:
				_interact()
			elif _phase_t > 0.8:
				if _is_pot(garden):
					ok(_hud.get("state").get("potForm|hidden", true) == true, "resuming skips the bowl buttons")
					_hud.call("press", "makingAuto")
				_go("making")
		"brew":
			var tea := Tea.new(j)
			tea.cue.connect(func(n: String) -> void: _cues.append(n))
			var ash := int(j.ware.ash)
			tea.open_fire(4, true)
			tea.pick("green")
			var id := str(j.brewWith.ware)
			ok(id != "" and id == PotteryMaking.ware_for(j, "green"), "green tea brews in my 개완 (brewWith.ware %s)" % id)
			var n := 0
			while str(j.get("phase", "")) != "" and str(j.get("phase", "")) != "choose" and n < 3000:
				Tea.tick_phase(j, 1.0 / 30.0)
				tea.brew(4)
				n += 1
			ok(str(j.get("flavor", "")) != "", "drunk: %s" % str(j.get("flavor", "")))
			ok(int(j.ware.ash) == ash + 1, "a handful of ash from the hearth (%d → %d)" % [ash, int(j.ware.ash)])
			j.ware.ash = 3
			PotteryMaking.settle(j)
			ok((j.ware.glazes as Array).has("ash") and int(j.ware.ash) == 0, "three handfuls of ash become the ash glaze")
			var saver: GDScript = load("res://core/save_store.gd")
			var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fresh_save.json"))
			data.j = j
			var back: Variant = saver.inspect(JSON.stringify(data))
			var bj: Dictionary = back.data.j if back is Dictionary and back.has("data") else {}
			var kept := false
			for p: Variant in bj.get("ware", {}).get("pieces", []):
				kept = kept or (p is Dictionary and str(p.id) == id and str(p.state) == "on_shelf")
			ok(kept and str(bj.brewWith.ware) == id and int(bj.ware.ash) == int(j.ware.ash),
				"save round trip keeps the 개완, the ware choice and the ash")
			for c: String in ["chop", "build", "lid", "seal", "ceramic"] + _cues:
				ok((load("res://systems/sound.gd") as GDScript).get_script_constant_map().CUES.has(c), "sound cue '%s' exists" % c)
			return _end(0)
	return false
