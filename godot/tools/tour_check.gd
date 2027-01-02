extends SceneTree
## autoplay.test.js-style golden check for systems/autoplay.gd and systems/coop.gd.
##   node tools/ref/tour-golden.mjs   (original modules → tools/golden/tour.json)
##   godot --headless --path . --script res://tools/tour_check.gd [-- golden.json]   (default tour-acts.json; the original tour.json by argument)
## plans: same save, same island → same errands and cup. traces: the scripted
## world of tour-golden.mjs run() at 60 Hz; label, buttons and island must be
## identical every tick, positions within 1 mm. Prints one JSON line, exits 1 on
## any mismatch. Tearoom guests (issue 1) are not in the original: see _guest_first and _trace.

const TOL := 0.001


class Body:
	extends RefCounted
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var vx := 0.0
	var vy := 0.0
	var vz := 0.0
	var ground := 0
	var home := 0
	var stage := 0
	var dest := 0
	var auto := false
	var swim := false
	var climb := false
	var glide := false
	var won := false
	var wall := -1
	var dive := 0.0
	var splashAge := -1.0
	var slash := 0.0
	var harvest := 0.0
	var dodge := 0.0

	func apply(d: Dictionary) -> void:
		for k: String in d:
			Coop._put(self, k, d[k])

	## flight.js reset(p, stage, home)
	func reset(s: int, h: int) -> void:
		var a := Terrain.island(h)
		x = a.x
		y = a.y
		z = a.z
		stage = s
		home = h
		ground = h
		dest = int(Tour.world.paths[h][0])
		vx = 0.0
		vy = 0.0
		vz = 0.0
		auto = false
		swim = false
		climb = false
		glide = false
		won = s == 3


var failures: Array = []


func _init() -> void:
	var argv := OS.get_cmdline_user_args()
	var path := argv[0] if argv.size() > 0 else "res://tools/golden/tour-acts.json"  # lead 2027-01-02: stage18 acts order by default; the original: -- res://tools/golden/tour.json
	var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	Tour.load_world()
	var report := {"baseline": golden.world.baseline}
	report.plans = _plans(golden.plans)
	report.traces = {}
	for name: String in golden.traces:
		report.traces[name] = _trace(name, golden.traces[name])
	report.coop = _coop(golden.coop)
	report.ok = failures.is_empty()
	if not failures.is_empty():
		report.failures = failures.slice(0, 12)
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)


func _plans(cases: Array) -> Dictionary:
	var same := 0
	var guest := 0
	for c: Dictionary in cases:
		var p := Body.new()
		p.reset(int(c.save.stage), int(c.save.home))
		p.won = c.save.won
		var tour := Tour.new(func(_id: String) -> void: pass)
		tour.toggle(p, true)
		tour.plan(p, (c.save.j as Dictionary).duplicate(true))
		if JSON.stringify(tour.tasks) == JSON.stringify(c.tasks) and tour.tea == c.tea:
			same += 1
		elif _guest_first(tour.tasks, c) and tour.tea == c.tea:
			same += 1
			guest += 1
		else:
			failures.append({"plan": c.save, "want": [c.tasks, c.tea], "got": [tour.tasks, tour.tea]})
	return {"cases": cases.size(), "same": same, "guest_first": guest}


## issue 1 (systems/guests): the original modules have no tearoom guests. A save whose hall has a guest
## waiting gets the 손님 차 errand first and the original plan unchanged after it.
static func _guest_first(got: Array, c: Dictionary) -> bool:
	var j: Dictionary = (c.save.j as Dictionary).duplicate(true)
	return int(c.save.home) == 3 and TearoomGuests.waiting(j) and TearoomGuests.can_brew(j) \
		and got.size() == (c.tasks as Array).size() + 1 and got[0] == "손님 차" and JSON.stringify(got.slice(1)) == JSON.stringify(c.tasks)


