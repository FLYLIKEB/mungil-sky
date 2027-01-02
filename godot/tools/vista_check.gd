extends SceneTree
## issue 3 (야외 찻자리) rules and the scene, headless:
##   godot --headless --path . --script res://tools/vista_check.gd
## 1 three spots on three islands, on the island's land (inside its rim, at its height)
## 2 E works only on the mat's spot and with a leaf and water; the tour stops only at unvisited spots
## 3 the scene: he kneels at the mat, the fox's place is beside him, the cup spends a leaf and water once,
##   the spot is kept (the rolled mat stays, a stamp fills), and it ends by itself
## 4 the tour has one 찻자리 errand on each spot's island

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
var v: VistaTea
var you := You.new()
var j := {}
var spent := false


func ok(c: bool, what: String) -> void:
	print(("ok   " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	var seen := {}
	var space := FoxSpace.new("res://baked/animals/space.json")
	for s: Array in VistaTea.SPOTS:
		var k := str(s[0])
		var i := int(s[1])
		var f := VistaTea.frame(k)
		ok(Terrain.gap(i, f.origin.x, f.origin.z) < -1.5 and absf(f.origin.y - Terrain.height(i, f.origin.x, f.origin.z)) < 0.01, "%s on island %d's land (%.1f m in from the rim, h %.1f)" % [k, i, -Terrain.gap(i, f.origin.x, f.origin.z), f.origin.y])
		var edge := f * Vector3(0, 0, float(s[3]) + 1.0)
		ok(Terrain.gap(i, edge.x, edge.z) > 0.0, "%s looks out over the rim" % k)
		var hs: Array[float] = []
		for c: Vector3 in [Vector3(-0.9, 0, -0.6), Vector3(0.9, 0, -0.6), Vector3(-0.9, 0, 0.6), Vector3(0.9, 0, 0.6), Vector3(0, 0, -1.5)]:
			var q := f * c
			hs.append(Terrain.height(i, q.x, q.z))
		ok(hs.max() - hs.min() < 0.12, "%s: the mat and the fox's place are flat" % k)
		ok(space.safe(i, f.origin, 1.2) and space.safe(i, f * VistaTea.FOX, 0.9) and space.clear(i, f * Vector3(0, 0, -1.2), f * Vector3(0, 0, float(s[3]) - 0.3)), "%s: no rock or wall on the mat, the fox's place or the view" % k)
		for pk: String in ["fire", "spring", "den"]:
			var pl := FoxSpace.place(i, pk)
			ok(Vector2(pl.x - f.origin.x, pl.z - f.origin.z).length() > 3.0, "%s clear of the %s" % [k, pk])
		seen[i] = true
	ok(seen.size() == 3, "three islands")
	j = {"leaves": 2, "water": 2, "phase": "", "jar": {"stone": 1}}
	var f := VistaTea.frame("herb")
	var sit := f * VistaTea.SIT
	you.ground = 4
	you.x = sit.x
	you.z = sit.z
	you.y = sit.y
	ok(VistaTea.near(you) == "herb", "near the 약초섬 mat")
	you.ground = 5
	ok(VistaTea.near(you) == "", "not from another island")
	you.ground = 4
	ok(VistaTea.spot(j, 4, "찻자리 · 약초섬 끝") != null and VistaTea.spot(j, 5, "찻자리 · 약초섬 끝") == null, "the tour stops at the 약초섬 spot on its island only")
	ok(not VistaTea.can_sit({"leaves": 0, "water": 3, "phase": ""}), "no leaf, no cup")
	ok(not VistaTea.can_sit({"leaves": 3, "water": 0, "phase": ""}), "no water, no cup")
	for row: Array in TourTable.ROWS:
		for l: String in row[3]:
			if l.begins_with("찻자리") and l != "찻자리 · 안개산 다원":  # systems/taste: the 다원 찻자리 is no rim spot (taste_check)
				var k := ""
				for key: String in VistaTea.LABELS:
					if VistaTea.LABELS[key] == l:
						k = key
				ok(k != "" and VistaTea.island_of(k) == int(row[1]), "tour row %d: %s on island %d" % [row[0], l, row[1]])
	ok("찻자리" in TourExt.PREFIXES, "the tour knows 찻자리 errands")
	for side: float in [-1.0, 1.0]:  # both hands at the held cup's sides, just under it, within the arm (shoulder ±0.218, 0.406; arm 0.47)
		var hand := Vector3(side * VistaTea.GRIP.x, VistaTea.GRIP.y, VistaTea.GRIP.z)
		var reach := (hand - Vector3(side * 0.218, 0.406, 0)).length()
		var at_cup := hand - VistaTea.HOLD
		ok(reach < VistaTea.ARM and absf(at_cup.x) < 0.1 and at_cup.y < 0.0 and at_cup.y > -0.12 and absf(at_cup.z) < 0.05, "hand %+d under the cup's side (%.2f m of the arm's %.2f)" % [int(side), reach, VistaTea.ARM])
	ok(VistaTea.HOLD.y > 0.55 and VistaTea.HOLD.y < 0.72 and VistaTea.HOLD.z < 0.32, "the cup at his mouth, close under his eyes (the head from 0.72)")
	ok(Vector2(VistaTea.VIEW_EYE.x, VistaTea.VIEW_EYE.z - VistaTea.SIT.z).length() > 6.0 and VistaTea.VIEW_LOOK.z > 10.0, "the view shot stands well back and looks out over the rim")
	v = VistaTea.attach(root)


func _process(_d: float) -> bool:
	n += 1
	if n == 2:
		v.pov(true)  # systems/taste: the look as he sees it
		ok(v._hands.visible and not v._tray.is_empty() and not v._tray[0].visible, "the look: his hands round the bowl, the tray out of it")
		v.pov(false)
		ok(not v._hands.visible and v._tray[0].visible and v._hidden.is_empty(), "after the look: all as it was")
		you.x += 0.5  # a step off the kneeling place: use() sets him on it
		ok(v.use(you, j), "E on the mat's spot starts the scene")
		ok(v.busy() and VistaTea.stamps(j).count("M6 15") == 0, "busy, no stamp yet")
	elif n > 2 and v.busy():
		v.update(1.0 / 30.0, you, j)
		var sit := VistaTea.frame("herb") * VistaTea.SIT
		if n == 40:
			ok(Vector2(you.x - sit.x, you.z - sit.z).length() < 0.01, "he kneels at the mat")
			var fs := v.fox_seat()
			ok(Vector2(float(fs.x) - sit.x, float(fs.z) - sit.z).length() < 1.2, "the fox sits beside him (%.2f m)" % Vector2(float(fs.x) - sit.x, float(fs.z) - sit.z).length())
		if n == 41:  # the sword lies on the far side from the fox, clear of the fox, the tray and the stove
			var sw: Node3D = v._sword
			var tip_a := sw.position + Vector3(0, 0, -0.41)
			var tip_b := sw.position + Vector3(0, 0, 0.65)
			ok(sw.visible and sw.position.x * VistaTea.FOX.x < 0.0, "the sword is laid on his right, the fox sits at his left")
			ok(Vector2(sw.position.x - VistaTea.FOX.x, sw.position.z - VistaTea.FOX.z).length() > 1.0 and absf(sw.position.x) > 0.3 and tip_b.z < 0.42 and tip_a.z > -0.9, "the sword clears the fox, the tray and the stove and stays on the mat")
		if not spent and int(j.leaves) == 1:
			spent = true
			ok(int(j.water) == 1 and not j.jar.has("stone"), "one cup: a leaf and the jar's water")
	elif n > 2:
		ok(int(j.leaves) == 1 and int(j.water) == 1, "spent once (%d leaves, %d water)" % [int(j.leaves), int(j.water)])
		ok(VistaTea.visited(j).has("herb") and VistaTea.stamps(j).count("M6 15") == 1, "the spot is kept: one stamp")
		ok(v._marks.has("herb"), "the rolled mat stays at the spot")
		ok(VistaTea.spot(j, 4, "찻자리 · 약초섬 끝") == null, "the tour does not stop there again")
		ok(n < 30 * 15, "the scene ends by itself (%.1f s)" % (n / 30.0))
		print("vista_check " + ("ok" if fails == 0 else "FAILED %d" % fails))
		return true
	return n > 30 * 20
