extends SceneTree
## issue 5 (계절과 날씨별 찻잎) rules and the weather view, headless:
##   godot --headless --path . --script res://tools/season_check.gd
## 1 the calendar: four seasons of three garden days; every weather comes round; snow only in winter
## 2 the leaf a pick gives: spring's first pick, a misty morning, the day after rain, summer, winter, else plain
## 3 제다 (TeaMaking, auto): the leaf goes into the batch and the can (colour knob, quality, brews in the can)
## 4 the cup (Tea.serve from my can): the leaf's phrase after the flavour, longer when it suits the tea;
##   a gathered-leaf cup is exactly as before
## 5 WeatherView: rain, mist and snow on their days and never under a roof; the bush's look per season

var fails := 0


func ok(c: bool, what: String) -> void:
	print(("ok   " if c else "FAIL ") + what)
	if not c:
		fails += 1


func fresh(day: int) -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fresh_save.json"))
	var j: Dictionary = GardenState.fill(data.j.duplicate(true))
	j.garden.day = day
	return j


## The wild bush with a flush `ago` days old on `day` (ago 4 = 쇤잎, a grade that suits green poorly).
func bush(j: Dictionary, day: int, ago: int) -> Dictionary:
	var b := TeaMaking.wild_bush(j)
	b.flush = day - ago
	return b


func make(j: Dictionary, tea: String) -> TeaMaking:
	var m := TeaMaking.new(j, tea)
	ok(m.start(), "%s batch starts on day %d" % [tea, int(j.garden.day)])
	m.auto = true
	var n := 0
	while not m.done and n < 60 * 120:
		m.step(1.0 / 60.0)
		n += 1
	return m


