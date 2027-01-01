extends SceneTree
## issue 9 captures (390x844). The same script runs on the lead (the old stand-ins) for "now".
## L: the eight Blender tools in a row on 솔재 beside 문길 (new only: the lead has none of them).
## B: each tool where it is used, the same moment on both sides: 찻자리 (화로, 주전자), the spring (물통,
##    물지게), the 숯가마 (가마, 바구니), the 약초섬 tea bush (바구니, 묘목), matcha whisked at the hall (차솔).
## C: the tour on 솔재 from 찻자리 · 솔재 벼랑 to 숯 · 굽기 (its earlier errands are cut here only).
##   timeout 600 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/tea_tools_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --tune=res://data/tune_house.json --out=<dir> [--part=L|B|W|C]
## (--tune: the house outline/toon values as on the web build; without Tune the toon globals do not exist and the ink shells draw white)
## <dir>: NN-<part>-<what>.png; for C also seq/NNNNNN.jpg (every 3rd frame) and hud.json.

const TOOLS_SCRIPT := "res://systems/tea_tools/tea_tools.gd"
const BENCH := 0.55  # the lineup's plank, above the meadow grass

var g: Node
var out := "/tmp/iss9-cap"
var only := ""
var n := 0
var k := 0
var part := ""
var at := 0
var seq := 0
var rec_from := 0
var log: Array = []
var last := ""
var once := {}
var brew: BrewStage
var cleared: Array[GeometryInstance3D] = []
var row: Node3D


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--part="):
			only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out + "/seq")
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)
	root.get_node("Hud").connect("changed", func(id: String, prop: String, value: Variant) -> void:
		if rec_from > 0:
			log.append([n - rec_from, id, prop, value]))


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%02d-%s-%s.png" % [out, k, part, name])
	print(n, " shot ", part, " ", name, " tour=", g.tour.label)
	k += 1


func _put(ground: int, x: float, z: float, heading: float) -> void:
	var p: Object = g.player
	p.ground = ground
	p.x = x
	p.z = z
	p.y = Terrain.height(ground, x, z)
	p.vx = 0.0
	p.vz = 0.0
	p.heading = heading


func _press(id: String) -> void:
	root.get_node("Hud").press(id)


func _next(name: String) -> void:
	part = name if only == "" else "end"
	at = n
	once.clear()


