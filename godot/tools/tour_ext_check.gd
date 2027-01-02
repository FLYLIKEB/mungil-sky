extends SceneTree
## Headless check for systems/tour (design/autoplay.md A1) with fake systems.
##   godot --headless --path . --script res://tools/tour_ext_check.gd [-- res://tools/golden/tour.json]
##   (default tour-acts.json, the plans as acts.json orders them; tour.json is the original's, before stage18)
## 1. off: tools/tour_check.gd must still pass (run it separately; ext null = original).
## 2. plans: on the 400 golden saves, ext on keeps the original errands (after acts.json, _after_acts) in the
##    original order (new labels only inserted), '출발' stays last.
## 3. lap: a finished save runs one whole circuit; the new labels come in table
##    order; state() shows the bonds, sea, climbs and garden.
## 4. failures: each fault leaves a skip record at the table's time and the lap
##    still ends. Prints one JSON line, exits 1 on any failure.

const DT := 1.0 / 60.0
const MAX_T := 1500.0

var failures: Array = []


class Body:
	extends RefCounted
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var vx := 0.0
	var vz := 0.0
	var ground := 0
	var home := 0
	var stage := 3
	var dest := 0
	var auto := false
	var swim := false
	var climb := false
	var won := true


## The systems tour_ext.gd asks. `fault` turns one behaviour bad.
class Fake:
	extends RefCounted
	var fault := ""
	var items := {}
	var crafts := {}
	var p: Body

	func _init(body: Body, f: String) -> void:
		p = body
		fault = f
		items = {"찻짐": _sand(0, 3, true), "오리베": _sand(1, 3, true), "조개": _sand(5, 6, false)}

	func _sand(h: int, n: int, deep: bool) -> Array:
		var a := Terrain.island(h)
		var out := []
		for k in n:
			out.append({"x": a.x + a.w + 3.0 + k * 2.0, "z": a.z + (k % 2) * 2.0 - 1.0, "deep": deep})
		return out

	func animal(j: Dictionary, home: int, sp: String) -> Variant:
		if fault == "absent:" + sp:
			return null
		var a := Terrain.island(home)
		if fault == "flee:" + sp:  # always 30 m ahead
			return {"x": p.x + 30.0, "z": p.z, "alarm": 0, "trust": 0}
		var o: Vector2 = {"고양이": Vector2(4.6, -0.35), "강아지": Vector2(0.3, 5.0), "산새": Vector2(-2.8, 1.4), "물고기(개울)": Vector2(2.0, 2.0)}.get(sp, Vector2(3.8, -4.6) if home == 0 else Vector2(-2.7, 3.1))
		if TourTable.RESIDENTS.has(sp):
			var f: Dictionary = j.foes[home]
			return {"x": f.x, "z": f.z, "alarm": 0, "trust": 1}
		return {"x": a.x + o.x, "z": a.z + o.y, "alarm": 1 if fault == "alarm:" + sp else 0, "trust": 2 if fault == "trusted" else 0}

	func farewell(_sp: String) -> bool:
		return false

	func sea_open(_j: Dictionary, q: String) -> bool:
		return q in ["찻짐", "오리베", "도공"]

	func cliff_edge(home: int, _n: int, _high: bool) -> Variant:
		var a := Terrain.island(home)
		return {"x": a.x + a.w * 0.95, "z": a.z, "ox": 1.0, "oz": 0.0}

	func sea_items(_j: Dictionary, q: String) -> Array:
		return items.get("조개" if q == "조개" else q, [])

	func school(_j: Dictionary) -> Variant:
		var a := Terrain.island(maxi(0, p.home))
		return {"x": a.x + a.w + 10.0, "z": a.z, "rest": false}

	func wall(_p: Object, _n: int) -> Variant:
		return null

	func sea_reward(_j: Dictionary, home: int) -> Variant:
		var a := Terrain.island(home)
		return {"x": a.x + 1.0, "z": a.z + 1.0}

	func craft(_j: Dictionary, home: int, label: String) -> Variant:
		var a := Terrain.island(home)
		var s: Dictionary = crafts.get(label, {})
		if s.is_empty():
			s = {"x": a.x - 2.0, "z": a.z + 1.5, "act": "use"}
			if not label.begins_with("다원"):
				s.merge({"open": false, "stage": "1", "t": 0.0})
			crafts[label] = s
		return s

	func caddy(_j: Dictionary, _tea: String) -> bool:
		return false

	## A press, as the game would take it.
	func press(id: String, tour: Tour) -> void:
		var l := tour.label
		if id == "jump" and fault != "deep":
			for q: String in items:
				var list: Array = items[q]
				for it: Dictionary in list:
					if Vector2(it.x - p.x, it.z - p.z).length() < 0.8:
						list.erase(it)
						return
		if crafts.has(l) and crafts[l].has("open"):
			if id == "use" and fault != "ui":
				crafts[l].open = true
			if id == "settle":
				_advance(crafts[l])

	func tick(dt: float) -> void:
		for q: String in items:  # shallow shells are picked by swimming over them
			var list: Array = items[q]
			for it: Dictionary in list.duplicate():
				if not it.deep and Vector2(it.x - p.x, it.z - p.z).length() < 0.8:
					list.erase(it)
		for l: String in crafts:
			var s: Dictionary = crafts[l]
			if s.has("open") and s.open and fault != "stuck":
				s.t += dt
				if s.t > 1.0:
					s.t = 0.0
					_advance(s)

	func _advance(s: Dictionary) -> void:
		if s.stage == "1":
			s.stage = "2"
		else:
			s.done = true