func _initialize() -> void:
	# 1 calendar
	var seen := {}
	for d in 12:
		seen[TeaSeason.weather(d)] = true
		if TeaSeason.weather(d) == "snow":
			ok(TeaSeason.season(d) == "winter", "snow falls in winter (day %d)" % d)
		if TeaSeason.weather(d) == "rain":
			ok(TeaSeason.season(d) != "winter", "rain is not in winter (day %d)" % d)
	ok(seen.keys().size() == 4 and seen.has("mist") and seen.has("rain") and seen.has("snow"), "clear, mist, rain and snow all come round in 12 days")
	ok(TeaSeason.season(0) == "spring" and TeaSeason.season(3) == "summer" and TeaSeason.season(6) == "autumn" and TeaSeason.season(9) == "winter" and TeaSeason.season(12) == "spring", "three garden days a season, then round again")
	# 2 leaf kinds
	ok(TeaSeason.leaf_kind({}, 0) == "first" and TeaSeason.leaf_kind({"picked": 0}, 1) != "first" and TeaSeason.leaf_kind({"picked": 2}, 12) == "first", "봄 첫물: the first pick of each spring only")
	ok(TeaSeason.leaf_kind({"picked": 0}, 1) == "mist", "안개 낀 아침 (day 1)")
	ok(TeaSeason.weather(2) == "rain" and TeaSeason.leaf_kind({"picked": 0}, 3) == "rain", "비 온 다음 날 (day 3, after day 2's rain)")
	ok(TeaSeason.leaf_kind({"picked": 0}, 4) == "summer" and TeaSeason.leaf_kind({"picked": 0}, 10) == "winter" and TeaSeason.leaf_kind({"picked": 0}, 7) == "plain", "여름 잎, 겨울 잎, an ordinary autumn day")
	# 3 제다
	var j0 := fresh(12)  # the next spring's first day: a flush four days old (쇤잎), like day 7's
	bush(j0, 12, 4)
	var m0 := make(j0, "green")
	var t0: Dictionary = (j0.pantry as Array).back()
	var j7 := fresh(7)
	(TeaMaking.wild_bush(j7) as Dictionary).picked = 6
	bush(j7, 7, 4)
	var m7 := make(j7, "green")
	var t7: Dictionary = (j7.pantry as Array).back()
	ok(m0.season == "first" and str(t0.season) == "first" and str(t0.note) == TeaSeason.note("first"), "a spring first flush goes into the can (%s)" % [t0])
	ok(m7.season == "plain" and str(t7.get("note", "x")) == "" and int(t7.left) == GardenState.BREWS_PER_CAN, "an ordinary day's can is as before (%s)" % [t7])
	ok(str(t0.grade) == str(t7.grade) and float(t0.quality) > float(t7.quality) + 0.05, "first flush suits green: quality %.2f vs %.2f for the same %s" % [float(t0.quality), float(t7.quality), t0.grade])
	ok(int(TeaMaking.wild_bush(j0).picked) == 12, "the pick marks the bush's day (the next spring pick is not first)")
	var j3 := fresh(3)
	(TeaMaking.wild_bush(j3) as Dictionary).picked = 1
	bush(j3, 3, 1)
	make(j3, "green")
	var t3: Dictionary = (j3.pantry as Array).back()
	ok(str(t3.season) == "rain" and int(t3.left) == GardenState.BREWS_PER_CAN + 1, "after rain the can holds one more brew (%d)" % int(t3.left))
	var j10 := fresh(10)
	(TeaMaking.wild_bush(j10) as Dictionary).picked = 9
	bush(j10, 10, 1)
	make(j10, "green")
	ok(int(((j10.pantry as Array).back() as Dictionary).left) == 1, "a winter leaf fills the can for one brew")
	var lk := TeaMaking.new(fresh(0), "green")
	lk.season = "first"
	lk.index = 1
	ok(str(lk.look().season) == "first", "제다's look carries the leaf (the making stage tints it)")
	var resumed := fresh(0)
	resumed.garden.batch = {"tea": "green", "leaf": "bud", "cultivar": "native", "step": 2, "handfuls": 2, "scores": [], "season": "mist"}
	var rm := TeaMaking.new(resumed, "green")
	rm.start()
	ok(rm.season == "mist", "a saved batch keeps its leaf")
	# 4 the cup
	var cups := {}
	for k: String in ["mine", "gathered"]:
		var j := fresh(0)
		j.leaves = 2
		j.water = 2
		j.phase = "choose"
		if k == "mine":
			GardenState.store(j, {"id": "t1", "tea": "green", "cultivar": "native", "grade": "one_leaf", "quality": 1.0, "note": TeaSeason.note("first"), "season": "first"})
		Tea.choose(j, "green")
		j.heat = float(Tea.TEAS.green[1]) if Tea.TEAS.green is Array else 80.0
		j.phase = "steep"
		j.clock = Tea.steep_target(j)
		for ph in 4:
			Tea.serve(j, 4)
		cups[k] = [str(j.get("flavor", "")), float(j.get("clear", 0.0))]
	ok(str(cups.mine[0]).ends_with(" · " + TeaSeason.note("first")) and not str(cups.gathered[0]).contains(TeaSeason.note("first")), "my first-flush cup tastes of it: %s" % cups.mine[0])
	ok(absf(float(cups.mine[1]) - float(cups.gathered[1]) * 1.1) < 0.01, "and its 맑음 lasts a tenth longer (%.0f s vs %.0f s)" % [float(cups.mine[1]), float(cups.gathered[1])])
	# 5 the view
	var w := WeatherView.attach(root)
	var b := Node3D.new()
	root.add_child(b)
	w.dress(b, MakingStage.SURFACE.bush)
	var want := {0: ["clear", "spring"], 1: ["mist", "spring"], 2: ["rain", "spring"], 6: ["mist", "autumn"], 9: ["snow", "winter"]}
	for d: int in want:
		var j := fresh(d)
		w.update(j, Vector3.ZERO, false, true)
		var st := w.state()
		ok(st.weather == want[d][0] and st.rain == (st.weather == "rain") and st.snow == (st.weather == "snow") and st.mist == (st.weather == "mist"), "day %d: %s falls (%s)" % [d, want[d][0], st])
		ok((w._looks[want[d][1]] as Node3D).visible and w._looks.values().filter(func(n: Node3D) -> bool: return n.visible).size() == 1, "day %d: the bush in %s" % [d, want[d][1]])
	var j2 := fresh(2)
	w.update(j2, Vector3.ZERO, true, true)
	ok(not w.state().rain, "no rain under a roof")
	var jf := fresh(0)
	bush(jf, 0, 1)
	w.update(jf, Vector3.ZERO, false, true)
	ok(bool(w.state().first), "a first flush waiting: the bright tuft on the bush")
	print("season_check " + ("ok" if fails == 0 else "FAILED %d" % fails))
	quit(1 if fails > 0 else 0)
