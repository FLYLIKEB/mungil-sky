extends SceneTree
## issue 12 (전쟁의 흔적): the broken spears, the left coat and the burnt ferry-keeper's house load inked and lit on 솔재,
## clear of the stops, the flight pad and the strait where the broken 백합교 would go (운룡's side places it); he and the
## animals go round them; #use by the spears shows the 묵념 picture and bows his head, it lifts by itself or at once on
## a press / the stick / Space; the house follows the rebuild stage; the tour bows once a lap and goes on.
##   godot --headless --path . --fixed-fps 60 --script res://tools/war_check.gd -- --mode=play [--grass=1]
## Prints ok/FAIL lines and "war_check ok", exits 1 on any failure.

const GLBS := ["res://assets/war/war_spears.glb", "res://assets/war/war_armour.glb", "res://assets/war/war_house.glb"]
const PAD := Vector3(-20.6, 0.0, -15.5)  # the lily flight pad on 솔재's north-west tip (radius about 2.2)
const BRIDGE := Vector3(-23.5, 0.0, -18.0)  # REPORT proposal A: 솔재's end of the narrowest strait, left free

var fails := 0
var g: Node
var n := 0
var step := 0
var mark := 0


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


func _hud() -> Dictionary:
	var s: Variant = root.get_node("Hud").get("state")
	return s if s is Dictionary else {}


func _bare_boxes() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var mats: Array = (g.baked.get("_by_uniform") as Dictionary).get(&"grass_bare_boxes", [])
	if mats.is_empty():
		return out
	for v: Vector4 in (mats[0] as ShaderMaterial).get_shader_parameter(&"grass_bare_boxes"):
		if v.z > v.x:
			out.append(Rect2(v.x, v.y, v.z - v.x, v.w - v.y))
	return out


func _has_box(r: Rect2) -> bool:
	for b: Rect2 in _bare_boxes():
		if b.is_equal_approx(r):
			return true
	return false


func _set_build(j: Dictionary, build: int, finished: bool) -> void:
	j.build = build
	j.finished = finished
	g.war.update(0.0, g.player, j, false, Vector2.ZERO)


