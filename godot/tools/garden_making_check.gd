# New (G2 check): TeaMaking from a fresh save to a can, the can brewed by b10 Tea, and the save round trip.
extends SceneTree
## godot --headless --path . --script res://tools/garden_making_check.gd
## Prints PASS/FAIL lines; exit 1 on any failure. Writes nothing outside /tmp.

var fails := 0


func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fresh_save.json"))
	var j: Dictionary = data.j
	j.water = 1
	var leaves_before := int(j.leaves)
	ok(TeaMaking.can_pick(j), "the wild 약초섬 bush has a flush on a fresh save")
	var m := TeaMaking.new(j)
	ok(m.steps == ["pick", "spread", "fix", "roll", "fix", "roll", "fix", "roll", "dry"], "green steps from tea_data.json %s" % [m.steps])
	var saves := [0]
	m.save_requested.connect(func() -> void: saves[0] += 1)
	var stored := [{}]
	m.finished.connect(func(e: Dictionary) -> void: stored[0] = e)
	ok(m.start(), "start")
	# 1) nobody touches anything: nothing moves on, nothing is lost (no timer, no fail)
	for i: int in 600:
		m.step(1.0 / 60.0)
	ok(m.kind() == "pick" and m.progress == 0.0, "idle 10 s changes nothing")
	# 2) frantic input is capped: 100 screen widths in one frame is one frame of gentle work
	m.index = 1
	m._begin()
	m.feed(100.0, 1.0 / 60.0)
	ok(m.progress < 0.02, "fast scrubbing is capped (%.4f)" % m.progress)
	# 3) a saved batch resumes at its step
	var resumed := TeaMaking.new(j.duplicate(true))
	ok(resumed.start() and resumed.kind() == "spread", "saved batch resumes at its step")
	# 4) watch-only mode goes all the way
	m.index = 0
	m._begin()
	m.auto = true
	var secs := 0.0
	while not m.done and secs < 120.0:
		m.step(1.0 / 60.0)
		secs += 1.0 / 60.0
	ok(m.done, "auto finishes in %.1f s" % secs)
	ok(secs < 40.0, "auto under 40 s")
	var e: Dictionary = stored[0]
	ok(e.get("tea") == "green" and int(e.get("left", 0)) == 2, "can stored %s" % [e])
	ok(j.garden.batch == null, "batch cleared")
	ok(int(saves[0]) >= m.steps.size(), "save asked each step (%d)" % saves[0])
	ok(not TeaMaking.can_pick(j), "bush picked: no flush until it regrows")
	# 5) b10 brew from the can with no gathered leaves
	ok(leaves_before == 0, "fresh save has no gathered leaves")
	var tea := Tea.new(j)
	tea.open_fire(4, false)
	tea.pick("green")
	ok(str(j.phase) == "heat" and tea.warning == "", "choose(green) works from the can")
	tea.auto_tea = true
	var t := 0.0
	var msg := [""]
	tea.announced.connect(func(s: String) -> void: msg[0] = s)
	while str(j.get("phase", "")) != "" and t < 60.0:
		Tea.tick_timers(j, 1.0 / 60.0)
		Tea.tick_phase(j, 1.0 / 60.0)
		if str(j.get("phase", "")) != "":
			tea.brew(4)
		t += 1.0 / 60.0
	ok(str(msg[0]).begins_with("녹차"), "brewed: %s" % msg[0])
	ok(int(j.leaves) == 0 and int(j.pantry[0].left) == 1, "one brew taken from the can, leaves untouched")
	# 6) save round trip (what SaveStore.write/read do) keeps the can
	data.j = j
	var raw := JSON.stringify(data, "", true, true)
	var back: Dictionary = load("res://core/save_store.gd").inspect(raw)  # static; the autoload name is not known in a --script parse
	ok(back.get("data") is Dictionary and int(back.data.j.pantry[0].left) == 1 and str(back.data.j.pantry[0].tea) == "green", "save round trip keeps the can")
	var f := FileAccess.open("/tmp/g2-making-save.json", FileAccess.WRITE)
	f.store_string(raw)
	print("garden_making_check: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails else 0)