func _init() -> void:
	Tour.load_world()
	var path := "res://tools/golden/tour-acts.json"  # stage20e: the default is the acts golden (the old tour.json keeps 373/400: 이야기 before the first chapter)
	for a in OS.get_cmdline_user_args():  # -- res://tools/golden/tour.json: the original's plans, before stage18's acts.json (lead 2027-01-02)
		if a.ends_with(".json"):
			path = a
	var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var save: Dictionary = golden.traces.ending.save
	var report := {}
	report.plans = _plans(golden.plans)
	var lap := _run(save, "")
	if OS.get_cmdline_user_args().has("debug"):
		var dbg := _run(save, "")
		var seq: Array[String] = []
		for e: Array in dbg.log:
			seq.append("%.1f %s %s %s" % [e[0], e[1], e[2], e[3]])
		print("\n".join(seq.slice(0, 400)))
		print(dbg.summary)
		print(dbg.labels)
		print(dbg.all)
		quit(0)
		return
	report.lap = lap.summary
	_lap_checks(lap)
	report.faults = {}
	for f: String in ["flee:고양이", "alarm:산토끼", "absent:늑대", "absent:반달가슴곰", "rail", "deep", "wall0", "ui", "stuck", "nosys", "coop", "trusted"]:
		report.faults[f] = _fault(save, f)
	report.ok = failures.is_empty()
	if not failures.is_empty():
		report.failures = failures.slice(0, 16)
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)


