# design/sea.md §8 S3 completion checks for systems/story/sea_quests.gd (no original function)
extends SceneTree
## timeout 120 godot --headless --path . --script res://tools/sea_quest_check.gd
## 1. errands open only after their original quest (questDone) and only at the giver
## 2. talk starts, reminds and ends like questTalk; lines are marked draft
## 3. every errand's things can be picked: cargo/shards with one original dive, shells without diving
## 4. a full net is pulled in once the swimmer is back on land; shards turn gold at three
## 5. j.sea survives a JSON save round trip: got ids stay, the thing in hand does not
## 6. the original quest fields of j are untouched

const DT := 1.0 / 60.0
var fails := 0
var _near := INF
var _deep := 0.0


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _at(i: int) -> Player:
	Tour.load_world()
	var r: Dictionary = Tour.world.places[i].resident
	var p := Player.new()
	Flight.reset(p, i, 0)
	p.x = float(r.x) + 0.6
	p.z = float(r.z)
	p.ground = i
	return p


func _swimmer(at: Vector2) -> Player:
	var p := Player.new()
	Flight.reset(p, 0, 0)
	p.x = at.x
	p.z = at.y
	p.y = -15.9
	p.ground = -1
	p.swim = true
	p.splash_age = 0.0
	return p


## Swim to the thing, dive once within 0.35 m if asked, bring it to the float. Returns the events seen.
func _fetch(sea: SeaQuests, id: String, thing: String, dive: bool) -> Array[String]:
	var s: SeaItems = sea.items[id]
	var target: Vector3 = s.things[thing]
	var start := Vector2(target.x, target.z) + Vector2(2.5, 0).rotated(hash(thing) % 6)
	var p := _swimmer(start)
	var seen: Array[String] = []
	var pressed := false
	_near = INF
	_deep = 0.0
	for n in 3000:
		var goal := Vector2(target.x, target.z) if s.carry == "" else Vector2(s.buoy.position.x, s.buoy.position.z)
		var d := goal - Vector2(p.x, p.z)
		if dive and s.carry == "" and not pressed and d.length() < 0.35:
			Flight.action(p)
			pressed = true
		var input := d / maxf(1.0, d.length()) if d.length() > 0.08 else Vector2.ZERO
		Flight.step(p, DT, input.x, input.y)
		if s.carry == "":
			_near = minf(_near, Vector3(p.x, p.y, p.z).distance_to(target))
			_deep = minf(_deep, p.y)
		var ev := sea.update(p, DT)
		if ev != "":
			seen.append(ev)
		if ev == "stow" or ev == "ready" or (s.carry == "" and pressed and p.dive == 0.0 and p.y > -15.95 and not seen.has("pick")):
			break
	if not seen.has("stow") and not seen.has("ready") and (dive or seen.has("pick")):
		print("  debug %s: end at (%.1f, %.1f, %.1f) swim %s climb %s ground %d float (%.1f, %.1f) thing (%.1f, %.2f, %.1f) nearest %.2f deepest %.2f" % [thing, p.x, p.y, p.z, p.swim, p.climb, p.ground, s.buoy.position.x, s.buoy.position.z, target.x, target.y, target.z, _near, _deep])
	return seen


