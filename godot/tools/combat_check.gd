# combat.test.js, autoplay-combat.test.js and a recorded game (tools/ref/combat-record.cjs) replayed against systems/journey.gd, combat_space.gd, combat.gd.
extends SceneTree
## godot --headless --path . --script res://tools/combat_check.gd -- [--trace=<dir>[,<dir>...]] [--out=<json>]
## 1. combat.test.js cases as asserts.
## 2. tools/golden/combat.json (node tools/ref/combat-golden.mjs): the tour
##    fights every island's first animal, 60 Hz, with and without tea; every
##    tick's walker, foe, health, button and message must match.
## 3. --trace dirs from combat-record.cjs: same save, same key timeline
##    through Player.update + Combat in main.js order, every tick compared.

var fails: Array[String] = []
var report := {}


func _init() -> void:
	CombatSpace.head = 0.0  # golden = the original spacing (the game adds 0.25 m so muzzles stay out of 문길)
	Tour.load_world()
	_unit()
	_golden()
	var args := {}
	for a: String in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if args.has("trace"):
		for dir: String in str(args.trace).split(","):
			_trace(dir)
	report.ok = fails.is_empty()
	report.fails = fails.slice(0, 40)
	print(JSON.stringify(report, "  "))
	if args.has("out"):
		var f := FileAccess.open(args.out, FileAccess.WRITE)
		f.store_string(JSON.stringify(report, "  "))
	quit(0 if fails.is_empty() else 1)


func check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)


func _fresh_j() -> Dictionary:
	return {"hp": 6.0, "leaves": 0.0, "water": 0.0, "armor": 0.0, "kills": 0.0, "regrow": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "phase": "", "foes": Journey.fresh_foes()}


## combat.test.js duel(): 이슬터, 1.9 m east of the animal.
func _duel() -> Array:
	var p := Player.new()
	Flight.reset(p, 1)
	var j := _fresh_j()
	var f: Dictionary = j.foes[1]
	p.x = float(f.x) + 1.9
	p.z = f.z
	f.active = true
	f.angle = PI / 2
	return [p, j, f]


func _unit() -> void:
	var n0 := fails.size()
	var d := _duel()
	var p: Player = d[0]
	var j: Dictionary = d[1]
	var f: Dictionary = d[2]
	# 이슬터 경계가 연속 약공을 막고 강공에 깨진다
	Journey.fight(p, j, "slash")
	check(f.hp == 6.0 and f.block > 0.0, "block 1")
	Journey.tick(p, j, 0.43)
	check(Journey.fight(p, j, "slash").contains("경계") and f.hp == 6.0, "block 2")
	Journey.tick(p, j, 0.43)
	check(Journey.fight(p, j, "heavy").contains("균형 무너짐") and f.block == 0.0 and f.hp == 4.0 and f.broken > j.rest, "break")
	# 붉은 예고에 베면 피해만 주고 금빛 경계에서 받아치면 적 공격을 취소한다
	d = _duel()
	p = d[0]; j = d[1]; f = d[2]
	f.wind = Journey.parry_window(j) + 0.01
	check(Journey.fight(p, j, "slash").contains("베기") and f.hp == 6.0 and f.wind > 0.0, "red slash")
	Journey.tick(p, j, 0.01)
	check(Journey.fight(p, j, "slash").contains("받아치기") and f.hp == 4.0 and f.wind == 0.0 and j.counter > 0.0 and j.hp == 6.0, "parry")
	# 청차는 붉은 예고의 일부를 금빛 반격 시간으로 바꾼다
	for roast: float in [0.0, 60.0]:
		d = _duel()
		p = d[0]; j = d[1]; f = d[2]
		j.roast = roast
		f.wind = 0.6
		Journey.fight(p, j, "heavy")
		check(f.hp == (5.0 if roast else 7.0), "oolong hp")
		check(f.wind == (0.0 if roast else 0.6), "oolong wind")
	# 마지막 순간 회피와 피격, 차 보호가 각각 다르게 적용된다
	for mode: String in ["dodge", "hit", "armor"]:
		d = _duel()
		p = d[0]; j = d[1]; f = d[2]
		f.wind = 0.001
		if mode == "dodge":
			Journey.fight(p, j, "dodge")
			check(Vector2(p.vx, p.vz).length() > 0.0, "dodge push")
		if mode == "armor":
			j.armor = 1.0
		var result := Journey.tick(p, j, 1.0 / 60.0)
		check(result.contains({"dodge": "피했다", "hit": "피격", "armor": "막았다"}[mode]), "last moment " + mode + ": " + result)
		check(j.hp == (4.0 if mode == "hit" else 6.0) and j.armor == 0.0 and (f.broken > 0.0) == (mode == "dodge"), "last moment state " + mode)
	# 처치 보상은 한 번만 주고 다음 동물가 등장한다
	d = _duel()
	p = d[0]; j = d[1]; f = d[2]
	f.hp = 2.0
	f.broken = 1.0
	check(Journey.fight(p, j, "slash").contains("물러남"), "kill")
	Journey.tick(p, j, 0.5)
	Journey.fight(p, j, "slash")
	check(j.kills == 1.0 and j.leaves == 2.0 and f.hp == 0.0, "reward once")
	for i in 280:
		Journey.tick(p, j, 1.0 / 60.0)
	check(f.type == "멧돼지" and f.hp > 0.0 and j.kills == 1.0 and j.leaves == 2.0, "next wave")
	# 표범의 예고선 안이라도 검이 닿기 전이나 옆으로 피하면 반격 적중 불가
	d = _duel()
	p = d[0]; j = d[1]; f = d[2]
	f.merge({"type": "표범", "wind": 0.36, "style": "rush", "charge": 1.9, "reach": 3.65}, true)
	p.x = float(f.x) + 3.23
	check(Journey.fight(p, j, "slash").contains("멀어요") and f.hp == 7.0 and j.get("impact", 0.0) == 0.0, "leopard far")
	p.x = float(f.x) + 1.25
	p.z = float(f.z) + 1.25
	check(Journey.fight(p, j, "slash").contains("밖") and f.hp == 7.0, "leopard aside")
	p.x = float(f.x) + 3.23
	p.z = f.z
	for i in 18:
		Journey.tick(p, j, 1.0 / 60.0)
	check(Journey.distance(p, f) < 2.24, "leopard closes")
	check(Journey.fight(p, j, "slash").contains("받아치기") and f.hp == 5.0, "leopard parry")
	# 곰은 거리를 두면 공격하지 않고 표범은 멀리서도 먼저 접근한다
	for pair: Array in [["반달가슴곰", false], ["표범", true]]:
		d = _duel()
		p = d[0]; j = d[1]; f = d[2]
		f.merge({"type": pair[0], "active": false}, true)
		p.x = float(f.x) + 3.35
		p.z = f.z
		Journey.tick(p, j, 0.01)
		check(f.active == pair[1], "alert " + str(pair[0]))
	report.unit = {"cases": 8, "failed": fails.size() - n0}


