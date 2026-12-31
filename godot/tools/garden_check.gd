# Headless check for G1/G4 (tea-garden.md §4, §5.4, §6.2, §6.3, §9). Writes nothing under user://.
extends SceneTree
##   godot --headless --path . --script res://tools/garden_check.gd -- [old-save.json] [out.json]
## With an old web save (mungil.tea.v2 JSON) it fills the garden fields, checks the original
## fields are unchanged, and writes the re-saved JSON to out.json for tools/garden_web_check.mjs.

const Store := preload("res://core/save_store.gd")

var fails := 0


func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		printerr("FAIL ", what)


func _init() -> void:
	var argv := OS.get_cmdline_user_args()
	if argv.size() >= 2:
		check_old_save(argv[0], argv[1])
	check_days()
	check_bush()
	check_storage()
	check_wheel()
	check_kiln()
	print("garden_check: %s (%d fails)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)


func check_old_save(path: String, out: String) -> void:
	var raw := FileAccess.get_file_as_string(path)
	var r := Store.inspect(raw)
	ok(r.get("data") is Dictionary, "old save passes Store.inspect")
	var data: Dictionary = r.data
	var before: Dictionary = JSON.parse_string(raw)
	ok(not data.j.has("garden"), "fixture is an old save without garden")
	GardenState.fill(data.j)
	for k: String in before.j:
		ok(str(data.j[k]) == str(before.j[k]), "j.%s unchanged" % k)
	for k: String in before:
		if k != "j":
			ok(str(data[k]) == str(before[k]), "%s unchanged" % k)
	ok(data.j.garden.v == 1 and data.j.garden.day == 0 and data.j.pantry.is_empty(), "defaults filled")
	# a second fill must not reset anything
	data.j.garden.day = 5
	GardenState.fill(data.j)
	ok(int(data.j.garden.day) == 5, "fill never overwrites")
	data.j.garden.day = 0
	var text := JSON.stringify(data, "", false, true)
	ok(not Store.inspect(text).is_empty(), "re-saved JSON passes Store.inspect")
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func check_days() -> void:
	var j := {}
	var passed := 0
	for n: int in 10:
		if GardenState.on_flight_finished(j):
			passed += 1
		if n == 2:
			ok(int(j.garden.day) == 0 and int(j.garden.flights) == 3, "3 flights: still day 0")
		if n == 3:
			ok(int(j.garden.day) == 1 and int(j.garden.flights) == 0, "4th flight: day 1")
	ok(passed == 2 and int(j.garden.day) == 2 and int(j.garden.flights) == 2, "10 flights (one tour) = 2.5 days")


func water_all(j: Dictionary) -> void:
	for p: Dictionary in j.garden.plots:
		p.watered = int(j.garden.day)


func check_bush() -> void:
	var j := GardenState.fill({})
	var g: Dictionary = j.garden
	g.plots.append(GardenState.new_plot("p0", 0, 0, "native", 0))
	g.plots.append(GardenState.new_plot("p1", 0, 1, "native", 0))
	g.plots.append(GardenState.new_plot("p2", 2, 0, "broad", 0))
	var p0: Dictionary = g.plots[0]
	var p1: Dictionary = g.plots[1]
	var broad: Dictionary = g.plots[2]
	# p1 skips water on day 1: one day behind. broad has no windbreak: never grows.
	GardenState.end_day(j)
	ok(p0.stage == "sprout" and p1.stage == "sprout", "watered day → sprout")
	p0.watered = 1
	GardenState.end_day(j)
	ok(p0.stage == "young" and p1.stage == "sprout", "unwatered day does not grow")
	ok(broad.stage == "seed", "broad leaf needs a windbreak")
	p0.watered = 2
	GardenState.end_day(j)
	ok(p0.stage == "mature" and int(p0.flush) == 3 and int(g.day) == 3, "native mature after 3 grown days, flush next day")
	var grades := []
	for d: int in range(3, 9):
		grades.append(GardenState.leaf_grade(p0, d))
	ok(grades == ["bud", "one_leaf", "two_leaf", "open_leaf", "coarse", "coarse"], "leaf grade by days since flush %s" % [grades])
	ok(GardenState.leaf_grade(p1, 3) == "", "no flush before mature")
	g.day = 4
	p0.weeds = 0
	var got := GardenState.pick(j, p0)
	ok(got.grade == "one_leaf" and got.handfuls == 2 and not got.tencha, "pick one_leaf: 2 handfuls")
	ok(GardenState.pick(j, p0).is_empty() and int(p0.regrow) == 6, "picked bush waits regrow_days")
	GardenState.end_day(j)
	ok(int(p0.flush) == -1, "day 5: still regrowing")
	GardenState.end_day(j)
	ok(int(p0.flush) == 6, "day 6: new flush")
	p0.weeds = 1
	ok(GardenState.pick_yield(p0, "two_leaf") == 2, "weeds: one handful less")
	p0.picks = 3
	ok(GardenState.leaf_grade(p0, 6) == "one_leaf", "prune due: one grade coarser")
	p0.pruned = true
	ok(GardenState.leaf_grade(p0, 6) == "bud", "pruned: grade back")
	ok(int(p0.weeds) == 1 and int(p1.weeds) == 1, "weeds come back every second day")
	var shade := GardenState.new_plot("s", 5, 0, "shade", 0)
	shade.grown = 4
	shade.shade = 2
	ok(GardenState.tencha(shade) and not GardenState.tencha(p0), "shade bush covered 2 days → 연차")
	ok(not GardenState.seed_dry({"got": 1}, 3) and GardenState.seed_dry({"got": 1}, 4), "seed dries after 3 days")


func check_storage() -> void:
	ok(is_equal_approx(GardenState.quality([], "native", "one_leaf", "green"), 1.0), "no minigame + fits → 1")
	ok(is_equal_approx(GardenState.quality([0.6, 0.8], "native", "two_leaf", "green"), 0.9), "mean 0.7 +0.1 +0.1")
	ok(is_equal_approx(GardenState.quality([0.6], "broad", "bud", "dark"), 0.5), "dark from bud: 0.6 +0.1 -0.2")
	ok(GardenState.band(0.44) == "rough" and GardenState.band(0.45) == "even" and GardenState.band(0.8) == "clear", "quality bands")
	var green := {"tea": "green", "quality": 0.86, "made": 0}
	ok(is_equal_approx(GardenState.aged(green, 5).quality, 0.86) and is_equal_approx(GardenState.aged(green, 6).quality, 0.76), "green loses 0.1 after 6 days")
	var white := {"tea": "white", "quality": 0.5, "made": 0}
	ok(is_equal_approx(GardenState.aged(white, 10).quality, 0.6) and is_equal_approx(GardenState.aged(white, 40).quality, 0.65), "white +0.05/5 days, max 0.15")
	var dark := {"tea": "dark", "quality": 0.5, "made": 0}
	ok(is_equal_approx(GardenState.aged(dark, 100).quality, 0.7) and GardenState.aged(dark, 4).note == "깊음", "dark +0.05/4 days, max 0.2")
	ok(GardenState.aged({"tea": "oolong", "made": 0}, 6).reroast, "oolong asks for re-roast after 6 days")
	ok(is_equal_approx(GardenState.aged({"tea": "matcha", "quality": 0.9, "ground": true, "made": 0}, 4).quality, 0.8), "ground matcha fades after 3 days")
	var j := GardenState.fill({})
	for n: int in 7:
		ok(GardenState.store(j, {"id": "t%d" % n, "tea": "green"}) == (n < 6), "can slot %d" % n)
	ok(GardenState.use_one(j, "t0") and GardenState.use_one(j, "t0") and j.pantry.size() == 5, "a can is two brews")


func check_wheel() -> void:
	var a := PotteryWheel.profile({"height": 0.45, "wall": 0.7, "flare": 0.3, "warp": 0.5})
	ok(a.size() == PotteryWheel.POINTS, "12 section points")
	ok(a[0] == Vector2.ZERO and a[11].x == 0.0, "section closes on the axis")
	for v: Vector2 in a:
		ok(v.x >= 0.0 and v.y >= 0.0, "point in lathe half-plane")
	var tall := PotteryWheel.profile({"height": 1.0})
	var wide := PotteryWheel.profile({"flare": 1.0})
	ok(tall[6].y > a[6].y and wide[6].x > a[6].x, "height raises the rim, flare widens it")
	var thin := PotteryWheel.profile({"wall": 0.0})
	var thick := PotteryWheel.profile({"wall": 1.0})
	ok(thick[6].x - thick[8].x > thin[6].x - thin[8].x, "wall thickens the rim")
	ok(is_equal_approx(PotteryWheel.warp_at({"warp": 0.0}, "w7", 1.0, 1.0), 1.0), "no warp, round lip")
	ok(PotteryWheel.warp_at({"warp": 1.0}, "w7", 0.7, 1.0) == PotteryWheel.warp_at({"warp": 1.0}, "w7", 0.7, 1.0), "warp is stable per id")


func check_kiln() -> void:
	var piece := {"id": "w7", "clay": "red", "shape": {"height": 0.45, "wall": 0.7, "flare": 0.3, "warp": 0.5},
		"air": 0.05, "dry": "shade", "glaze": "green", "dip": 1.9, "kiln": {"chamber": "front", "stoke": 0.82}, "marks": ["paw"]}
	var first := PotteryKiln.fire(piece)
	for n: int in 20:
		ok(str(PotteryKiln.fire(piece)) == str(first), "same id → same result")
	var reloaded: Dictionary = JSON.parse_string(JSON.stringify(piece))
	ok(str(PotteryKiln.fire(reloaded)) == str(first), "same result after a save round trip")
	ok(first.marks.has("paw"), "drying paw mark kept")
	# Over many ids the chamber leans as designed: front has more ash marks and more slumps than back.
	var tally := {"front": {"ash": 0, "slump": 0, "whole": 0}, "back": {"ash": 0, "slump": 0, "whole": 0}}
	var results := {}
	for n: int in 2000:
		for ch: String in tally:
			var p := piece.duplicate(true)
			p.id = "w%d" % n
			p.kiln = {"chamber": ch, "stoke": 0.95}
			p.shape.wall = 0.1
			p.dip = 1.0
			var r := PotteryKiln.fire(p)
			results[r.result] = true
			tally[ch].ash += int(r.marks.has("natural_ash"))
			tally[ch].slump += int(r.result == "slump")
			tally[ch].whole += int(r.result == "whole")
	print("kiln 2000 ids, stoke 0.95, wall 0.1: ", tally, " states seen ", results.keys())
	ok(tally.front.ash > tally.back.ash * 2 and tally.front.slump > tally.back.slump * 2, "front chamber: more ash, more slump")
	ok(tally.back.whole > tally.front.whole, "back chamber is safer")
	ok(results.has("burst") and results.has("crack") and results.has("slump"), "every main state can happen")
	ok(PotteryKiln.dip_band(0.5) == "thin" and PotteryKiln.dip_band(1.2) == "even" and PotteryKiln.dip_band(1.9) == "thick", "dip bands")
	var r := PotteryKiln.rng("w7")
	var r2 := PotteryKiln.rng("w7")
	ok(r.call() == r2.call() and PotteryKiln.rng("w8").call() != PotteryKiln.rng("w7").call(), "rng seeded by id")