func _process(_dt: float) -> bool:
	n += 1
	if n < 12:
		return false
	var war: WarTraces = g.war
	var p: Object = g.player
	var j: Dictionary = g.journey
	var rig: HeroRig = g.rig
	match step:
		0:
			ok(war != null, "WarTraces is attached to 솔재")
			var roots := [war._spears, war._armour, war._house]
			for i: int in 3:
				ok(ResourceLoader.exists(GLBS[i]), "%s is in the game" % GLBS[i].get_file())
				var parts := 0
				var bare := []
				var inked := 0
				var lit := 0
				for mi: Node in (roots[i] as Node3D).find_children("*", "MeshInstance3D", true, false):
					if mi.name == &"toon hull":
						continue
					parts += 1
					var h := mi.get_node_or_null("toon hull") as MeshInstance3D
					if h and h.material_override is ShaderMaterial and (h.material_override as ShaderMaterial).shader.code.contains("toon_ink"):
						inked += 1
					else:
						bare.append(str(mi.name))
					var pm := (mi as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
					if pm and pm.shader == MakingStage.PROP_SHADER:
						lit += 1
				ok(parts >= 3 and inked == parts and lit == parts, "%s: %d parts, all inked and lit like the world (%d inked, %d lit; no ink on %s)" % [GLBS[i].get_file().get_basename(), parts, inked, lit, bare])
			# where they stand: on the island, clear of the stops, the pad and the bridge site
			var stops := {"fire": Vector3(2, 0, 1.6), "spring": Vector3(2, 0, -2.6), "den": Vector3(-4.4, 0, -1), "kiln": CharcoalKiln.frame() * CharcoalKiln.STAND,
				"vista": VistaTea.frame("soljae").origin, "post": NightPlay.fire(0) + Vector3(1.25, 0, 1.25), "cairn": PathProps.ground(PathProps.CAIRN.x, PathProps.CAIRN.y),
				"평상": RestSpots.seat(), "pad": PAD}
			for s: Vector3 in PathProps.SOTDAE:
				stops["솟대"] = Vector3(s.x, 0, s.z)
			var traces := {"spears": WarTraces.SPEARS, "armour": WarTraces.ARMOUR, "house": WarTraces.HOUSE}
			for k: String in traces:
				var at: Vector3 = traces[k]
				var edge := Terrain.gap(0, at.x, at.z)
				var worst := 99.0
				var by := ""
				for s: String in stops:
					var sp: Vector3 = stops[s]
					var d := Vector2(at.x - sp.x, at.z - sp.z).length()
					if d < worst:
						worst = d
						by = s
				var need := 4.5 if k == "house" else 3.0
				ok(edge < -1.0 and worst > need, "the %s: %.1f m in from the rim, %.1f m from the nearest stop (%s)" % [k, -edge, worst, by])
				ok(Vector2(at.x - BRIDGE.x, at.z - BRIDGE.z).length() > 3.0, "the %s leaves the strait's bridge site free (%.1f m)" % [k, Vector2(at.x - BRIDGE.x, at.z - BRIDGE.z).length()])
			var st := WarTraces.stand_point()
			ok(Terrain.gap(0, st.x, st.z) < -1.5, "his 묵념 point is on the grass, %.1f m in from the rim" % -Terrain.gap(0, st.x, st.z))
			# he goes round them, through the game's own Obstacles
			var w := Walker.new()
			var stuck := []
			for b: Dictionary in WarTraces.solids():
				w.x = float(b.x) + 0.03
				w.z = float(b.z)
				w.y = float(b.bottom) + 0.3
				g.obstacles.boundaries(w)
				if Vector2(w.x - float(b.x), w.z - float(b.z)).length() < 0.1:
					stuck.append(Vector2(b.x, b.z))
			ok(stuck.is_empty(), "he is pushed out of the hearth, the posts, the coat's boulder and the spear (%d solids, stuck in %s)" % [WarTraces.solids().size(), stuck])
			var hf := WarTraces.frame(WarTraces.HOUSE)
			var fs: FoxSpace = g.space
			ok(fs.obstacle(0, hf * Vector3(-3.0, 0.3, -1.1), hf * Vector3(3.0, 0.3, -1.1), 0.2) != FoxSpace.NONE, "an animal's line through the house's back posts is blocked (FoxSpace)")
			# the meadow
			if g.grass == null:
				print("skip the bare grass: no meadow in this run (add --grass=1)")
			else:
				var sb := WarTraces.world_box(WarTraces.SPEARS, WarTraces.SPEARS_BARE)
				ok(_has_box(sb) and sb.has_point(Vector2(st.x, st.z)), "no grass over the spears' stones and his point (%s)" % sb)
				ok(_has_box(RestSpots.bare_box()), "the 평상's bare box (issue 11) is still there beside them")
			# the house follows the rebuild stages
			var keep := [j.get("build", 0), j.get("finished", false)]
			var want := {0: ["burnt", "house_flowers"], 1: ["pile", "frame"], 2: ["pile", "frame", "roof"], 3: ["pile", "frame", "roof", "lamp"], 4: ["pile", "frame", "roof", "lamp"]}
			for s: int in 5:
				_set_build(j, mini(s, 3), s == 4)
				var shown := []
				for part: String in WarTraces.STAGE_PARTS:
					var nd := war._house.find_child(part, true, false) as Node3D
					if nd and nd.visible:
						shown.append(part)
				ok(war.stage == s and shown == want[s] and war._light.visible == (s >= 3), "stage %d: %s%s" % [s, shown, ", the lantern lit" if s >= 3 else ""])
				if g.grass != null:
					ok(_has_box(WarTraces.world_box(WarTraces.HOUSE, WarTraces.HOUSE_BARE)) == (s >= 1), "  the floor's grass %s" % ("cleared" if s >= 1 else "grown through (stage 0)"))
			_set_build(j, int(keep[0]), bool(keep[1]))
			var paper := (war._house.find_child("lamp", true, false) as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
			ok(paper != null and (paper.get_shader_parameter(&"emissive") as Vector3).length() > 0.5, "the lantern's paper glows (the prop shader's emissive)")
			# #use by the spears
			p.ground = 0
			p.x = st.x + 0.3
			p.z = st.z
			p.y = st.y
			ok(war.can_mourn(p), "by the spears #use can bow")
			g._sea_hud()
			var hud := _hud()
			ok(hud.get("use|hidden") == false and str(hud.get("use|attr:data-short", "")) == "묵념" and str(hud.get("use|attr:data-slot", "")) in ["action", "side"], "touch: #use shows the chrysanthemum (묵념, slot %s)" % hud.get("use|attr:data-slot"))
			g._on_pressed("use")
			ok(war.mourning() and not war.busy() and not g._held(), "a press on #use bows him (his own bow does not hold the game)")
			mark = n
			step = 1
		1:
			if n - mark < 90:
				return false
			var st := WarTraces.stand_point()
			ok(Vector2(p.x - st.x, p.z - st.z).length() < 0.01 and absf(p.heading - WarTraces.SPEARS.y) < 0.01, "he stands behind the spears, facing them and the strait")
			ok(rig.head.rotation.x > 0.35 and rig.torso.rotation.x > 0.1, "head bowed (%.2f), back a little forward (%.2f)" % [rig.head.rotation.x, rig.torso.rotation.x])
			var cam: Camera3D = g.cam
			var head := rig.head.global_position
			var d := cam.global_position.distance_to(head)
			ok(d > 2.5 and d < 7.0 and (-cam.global_transform.basis.z).dot((head - cam.global_position).normalized()) > 0.9, "the camera looks at him from %.1f m" % d)
			g._sea_hud()
			ok(_hud().get("use|hidden") == false and str(_hud().get("use|attr:data-short", "")) == "묵념", "while bowed the button stays (a press lifts his head)")
			root.get_node("GameInput").touch_move = Vector2(1, 0)
			mark = n
			step = 2
		2:
			if n - mark < 3:
				return false
			root.get_node("GameInput").touch_move = Vector2.ZERO
			ok(not war.mourning(), "the stick lifts his head at once")
			war.use(p)
			g._jump()
			ok(not war.mourning() and p.ground >= 0, "Space / #jump lifts it (no jump)")
			war.use(p)
			g._on_pressed("use")
			ok(not war.mourning(), "#use again lifts it")
			war.use(p)
			mark = n
			step = 3
		3:
			if n - mark < int(WarTraces.MOURN * 60.0) + 20:
				return false
			ok(not war.mourning(), "left alone he lifts his head after %.1f s" % WarTraces.MOURN)
			# the tour
			var row: Array = []
			for r: Array in TourTable.ROWS:
				if int(r[0]) == 9:
					row = r[3]
			ok(row.find("묵념 · 솔재 나루터") == row.find("쉼 · 솔재 평상") + 1, "the tour's 솔재 row bows after the 평상 (%s)" % [row])
			ok(TourExt.PREFIXES.has("묵념"), "TourExt knows the 묵념 errand")
			var sp: Dictionary = WarTraces.spot(0)
			var st := WarTraces.stand_point()
			ok(Vector2(sp.x - st.x, sp.z - st.z).length() < 0.01 and WarTraces.spot(1) == null, "the tour goes to his point behind the spears, only on 솔재")
			p.x = st.x
			p.z = st.z
			p.y = st.y
			p.ground = 0
			g.tour.running = true
			g.tour.label = "묵념 · 솔재 나루터"
			g._use()
			ok(war.mourning() and war.busy() and g._held(), "the tour's press bows him and the tour waits (%s)" % war.state())
			mark = n
			step = 4
		4:
			if n - mark < int(WarTraces.MOURN * 60.0) + 20:
				return false
			ok(not war.mourning() and not g._held(), "after %.1f s he lifts his head and the tour goes on" % WarTraces.MOURN)
			g.tour.running = false
			print("war_check ok" if fails == 0 else "war_check FAILED %d" % fails)
			quit(1 if fails else 0)
			step = 5
	return false
