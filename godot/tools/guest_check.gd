extends SceneTree
## issue 1 (systems/guests/tearoom_guests.gd): a guest comes, is served, reacts; three rounds.
##   timeout 60 godot --headless --path . --script res://tools/guest_check.gd
## 1 the lit hall after its first tea: yeoni sits, her state from the day; the tour's cup is the suiting one
##   and brews with the normal tea service (auto): she eases (her reaction), the visit is logged
## 2 next garden day, served by hand with a tea that does not suit: a nod, half the ease, no penalty
## 3 my own tea (a can) and my own bowl: the guest looks at the bowl (admire); the bowl goes into brewWith
## 4 the tour has a "손님 차" errand at the hall while a guest waits, none before the hall is finished

class Walker:
	var x := 0.6
	var y := 32.0
	var z := -141.6
	var ground := 3

var g: TearoomGuests
var tea: Tea
var j: Dictionary
var p := Walker.new()
var n := 0
var round_ := 0
var fails := 0


func ok(c: bool, what: String) -> void:
	print(("ok   " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	Tour.load_world()
	j = {"build": 3, "finished": true, "style": "open", "introduced": true, "leaves": 6, "water": 6, "cups": 1, "phase": "", "hp": 6}
	GardenState.fill(j)
	var before := j.duplicate(true)
	before.finished = false
	ok(not TearoomGuests.waiting(before), "no guest before the hall's first tea")
	var unmet := j.duplicate(true)
	unmet.introduced = false
	ok(not TearoomGuests.waiting(unmet), "no guest before the hall's own first guest (손님)")
	var c2 := {"home": 3, "j": j, "first": false, "tasks": ["손님 차"]}
	var walk := false
	for r: Array in Tour.steps():
		if (r[0] as Array).has("산길 탐방"):
			walk = (r[1] as Callable).call(c2)
	ok(walk, "산길 탐방 still follows a guest's cup")
	var c := {"home": 3, "j": j}
	var row: Array = []
	for r: Array in Tour.steps():
		if (r[0] as Array).has("손님 차"):
			row = r
	ok(not row.is_empty() and Tour.KINDS["손님 차"] == "fire", "the tour has a 손님 차 errand at the fire")
	ok(not row.is_empty() and not (row[1] as Callable).call({"home": 3, "j": before}), "no 손님 차 before the hall is finished")
	ok(not row.is_empty() and (row[1] as Callable).call(c), "손님 차 while a guest waits")
	tea = Tea.new(j)
	g = TearoomGuests.new()
	g.fire = Vector3(0, 32, -143.8)
	root.add_child(g)
	g.serve.connect(func(id: String, _w: String) -> void:
		tea.open_fire(3, true)
		tea.pick(id))


func _process(dt: float) -> bool:
	n += 1
	dt = 1.0 / 30.0
	Tea.tick_phase(j, dt)
	if str(j.get("phase", "")) != "":
		tea.brew(3)
	g.update(dt, n * dt, j, p)
	match round_:
		0:
			if g.stage == "wait":
				ok(g.who == "yeoni", "first guest is yeoni (%s, %s)" % [g.who, g.mood])
				g.open(true, j)
				round_ = 1
		1:
			if g.stage == "react" and g.reaction != "":
				ok(str(j.guests.log[-1].tea) == TearoomGuests.best(g.mood), "the tour served the suiting tea (%s for %s)" % [j.guests.log[-1].tea, g.mood])
				ok(g.reaction == TearoomGuests.FIX[g.mood], "reaction %s" % g.reaction)
				ok(int(j.cups) == 2 and (j.guests.queue as Array).is_empty(), "one cup drunk, today's queue done")
				round_ = 2
		2:
			if g.stage == "stay":
				p.x = 30.0  # walk away: the guest goes home
			if g.stage == "" and g.who == "":
				ok(true, "the guest left")
				j.garden.day = 1
				j.questDone = {"0": true}
				p.x = 0.6
				round_ = 3
		3:
			if g.stage == "wait":
				ok(g.who != "", "day 1 guest %s (%s)" % [g.who, g.mood])
				g.open(false, j)
				var other := "dark" if TearoomGuests.best(g.mood) != "dark" else "oolong"
				g.pressed("gt_" + other, j)
				ok(g.stage == "brew", "served by hand: %s" % other)
				round_ = 4
		4:
			if g.stage == "react" and g.reaction != "":
				ok(g.reaction == "nod", "a tea that does not suit: a nod (%s)" % g.reaction)
				ok(int(j.hp) >= 6 and int(j.leaves) == 4, "no penalty: leaves %d hp %s" % [int(j.leaves), str(j.hp)])
				for i in 90:
					g.update(dt, 0.0, j, p)
				ok(g.state().w > 0.3 and g.state().w < 0.7, "half the ease (w %s)" % g.state().w)
				p.x = 30.0
				round_ = 5
		5:
			if g.stage == "":
				j.garden.day = 2
				p.x = 0.6
				j.pantry = [{"id": "t1", "tea": "white", "left": 2}, {"id": "t2", "tea": "red", "left": 2}, {"id": "t3", "tea": "matcha", "left": 2}, {"id": "t4", "tea": "green", "left": 2}]
				(j.ware.pieces as Array).append({"id": "w7", "form": "chawan", "clay": "red", "glaze": "ash", "state": "on_shelf", "given": "",
					"shape": {"height": 0.5, "wall": 0.5, "flare": 0.6, "warp": 0.0}, "marks": []})
				round_ = 6
		6:
			if g.stage == "wait":
				g.open(false, j)
				g.pressed("gw_w7", j)
				g.pressed("gt_matcha", j)
				ok(str(j.brewWith.ware) == "w7" and str(j.brewWith.tea) == "t3", "my bowl and my can go into the brew (%s)" % str(j.brewWith))
				round_ = 7
		7:
			if g.stage == "react" and g.reaction != "":
				ok(g.admire, "my own tea and bowl: the guest looks at the bowl")
				ok(bool(j.guests.log[-1].mine) and str(j.guests.log[-1].ware) == "w7", "logged as mine")
				round_ = 8
		8:
			print("guest_check ok" if fails == 0 else "guest_check FAILED %d" % fails)
			quit(0 if fails == 0 else 1)
	if n > 30 * 240:
		print("guest_check timeout in round %d (stage %s)" % [round_, g.stage])
		quit(1)
	return false
