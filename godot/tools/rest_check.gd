extends SceneTree
## issue 11 (쉬는 자리): the 평상 under its 처마 loads, carries the common ink line and stands on 솔재 clear of the stops;
## he and the animals go round it (through the game's own Obstacles path); #use sits him cross-legged on the cushion
## without the body going into the planks; any press or the stick stands him at once; under the eave the rain stops;
## the tour sits there once a lap and goes on.
##   godot --headless --path . --fixed-fps 60 --script res://tools/rest_check.gd -- --mode=play
## Prints ok/FAIL lines and "rest_check ok", exits 1 on any failure.

var fails := 0
var g: Node
var n := 0
var step := 0
var mark := 0
var seen := {}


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


## The platform's top and box in the world (RestSpots.BOXES[0]).
func _plank() -> Dictionary:
	var f := RestSpots.frame()
	var b: Array = RestSpots.BOXES[0]
	return {"f": f, "top": f.origin.y + float(b[4]), "c": Vector3(b[0], 0, b[1]), "w": float(b[2]), "d": float(b[3])}


func _inside_plank(p: Vector3, margin := 0.0) -> bool:
	var k := _plank()
	var l: Vector3 = (k.f as Transform3D).affine_inverse() * p
	return absf(l.x - k.c.x) < k.w - margin and absf(l.z - k.c.z) < k.d - margin


