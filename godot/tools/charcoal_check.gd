extends SceneTree
## issue 4 (숯 굽기) rules and the scene, headless:
##   godot --headless --path . --script res://tools/charcoal_check.gd
## 1 the kiln stands on 솔재's land: flat, clear of rocks and walls, the camp, spring, den, pines and the 찻자리
## 2 timber: the hall's three are never burnt; one spare timber → three charcoal; E only in front of the mouth
## 3 the tour: "숯 · 나무" fells a pine when there is nothing to spare (after the hall), "숯 · 굽기" burns
## 4 the scene: he stands at the mouth, the fire and smoke run, the charcoal comes out once, it ends by itself
## 5 the hearth heats faster on a piece of charcoal and the pottery kiln's glow holds longer; without charcoal
##   both are exactly as before

class You:
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var vx := 0.0
	var vz := 0.0
	var ground := 0
	var heading := 0.0

var fails := 0
var n := 0
var k: CharcoalKiln
var you := You.new()
var j := {}
var fired := false
var smoked := false


func ok(c: bool, what: String) -> void:
	print(("ok   " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	var space := FoxSpace.new("res://baked/animals/space.json")
	var f := CharcoalKiln.frame()
	var i := CharcoalKiln.ISLAND
	ok(Terrain.gap(i, f.origin.x, f.origin.z) < -2.5 and absf(f.origin.y - Terrain.height(i, f.origin.x, f.origin.z)) < 0.01, "the kiln is on 솔재's land (%.1f m in from the rim)" % -Terrain.gap(i, f.origin.x, f.origin.z))
	var hs: Array[float] = []
	var clear := space.safe(i, f.origin, 2.5)
	for d: Vector3 in [Vector3(1.3, 0, 0), Vector3(-1.3, 0, 0), Vector3(0, 0, 1.3), Vector3(0, 0, -1.3), CharcoalKiln.STAND]:
		var q := f * d
		hs.append(Terrain.height(i, q.x, q.z))
		clear = clear and space.safe(i, q, 1.0)
	ok(hs.max() - hs.min() < 0.1 and clear, "flat and clear of rocks and walls round the dome and where he stands")
	for pk: String in ["fire", "spring", "den", "resident"]:
		var pl := FoxSpace.place(i, pk)
		ok(Vector2(pl.x - f.origin.x, pl.z - f.origin.z).length() > 4.0, "clear of the %s" % pk)
	var vs := VistaTea.frame("soljae").origin
	ok(Vector2(vs.x - f.origin.x, vs.z - f.origin.z).length() > 4.0, "clear of the 찻자리")
	var sd := CharcoalKiln.solid()
	ok(absf(float(sd.x) - f.origin.x) < 0.01 and float(sd.top) > f.origin.y + 1.0, "the dome is a solid he walks round")
	# 2 timber
	ok(CharcoalKiln.spare({"timber": 2, "build": 1}) == 0 and not CharcoalKiln.can_burn({"timber": 2, "build": 1, "phase": ""}), "the hall's timber is kept (2 timber, 2 still to build)")
	ok(CharcoalKiln.can_burn({"timber": 1, "build": 3, "phase": ""}), "after the hall a timber can burn")
	ok(not CharcoalKiln.can_burn({"timber": 1, "build": 3, "phase": "heat"}), "not while tea is made")
	var r := {"timber": 1, "build": 3}
	CharcoalKiln.record(r)
	ok(int(r.timber) == 0 and int(r.charcoal) == CharcoalKiln.YIELD, "one timber → %d charcoal" % CharcoalKiln.YIELD)
	# 3 tour
	var pines: Array = [{"id": 0, "x": -6.9, "z": -3.2, "felled": true}, {"id": 1, "x": 6.9, "z": 3.2, "felled": false}, {"id": 2, "x": 0.0, "z": -40.0, "felled": false}]
	var ps: Variant = CharcoalKiln.pine_spot({"timber": 0, "build": 3}, 0, pines)
	ok(ps != null and str(ps.act) == "heavy" and Vector2(float(ps.x) - 6.9, float(ps.z) - 3.2).length() < 2.1, "숯 · 나무: a heavy stroke at 솔재's standing pine (within the 2.1 m reach)")
	ok(CharcoalKiln.pine_spot({"timber": 1, "build": 3}, 0, pines) == null and CharcoalKiln.pine_spot({"timber": 0, "build": 2}, 0, pines) == null, "no felling with timber to spare, nor before the hall is built")
	ok(CharcoalKiln.spot({"timber": 1, "build": 3, "phase": ""}, 0) != null and CharcoalKiln.spot({"timber": 1, "build": 3, "phase": ""}, 4) == null, "숯 · 굽기 stops at the kiln on 솔재 only")
	var labels: Array[String] = []
	for row: Array in TourTable.ROWS:
		for l: String in row[3]:
			if l.begins_with("숯"):
				labels.append(l)
				ok(int(row[1]) == CharcoalKiln.ISLAND, "tour row %d: %s on 솔재" % [row[0], l])
	ok(labels == ["숯 · 나무", "숯 · 굽기"] and "숯" in TourExt.PREFIXES, "the tour fells, then burns, in one visit")
	# 5 hearth and pottery kiln
	var t0 := {"leaves": 2, "water": 2, "charcoal": 0, "phase": "choose"}
	var t1 := {"leaves": 2, "water": 2, "charcoal": 2, "phase": "choose"}
	ok(Tea.choose(t0, "green") == "" and Tea.choose(t1, "green") == "", "two cups set to heat")
	for s in 30:
		Tea.tick_phase(t0, 1.0 / 30.0)
		Tea.tick_phase(t1, 1.0 / 30.0)
	ok(not t0.has("coal") and absf(float(t0.heat) - 58.0) < 0.2, "no charcoal: the hearth as before (%.1f ℃ after 1 s)" % float(t0.heat))
	ok(bool(t1.coal) and int(t1.charcoal) == 1 and float(t1.heat) > float(t0.heat) + 4.0, "on charcoal: one piece spent, hotter sooner (%.1f ℃)" % float(t1.heat))
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/fresh_save.json"))
	var decay := {}
	for c: int in [0, 1]:
		var pj: Dictionary = GardenState.fill(data.j.duplicate(true))
		pj.ware.glazes = ["none"]
		pj.charcoal = c
		var m := PotteryMaking.new(pj, "chawan")
		m.start()
		m.auto = true
		var guard := 0
		while m.kind() != "kiln" and guard < 60 * 400:
			m.step(1.0 / 60.0)
			if m.wait_day >= 0:
				pj.garden.day = int(pj.garden.day) + 5
				m = PotteryMaking.new(pj, "chawan")
				m.start()
				m.auto = true
			guard += 1
		m.auto = false
		m.choice = "middle"
		m.glow = 1.0
		m.step(1.0)
		decay[c] = [1.0 - m.glow, m.coal, int(pj.get("charcoal", 0))]
	ok(decay.has(0) and not bool(decay[0][1]) and absf(float(decay[0][0]) - 0.09) < 0.01, "no charcoal: the kiln's glow fades as before (%s)" % [decay.get(0)])
	ok(decay.has(1) and bool(decay[1][1]) and int(decay[1][2]) == 0 and float(decay[1][0]) < float(decay[0][0]) * 0.6, "on charcoal: one piece spent, the glow holds (%s)" % [decay.get(1)])
	k = CharcoalKiln.attach(root)
	j = {"timber": 2, "build": 3, "phase": ""}


func _process(_d: float) -> bool:
	n += 1
	var at := CharcoalKiln.frame() * CharcoalKiln.STAND
	if n == 2:
		you.x = at.x + 2.5
		you.z = at.z
		you.y = at.y
		ok(not CharcoalKiln.near(you) and not k.use(you, j), "not from 2.5 m off")
		you.x = at.x + 0.8
		ok(k.use(you, j) and k.busy(), "E in front of the mouth starts the burn")
	elif n > 2 and k.busy():
		k.update(1.0 / 30.0, you, j, Vector3.ZERO, false)
		fired = fired or k._flames.emitting
		smoked = smoked or k._smoke.emitting
		if n == 20:
			ok(Vector2(you.x - at.x, you.z - at.z).length() < 0.01, "he stands at the mouth")
	elif n > 2:
		ok(fired and smoked, "fire in the mouth and smoke from the chimney")
		ok(int(j.timber) == 1 and int(j.charcoal) == CharcoalKiln.YIELD, "one timber in, %d charcoal out, once (%s)" % [CharcoalKiln.YIELD, j])
		ok(k._lumps[2].visible and not k._lumps[3].visible, "the basket shows three pieces")
		ok(n < 30 * 16, "the burn ends by itself (%.1f s)" % (n / 30.0))
		print("charcoal_check " + ("ok" if fails == 0 else "FAILED %d" % fails))
		return true
	return n > 30 * 30