# ---- the scripted world (tour-golden.mjs run()) ---------------------------------
func _trace(name: String, want: Dictionary) -> Dictionary:
	var save: Dictionary = want.save
	var p := Body.new()
	p.reset(int(save.stage), int(save.home))
	p.won = save.won
	var j: Dictionary = (save.j as Dictionary).duplicate(true)
	j.guests = {"day": TearoomGuests.day(j), "queue": [], "log": []}  # issue 1: today's guests already served (the original world has none)
	var trees: Array = []
	for i in Terrain.ISLANDS.size():
		var a := Terrain.island(i)
		for k in 2:
			trees.append({"id": float(i * 2 + k), "x": a.x + 3.0 - k * 6.0, "z": a.z + 3.0, "felled": (j.felled as Array).has(float(i * 2 + k))})
	var flight := [0.0]
	var clicks: Array[String] = []
	var settle := func() -> void: p.y = Tour.walk_height(Tour.world.homes.get(p.ground), p, Terrain.height(p.ground, p.x, p.z))
	settle.call()
	var press := func(id: String) -> void:
		clicks.append(id)
		match id:
			"guide":
				if p.ground >= 0:
					p.ground = -1
					flight[0] = 1.0
			"use":
				var kind := Tour.near(p, j)
				clicks.append(kind)
				match kind:
					"pick": _gather(p, j)
					"witness": _obj(j, "memories")[str(p.ground)] = true
					"villager": _quest_talk(p.ground, j)
					"guest": j.introduced = true
					"fire": j.phase = "build" if p.ground == 3 and p.won and Tour._n(j.build) < 3 else "choose"
			"openHall":
				j.build = Tour._n(j.build) + 1
				j.timber = Tour._n(j.timber) - 1
				j.phase = ""
			"leave":
				j.phase = ""
			"cut":
				for t: Dictionary in trees:
					if not t.felled and Vector2(t.x - p.x, t.z - p.z).length() < 1.9:
						t.felled = true
						(j.felled as Array).append(t.id)
						j.timber = Tour._n(j.timber) + 1
						break
			"green", "white", "oolong", "red", "matcha":
				if j.phase == "choose" and Tour._t(j.leaves) and Tour._t(j.water):
					j.tea = id
					j.strokes = 7
					j.leaves = Tour._n(j.leaves) - 1
					j.water = Tour._n(j.water) - 1
					j.cups = Tour._n(j.cups) + 1
					_quest_brew(j, p.ground)
					j.finished = Tour._t(j.finished) or (p.ground == 3 and Tour._n(j.build) == 3)
					j.phase = ""
	var tour := Tour.new(press, trees)
	tour.toggle(p, true)
	var mode: String = save.get("mode", "play")
	var dt := 1.0 / 60.0
	var rows: Array = want.rows
	var worst := 0.0
	var bad := -1
	for k in rows.size():
		clicks.clear()
		var move: Variant = tour.update(dt, p, j, mode)
		var regrow: Array = j.regrow
		for i in regrow.size():
			regrow[i] = maxf(0.0, float(regrow[i]) - dt)
		if flight[0] > 0.0:
			flight[0] -= dt
			if flight[0] <= 1e-9:
				flight[0] = 0.0
				var a := Terrain.island(p.dest)
				p.ground = p.dest
				p.home = p.dest
				p.x = a.x
				p.z = a.z + 2.0
				p.auto = false
				settle.call()
		elif move != null and p.ground >= 0:
			p.vx = move.x * 9.0
			p.vz = move.z * 9.0
			p.x += p.vx * dt
			p.z += p.vz * dt
			settle.call()
		else:
			p.vx = 0.0
			p.vz = 0.0
		var r: Array = rows[k]
		var d := maxf(absf(p.x - float(r[4])), absf(p.z - float(r[5])))
		if move != null and r[2] != null:
			d = maxf(d, maxf(absf(move.x - float(r[2])), absf(move.z - float(r[3]))))
		worst = maxf(worst, d)
		if bad < 0 and (tour.label != r[0] or " ".join(clicks) != r[1] or p.ground != int(r[6]) or (move == null) != (r[2] == null) or d > TOL):
			bad = k
			failures.append({"trace": name, "tick": k, "want": r, "got": [tour.label, " ".join(clicks), move, p.x, p.z, p.ground]})
	var end := {}
	for key: String in want.end:
		end[key] = j.get(key, {})
	var end_same := JSON.stringify(end, "", true) == JSON.stringify(want.end, "", true)
	if not end_same:
		failures.append({"trace": name, "end_want": want.end, "end_got": end})
	return {"ticks": rows.size(), "first_mismatch": bad, "max_pos_diff_m": worst, "end_same": end_same, "last": rows[-1][0]}


static func _obj(j: Dictionary, key: String) -> Dictionary:
	if not j.get(key) is Dictionary:
		j[key] = {}
	return j[key]


## journey.js gather()
static func _gather(p: Body, j: Dictionary) -> void:
	j.herbs = Tour._t(j.herbs) or p.ground == 4
	j.spring = Tour._t(j.spring) or p.ground == 5
	j.regrow[p.ground] = 9.0
	j.harvest = 0.65
	j.leaves = Tour._n(j.leaves) + (3.0 if p.ground == 4 else 1.0)
	j.water = Tour._n(j.water) + (4.0 if p.ground == 5 else 1.0)


## quests.js encounters[i].ready
static func _quest_ready(i: int, j: Dictionary) -> bool:
	return Tour._n(j.leaves) >= 2.0 if i == 0 else Tour._flag(j, "questTea", i)


