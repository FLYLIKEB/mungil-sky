extends SceneTree
## issue 10 (길과 풍경): the Blender pieces load, carry the common ink line and stand in the game; the cairn
## stacks by hand and on the tour; he and the animals go round what stands; nothing sits on the tour's stops.
##   godot --headless --path . --script res://tools/path_props_check.gd -- --mode=play
## Prints ok/FAIL lines and "path_props_check ok", exits 1 on any failure.

const NAMES := ["cairn_base", "cairn_stone", "cairn_stone_b", "stepping", "mill_wheel", "mill_frame", "bamboo", "sotdae", "chime", "boat"]

var fails := 0
var g: Node
var n := 0


func ok(c: bool, what: String) -> void:
	print(("ok   " if c else "FAIL ") + what)
	if not c:
		fails += 1


class Walker:
	var x := 0.0
	var z := 0.0
	var y := 30.0
	var ground := 0


func _initialize() -> void:
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	n += 1
	if n < 12:
		return false
	# the pieces
	var bench := Node3D.new()
	root.add_child(bench)
	for name: String in NAMES:
		ok(ResourceLoader.exists(PathProps.DIR % name), "path_%s.glb is in the game" % name)
		var t := PathProps.make(name, bench)
		var parts := 0
		var inked := 0
		var lit := 0
		for mi: Node in t.find_children("*", "MeshInstance3D", true, false):
			if mi.name == &"toon hull":
				continue
			parts += 1
			var h := mi.get_node_or_null("toon hull") as MeshInstance3D
			if h and h.material_override is ShaderMaterial and (h.material_override as ShaderMaterial).shader.code.contains("toon_ink"):
				inked += 1
			var pm := (mi as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
			if pm and pm.shader == MakingStage.PROP_SHADER:
				lit += 1
		ok(parts > 0 and inked == parts and lit == parts, "%s: %d parts, all inked and lit like the world" % [name, parts])
	bench.free()
	# in the game
	var pp: PathProps = g.paths
	ok(pp != null, "PathProps is attached to 솔재")
	var count := {}
	for t: Node in g.find_children("path_*", "", true, false):
		if t.get_parent().name != t.name:
			count[str(t.name)] = int(count.get(str(t.name), 0)) + 1
	print("     in the game: ", count)
	ok(int(count.get("path_stepping", 0)) == 5 and int(count.get("path_sotdae", 0)) == 3 and int(count.get("path_bamboo", 0)) == 4, "5 stepping stones, 3 솟대, 4 bamboo clumps")
	ok(int(count.get("path_mill_wheel", 0)) == 1 and int(count.get("path_mill_frame", 0)) == 1 and int(count.get("path_boat", 0)) == 1, "the 물레방아 and the 나룻배 at the 다원's creek")
	ok(int(count.get("path_chime", 0)) == 4, "four 풍경 under the hall roof's corners")
	ok(int(count.get("path_cairn_base", 0)) >= 1, "the cairn's footing on 솔재")
	for s: Vector3 in PathProps.steps():
		ok(s.y >= Terrain.height(0, s.x, s.z), "a stepping stone at %s stands on the stream, not under the ground" % s)
	# clear of the tour's stops on 솔재 (fire, spring, den, the kiln's stand, the 찻자리, the lantern post)
	var stops := {"fire": Vector3(2, 0, 1.6), "spring": Vector3(2, 0, -2.6), "den": Vector3(-4.4, 0, -1), "kiln": CharcoalKiln.frame() * CharcoalKiln.STAND, "vista": VistaTea.frame("soljae").origin, "post": NightPlay.fire(0) + Vector3(1.25, 0, 1.25)}
	for b: Dictionary in PathProps.solids():
		var near := ""
		for k: String in stops:
			var sp: Vector3 = stops[k]
			if Vector2(float(b.x) - sp.x, float(b.z) - sp.z).length() < 2.0:
				near = k
		ok(near == "", "the thing at (%.1f, %.1f) is 2 m or more from every 솔재 stop %s" % [b.x, b.z, near])
	# he and the animals go round
	var c := PathProps.ground(PathProps.CAIRN.x, PathProps.CAIRN.y)
	var w := Walker.new()
	w.x = c.x + 0.05
	w.z = c.z
	w.y = c.y
	Obstacles.resolve_scenery(g.player.solids, w)
	ok(Vector2(w.x - c.x, w.z - c.z).length() > 0.25, "he is pushed out of the cairn (%.2f m)" % Vector2(w.x - c.x, w.z - c.z).length())
	var fs: FoxSpace = g.space
	var hit := fs.obstacle(0, c + Vector3(-2.0, 0.3, 0), c + Vector3(2.0, 0.3, 0), 0.2)
	ok(hit != FoxSpace.NONE and Vector2(hit.x - c.x, hit.y - c.z).length() < 0.1, "an animal's line through the cairn is blocked (FoxSpace)")
	var pole := PathProps.SOTDAE[0] as Vector3
	var hit2 := fs.obstacle(0, Vector3(pole.x - 2.0, 30.3, pole.z), Vector3(pole.x + 2.0, 30.3, pole.z), 0.2)
	ok(hit2 != FoxSpace.NONE, "and through a 솟대")
	# the cairn by hand
	var j := {}
	var p: Object = g.player
	p.ground = 0
	p.x = c.x + 0.8
	p.z = c.z + 0.6
	ok(pp.can_stack(p, j), "beside the cairn #use stacks (돌탑)")
	ok(pp.use(p, j) and int(j.cairn) == 1, "one press, one stone (%s)" % j.get("cairn"))
	ok(not pp.can_stack(p, j), "not again while the stone settles")
	for i in 40:
		pp.update(1.0 / 30.0, j)
	var stones := 0
	for t: Node in pp.find_children("path_cairn_stone", "", true, false):
		if t.get_parent().name != t.name:
			stones += 1
	ok(stones == 1, "the stone is on the footing (%d)" % stones)
	ok(is_equal_approx(PathProps.stone_y(0), 0.2) and is_equal_approx(PathProps.stone_y(2) - PathProps.stone_y(1), 0.07 * PathProps.stone_scale(1)) and PathProps.stone_scale(PathProps.CAIRN_MAX - 1) > 0.5, "each stone rests flush on the one below, smaller each time")
	j.cairn = PathProps.CAIRN_MAX
	ok(not pp.can_stack(p, j), "the cap is on at %d stones" % PathProps.CAIRN_MAX)
	j.cairn = 1
	p.x = c.x + 4.0
	ok(not pp.can_stack(p, j) and not pp.use(p, j), "away from the cairn nothing happens")
	# the tour
	var row: Array = []
	for r: Array in TourTable.ROWS:
		if int(r[1]) == 0 and (r[3] as Array).has("돌탑 · 솔재"):
			row = r[3]
	ok(not row.is_empty() and row.find("돌탑 · 솔재") > row.find("숯 · 굽기"), "the tour on 솔재 has 돌탑 · 솔재 after 숯 · 굽기")
	ok("돌탑" in TourExt.PREFIXES, "the tour knows the errand")
	var s: Variant = PathProps.spot({}, 0)
	ok(s is Dictionary and Vector2(float(s.x) - c.x, float(s.z) - c.z).length() < PathProps.REACH - 0.2, "its spot is within reach of the cairn")
	ok(PathProps.spot({}, 3) == null and PathProps.spot({"cairn": PathProps.CAIRN_MAX}, 0) == null, "no spot elsewhere, none once the cap is on")
	print("path_props_check ok" if fails == 0 else "path_props_check FAILED (%d)" % fails)
	quit(1 if fails > 0 else 0)
	return true