func _process(_d: float) -> bool:
	n += 1
	if rec_from > 0 and (n - rec_from) % 3 == 0:
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, seq], 0.85)
		seq += 1
	var j: Dictionary = g.journey
	if n == 20:
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3, "phase": "", "hp": 6.0, "leaves": 6, "water": 6, "timber": 6, "bucket": ""}, true)
		j.erase("vistas")
		g.player.stage = 3
		g.player.won = true
		g._course_seen = true
		part = only if only != "" else ("L" if ResourceLoader.exists(TOOLS_SCRIPT) else "B")
		at = n
	if n < 21:
		return false
	var t := n - at
	var f0: Dictionary = Tour.world.places[0].fire
	match part:
		"L":  # the tools on a plank bench above the meadow's grass, a fixed camera, 문길 behind them for scale
			var c := Vector3(float(f0.x) - 3.0, 0, float(f0.z) + 5.0)
			c.y = Terrain.height(0, c.x, c.z) + BENCH
			if t == 1:
				if not ResourceLoader.exists(TOOLS_SCRIPT):
					_next("B")
					return false
				var tt: Script = load(TOOLS_SCRIPT)
				row = Node3D.new()
				g.add_child(row)
				var wood := ShaderMaterial.new()
				wood.shader = MakingStage.PROP_SHADER
				wood.set_shader_parameter("albedo", Color(0.45, 0.33, 0.22))
				for b: Array in [[Vector3(0, -0.025, 0), Vector3(1.3, 0.05, 0.72)], [Vector3(-0.55, -BENCH * 0.5, 0), Vector3(0.08, BENCH, 0.6)], [Vector3(0.55, -BENCH * 0.5, 0), Vector3(0.08, BENCH, 0.6)]]:
					var mi := MeshInstance3D.new()
					var bm := BoxMesh.new()
					bm.size = b[1]
					mi.mesh = bm
					mi.material_override = wood
					mi.position = c + (b[0] as Vector3)
					row.add_child(mi)
				var xs := {"brazier": Vector2(-0.44, -0.12), "basket": Vector2(0.02, -0.14), "bucket": Vector2(0.47, -0.12), "kettle": Vector2(-0.33, 0.2), "whisk": Vector2(0.03, 0.22), "seedling": Vector2(0.36, 0.2)}
				for name: String in xs:
					var y := 0.075 if name == "kettle" else 0.095 if name == "whisk" else 0.0
					var p: Vector2 = xs[name]
					tt.call("make", name, row, c + Vector3(p.x, y, p.y), Vector3(0, -0.5 if name == "kettle" else 0.0, 0))
				tt.call("make", "yoke", row, c + Vector3(0.0, 0.42, -0.36), Vector3(0, 0, 0))
				var kz := c.z - 3.4
				tt.call("make", "kiln", row, Vector3(c.x + 0.4, Terrain.height(0, c.x + 0.4, kz), kz))
				_put(0, c.x - 0.15, c.z - 0.75, 0.0)
			if t == 20:
				g.set_process(false)
			if t > 20:
				var cam: Camera3D = g.cam
				var close := t > 40
				var eye := c + (Vector3(-0.15, 0.45, 1.0) if close else Vector3(0.0, 1.0, 2.9))
				cam.global_position = eye
				cam.look_at(c + (Vector3(-0.3, 0.08, 0.1) if close else Vector3(0.0, 0.3, -0.5)), Vector3.UP)
				root.get_node("Daylight").call("apply", g.view, eye, c, 0)
			if t == 40:
				_shot("lineup")
			if t == 60:
				_shot("lineup-close")
				g.set_process(true)
				row.queue_free()
				_next("B")
		"B":
			var sit := VistaTea.frame("soljae") * VistaTea.SIT
			var src := WaterDraw.source("creek")
			var kiln := CharcoalKiln.frame()
			var bush := MakingStage.ground("bush")
			if t == 1:
				_put(0, sit.x, sit.z, VistaTea.frame("soljae").basis.get_euler().y)
			if t == 20:
				_press("use")
			if t == 20 + 30 * 3:
				_shot("vista-brew")
			if t == 20 + int(30 * 5.0):
				_shot("vista-pour")
			if t == 20 + 30 * 15:
				var s := src * Vector3(0, 0, WaterDraw.STAND)
				_put(0, s.x, s.z, src.basis.get_euler().y + PI)
			if t == 20 + 30 * 15 + 20:
				_press("use")
			if t == 20 + 30 * 15 + 50:
				_shot("spring-draw")
			if t == 20 + 30 * 26:
				j.bucket = ""
				var s := kiln * CharcoalKiln.STAND
				_put(0, s.x, s.z, 0.0)
			if t == 20 + 30 * 26 + 20:
				_press("use")
			if t == 20 + 30 * 26 + 30 * 6:
				_shot("kiln-burn")
			if t == 20 + 30 * 26 + int(30 * 13.0):
				_shot("kiln-basket")
			if t > 20 + 30 * 26 + int(30 * 13.0) and t <= 20 + 30 * 26 + int(30 * 13.0) + 30:  # the dome itself, clear of the crowns over the stand
				g.set_process(false)
				var eye := kiln * Vector3(1.6, 1.7, 3.9)
				var aim := kiln * Vector3(0.0, 0.55, 0.0)
				var cam: Camera3D = g.cam
				cam.global_position = eye
				cam.look_at(aim, Vector3.UP)
				root.get_node("Daylight").call("apply", g.view, eye, aim, 0)
			if t == 20 + 30 * 26 + int(30 * 13.0) + 30:
				_shot("kiln-look")
				g.set_process(true)
			if t == 20 + 30 * 44:
				_put(4, bush.x + 0.3, bush.z - 0.6, PI * 0.8)  # beside the bush, off the view's line
			if t >= 20 + 30 * 44 + 70:  # a fixed view over the bush: the basket beside it, the seedling row beyond
				g.set_process(false)
				var aim := Vector3(32.5, 0.0, -3.0)
				aim.y = Terrain.height(4, aim.x, aim.z) + 0.2
				var eye := Vector3(34.9, 0.0, -0.9)
				eye.y = Terrain.height(4, eye.x, eye.z) + 1.7
				var cam: Camera3D = g.cam
				cam.global_position = eye
				cam.look_at(aim, Vector3.UP)
				root.get_node("Daylight").call("apply", g.view, eye, aim, 4)
			if t == 20 + 30 * 44 + 90:
				_shot("garden")
				g.set_process(true)
				_next("W")
		"W":  # matcha whisked at the hall hearth: the guests' brewing set (BrewStage), driven here
			var f3: Dictionary = Tour.world.places[3].fire
			var fire := Vector3(float(f3.x), float(f3.y), float(f3.z))
			if t == 1:
				_put(3, fire.x + 0.6, fire.z + 1.6, PI)
				brew = BrewStage.new()
				g.add_child(brew)
				brew.setup(fire, g.baked)
				brew.set_ware({})
			if t == 30:
				g.set_process(false)
			if t > 1:
				brew.visible = true
				brew.update({"phase": "whisk", "clock": t / 30.0, "tea": "matcha", "heat": 80}, 1.0 / 30.0, brew.body(), Vector3.RIGHT)
			if t > 30:  # the guests' brewing view (TearoomGuests.camera: brew_eye over the table, props on the line hidden)
				var table := brew.table()
				var eye := table + Vector3(0.9, 1.9, 1.8) * 0.4  # closer in than the guests' view: the whisk in his hand reads
				var aim := table + Vector3(-0.05, 0.05, 0.0)
				var cam: Camera3D = g.cam
				cam.global_position = eye
				cam.look_at(aim, Vector3.UP)
				(g.hero as Node3D).visible = false
				if t == 31:
					for mn: Node in g.find_children("*", "GeometryInstance3D", true, false):  # the bake and what stands beside it (issue 7 decor)
						var mi := mn as GeometryInstance3D
						var bb := (mi.global_transform * mi.get_aabb()).abs()
						if mi.visible and bb.get_center().distance_to(fire) < 5.0 and not brew.is_ancestor_of(mi) and ((bb.size.length() < 1.8 and (bb.intersects_segment(eye, table) or bb.grow(0.9).has_point(eye))) or (bb.get_center().distance_to(table) < 0.5 and (bb.size.y > 0.8 or (bb.size.x > 1.2 and bb.size.y < 0.1)))):  # + TearoomGuests._brew_step: the 1 m piece and the ring on the set's spot
							mi.visible = false
							cleared.append(mi)
				root.get_node("Daylight").call("apply", g.view, cam.global_position, fire, 3)
			if t == 75:
				_shot("whisk")
			if t == 80:
				g.set_process(true)
				(g.hero as Node3D).visible = true
				for mi: GeometryInstance3D in cleared:
					mi.visible = true
				brew.queue_free()
				_next("C")
		"C":
			if t == 1:
				j.erase("vistas")
				j.leaves = 6
				j.water = 6
				j.timber = 6
				j.bucket = ""
				_put(0, float(f0.x) + 3.0, float(f0.z) + 4.0, PI)
				rec_from = n
				var st: Dictionary = root.get_node("Hud").get("state")
				for key: String in st:
					log.append([0, key.get_slice("|", 0), key.substr(key.find("|") + 1), st[key]])
			if t == 20:
				_shot("before")
			if t == 30:
				g._toggle_tour(true)
				g.tour.route = 0
			if t > 30 and not once.has("planned") and not (g.tour.tasks as Array).is_empty():
				once["planned"] = true
				var all: Array = g.tour.tasks
				var from := all.find("찻자리 · 솔재 벼랑")
				if from > 0:
					g.tour.tasks = all.slice(from) as Array[String]
				print(n, " planned ", all.size(), " -> ", g.tour.tasks)
			var busy := "%s %s" % [g.vista.busy(), g.charcoal.busy()]
			var key := "%s %s" % [g.tour.label, busy]
			if key != last:
				print(n, " ", key)
				last = key
				if g.vista.busy() and not once.has("vista"):
					once["vista"] = n
				if g.charcoal.busy() and not once.has("kiln"):
					once["kiln"] = n
				if once.has("kiln") and not g.charcoal.busy() and not once.has("kiln_done"):
					once["kiln_done"] = n
			if once.has("vista") and n == int(once["vista"]) + 30 * 5:
				_shot("tour-vista")
			if once.has("kiln") and n == int(once["kiln"]) + 30 * 6:
				_shot("tour-kiln")
			if once.has("kiln") and n == int(once["kiln"]) + 30 * 13:
				_shot("tour-basket")
			if (once.has("kiln_done") and n == int(once["kiln_done"]) + 30) or t > 30 * 120:
				if t > 30 * 120:
					print("C timeout ", g.tour.label)
				_shot("after")
				part = "end"
		"end":
			if rec_from > 0:
				var fl := FileAccess.open(out + "/hud.json", FileAccess.WRITE)
				fl.store_string(JSON.stringify({"fps": 30, "frames": n - rec_from, "puts": log}))
				fl.close()
			print("tea_tools_capture done, seq ", seq)
			quit(0)
	return false
