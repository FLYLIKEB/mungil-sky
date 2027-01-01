extends SceneTree
## issue 12 captures (390x844). V runs on the lead too (nothing there yet) for "now": the frames are plain numbers here.
## V: the spears by the old bridgehead (the strait and 이슬터 beyond), the coat on its boulder, the strait itself (where the
##    bridge could be: a proposal only), the trail from the pad into the village, the ferry-keeper's house at stages 0..3.
## S: 묵념 by hand: beside the spears, #use (through the Hud); shots while his head is bowed; he lifts it by himself.
## C: the tour on 솔재 from 쉼 · 솔재 평상 through 묵념 · 솔재 나루터 (the earlier errands cut here only).
##   timeout 600 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/war_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --tune=res://data/tune_house.json --out=<dir> [--part=V|S|C]
## <dir>: NN-<part>-<what>.png; for C also seq/NNNNNN.jpg (every 3rd frame) and hud.json.

var g: Node
var out := "/tmp/iss12-cap"
var only := ""
var part := ""
var n := 0
var at := 0
var k := 0
var seq := 0
var rec_from := 0
var log: Array = []
var once := {}
var last := ""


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


func _war() -> Variant:
	return g.get("war")


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%02d-%s-%s.png" % [out, k, part, name])
	var w: Variant = _war()
	print(n, " shot ", part, " ", name, " tour=", g.tour.label, " war=", w.state() if w != null else {}, " at ", Vector3(g.player.x, g.player.y, g.player.z))
	k += 1


func _put(x: float, z: float, heading: float) -> void:
	var p: Object = g.player
	p.ground = 0
	p.x = x
	p.z = z
	p.y = Terrain.height(0, x, z)
	p.vx = 0.0
	p.vz = 0.0
	p.heading = heading


func _look(eye: Vector3, aim: Vector3) -> void:
	g.set_process(false)
	var cam: Camera3D = g.cam
	cam.global_position = eye
	cam.look_at(aim, Vector3.UP)
	root.get_node("Daylight").call("apply", g.view, eye, aim, 0)


## The same numbers as WarTraces (SPEARS, ARMOUR, HOUSE), so the lead's run looks at the same grass.
func _f(x: float, turn: float, z: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn), Vector3(x, Terrain.height(0, x, z), z))


func _spears() -> Transform3D:
	return _f(-23.44, -2.443, -17.1)


func _armour() -> Transform3D:
	return _f(-22.9, PI / 2.0, -12.5)


func _house() -> Transform3D:
	return _f(-20.0, 0.0, -9.6)


func _stage(j: Dictionary, s: int) -> void:
	j["build"] = mini(s, 3)
	j["finished"] = s >= 4
	var w: Variant = _war()
	if w != null:
		w.update(0.0, g.player, j, false, Vector2.ZERO)  # the game is held still for the shot: read the stage now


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
		j.merge({"build": 0, "style": "open", "finished": false, "introduced": true, "sharedTea": true, "promise": 3, "phase": "", "hp": 6.0, "leaves": 6, "water": 6, "timber": 6, "bucket": "", "vistas": {"soljae": 1}, "cairn": 2}, true)
		g.player.stage = 3
		g.player.won = true
		g._course_seen = true
		part = only if only != "" else "V"
		at = n
	if n < 21:
		return false
	var t := n - at
	var sp := _spears()
	var ar := _armour()
	var ho := _house()
	match part:
		"V":
			if t == 1:
				_put(-14.0, -4.0, 0.0)
				_look(sp * Vector3(1.6, 1.3, -2.2), sp * Vector3(0.0, 0.45, 0.3))
			if t == 20:
				_shot("spears")
				_look(sp * Vector3(0.9, 1.9, -4.0), sp * Vector3(0.0, 0.0, 6.0))
			if t == 40:
				_shot("strait")
				_look(ar * Vector3(0.9, 1.2, 2.2), ar * Vector3(0.1, 0.5, 0.0))
			if t == 60:
				_shot("armour")
				_look(Vector3(-24.5, ho.origin.y + 5.5, -20.0), Vector3(-21.0, ho.origin.y, -9.0))  # from over the strait by the pad: spears, coat, house
			if t == 80:
				_shot("trail")
				_stage(j, 0)
				_look(ho * Vector3(-4.2, 3.0, 7.6), ho * Vector3(0.2, 1.0, 0.0))
			if t == 100:
				_shot("house-0")
				_stage(j, 1)
			if t == 120:
				_shot("house-1")
				_stage(j, 2)
			if t == 140:
				_shot("house-2")
				_stage(j, 3)
			if t == 160:
				_shot("house-3")
				_stage(j, 0)
				g.set_process(true)
				_next("S")
		"S":
			var s := sp * Vector3(0.0, 0.0, -0.95)
			if t == 1:
				_put(s.x + 0.3, s.z, 2.53)
				rec_from = n  # hud-S.json: the 묵념 button for the touch replay (tools/use-check.cjs)
			if t == 120:
				var w: Variant = _war()
				print(n, " can mourn ", w.call("can_mourn", g.player) if w != null else "")
				_shot("beside")
				root.get_node("Hud").call("press", "use")
			if t == 150:
				_shot("bow-1s")
			if t == 225:
				_shot("bow-3s")
			if t == 300:
				_shot("bow-6s")  # 4.5 s: he has lifted his head by himself
				var fs := FileAccess.open(out + "/hud-S.json", FileAccess.WRITE)
				fs.store_string(JSON.stringify({"fps": 30, "frames": n - rec_from, "puts": log}))
				fs.close()
				log.clear()
				rec_from = 0
				_next("C")
		"C":
			if t == 1:
				_put(-1.0, 2.0, 0.0)
				rec_from = n
				g._toggle_tour(true)
			if t == 3:
				var all: Array = g.tour.tasks
				var from := all.find("쉼 · 솔재 평상")
				if from > 0:
					g.tour.tasks = all.slice(from) as Array[String]
				print(n, " planned ", all.size(), " -> ", g.tour.tasks)
			var w2: Variant = _war()
			var lab := str(g.tour.label)
			if lab != last:
				print(n, " ", lab, " ", w2.state() if w2 != null else "")
				last = lab
			if lab.begins_with("묵념") and (n - at) % 30 == 0:
				print(n, " mourn walk ", Vector3(g.player.x, g.player.y, g.player.z), " ", w2.state() if w2 != null else "")
			if w2 != null and w2.mourning() and not once.has("bow"):
				once["bow"] = n
			if once.has("bow") and n == int(once["bow"]) + 60:
				_shot("tour-bow")
			if not once.has("end") and (lab.begins_with("밤") or (once.has("bow") and not w2.mourning() and n > int(once["bow"]) + 30)):
				once["end"] = n
			if (once.has("end") and n == int(once["end"]) + 40) or t > 30 * 150:
				if t > 30 * 150:
					print("C timeout ", lab)
				_shot("after")
				part = "end"
		"end":
			if rec_from > 0:
				var fl := FileAccess.open(out + "/hud.json", FileAccess.WRITE)
				fl.store_string(JSON.stringify({"fps": 30, "frames": n - rec_from, "puts": log}))
				fl.close()
			print("war_capture done, seq ", seq)
			quit(0)
	return false
