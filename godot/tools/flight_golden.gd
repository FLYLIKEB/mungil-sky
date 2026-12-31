# flight.test.js / tools/ref/flight-golden.mjs: the same cases through systems/flight.gd
extends SceneTree
## godot --headless --path . --script res://tools/flight_golden.gd -- <golden.json>
## Prints the largest difference per case; fails above 1 mm (PORT.md §6).

const CASES := "res://tools/golden/flight-cases.json"


func _snap(p: Player, e: String) -> Array:
	return [p.x, p.y, p.z, p.vx, p.vy, p.vz, p.ground, int(p.glide), int(p.swim), int(p.climb), p.dive, p.stage, p.surge, p.plunge, p.trick, e, int(p.leaving)]


func _run(ops: Array) -> Array:
	var p := Player.new()
	var rows: Array = []
	for op: Array in ops:
		var k: String = op[0]
		if k == "reset":
			Flight.reset(p, int(op[1]), int(op[2]))
		elif k == "set":
			for key: String in (op[1] as Dictionary):
				p.set(key, op[1][key])
		elif k == "island":
			var a := Flight.isle(int(op[1]))
			p.x = a.x
			p.y = a.y
			p.z = a.z
			p.ground = int(op[1])
		elif k == "splash":
			var i := int(op[1])
			Flight.reset(p, 0, i)
			var a := Terrain.island(i)
			p.x = a.x + a.w + 3.0
			p.y = -14.95
			p.vy = -10.0
			p.ground = -1
			p.glide = true
			rows.append(_snap(p, Flight.step(p, 1.0 / 60.0, 0.0, 0.0)))
		elif k == "at_site":
			var s := Flight.home(int(op[1]))
			var q := Flight.site_at(s, float(op[2]), float(op[3]))
			p.x = q.x
			p.z = q.y
			p.y = Flight.walk_height(s, p, Terrain.height(int(op[1]), p.x, p.z))
		elif k == "action":
			Flight.action(p)
			rows.append(_snap(p, ""))
		else:
			var dt: float = op[1]
			var x: float = op[2]
			var z: float = op[3]
			if k == "step_site":
				var s := Flight.home(p.ground)
				var w := Flight.site_at(s, x, z) - Flight.site_at(s, 0.0, 0.0)
				x = w.x
				z = w.y
			var until: String = op[5] if op.size() > 5 else ""
			for n in int(op[4]):
				var e := Flight.step(p, dt, x, z)
				rows.append(_snap(p, e))
				if until == "auto" and not p.auto:
					break
				if until == "summit" and e == "summit":
					break
				if e == "rescue" and until == "":
					break
	return rows


func _init() -> void:
	var golden: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var cases: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CASES))
	var worst := 0.0
	var bad := 0
	for name: String in cases:
		var mine := _run(cases[name])
		var theirs: Array = golden[name]
		var diff := 0.0
		var mismatch := ""
		if mine.size() != theirs.size():
			mismatch = "rows %d vs %d" % [mine.size(), theirs.size()]
		for r in mini(mine.size(), theirs.size()):
			for c in (theirs[r] as Array).size():
				var a: Variant = mine[r][c]
				var b: Variant = theirs[r][c]
				if b is String:
					if str(a) != b and mismatch == "":
						mismatch = "row %d col %d: %s vs %s" % [r, c, a, b]
				else:
					diff = maxf(diff, absf(float(a) - float(b)))
		worst = maxf(worst, diff)
		if mismatch != "" or diff > 1e-3:
			bad += 1
		var events: Array = []
		for row: Array in theirs:
			if row[15] != "" and not events.has(row[15]):
				events.append(row[15])
		print("%-18s rows %4d  max|Δ| %s  %s %s" % [name, theirs.size(), str(diff), "/".join(events), mismatch])
	print("FLIGHT GOLDEN ", "OK" if bad == 0 else "FAIL %d" % bad, " worst ", worst)
	quit(1 if bad else 0)
