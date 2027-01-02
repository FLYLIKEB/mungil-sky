extends SceneTree
## systems/taste rules: old saves keep their colour, a fresh save has lost all five, 맑음's cup waits on
## CLEAR_WHEN (산하's third meeting, read from j.castHeard), then the tour heads to 이슬터.
##   godot --headless --path . --script res://tools/taste_check.gd

var fails := 0


func ok(c: bool, what: String) -> void:
	print(("ok   " if c else "FAIL ") + what)
	if not c:
		fails += 1


## 회감 (Taste._road): owed after the clear cup, it comes where HOEGAM_AT says, once, on foot.
func _hoegam(j: Dictionary) -> void:
	var t := Taste.new()
	var p := Player.new()
	p.ground = 0
	p.vx = 1.0
	var off := Anhaesan.world(Taste.PASS_U - 3.0, 0.0)  # in front of the 다원, short of the pass
	var on := Anhaesan.world(Taste.PASS_U + 5.0, 0.0)  # up the pass behind it
	j.taste.sweet = 0
	p.x = on.x
	p.z = on.y
	for i in 120:
		t._road(1.0 / 30.0, p, j)
	ok(t._hg < 0.0, "회감: none owed, none comes")
	j.taste.sweet = 1
	p.x = off.x
	p.z = off.y
	for i in 30 * 20:
		t._road(1.0 / 30.0, p, j)
	ok(Taste.HOEGAM_AT != "pass" or (t._hg < 0.0 and int(j.taste.sweet) == 1), "회감 (%s): short of the pass, still owed" % Taste.HOEGAM_AT)
	p.x = on.x
	p.z = on.y
	for i in 30 * 3:
		t._road(1.0 / 30.0, p, j)
	ok(t._hg >= 0.0 and int(j.taste.sweet) == 0, "회감 comes on the climb behind the 다원, and is not owed any more")
	t.free()


func _initialize() -> void:
	var old := {"leaves": 3, "water": 3, "phase": "", "vistas": {"soljae": true}, "castHeard": {"sanha": 3}}
	ok(not Taste.has(old) and Taste.missing(old) == 0 and Taste.back(old, "clarity"), "a save from before: every grain, no fade")
	ok(not Taste.ready(old) and Taste.heading(old) == -1, "a save from before: no clear cup due, no heading")
	ok(VistaTea.spot(old, 0, "찻자리 · 안개산 다원") == null and VistaTea.spot(old, 0, "찻자리 · 솔재 벼랑") == null, "a save from before: no new stop")
	var j := {"leaves": 3, "water": 3, "phase": ""}
	j.taste = Taste.fresh()
	ok(Taste.missing(j) == 5 and Taste.GRAINS.size() == 5, "a fresh save: five grains, all lost")
	ok(not Taste.ready(j) and VistaTea.spot(j, 0, "찻자리 · 안개산 다원") == null, "no meetings heard: no clear cup, the tour does not sit at the 다원")
	j.castHeard = {"sanha": int(Taste.CLEAR_WHEN.get_slice(":", 1)) - 1}
	ok(not Taste.ready(j), "one meeting short of %s: not yet" % Taste.CLEAR_WHEN)
	j.castHeard.sanha += 1
	ok(Taste.ready(j) and VistaTea.spot(j, 0, "찻자리 · 안개산 다원") is Dictionary and VistaTea.spot(j, 4, "찻자리 · 안개산 다원") == null, "%s heard: the tour sits at the 다원 (on 솔재's island)" % Taste.CLEAR_WHEN)
	j.taste.clarity = 1
	j.taste.go = Taste.PLACE
	ok(Taste.missing(j) == 4 and not Taste.ready(j) and VistaTea.spot(j, 0, "찻자리 · 안개산 다원") == null, "맑음 back: four lost, no more stop")
	ok(Taste.heading(j) == 1 and Terrain.NAMES[Taste.heading(j)] == "이슬터", "the tour heads to 이슬터")
	_hoegam(j)
	var r := TourTable.row(0, "찻자리 · 안개산 다원")
	ok(r.size() > 0 and TourTable.timeout(r, "찻자리 · 안개산 다원") > 30.0, "the tour row has the 다원 찻자리, with time for the road")
	ok(not TourTable.row(0, "찻자리 · 솔재 벼랑").is_empty(), "솔재's rim 찻자리 still there")
	var fresh: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fresh_save.json"))
	ok(Taste.has(fresh.j) and Taste.missing(fresh.j) == 5 and int(fresh.j.taste.get("sweet", -1)) == 0 and not fresh.j.has("castHeard"), "data/fresh_save.json starts without taste (and makes no meeting record)")
	for k: String in Taste.KEYS:
		var d: Array = Taste.KEYS[k]
		ok(float(d[1]) <= float(d[3]) and float(d[3]) <= float(d[2]) and str(d[0]).contains("("), "%s: default in range, named \"이름 (설명)\"" % k)
	print("taste_check ", "ok" if fails == 0 else "FAILED %d" % fails)
	quit(1 if fails else 0)