func _plans(cases: Array) -> Dictionary:
	var kept := 0
	var added := 0
	var widened := 0
	for c: Dictionary in cases:
		var p := Body.new()
		var a := Terrain.island(int(c.save.home))
		p.x = a.x
		p.z = a.z
		p.ground = int(c.save.home)
		p.home = p.ground
		p.stage = int(c.save.stage)
		p.won = c.save.won
		var tour := Tour.new(func(_id: String) -> void: pass)
		tour.ext = TourExt.new(Fake.new(p, ""))
		tour.toggle(p, true)
		tour.plan(p, (c.save.j as Dictionary).duplicate(true))
		var want: Array = _after_acts(c.tasks, p.home, tour.ext, c.save.j)
		if not want.has("길 열기") and tour.tasks.has("길 열기"):
			# Intended (§1 #5): after the chapter islands 2 and 5 fight too, so the
			# "nothing else to do" walk (산길 탐방) is no longer added there.
			want = want.filter(func(t: String) -> bool: return t != "산길 탐방")
			widened += 1
		var i := 0
		for t: String in tour.tasks:
			if i < want.size() and t == want[i]:
				i += 1
		if i == want.size() and tour.tasks[-1] == "출발" and tour.tea == c.tea:
			kept += 1
		else:
			failures.append({"plan": c.save, "want": want, "got": tour.tasks})
		if p.stage < 3:  # §4: one small animal at most, no residents or sea; home tea first on 약초섬
			var bonds := tour.tasks.filter(func(t: String) -> bool: return t.begins_with("교감"))
			var cup := tour.tasks.find("차 한 잔")
			if bonds.size() > 1 or bonds.any(func(t: String) -> bool: return TourTable.RESIDENTS.has(TourTable.species(t))) \
					or tour.tasks.any(func(t: String) -> bool: return TourTable.sea(t)) \
					or (p.home == 4 and cup >= 0 and tour.tasks.find("제다 · 녹차") != cup - 1):
				failures.append({"before_chapter": c.save.home, "got": tour.tasks})
		added += tour.tasks.size() - want.size()
	if kept != cases.size():
		failures.append({"plans_kept": kept, "of": cases.size()})
	return {"cases": cases.size(), "original_order_kept": kept, "labels_added": added, "fights_widened": widened}


## stage20: the original's errands as the ext lets them through acts.json (TourExt._acts): a 재건, 답례,
## 손님 or 찻길의 기억 held for its era is not lost, and a memory the era opens comes before 출발.
func _after_acts(tasks: Array, home: int, ext: TourExt, j: Dictionary) -> Array:
	var t := Tour.new(func(_id: String) -> void: pass)
	t.home = home
	t.tasks.assign(tasks)
	ext._acts(t, (j as Dictionary).duplicate(true))
	return t.tasks


## One lap from the finished save with one fault.
func _run(save: Dictionary, fault: String) -> Dictionary:
	var p := Body.new()
	var h := int(save.home)
	var a0 := Terrain.island(h)
	p.x = a0.x
	p.z = a0.z
	p.ground = h
	p.home = h
	p.dest = int(Tour.world.paths[h][0])
	var j: Dictionary = save.j.duplicate(true)
	var fake := Fake.new(p, fault)
	var holder := []
	var t := [0.0]
	var flight := [0.0]
	var fall := [-1.0]
	var climbing := [0.0]
	var log: Array = []
	var press := func(id: String) -> void:
		var tr: Tour = holder[0]
		log.append([t[0], "press", id, tr.label])
		if id == "guide" and p.ground >= 0:
			p.ground = -1
			flight[0] = 1.0
		fake.press(id, tr)
	var tour := Tour.new(press)
	holder.append(tour)
	tour.ext = TourExt.new(null if fault == "nosys" else fake)
	tour.ext.coop = fault == "coop"
	tour.toggle(p, true)
	var labels: Array[String] = []
	var starts := {}
	var seen := 0
	var st := tour.state()
	while t[0] < MAX_T and tour.laps < 1:
		st = tour.state()  # the lap's own counters, before the next lap's plan resets them
		var move: Variant = tour.update(DT, p, j, "play")
		t[0] += DT
		fake.tick(DT)
		if labels.is_empty() or labels[-1] != tour.label:
			labels.append(tour.label)
			if not starts.has(tour.label + "#" + str(tour.route)):  # 마을로 돌아가기 / 물가에서 등반 interleave
				starts[tour.label + "#" + str(tour.route)] = t[0]
		while seen < tour.ext.skipped.size():
			var r: Dictionary = tour.ext.skipped[seen]
			log.append([t[0], "skip", r.label, r.why, t[0] - float(starts.get(r.label + "#" + str(r.route), t[0])), r.age])
			seen += 1
		var a := Terrain.island(maxi(0, p.home))
		if flight[0] > 0.0:
			flight[0] -= DT
			if flight[0] <= 1e-9:
				flight[0] = 0.0
				var b := Terrain.island(p.dest)
				p.ground = p.dest
				p.home = p.dest
				p.x = b.x
				p.z = b.z + 2.0
				p.auto = false
			continue
		if fall[0] >= 0.0:  # off the edge: splash after 0.6 s
			fall[0] += DT
			if fall[0] > 0.6:
				fall[0] = -1.0
				p.swim = true
			continue
		if p.swim:
			var climb_label := tour.label.begins_with("벼랑 오르기") or tour.label == "물가에서 등반"
			climbing[0] = climbing[0] + DT if climb_label else 0.0
			if climbing[0] > 2.0 and (fault != "wall0" or tour.ext._wall >= 1):
				p.swim = false
				p.ground = p.home
				p.x = a.x + a.w * 0.8
				p.z = a.z
				climbing[0] = 0.0
				continue
			if move != null:
				p.vx = move.x * 6.5
				p.vz = move.z * 6.5
				p.x += p.vx * DT
				p.z += p.vz * DT
			continue
		if move != null and p.ground >= 0:
			p.vx = move.x * 9.0
			p.vz = move.z * 9.0
			p.x += p.vx * DT
			p.z += p.vz * DT
			if tour.ext.plunging and fault != "rail" and Vector2(p.x - a.x, p.z - a.z).length() > a.w:
				p.ground = -1
				fall[0] = 0.0
		elif p.ground >= 0:
			p.vx = 0.0
			p.vz = 0.0
	var all := labels.slice(0)
	var ext_labels: Array[String] = []
	for l: String in labels:
		if tour.ext.handles(l) and (ext_labels.is_empty() or ext_labels[-1] != l):
			ext_labels.append(l)
	return {"all": all, "tour": tour, "log": log, "labels": ext_labels, "state": st, "t": t[0],
		"summary": {"seconds": snappedf(t[0], 0.01), "laps": tour.laps, "labels": ext_labels.size(), "bonded": (st.bonded as Array).size(),
			"sea_picked": st.sea.picked, "climbs": st.climbs, "garden": st.garden, "skipped": (st.skipped as Array).size()}}