func _init() -> void:
	var sea := SeaQuests.new()
	root.add_child(sea)
	var data: Dictionary = sea.data
	_check(data.quests.size() == 3 and data.quests.values().all(func(q: Dictionary) -> bool: return q.draft == true), "three errands, every one marked draft")
	var j := {"questDone": {}, "questStarted": {}, "leaves": 2}
	var before := JSON.stringify(j.questDone) + JSON.stringify(j.questStarted)
	sea.bind(j)
	_check(sea.near(_at(0)) == "" and sea.near(_at(1)) == "" and sea.near(_at(2)) == "", "closed before the original quests: no giver answers")
	j.questDone = {"0": true}
	_check(sea.near(_at(0)) == "cargo" and sea.near(_at(1)) == "", "questDone[0] opens the merchant's cargo only")
	var far := _at(0)
	far.x += 3.0
	_check(sea.near(far) == "", "out of talk reach (1.88 m) nobody answers")
	var lines := sea.talk("cargo", _at(0))
	_check(lines.size() == 3 and lines[0][0] == "떠돌이 차 상인" and lines[2][0] == "찻길 수첩", "first talk: two lines and the notebook hint")
	_check(j.sea.quests.cargo.started == true and sea.items.has("cargo"), "the errand starts and its float lands")
	var floors := (sea.items.cargo as SeaItems).things.values().map(func(v: Vector3) -> float: return v.y)
	_check(floors.all(func(y: float) -> bool: return y >= -18.0 and y <= -17.4), "cargo floors %s in -18.0..-17.4" % str(floors.map(func(y: float) -> float: return snappedf(y, 0.01))))
	_check(sea.talk("cargo", _at(0))[0][1] == data.quests.cargo.first[1], "talk again before the net is full: the reminder")
	var events: Array[String] = []
	for thing: String in (sea.items.cargo as SeaItems).things:
		events.append_array(_fetch(sea, "cargo", thing, true))
	_check(events.count("pick") == 3 and events.count("surface") == 3 and events.has("ready"), "three dives pick, surface and stow: %s" % " ".join(events))
	_check(j.sea.quests.cargo.got.size() == 3 and j.sea.carry == "", "j.sea records the three in the net")
	# a JSON round trip mid-errand (before climbing): got stays
	var raw := JSON.stringify(j)
	var back: Dictionary = JSON.parse_string(raw)
	var sea2 := SeaQuests.new()
	root.add_child(sea2)
	sea2.bind(back)
	_check((sea2.items.cargo as SeaItems).got.size() == 3 and (sea2.items.cargo as SeaItems).buoy.knots == 3, "reload: the net still holds three (three knots)")
	_check(sea.hint("cargo") == data.quests.cargo.hint_ready, "hint says climb back")
	var climber := _at(0)
	var ev := sea.update(climber, DT)
	_check(ev == "pulled" and j.sea.quests.cargo.get("pulled") == true and not sea.items.has("cargo"), "back on land: the merchant pulls the float in")
	var end := sea.talk("cargo", _at(0))
	_check(end.size() == 2 and end[0][1] == data.quests.cargo.end and j.sea.quests.cargo.done == true, "talk ends the errand with the reward line")
	_check(sea.talk("cargo", _at(0)) == [["떠돌이 차 상인", data.quests.cargo.memory]], "afterwards the memory line")
	# shards: three of five, gold knots, the rest stay on the floor
	j.questDone["1"] = true
	_check(sea.near(_at(1)) == "shards", "questDone[1] opens Oribe's shards")
	sea.talk("shards", _at(1))
	var shards: SeaItems = sea.items.shards
	var sfloors := shards.things.values().map(func(v: Vector3) -> float: return snappedf(v.y, 0.01))
	_check(sfloors.all(func(y: float) -> bool: return y >= -18.0 and y <= -17.4), "shard floors %s in -18.0..-17.4" % str(sfloors))
	var sev: Array[String] = []
	for thing: String in shards.things.keys().slice(0, 3):
		sev.append_array(_fetch(sea, "shards", thing, true))
	_check(sev.has("ready") and shards.buoy.get("_gilded") != null, "three shards fill the net and the knots turn gold")
	sea.update(_at(1), DT)
	_check(j.sea.quests.shards.get("pulled") == true and sea.items.has("shards"), "pulled in, but the two left stay on the sea floor")
	# shells: six without diving
	j.questDone["2"] = true
	_check(sea.near(_at(2)) == "shells", "questDone[2] opens the potter's shells")
	sea.talk("shells", _at(2))
	var shells: SeaItems = sea.items.shells
	var hev: Array[String] = []
	for thing: String in shells.things:
		hev.append_array(_fetch(sea, "shells", thing, false))
	_check(hev.count("pick") == 6 and hev.has("ready"), "six shells picked without a single dive: %d picks" % hev.count("pick"))
	# carry does not survive a reload
	j.sea.carry = "shell-a"
	var back2: Dictionary = JSON.parse_string(JSON.stringify(j))
	var sea3 := SeaQuests.new()
	root.add_child(sea3)
	sea3.bind(back2)
	_check(sea3.items.has("shells") and (sea3.items.shells as SeaItems).carry == "", "a thing in hand at save time goes back to the floor")
	_check(JSON.stringify({}) == "{}" and before != "" and j.questStarted.is_empty() and j.leaves == 2, "original quest fields untouched (questStarted, leaves)")
	_check(sea.pages().size() == 3, "the notebook lists the three begun errands")
	print("SEA QUEST CHECK " + ("OK" if fails == 0 else "FAILED (%d)" % fails))
	quit(1 if fails else 0)