## quests.js questTalk(): state changes only (lines are B7's).
static func _quest_talk(i: int, j: Dictionary) -> void:
	if not i in [0, 1, 2, 4] or Tour._flag(j, "questDone", i):
		return
	if not Tour._flag(j, "questStarted", i):
		_obj(j, "questStarted")[str(i)] = true
		return
	if not _quest_ready(i, j):
		return
	_obj(j, "questDone")[str(i)] = true
	if i == 0:
		j.leaves = Tour._n(j.leaves) - 2
		j.water = Tour._n(j.water) + 3
		j.armor = Tour._n(j.armor) + 1
	elif i == 4:
		j.hp = 6.0
		j.leaves = Tour._n(j.leaves) + 3


## quests.js questBrew()
static func _quest_brew(j: Dictionary, ground: int) -> void:
	if ground < 0 or not j.get("questStarted") is Dictionary:
		return
	var progress := _obj(j, "questTea")
	if Tour._flag(j, "questStarted", 1) and j.tea == "matcha" and Tour._n(j.strokes) >= 7:
		progress["1"] = true
	if Tour._flag(j, "questStarted", 2) and Tour._t(j.spring) and ground == 2 and j.tea == "oolong":
		progress["2"] = true
	if Tour._flag(j, "questStarted", 4) and j.tea == "green":
		if ground == 4:
			progress.firstGreen = true
		elif Tour._t(progress.get("firstGreen")):
			progress["4"] = true


# ---- coop -----------------------------------------------------------------------
func _coop(g: Dictionary) -> Dictionary:
	var out := {}
	var same := 0
	for c: Array in g.parsed:
		var got := Coop.parse_orders(c[0], int(c[1]))
		if JSON.stringify(got, "", true) == JSON.stringify(c[2], "", true):
			same += 1
		else:
			failures.append({"parse": c[0], "want": c[2], "got": got})
	out.parsed = [same, g.parsed.size()]
	var p := Body.new()
	p.reset(3, 0)
	var coop := Coop.new(p, {"act": func(_n: int, _v: String) -> String: return "", "step": func(_q: Object, _dt: float, _x: float, _z: float) -> void: pass}, Body.new())
	same = 0
	for c: Array in g.next:
		if coop.next_island(int(c[0]), int(c[1])) == int(c[2]):
			same += 1
		else:
			failures.append({"next": c})
	out.next_island = [same, g.next.size()]
	var worst := 0.0
	same = 0
	for k: int in g.steer.size():
		var c: Dictionary = g.steer[k]
		var lead := Body.new()
		lead.reset(3, int(c.p.home))
		var q := Body.new()
		var duo := Coop.new(lead, {"act": func(_n: int, _v: String) -> String: return "", "step": func(_q: Object, _dt: float, _x: float, _z: float) -> void: pass}, q)
		duo.run("지우 따라와")
		lead.apply(c.p)
		q.apply(c.p2)
		duo.update(1.0 / 60.0, 0.0, true)
		lead.apply(c.p)
		q.apply(c.p2)
		var v := duo.steer(float(c.yaw))
		var want: Array = c.out
		var d := maxf(absf(v.x - float(want[0])), absf(v.z - float(want[1])))
		worst = maxf(worst, d)
		if d < TOL and q.auto == want[2] and q.dest == int(want[3]) and duo.follow == want[4]:
			same += 1
		else:
			failures.append({"steer": k, "want": want, "got": [v.x, v.z, q.auto, q.dest, duo.follow]})
		lead.apply(c.p)
		q.apply(c.p2)
		duo.separate()
		var s: Array = g.separate[k].out
		var e := maxf(absf(q.x - float(s[0])), maxf(absf(q.y - float(s[1])), absf(q.z - float(s[2]))))
		worst = maxf(worst, e)
		if e >= TOL:
			failures.append({"separate": k, "want": s, "got": [q.x, q.y, q.z]})
	out.steer = [same, g.steer.size()]
	out.steer_separate_max_diff_m = worst
	same = 0
	for c: Array in g.restore:
		var lead := Body.new()
		lead.reset(3, 0)
		var duo := Coop.new(lead, {"act": func(_n: int, _v: String) -> String: return ""}, Body.new())
		duo.restore(c[0])
		if JSON.stringify(JSON.parse_string(JSON.stringify(duo.save())), "", true) == JSON.stringify(c[1], "", true):
			same += 1
		else:
			failures.append({"restore": c[0], "want": c[1], "got": duo.save()})
	out.restore = [same, g.restore.size()]
	same = 0
	for c: Array in g.described:
		var got: String = Coop.describe_player(int(c[1]), c[0], c[2])
		if got == c[3]:
			same += 1
		else:
			failures.append({"describe": c, "got": got})
	out.described = [same, g.described.size()]
	return out