## tools/golden/combat.json: tour + tick + step, tick by tick.
func _golden() -> void:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/golden/combat.json"))
	var out := []
	for fight: Dictionary in g.fights:
		var home := int(fight.home)
		var p := Player.new()
		Flight.reset(p, 3, home)
		var j := _fresh_j()
		j.merge({"cups": 1.0, "kills": 1.0, "felled": [1.0]}, true)
		if fight.tea:
			j.roast = 120.0
			j.bright = 120.0
			j.strong = 120.0
		var f: Dictionary = j.foes[home]
		if home == 2 or home == 5:
			p.x = float(f.x) + 1.8
			p.z = f.z
			f.active = true
		var said := [""]
		var press := [""]
		var tour := Tour.new(func(id: String) -> void:
			press[0] = id
			var kind: String = {"cut": "slash", "heavy": "heavy", "roll": "dodge"}.get(id, "")
			said[0] = Journey.fight(p, j, kind) if kind != "" else "")
		tour.can_parry = Journey.can_parry
		tour.toggle(p, true)
		var dt := 1.0 / 60.0
		var worst := 0.0
		var first := -1
		var rows: Array = fight.rows
		for n in rows.size():
			press[0] = ""
			said[0] = ""
			var move: Variant = tour.update(dt, p, j, "play")
			var msg := Journey.tick(p, j, dt)
			var d := dt
			while d > 1e-8:
				Flight.step(p, minf(d, 1.0 / 120.0), float(move.x) if move != null else 0.0, float(move.z) if move != null else 0.0)
				d -= 1.0 / 120.0
			var want: Array = rows[n]
			var got := [p.x, p.z, p.vx, p.vz, f.x, f.z, f.hp, Tour._n(f.get("wind")), Tour._t(f.get("active")), Tour._n(f.get("cool")), j.hp, j.rest, tour.label, press[0], said[0], msg]
			for k in 12:
				var e := absf(float(got[k]) - float(want[k]))
				worst = maxf(worst, e)
				if e > 1e-6 and first < 0:
					first = n
			for k in range(12, 16):
				if str(got[k]) != str(want[k]) and first < 0:
					first = n
					fails.append("golden %d%s tick %d field %d: %s != %s" % [home, " tea" if fight.tea else "", n, k, got[k], want[k]])
		check(first < 0, "golden %d%s diverges at tick %d (max %s)" % [home, " tea" if fight.tea else "", first, worst])
		out.append({"home": home, "tea": fight.tea, "ticks": rows.size(), "max_error": worst, "first_mismatch": first})
	report.golden = out