## The table in data order, as one lap with everything there should run it.
## autoplay-story: route r is plan() call r + 1, so the free swim ends every
## TourExt.FREE_SWIM-th route that has no 바다로 of its own.
func _expected() -> Array[String]:
	var out: Array[String] = []
	var bonded := {}
	var sea_in := {}
	for r: Array in TourTable.ROWS:
		if (r[3] as Array).has("바다로"):
			sea_in[r[2]] = true
	var route := 0
	for r: Array in TourTable.ROWS + [[0, 0, 99, [], 0.0, "", ""]]:
		if r[2] != route:
			if (route + 1) % TourExt.FREE_SWIM == 0 and not sea_in.has(route):
				out.append_array(["바다로", "바다 헤엄", "벼랑 오르기"])
			route = r[2]
		for l: String in r[3]:
			var sp := TourTable.species(l)
			if l == "길 열기" or out.has(l) and not TourTable.sea(l) or bonded.has(sp):
				continue
			if sp != "":
				bonded[sp] = true
			out.append(l)
	return out


func _lap_checks(lap: Dictionary) -> void:
	var s: Dictionary = lap.summary
	if s.laps != 1:
		failures.append({"lap": "did not finish", "summary": s})
	var want := _expected()
	if JSON.stringify(lap.labels) != JSON.stringify(want):
		failures.append({"lap_order": {"want": want, "got": lap.labels}})
	var st: Dictionary = lap.state
	if (st.bonded as Array).size() != 12 or int(st.sea.picked) != 12 or int(st.climbs) != 4 + _free_swims() or (st.skipped as Array).any(func(r: Dictionary) -> bool: return lap.tour.ext.handles(r.label)):
		failures.append({"lap_state": st})