func _process(dt: float) -> bool:
	n += 1
	if n < 12:
		return false
	var rest: RestSpots = g.rest_spots
	var p: Object = g.player
	var j: Dictionary = g.journey
	var rig: HeroRig = g.rig
	match step:
		0:
			ok(ResourceLoader.exists(RestSpots.GLB), "rest_shelter.glb is in the game")
			ok(rest != null, "RestSpots is attached to 솔재")
			var sh := rest.get_node("rest_shelter") as Node3D
			var parts := 0
			var inked := 0
			var lit := 0
			var names := []
			for mi: Node in sh.find_children("*", "MeshInstance3D", true, false):
				if mi.name == &"toon hull":
					continue
				parts += 1
				names.append(str(mi.name))
				var h := mi.get_node_or_null("toon hull") as MeshInstance3D
				if h and h.material_override is ShaderMaterial and (h.material_override as ShaderMaterial).shader.code.contains("toon_ink"):
					inked += 1
				var pm := (mi as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
				if pm and pm.shader == MakingStage.PROP_SHADER:
					lit += 1
			ok(parts >= 5 and inked == parts and lit == parts, "the shelter: %d parts %s, all inked and lit like the world" % [parts, names])
			var bb := AABB()
			for mi: Node in sh.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				bb = bb.merge(sh.global_transform.affine_inverse() * m.global_transform * m.get_aabb()) if bb.size != Vector3.ZERO else sh.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
			ok(bb.position.y > -0.05 and bb.end.y < 3.6 and absf(bb.size.x - 4.0) < 0.5 and absf(bb.size.z - 3.3) < 0.5, "it stands on the ground, 2.3 m eaves, the roof about 4 x 3.3 m (%s)" % bb)
			# clear of the tour's stops on 솔재 and of issue 10's pieces
			var stops := {"fire": Vector3(2, 0, 1.6), "spring": Vector3(2, 0, -2.6), "den": Vector3(-4.4, 0, -1), "kiln": CharcoalKiln.frame() * CharcoalKiln.STAND,
				"vista": VistaTea.frame("soljae").origin, "post": NightPlay.fire(0) + Vector3(1.25, 0, 1.25), "cairn": PathProps.ground(PathProps.CAIRN.x, PathProps.CAIRN.y)}
			for s: Vector3 in PathProps.SOTDAE:
				stops["솟대"] = Vector3(s.x, 0, s.z)
			var f := RestSpots.frame()
			var worst := 99.0
			var at := ""
			for cx: float in [-1.9, 1.9]:
				for cz: float in [-1.55, 1.55]:
					var corner := f * Vector3(cx, 0, cz)
					for k: String in stops:
						var sp: Vector3 = stops[k]
						var d := Vector2(corner.x - sp.x, corner.z - sp.z).length()
						if d < worst:
							worst = d
							at = k
			ok(worst > 2.0, "the roof's corners are 2 m or more from every 솔재 stop (nearest %s %.1f m)" % [at, worst])
			var clear := true
			for bm: Vector3 in PathProps.BAMBOO:
				var l := f.affine_inverse() * PathProps.ground(bm.x, bm.z)
				if absf(l.x) < 1.9 + 0.5 and absf(l.z) < 1.55 + 0.5:
					clear = false
			ok(clear, "the bamboo stands clear of the eaves")
			var edge := Terrain.gap(0, RestSpots.seat().x, RestSpots.seat().z)
			ok(edge < -1.0, "his seat is on the island, %.1f m in from the rim" % -edge)
			# the meadow leaves the 평상 and the grass before him bare (GrassField's grass_bare_box, set on the baked scene)
			var mats: Array = (g.baked.get("_by_uniform") as Dictionary).get(&"grass_bare_boxes", [])
			var box := Rect2()
			for v: Vector4 in ((mats[0] as ShaderMaterial).get_shader_parameter(&"grass_bare_boxes") if not mats.is_empty() else PackedVector4Array()):
				if Rect2(v.x, v.y, v.z - v.x, v.w - v.y).has_point(Vector2(RestSpots.seat().x, RestSpots.seat().z)):
					box = Rect2(v.x, v.y, v.z - v.x, v.w - v.y)
			var f0 := RestSpots.frame()
			var inside := box.has_point(Vector2(RestSpots.seat().x, RestSpots.seat().z))
			for c: Vector3 in [Vector3(-0.95, 0, -0.75), Vector3(0.95, 0, -0.75), Vector3(-0.95, 0, 0.55), Vector3(0.95, 0, 0.55), Vector3(0, 0, 1.55)]:
				var w := f0 * c
				inside = inside and box.has_point(Vector2(w.x, w.z))
			if g.grass == null:
				print("skip the bare grass: no meadow in this run (add --grass=1)")
			else:
				ok(not mats.is_empty() and inside, "no grass on the 평상 or before him: %d grass materials carry the bare box %s, over the planks, his seat and the front eave" % [mats.size(), box])
			# he goes round it: through the game's own Obstacles (boundaries), not just the box maths
			var k2 := _plank()
			var w := Walker.new()
			var mid: Vector3 = (k2.f as Transform3D) * Vector3(0.1, 0, 0.0)
			w.x = mid.x
			w.z = mid.z
			w.y = mid.y
			g.obstacles.boundaries(w)
			ok(not _inside_plank(Vector3(w.x, w.y, w.z), -0.2), "he is pushed out of the platform by the game's boundaries (to %.2f, %.2f)" % [w.x, w.z])
			var post := f * Vector3(1.35, 0, 1.0)
			w.x = post.x + 0.05
			w.z = post.z
			g.obstacles.boundaries(w)
			ok(Vector2(w.x - post.x, w.z - post.z).length() > 0.25, "and out of a post")
			var kiln := CharcoalKiln.frame().origin
			w.x = kiln.x + 0.1
			w.z = kiln.z
			g.obstacles.boundaries(w)
			ok(Vector2(w.x - kiln.x, w.z - kiln.z).length() > 0.5, "the kiln (issue 4) and issue 10's pieces now push him out too, away from the house (%.2f m)" % Vector2(w.x - kiln.x, w.z - kiln.z).length())
			var fs: FoxSpace = g.space
			var hit := fs.obstacle(0, mid + Vector3(-3.0, 0.3, 0), mid + Vector3(3.0, 0.3, 0), 0.2)
			ok(hit != FoxSpace.NONE, "an animal's line across the platform is blocked (FoxSpace)")
			# sitting by hand
			var s2 := RestSpots.seat()
			p.ground = 0
			p.x = s2.x + 0.5
			p.z = s2.z + 0.3
			p.y = s2.y
			ok(rest.can_sit(p), "beside the platform #use can sit him")
			g._sea_hud()
			var hud: Dictionary = root.get_node("Hud").get("state") if root.get_node("Hud").get("state") is Dictionary else {}
			ok(hud.get("use|hidden") == false and str(hud.get("use|attr:data-short", "")) == "쉬기" and str(hud.get("use|attr:data-slot", "")) in ["action", "side"], "touch: #use shows the shelter picture (쉬기, slot %s)" % hud.get("use|attr:data-slot"))
			g._on_pressed("use")
			ok(rest.sitting() and not rest.busy(), "a press on #use sits him (his own sit does not hold the game)")
			g._sea_hud()
			ok(hud.get("use|hidden") == false and str(hud.get("use|attr:data-short", "")) == "일어서기" and str(hud.get("use|attr:data-slot", "")) in ["action", "side"] and hud.get("hud|hidden", false) == false,
					"seated: the same button reads 일어서기, in a drawn slot (%s), the HUD shown" % hud.get("use|attr:data-slot"))
			mark = n
			step = 1
		1:
			if n - mark < 90:  # 1.5 s at 60 fps
				if n - mark == 30:
					seen["head0"] = rig.head.rotation
				return false
			var s3 := RestSpots.seat()
			ok(Vector2(p.x - s3.x, p.z - s3.z).length() < 0.01 and absf(p.heading - RestSpots.AT.y) < 0.01, "his point is on the grass in front, looking out over the rim")
			var k := _plank()
			var hips := rig.pivot.global_position
			ok(hips.y > float(k.top) + 0.04 and _inside_plank(hips, 0.15), "his hips are on the cushion, above the planks (%.2f over, on the platform)" % (hips.y - float(k.top)))
			var low := 99.0
			for l: Dictionary in rig.limbs:
				for nd: Node3D in [l.leg, l.knee]:
					low = minf(low, nd.global_position.y)
				for mi: Node in (l.knee as Node3D).find_children("*", "MeshInstance3D", true, false):
					var m := mi as MeshInstance3D
					if m.name != &"toon hull" and m.mesh:
						for v: Vector3 in m.mesh.get_faces():  # the real vertices (a turned AABB would overstate the reach)
							low = minf(low, (m.global_transform * v).y)
			ok(low > float(k.top) - 0.03, "legs, knees and feet stay on top of the planks (lowest %.3f m above)" % (low - float(k.top)))
			var knees_on := true
			for l: Dictionary in rig.limbs:
				if not _inside_plank((l.knee as Node3D).global_position, 0.02):
					knees_on = false
			ok(knees_on, "both knees over the platform, not over its edge")
			ok(not (rig.head.rotation as Vector3).is_equal_approx(seen.get("head0", Vector3.ZERO)), "alive: his head moves while he sits")
			var fox := rest.fox_seat()
			ok(not _inside_plank(Vector3(float(fox.x), 30.0, float(fox.z)), -0.3), "the fox's place is on the grass beside the platform")
			# the camera under the eave or outside the roof, and nothing between it and him
			var cam: Camera3D = g.cam
			var e := cam.global_position
			var l2 := RestSpots.frame().affine_inverse() * e
			var under := absf(l2.x) < 1.9 and absf(l2.z) < 1.55
			ok(not under or l2.y < RestSpots.EAVE_Y - 0.2, "the seated camera is under the eave or outside the roof (%.2f, %.2f, %.2f)" % [l2.x, l2.y, l2.z])
			var head := rig.head.global_position
			var blocked := false
			for b: Dictionary in RestSpots.solids():
				if float(b.w) < 0.2:  # the posts
					var pp := Vector2(b.x, b.z)
					if Geometry2D.get_closest_point_to_segment(pp, Vector2(e.x, e.z), Vector2(head.x, head.z)).distance_to(pp) < 0.12:
						blocked = true
			ok(not blocked, "no post between the camera and his head")
			# the stick stands him up at once
			root.get_node("GameInput").touch_move = Vector2(1, 0)
			mark = n
			step = 2
		2:
			if n - mark < 3:
				return false
			root.get_node("GameInput").touch_move = Vector2.ZERO
			ok(not rest.sitting(), "the stick stands him up at once")
			mark = n
			step = 3
		3:
			if n - mark < 30:
				return false
			var hips2: float = rig.pivot.global_position.y - float(p.y)
			ok(hips2 > 0.6, "standing again: his hips back at standing height (%.2f)" % hips2)
			var s4 := RestSpots.seat()
			p.x = s4.x
			p.z = s4.z
			rest.use(p)
			g._jump()
			ok(not rest.sitting() and p.ground >= 0, "Space / #jump stands him up (no jump off the cushion)")
			rest.use(p)
			g._on_pressed("use")
			ok(not rest.sitting(), "#use again stands him up")
			# rain under the eave
			GardenState.fill(j)
			var rainy := -1
			for d in range(0, 200):
				if TeaSeason.weather(d) == "rain":
					rainy = d
					break
			(j.garden as Dictionary).day = rainy
			rest.use(p)
			mark = n
			step = 4
		4:
			if n - mark < 20:
				return false
			var ws: Dictionary = g.weather_view.state()
			ok(str(ws.weather) == "rain" and not bool(ws.rain) and RestSpots.under_roof(p), "a rain day: under the 처마 the rain does not fall on him")
			var drops := 0
			for c: Node in rest.find_children("*", "CPUParticles3D", true, false):
				if (c as CPUParticles3D).visible:
					drops += 1
			ok(drops == 6, "it falls round the roof and drips off the eaves; behind him (where the seated camera stands) the sheet and the drips are off (%d)" % drops)
			rest.stand()
			var out_at := RestSpots.frame() * Vector3(0.0, 0.0, -4.0)  # inland, past the back eave
			p.x = out_at.x
			p.z = out_at.z
			p.ground = 0
			mark = n
			step = 5
		5:
			if n - mark < 10:
				return false
			var ws2: Dictionary = g.weather_view.state()
			ok(bool(ws2.rain) and not RestSpots.under_roof(p), "out from under it, the rain falls on him again")
			(j.garden as Dictionary).day = 0
			# the tour
			var row: Array = []
			for r: Array in TourTable.ROWS:
				if int(r[0]) == 9:
					row = r[3]
			ok(row.find("쉼 · 솔재 평상") == row.find("돌탑 · 솔재") + 1, "the tour's 솔재 row rests after 돌탑 (%s)" % [row])
			ok(TourExt.PREFIXES.has("쉼"), "TourExt knows the 쉼 errand")
			var f := RestSpots.frame()
			var behind := f * Vector3(0.3, 0, -3.0)
			p.x = behind.x
			p.z = behind.z
			var sp: Dictionary = RestSpots.spot(0, p)
			var corner := f.affine_inverse() * Vector3(sp.x, 0, sp.z)
			ok(absf(corner.x) > 2.0 and corner.z > 1.6, "from inland the tour is sent round a corner past the eaves first (%.1f, %.1f)" % [corner.x, corner.z])
			var front := f * Vector3(1.0, 0, 1.6)
			p.x = front.x
			p.z = front.z
			var sp2: Dictionary = RestSpots.spot(0, p)
			ok(Vector2(sp2.x - RestSpots.seat().x, sp2.z - RestSpots.seat().z).length() < 0.01, "round the front, the seat")
			ok(RestSpots.spot(1, p) == null, "no 쉼 on another island")
			p.x = RestSpots.seat().x
			p.z = RestSpots.seat().z
			p.y = RestSpots.seat().y
			p.ground = 0
			g.tour.running = true
			g.tour.label = "쉼 · 솔재 평상"
			print("     before the press: near ", RestSpots.near(p), " can ", rest.can_sit(p), " sitting ", rest.sitting(), " at ", Vector3(p.x, p.y, p.z))
			g._use()
			ok(rest.sitting() and rest.busy() and g._held(), "the tour's press sits him and the tour waits (%s)" % rest.state())
			mark = n
			step = 6
		6:
			if n - mark < int(RestSpots.TOUR_REST * 60.0) + 20:
				return false
			ok(not rest.sitting() and not g._held(), "after %.0f s he stands and the tour goes on" % RestSpots.TOUR_REST)
			g.tour.running = false
			print("rest_check ok" if fails == 0 else "rest_check FAILED %d" % fails)
			quit(1 if fails else 0)
			step = 7
	return false
