extends SceneTree
## issue 11 captures (390x844). V runs on the lead too (no shelter) for "now".
## V: the 평상 and its 처마 from the path, and from the grass in front.
## S: sitting by hand: beside the platform, #use (touch press through the Hud); seated shots; the stick stands him up.
## R: a rain day: walking up in the rain, then sitting under the eave.
## C: the tour on 솔재 from 돌탑 · 솔재 through 쉼 · 솔재 평상 (its earlier errands are cut here only).
##   timeout 600 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/rest_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --tune=res://data/tune_house.json --out=<dir> [--part=V|S|R|C]
## <dir>: NN-<part>-<what>.png; for C also seq/NNNNNN.jpg (every 3rd frame) and hud.json.

var g: Node
var out := "/tmp/iss11-cap"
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


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%02d-%s-%s.png" % [out, k, part, name])
	var r: Variant = g.rest_spots.state() if g.get("rest_spots") != null else {}
	print(n, " shot ", part, " ", name, " tour=", g.tour.label, " rest=", r, " at ", Vector3(g.player.x, g.player.y, g.player.z))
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


## The shelter's frame (the same numbers as RestSpots.AT, so the lead's run looks at the same grass).
func _f() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), Vector3(0.6, Terrain.height(0, 0.6, -6.7), -6.7))


func _rain_day() -> int:
	for d in range(0, 200):
		if TeaSeason.weather(d) == "rain" and TeaSeason.season(d) == "summer":
			return d
	return 0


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
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3, "phase": "", "hp": 6.0, "leaves": 6, "water": 6, "timber": 6, "bucket": "", "vistas": {"soljae": 1}, "cairn": 2}, true)
		g.player.stage = 3
		g.player.won = true
		g._course_seen = true
		part = only if only != "" else "V"
		at = n
	if n < 21:
		return false
	var t := n - at
	var f := _f()
	match part:
		"V":
			if t == 1:
				_put(-2.0, -3.0, 0.0)
				_look(f * Vector3(-3.2, 1.6, 5.2), f * Vector3(0.0, 1.2, 0.0))
			if t == 20:
				_shot("path")
				_look(f * Vector3(1.0, 1.2, 3.4), f * Vector3(-0.3, 0.9, 0.0))
			if t == 40:
				_shot("front")
				_look(f * Vector3(0.6, 1.7, -4.2), f * Vector3(0.0, 0.8, 4.0))
			if t == 60:
				_shot("behind")
				g.set_process(true)
				_next("S")
		"S":
			var s := f * Vector3(-0.25, 0.0, 0.82)
			if t == 1:
				_put(s.x + 0.6, s.z - 0.9, PI)
			if t == 150:
				print(n, " can sit ", g.get("rest_spots").call("can_sit", g.player) if g.get("rest_spots") != null else "")
				_shot("beside")
				root.get_node("Hud").call("press", "use")
			if t == 180:
				_shot("sit-1s")
			if t == 270:
				_shot("sit-4s")
			if t == 360:
				_shot("sit-7s")
			if t == 420:
				_shot("sit-9s")
				root.get_node("GameInput").touch_move = Vector2(1.0, 0.0)  # the stick: sideways, along the front of the platform
			if t == 432:
				_shot("stand")
			if t == 450:
				root.get_node("GameInput").touch_move = Vector2.ZERO
				_shot("walked")
				_next("R")
		"P":  # the seated pose only: side and front, the game held still
			var s3 := f * Vector3(-0.25, 0.0, 0.82)
			if t == 1:
				_put(s3.x, s3.z, PI)
			if t == 60:
				g.rest_spots.use(g.player)
			if t == 100:
				_look(f * Vector3(-2.6, 0.75, 0.2), f * Vector3(-0.25, 0.6, 0.2))
			if t == 104:
				_shot("pose-side")
				_look(f * Vector3(-0.25, 0.9, 2.6), f * Vector3(-0.25, 0.6, 0.2))
			if t == 108:
				_shot("pose-front")
				_look(f * Vector3(-0.25, 2.0, 1.6), f * Vector3(-0.25, 0.45, 0.2))
			if t == 112:
				_shot("pose-top")
				part = "end"
		"R":
			if t == 1:
				GardenState.fill(j)
				(j.garden as Dictionary).day = _rain_day()
				_put(f.origin.x + 2.0, f.origin.z + 3.5, PI)
			if t == 40:
				_shot("rain-walk")
				var s2 := f * Vector3(-0.25, 0.0, 0.82)
				_put(s2.x, s2.z, PI)
				root.get_node("Hud").call("press", "use")
			if t == 130:
				_shot("rain-sit")
			if t == 260:
				_shot("rain-view")
				root.get_node("Hud").call("press", "use")
			if t == 290:
				_shot("rain-stand")
				(j.garden as Dictionary).day = 0
				_next("C")
		"C":
			if t == 1:
				_put(-1.0, 2.0, 0.0)
				rec_from = n
				g._toggle_tour(true)
			if t == 3:
				var all: Array = g.tour.tasks
				var from := all.find("돌탑 · 솔재")
				if from > 0:
					g.tour.tasks = all.slice(from) as Array[String]
				print(n, " planned ", all.size(), " -> ", g.tour.tasks)
			var key := "%s %s" % [g.tour.label, g.rest_spots.state() if g.get("rest_spots") != null else ""]
			var lab := str(g.tour.label)
			if lab != last:
				print(n, " ", key)
				last = lab
			if lab.begins_with("쉼") and (n - at) % 30 == 0:
				print(n, " rest walk ", Vector3(g.player.x, g.player.y, g.player.z), " ", g.rest_spots.state() if g.get("rest_spots") != null else "")
			if lab.begins_with("쉼") and not once.has("rest"):
				once["rest"] = n
			if g.get("rest_spots") != null and g.rest_spots.sitting() and not once.has("sat"):
				once["sat"] = n
			if once.has("sat") and n == int(once["sat"]) + 45:
				_shot("tour-sit")
			if once.has("sat") and n == int(once["sat"]) + 190:
				_shot("tour-view")
			if not once.has("end") and (lab.begins_with("밤") or (once.has("sat") and not g.rest_spots.sitting() and n > int(once["sat"]) + 60)):
				once["end"] = n
			if (once.has("end") and n == int(once["end"]) + 40) or t > 30 * 120:
				if t > 30 * 120:
					print("C timeout ", lab)
				_shot("after")
				part = "end"
		"end":
			if rec_from > 0:
				var fl := FileAccess.open(out + "/hud.json", FileAccess.WRITE)
				fl.store_string(JSON.stringify({"fps": 30, "frames": n - rec_from, "puts": log}))
				fl.close()
			print("rest_capture done, seq ", seq)
			quit(0)
	return false