func _fault(save: Dictionary, fault: String) -> Dictionary:
	var run := _run(save, fault)
	var skips: Array = run.log.filter(func(e: Array) -> bool: return e[1] == "skip")
	var ext: TourExt = run.tour.ext
	var mine: Array = skips.filter(func(e: Array) -> bool: return ext.handles(e[2]))
	var out := {"laps": run.summary.laps, "seconds": snappedf(run.t, 0.01), "skips": mine.map(func(e: Array) -> Array: return [e[2], e[3], e[5], snappedf(e[4], 0.01)])}
	var ok: bool = run.summary.laps == 1
	var row := func(n: int) -> Array: return TourTable.ROWS[n - 1]
	match fault:
		"flee:고양이":
			ok = ok and _timed(mine, "교감 · 고양이", "시간 초과", row.call(2)[4])
		"alarm:산토끼":
			ok = ok and mine.filter(func(e: Array) -> bool: return e[2] == "교감 · 산토끼" and e[3] == "놀라 달아남").size() >= 1 \
				and run.log.filter(func(e: Array) -> bool: return e[1] == "press" and e[3] == "교감 · 산토끼").is_empty()
		"absent:늑대":
			ok = ok and _timed(mine, "교감 · 늑대", "상주 없음", minf(row.call(6)[4], TourExt.RESIDENT_WAIT))
		"absent:반달가슴곰":
			ok = ok and _timed(mine, "교감 · 반달가슴곰", "상주 없음", minf(row.call(36)[4], TourExt.RESIDENT_WAIT))
		"rail":
			ok = ok and mine.any(func(e: Array) -> bool: return e[3] == "벼랑에서 못 떨어짐") and int(run.state.climbs) == 0 and not run.labels.has("바다 의뢰 · 찻짐")
		"deep":
			ok = ok and _timed(mine, "바다 의뢰 · 찻짐", "다음 바퀴로 (3 남음)", row.call(19)[4]) and mine.any(func(e: Array) -> bool: return e[3] == "물건 건너뜀")
		"wall0":
			ok = ok and _timed(mine, "벼랑 오르기", "다른 벽으로", TourTable.timeout([], "벼랑 오르기")) and int(run.state.climbs) == 4 + _free_swims()
		"ui":
			ok = ok and mine.filter(func(e: Array) -> bool: return e[3] == "UI 안 뜸").size() >= 5
		"stuck":
			ok = ok and mine.any(func(e: Array) -> bool: return str(e[3]).begins_with("단계 고름"))
		"nosys":
			ok = ok and not mine.is_empty() and mine.all(func(e: Array) -> bool: return str(e[3]).begins_with("연결 전"))
		"trusted":  # bonded before: one stroke and leave, no play (A2 §2.2)
			var plays: Array = run.log.filter(func(e: Array) -> bool: return e[1] == "press" and e[2] == "bondPlay" and not str(e[3]).begins_with("교감 · 물고기") and TourTable.RESIDENTS.find(TourTable.species(str(e[3]))) < 0 and e[3] != "물고기 떼")
			var kinds := {}  # every non-resident species the lap visits gets its hello (greeted is by species)
			for l: String in run.labels:
				if l.begins_with("교감 · ") and TourTable.RESIDENTS.find(TourTable.species(l)) < 0:
					kinds[TourTable.species(l)] = true
			ok = ok and plays.is_empty() and (run.state.greeted as Array).size() >= kinds.size() and kinds.size() >= 6
			out.greeted = run.state.greeted
		"coop":
			ok = ok and not run.labels.any(func(l: String) -> bool: return TourTable.sea(l))
	if not ok:
		failures.append({"fault": fault, "got": out})
	out.ok = ok
	return out


## A skip with this reason when the errand's age (the original's clock: it
## stops during button waits and the walk back to the village) passes the table's time.
## The free swims in one lap (each ends on a climb, so wall0 skips one 다른 벽으로 more).
func _free_swims() -> int:
	return _expected().count("바다 헤엄")


func _timed(skips: Array, label: String, why: String, limit: float) -> bool:
	for e: Array in skips:
		if e[2] == label and e[3] == why:
			return float(e[5]) > limit - 0.02 and float(e[5]) <= limit + 0.7
	return false
