# design/sea.md §4 one-handed sea errand through the HUD (no original function)
extends SceneTree
## timeout 580 godot --fixed-fps 30 --path . --script res://tools/sea_quest_demo.gd -- --mode=play --size=390x844 [--hud=<log.json>] [--frames_dir=<dir>]
## --frames_dir: every frame as a 390x844 JPEG (ffmpeg -framerate 30 -i f%05d.jpg)
## The merchant's 가라앉은 찻짐 from start to end, with only what a phone gives:
## the stick (Hud.move_stick, as the DOM stick sends it), the jump button
## (잠수) and the #use / #nextLine / #bond / #bondPlay buttons (Hud.press).
## 1 walk into the merchant's house, talk (the errand starts, the float lands);
## 2 walk out and off the south cliff; 3 swim evenly away (the school circles once);
## 4 dive for each parcel and bring it to the float; 5 stop and greet, stroke and
## play with the fish; 6 climb the wall (the merchant pulls the float in);
## 7 walk back in and finish the errand. --hud writes every Hud.put with its
## frame for tools/ref/hud-overlay.cjs (the real play.html over the frames).
## Prints "SEA QUEST DEMO ..." lines; exits 1 if a step does not happen.

var _game: Node
var _hud: Node     # autoload Hud, untyped: autoloads load after a --script
var _player: Player
var _sea: SeaQuests
var _frame := 0
var _t := 0.0
var _phase := "setup"
var _phase_t := 0.0
var _path: Array[Vector2] = []
var _talk_next := 0.0
var _saw_dive := false
var _pressed := false
var _target := ""
var _bonds := 0
var _events: Array[String] = []
var _log: Array = []
var _ring := false
var _dir := ""

const DOOR_OUT := Vector2(-21.57, 10.05)  # homes.js site.at(0, 6): in front of the merchant's door
const PORCH := Vector2(-20.91, 11.22)     # site.at(0, 4.65)
const INSIDE := Vector2(-19.11, 14.40)    # site.at(0, 1)
const BYPASS := Vector2(-14.5, 9.5)       # round the merchant's house on the inland side
const CLIFF := Vector2(-11.4, 23.4)       # cliff edge above the cargo sand (bearing ~116°, outside 안개산)


func _initialize() -> void:
	_game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	_hud = root.get_node("Hud")
	_hud.connect("changed", _on_hud)
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--frames_dir="):
			_dir = a.substr(13)
			DirAccess.make_dir_recursive_absolute(_dir)


func _on_hud(id: String, prop: String, value: Variant) -> void:
	_log.append([_frame, id, prop, value])


func _say(s: String) -> void:
	var line := "SEA QUEST DEMO %6.2f %s" % [_t, s]
	print(line)
	_events.append(line)


func _go(phase: String) -> void:
	_phase = phase
	_phase_t = 0.0
	_say("→ " + phase)


## Push the stick toward world direction w (main.js maps the stick through the camera yaw).
func _steer(w: Vector2, strength := 1.0) -> void:
	if w.length() < 0.001:
		_hud.call("move_stick", Vector2.ZERO, false)
		return
	# Player.update turns the stick by the porch (site.angle) on a porch, else by the camera yaw.
	var site := Flight.home(_player.ground)
	var turn: float = site.angle if Flight.porch(site, _player) else _player.yaw
	var c := cos(turn)
	var s := sin(turn)
	var n := w.normalized()
	var k := Vector2(n.x * c - n.y * s, n.x * s + n.y * c) * 35.0 * clampf(strength, 0.0, 1.0)
	_hud.call("move_stick", k, true)


## Keep the camera behind the swimmer/walker like a thumb on the right side.
func _follow(dt: float) -> void:
	var v := Vector2(_player.vx, _player.vz)
	if v.length() > 0.6:
		var want := atan2(-v.x, -v.y)
		_player.yaw = lerp_angle(_player.yaw, want, minf(1.0, dt * 1.5))


func _walk_path(dt: float) -> bool:
	if _path.is_empty():
		_steer(Vector2.ZERO)
		return true
	var d := _path[0] - Vector2(_player.x, _player.z)
	if d.length() < 0.35:
		_path.pop_front()
		return _path.is_empty()
	_steer(d, clampf(d.length(), 0.35, 1.0))
	_follow(dt)
	return false


