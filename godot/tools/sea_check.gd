# design/sea.md §8 S1 completion checks for systems/sea (no original function)
extends SceneTree
## godot --headless --path . --script res://tools/sea_check.gd
## 1. one original dive (one press, no hold) picks each thing on the -17.4..-18.0 floor
## 2. swimming over it without diving does not; 3. the float stows within 3 m only
## 4. SeaItems never changes the swimmer (same states with and without it)

const DT := 1.0 / 60.0
var fails := 0
var _made: Array[SeaItems] = []


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _new_sea() -> SeaItems:
	var s := SeaItems.new()
	_made.append(s)
	return s


func _swimmer(at: Vector2) -> Player:
	var p := Player.new()
	Flight.reset(p, 0, 0)
	p.x = at.x
	p.z = at.y
	p.y = -15.9
	p.ground = -1
	p.swim = true
	p.splash_age = 0.0
	return p


## Swim towards the target, press dive once within 0.35 m, keep steering. Returns [picked, deepest y, nearest 3D].
func _dive_for(sea: SeaItems, id: String, from: Vector2, press: bool) -> Array:
	var p := _swimmer(from)
	var thing: Vector3 = sea.things[id]
	var pressed := false
	var deepest := 0.0
	var nearest := INF
	for n in 600:
		var d := Vector2(thing.x - p.x, thing.z - p.z)
		if press and not pressed and d.length() < 0.35:
			Flight.action(p)
			pressed = true
		var input := d / maxf(1.0, d.length()) if d.length() > 0.08 else Vector2.ZERO
		Flight.step(p, DT, input.x, input.y)
		deepest = minf(deepest, p.y)
		nearest = minf(nearest, Vector3(p.x, p.y, p.z).distance_to(thing))
		if sea.update(p, DT) == "pick":
			return [true, deepest, nearest]
		if pressed and p.dive == 0.0 and p.y > -15.95:
			break
	return [false, deepest, nearest]


func _init() -> void:
	var sea := _new_sea()
	# Open-water reach of one press: how deep the original dive gets the body.
	var p := _swimmer(Vector2(0, -60))
	Flight.action(p)
	var bottom := 0.0
	for n in 120:
		Flight.step(p, DT, 0.0, 0.0)
		bottom = minf(bottom, p.y)
	print("one dive in open water bottoms at y=%.3f (floor -20); hand reach %.1f m → floors up to %.2f are reachable" % [bottom, SeaItems.REACH, bottom - SeaItems.REACH])
	for id: String in sea.things:
		var t: Vector3 = sea.things[id]
		_check(t.y >= -18.0 and t.y <= -17.4, "%s floor %.2f within -18.0..-17.4" % [id, t.y])
		var a := Terrain.island(0)
		var out := Vector2(t.x - a.x, t.z - a.z).normalized()
		var from := Vector2(t.x, t.z) + out * 3.0
		var fresh := _new_sea()
		var r := _dive_for(fresh, id, from, true)
		_check(bool(r[0]), "%s picked with one dive (deepest %.2f, nearest %.2f m)" % [id, r[1], r[2]])
		var s2 := _new_sea()
		var r2 := _dive_for(s2, id, from, false)
		_check(not bool(r2[0]), "%s not picked when swimming over without diving (nearest %.2f m)" % [id, r2[2]])
	# Float: holding a thing, surfaced, 2.95 m stows, 3.05 m does not.
	for dist: float in [3.05, 2.95]:
		var s3 := _new_sea()
		s3.carry = "cargo-a"
		var f := s3.buoy.position
		var q := _swimmer(Vector2(f.x + dist, f.z))
		var e := s3.update(q, DT)
		_check((e == "stow") == (dist < 3.0), "float at %.2f m → %s" % [dist, e if e != "" else "nothing"])
	# Full errand: three dives, three stows, "ready" on the third.
	var s4 := _new_sea()
	var events: Array[String] = []
	for id: String in s4.things:
		var t: Vector3 = s4.things[id]
		var q := _swimmer(Vector2(t.x, t.z))
		Flight.action(q)
		for n in 120:
			Flight.step(q, DT, 0.0, 0.0)
			var e := s4.update(q, DT)
			if e != "":
				events.append(e)
		var f := s4.buoy.position
		q.x = f.x + 1.0
		q.z = f.z
		events.append(s4.update(q, DT))
	_check(s4.full() and events.has("ready") and s4.buoy.knots == 3, "three stows fill the net: " + ",".join(events))
	var saved := s4.to_save()
	var s5 := _new_sea()
	s5.load_save(JSON.parse_string(JSON.stringify(saved)))
	_check(s5.got == s4.got and s5.buoy.position.is_equal_approx(s4.buoy.position), "save round trip " + JSON.stringify(saved))
	# Read only: the same swim, dive, climb with and without SeaItems.update.
	var runs: Array = []
	for with_sea: bool in [false, true]:
		var s6 := _new_sea()
		var t: Vector3 = s6.things["cargo-a"]
		var q := _swimmer(Vector2(t.x, t.z) + Vector2(t.x, t.z).normalized() * 2.0)
		var trace: Array = []
		for n in 1500:
			if n == 30:
				Flight.action(q)
			var w := Flight.water_target(q.x, q.z)
			var e := Flight.step(q, DT, float(w.dx), float(w.dz))
			if with_sea:
				s6.update(q, DT)
			trace.append([q.x, q.y, q.z, q.vx, q.vy, q.vz, q.swim, q.climb, q.ground, e])
			if e == "summit":
				break
		runs.append(trace)
	_check(runs[0] == runs[1] and (runs[0] as Array).back()[9] == "summit", "swim→dive→climb identical with and without SeaItems (%d steps, ends %s)" % [(runs[0] as Array).size(), (runs[0] as Array).back()[9]])
	for s: SeaItems in _made:
		s.free()
	print("SEA CHECK ", "OK" if fails == 0 else "FAIL %d" % fails)
	quit(1 if fails else 0)
