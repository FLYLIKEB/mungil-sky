# New (G2 pottery check): PotteryMaking from a fresh save to a fired 다완 and 개완, with the days between.
extends SceneTree
## timeout 60 godot --headless --path . --script res://tools/pottery_check.gd
## Prints PASS/FAIL lines; exit 1 on any failure. Writes nothing outside /tmp.

var fails := 0


func ok(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)
	if not cond:
		fails += 1


## Runs `m` in auto until it finishes, waits or `limit` seconds pass. Returns seconds used.
func run(m: PotteryMaking, limit: float = 120.0) -> float:
	var t := 0.0
	while not m.done and m.wait_day < 0 and t < limit:
		m.step(1.0 / 60.0)
		t += 1.0 / 60.0
	return t


func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fresh_save.json"))
	var j: Dictionary = GardenState.fill(data.j)
	j.ware.glazes = ["none", "ash"]
	var m := PotteryMaking.new(j, "chawan")
	ok(m.steps == ["dig", "wedge", "throw", "trim", "dry", "glaze", "kiln", "open"], "다완 steps %s" % [m.steps])
	ok(m.start() == "", "start")
	# 1) idle: nothing moves, nothing is lost
	for i: int in 600:
		m.step(1.0 / 60.0)
	ok(m.kind() == "dig" and m.progress == 0.0, "idle 10 s changes nothing")
	m.tap()
	ok(m.kind() == "wedge" and int(j.ware.clay.red) == 2, "one tap digs two handfuls (%s)" % [j.ware.clay])
	# 2) wedging can't be mashed: 50 pushes in one frame = one frame of gentle pushing
	m.feed(50.0, 1.0 / 60.0)
	ok(m.progress < 0.01, "wedging capped (%.4f)" % m.progress)
	# 3) throwing: an early slip does not end it; shapes follow the thumb and stay in 0..1
	m.auto = true
	while m.kind() != "throw":
		m.step(1.0 / 60.0)
	m.auto = false
	ok(m.kind() == "throw", "at the wheel")
	m.shape_clay(0.02, 0.0, 0.0, 0.1)
	m.release()
	ok(m.kind() == "throw", "lifting the thumb in the first %.1f s doesn't end the throw" % PotteryMaking.THROW_MIN)
	for i: int in 120:
		m.shape_clay(5.0, 0.004, 0.01 * sin(i * 0.7), 1.0 / 60.0)
	var sh: Dictionary = m.shape.duplicate()
	ok(float(sh.height) <= 1.0 and float(sh.height) > 0.5 and float(sh.wall) < 1.0, "thumb up raises the wall, capped (%s)" % [sh])
	m.release()
	ok(m.kind() == "trim" and (m.piece.shape as Dictionary).get("height") == sh.height, "release ends the throw, shape kept")
	# 4) trimming never cuts through, however long the finger stays
	for i: int in 600:
		m.hold(1.0 / 60.0)
	m.release()
	ok(m.kind() == "dry" and float(m.piece.foot) <= 1.0, "trim held 10 s: foot %.2f, no hole" % m.piece.foot)
	m.tap("shade")
	ok(m.piece.state == "drying" and int(m.piece.ready) == int(j.garden.day) + 2 and m.wait_day >= 0, "shade drying: ready on day %d" % m.piece.ready)
	# 5) the next visit before it is dry: wait; after two days: the potter has bisque-fired it
	var early := PotteryMaking.new(j)
	ok(early.start() == "wait" and early.form == "chawan", "before the day: wait")
	j.garden.day = int(j.garden.day) + 2
	var later := PotteryMaking.new(j)
	ok(later.start() == "" and later.kind() == "glaze" and later.piece.state == "bisqued", "two days later: glaze (bisqued)")
	later.auto = true
	var secs := run(later)
	ok(later.piece.state == "cooling" and later.piece.glaze == "ash" and later.wait_day >= 0, "auto: ash glaze, %.1f s of fire, cooling" % secs)
	ok(float((later.piece.kiln as Dictionary).stoke) > 0.5, "auto stoking keeps the glow in the band (%.2f)" % later.piece.kiln.stoke)
	j.garden.day = int(j.garden.day) + 1
	var opened := [{}]
	var last := PotteryMaking.new(j)
	last.finished.connect(func(p: Dictionary) -> void: opened[0] = p)
	ok(last.start() == "" and last.kind() == "open", "a day later: open the door")
	last.tap()
	var bowl: Dictionary = opened[0]
	ok(last.done and str(bowl.get("result", "")) != "" and str(bowl.state) in ["on_shelf", "shards"], "opened: %s %s %s" % [bowl.get("id"), bowl.get("result"), bowl.get("marks")])
	ok(PotteryKiln.fire(bowl).result == bowl.result, "same id, same kiln result")
	ok(PotteryMaking.active_piece(j).is_empty(), "nothing left in progress")
	# 6) 개완 from white clay: three throws (body, lid, saucer), no digging here
	j.ware.clay.white = 2
	var g := PotteryMaking.new(j, "gaiwan", "white")
	ok(g.steps == ["wedge", "throw", "throw", "throw", "trim", "dry", "glaze", "kiln", "open"], "개완 steps %s" % [g.steps])
	ok(g.start() == "", "gaiwan start")
	g.auto = true
	run(g)
	ok((g.piece.parts as Dictionary).keys() == ["body", "lid", "saucer"] and int(j.ware.clay.white) == 0, "three parts thrown %s" % [g.piece.parts.keys()])
	ok(float(g.piece.shape.wall) < 0.4, "auto 개완 body is thin (wall %.2f)" % g.piece.shape.wall)
	j.garden.day = int(j.garden.day) + 2
	g = PotteryMaking.new(j)
	g.auto = true
	ok(g.start() == "", "gaiwan after drying")
	run(g)
	j.garden.day = int(j.garden.day) + 1
	g = PotteryMaking.new(j)
	g.auto = true
	var st := g.start()
	print("  gaiwan 3rd visit: ", st, " ", g.kind(), " ", g.piece.state, " ready ", g.piece.ready, " day ", j.garden.day)
	run(g)
	ok(g.done and g.piece.form == "gaiwan", "gaiwan opened: %s %s" % [g.piece.result, g.piece.marks])
	var no_clay := PotteryMaking.new(j, "gaiwan", "white")
	ok(no_clay.start() == "clay", "no white clay left: asks for clay")
	# 7) save round trip keeps the pieces
	var saver: GDScript = load("res://core/save_store.gd")
	data.j = j
	var text := JSON.stringify(data)
	FileAccess.open("/tmp/g2-pottery-save.json", FileAccess.WRITE).store_string(text)
	var back: Variant = saver.inspect(text)
	var pieces: Array = back.data.j.ware.pieces if back is Dictionary and back.has("data") else []
	ok(pieces.size() == 2 and str(pieces[1].form) == "gaiwan", "save round trip keeps 2 pieces")
	print("pottery_check: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails else 0)