func _press(id: String) -> void:
	_hud.call("press", id)


func _process(dt: float) -> bool:
	_frame += 1
	_t += dt
	if _dir != "":  # Movie Maker records the project window size, not the 390x844 one
		root.get_viewport().get_texture().get_image().save_jpg("%s/f%05d.jpg" % [_dir, _frame], 0.92)
	_phase_t += dt
	if _player == null:
		_player = _game.get("player")
		var st: Dictionary = _hud.get("state")
		var pre: Array = []
		for k: String in st:  # puts from soljae _ready, before the connect
			var parts := k.split("|", true, 1)
			pre.append([0, parts[0], parts[1], st[k]])
		_log = pre + _log
		_sea = _game.get("sea")
		if Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("--hud=")):
			for n: Node in _game.get_children():
				if n is CanvasLayer:
					(n as CanvasLayer).visible = false  # the DOM overlay draws the stick and buttons
		return false
	if fmod(_t, 1.0) < dt and _phase != "setup":
		print("  %5.1f %-9s at (%.2f, %.2f, %.2f) g%d swim %s climb %s path %s yaw %.2f" % [_t, _phase, _player.x, _player.y, _player.z, _player.ground, _player.swim, _player.climb, str(_path.slice(0, 1)), _player.yaw])
	if _phase_t > {"walk_in": 25.0, "talk": 20.0, "walk_out": 25.0, "steady": 15.0, "fetch": 90.0, "open": 6.0, "bond": 15.0, "climb": 30.0, "walk_back": 40.0, "finish": 20.0, "end": 5.0}.get(_phase, 60.0):
		return _fail("timeout")
	if fish_ring_started():
		_say("the school circles once (j.sea.ring = %s)" % str(_game.get("journey").sea.ring))
	match _phase:
		"setup":
			if _t > 0.5:
				var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fresh_save.json")).j
				j.questDone = {"0": true}  # the merchant's original errand (짐꾼의 이름) is done
				j.questStarted = {"0": true}
				_game.call("_set_journey", j)
				_sea.cue.connect(func(n: String) -> void: if n == "splash": _say("float lands"))
				_path = [DOOR_OUT, PORCH, INSIDE]
				_go("walk_in")
		"walk_in":
			if _sea.near(_player) == "cargo" or _walk_path(dt):
				_steer(Vector2.ZERO)
				if _sea.near(_player) == "cargo":
					_go("talk")
				elif _phase_t > 20.0:
					return _fail("could not reach the merchant")
		"talk", "finish":
			if _phase_t > 0.6 and _game.get("_talk").is_empty() and _talk_next == 0.0:
				_press("use")
				_talk_next = _t + 1.9
				_say("talk: " + str(_game.get("_talk").size()) + " lines")
			elif _talk_next > 0.0 and _t >= _talk_next:
				if _game.get("_talk").is_empty():
					_talk_next = 0.0
					if _phase == "talk":
						_say("errand started: " + str(_sea.quest("cargo").started))
						_path = [PORCH, DOOR_OUT, BYPASS, CLIFF]
						_go("walk_out")
					else:
						_say("errand done: " + str(_sea.quest("cargo").done))
						_go("end")
				else:
					_press("nextLine")
					_talk_next = _t + 1.9
		"walk_out":
			if _player.ground < 0 or _walk_path(dt):
				if _player.ground >= 0:
					var a := Terrain.island(0)
					_steer(Vector2(CLIFF.x - a.x, CLIFF.y - a.z))  # keep walking off the edge
					_follow(dt)
				else:
					var a := Terrain.island(0)
					_steer(Vector2(a.x - _player.x, a.z - _player.z), 0.6)  # lean back so the fall lands near the shore
				if _player.swim:
					_go("steady")
				elif _phase_t > 25.0:
					return _fail("never reached the water")
		"steady":
			# Swim straight out along the shore: speed 7, no turns, ~9 s.
			_steer(Vector2(-0.2, 1.0))
			_follow(dt)
			if fmod(_phase_t, 1.0) < dt:
				var rg: FishRing = _game.get("fish_ring")
				print("    ring steady %.1f company %.1f" % [rg.steady, float(_game.get("fish").get("_company"))])
			if _phase_t > 9.5:
				_go("fetch")
		"fetch":
			var s: SeaItems = _sea.items.get("cargo")
			if s == null:
				return _fail("no cargo items")
			if s.carry == "":
				var left := s.left()
				if left.is_empty():
					_go("open")
					return false
				if _target != left[0]:
					_target = left[0]
					_pressed = false
				var thing: Vector3 = s.things[_target]
				var d := Vector2(thing.x - _player.x, thing.z - _player.z)
				_steer(d, clampf(d.length(), 0.25, 1.0))
				_follow(dt)
				if not _pressed and d.length() < 0.35 and _player.dive == 0.0:
					_press("jump")
					_pressed = true
				if _pressed and _player.dive == 0.0 and _player.y > -15.95 and s.carry == "":
					_pressed = false  # missed: try again
			else:
				var b := s.buoy.position
				var d := Vector2(b.x - _player.x, b.z - _player.z)
				_steer(d, clampf(d.length() * 0.5, 0.3, 1.0))
				_follow(dt)
			if _phase_t > 90.0:
				return _fail("fetch took too long")
		"open":
			# Swim a few metres off the wall so the camera is not pressed to the sand.
			var w := Flight.water_target(_player.x, _player.z)
			_steer(Vector2(-float(w.dx), -float(w.dz)), 0.7 if _phase_t < 2.6 else 0.0)
			_follow(dt)
			if _phase_t > 3.6:
				_go("bond")
		"bond":
			_steer(Vector2.ZERO)
			var pet: Object = _game.get("petting")
			if _phase_t > 1.2 and _bonds < 4 and fmod(_phase_t, 1.6) < dt:
				if str(pet.get("label")) != "" or _bonds > 0:
					_press("bondPlay" if _bonds == 3 else "bond")
					_bonds += 1
					_say("bond press %d · %s · trust %d" % [_bonds, str(pet.get("label")), int(pet.get("trust"))])
			if _bonds >= 4 and fmod(_phase_t, 1.6) < dt:
				var trust: Variant = _game.get("journey").get("animalTrust", {}).get("물고기")
				_say("fish trust in j.animalTrust: " + str(trust))
				_press("bondExit")
				_go("climb")
			if _phase_t > 14.0 and _bonds == 0:
				return _fail("no fish to bond with")
		"climb":
			var w := Flight.water_target(_player.x, _player.z)
			if _player.swim:
				_steer(Vector2(float(w.dx), float(w.dz)))  # water_target dx, dz point at the island
				_follow(dt)
			elif _player.climb:
				_steer(Vector2(float(w.dx), float(w.dz)))
			elif _player.ground >= 0:
				_steer(Vector2.ZERO)
				if _sea.quest("cargo").get("pulled", false):
					_say("on top; the merchant pulled the float in")
					_path = [DOOR_OUT, PORCH, INSIDE]
					_go("walk_back")
			if _phase_t > 30.0:
				return _fail("climb failed")
		"walk_back":
			if _sea.near(_player) == "cargo" or _walk_path(dt):
				_steer(Vector2.ZERO)
				if _sea.near(_player) == "cargo":
					_go("finish")
			if _phase_t > 40.0:
				return _fail("could not get back to the merchant")
		"end":
			if _phase_t > 2.0:
				var ok: bool = _sea.quest("cargo").done and _ring and int(_game.get("journey").get("animalTrust", {}).get("물고기", 0)) >= 2
				print("SEA QUEST DEMO " + ("OK" if ok else "FAILED (done %s ring %s)" % [_sea.quest("cargo").done, _ring]))
				_write()
				quit(0 if ok else 1)
	return false


var _was_ring := false
func fish_ring_started() -> bool:
	var r: float = (_game.get("fish_ring") as FishRing).time
	var now := r >= 0.0
	var started := now and not _was_ring
	_was_ring = now
	if started:
		_ring = true
	return started


func _fail(why: String) -> bool:
	_say("FAILED: " + why + " (phase %s, at %.1f %.1f %.1f, swim %s climb %s ground %d)" % [_phase, _player.x, _player.y, _player.z, _player.swim, _player.climb, _player.ground])
	print("SEA QUEST DEMO FAILED")
	_write()
	quit(1)
	return false


func _write() -> void:
	var path := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--hud="):
			path = a.substr(6)
	if path == "":
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"fps": roundi(_frame / maxf(_t, 0.001)), "frames": _frame, "puts": _log, "events": _events}))
	f.close()