## A combat-record.cjs run replayed in main.js order.
func _trace(dir: String) -> void:
	var start: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/start.json"))
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "/trace.json"))
	var drive_name := dir.get_file().get_slice("-", 0)
	var drives: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/ref/combat-drives.json"))
	var timeline: Array = (drives[drive_name] as Array).duplicate(true)
	var p := Player.new()
	var sp: Dictionary = start.p
	Flight.reset(p, int(sp.stage), int(sp.home))
	p.x = sp.x
	p.y = sp.y
	p.z = sp.z
	p.yaw = start.view.yaw
	p.pitch = start.view.pitch
	p.zoom = start.view.zoom
	p.solids = start.scenery
	CombatSpace.scenery = start.scenery
	var j: Dictionary = start.j
	var obstacles := Obstacles.new(start.scenery, start.pines)
	obstacles.restore_trees(j.get("felled", []))
	p.obstacles = obstacles
	var field := Combat.Field.new(obstacles)
	var combat := Combat.new(p, j, field)
	# fox-space solids rebuilt from data must equal the original's list.
	var worst_solid := 0.0
	for i in 6:
		var mine := field.solids(i)
		var want_s: Array = start.solids[i]
		if mine.size() != want_s.size():
			fails.append("field %d: %d solids, original %d" % [i, mine.size(), want_s.size()])
			continue
		for n in mine.size():
			for key: String in ["x", "z", "r", "height"]:
				worst_solid = maxf(worst_solid, absf(float(mine[n][key]) - float(want_s[n][key])))
	check(worst_solid < 1e-9, "field solids differ by %s" % worst_solid)
	var held := {}
	var worst := {"p": 0.0, "foe": 0.0, "j": 0.0}
	var first := -1
	var toast := [""]
	combat.announce = func(m: String) -> void: toast[0] = m
	for k in rows.size():
		var want: Dictionary = rows[k]
		# The row is the state after k frames; keys for frame k land before it.
		var t := k / 60.0
		if k > 0:
			var dt := combat.frame_dt((float(want.now) - float(rows[k - 1].now)) / 1000.0)
			combat.begin(dt)
			combat.clock += dt
			combat.tick(dt)
			var mv := Vector2(float(held.get("move_right", false)) - float(held.get("move_left", false)), float(held.get("move_forward", false)) - float(held.get("move_back", false)))
			p.update(dt, mv.limit_length(1.0))
			combat.status()
			obstacles.update(dt, [p], j, str(j.get("phase", "")) == "", p)
			if combat.clock > combat.notice_until:  # main.js: t > noticeUntil clears #toast
				toast[0] = ""
			combat.settle()
		# gameState.journey is the frame's snapshot; the walker and the toast are live.
		var f: Dictionary = combat.foe().duplicate(true)
		var js := j.duplicate(true)
		while not timeline.is_empty() and float(timeline[0][0]) <= t + 1e-9:
			var ev: Array = timeline.pop_front()
			held[ev[1]] = ev[2]
			if ev[2] and ev[1] in ["cut", "heavy", "roll"]:
				combat.press(ev[1])
		var wp: Dictionary = want.p
		var wf: Dictionary = want.foe
		var ep := maxf(absf(p.x - float(wp.x)), absf(p.z - float(wp.z)))
		ep = maxf(ep, absf(p.y - float(wp.y)))
		var ef := maxf(absf(float(f.x) - float(wf.x)), absf(float(f.z) - float(wf.z)))
		for key: String in ["hp", "wind", "cool", "block", "broken", "hit", "swing"]:
			ef = maxf(ef, absf(Tour._n(f.get(key)) - Tour._n(wf.get(key))))
		var ej := 0.0
		for key: String in (want.j as Dictionary).keys():
			ej = maxf(ej, absf(Tour._n(js.get(key)) - Tour._n(want.j[key])))
		# The 2 s toast may clear one frame apart (main.js t is summed from page start).
		var same: bool = Tour._t(f.get("active")) == Tour._t(wf.get("active")) and (toast[0] == str(want.toast) or absf(combat.clock - combat.notice_until) < 2.0 / 60.0)
		worst.p = maxf(worst.p, ep)
		worst.foe = maxf(worst.foe, ef)
		worst.j = maxf(worst.j, ej)
		if OS.has_environment("B9_DEBUG") and absi(k - int(OS.get_environment("B9_DEBUG"))) < 5:
			print(k, " ", p.x, " ", p.z, " | ", f.x, " ", f.z, " cool=", f.get("cool"), " wind=", f.get("wind"))
		if first < 0 and (ep > 1e-4 or ef > 1e-4 or ej > 1e-6 or not same):
			first = k
			fails.append("trace %s tick %d: p %s foe %s j %s active %s/%s toast '%s'/'%s'" % [dir.get_file(), k, ep, ef, ej, f.get("active"), wf.get("active"), toast[0], want.toast])
	var traces: Array = report.get("traces", [])
	traces.append({"dir": dir, "ticks": rows.size(), "max": worst, "first_mismatch": first, "field_solids_max": worst_solid})
	report.traces = traces
