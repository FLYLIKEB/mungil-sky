extends SceneTree
## issue 10 captures (390x844). The same script runs on the lead (no issue 10) for "now".
## V: fixed views of each place (징검다리, 솟대, 대숲, 물레방아 · 나룻배, 풍경, the 찻자리 cairn).
## S: 돌탑 by hand: beside the cairn, #use three times (touch press through the Hud).
## C: the tour on 솔재 from 숯 · 굽기 through 돌탑 · 솔재 (its earlier errands are cut here only).
##   timeout 600 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/path_props_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --tune=res://data/tune_house.json --out=<dir> [--part=V|G|S|C]
## <dir>: NN-<part>-<what>.png; for C also seq/NNNNNN.jpg (every 3rd frame) and hud.json.

var g: Node
var out := "/tmp/iss10-cap"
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
	print(n, " shot ", part, " ", name, " tour=", g.tour.label, " cairn=", g.journey.get("cairn", 0))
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


func _next(name: String) -> void:
	part = name if only == "" else "end"
	at = n
	once.clear()


func _look(eye: Vector3, aim: Vector3, ground: int) -> void:
	g.set_process(false)
	var cam: Camera3D = g.cam
	cam.global_position = eye
	cam.look_at(aim, Vector3.UP)
	root.get_node("Daylight").call("apply", g.view, eye, aim, ground)


func _on(x: float, z: float, up: float) -> Vector3:
	return Vector3(x, Terrain.height(0, x, z) + up, z)


## [name, eye, aim, ground] — the same places on both sides.
func _views() -> Array:
	var s := Anhaesan.site()
	var corner := Vector3(0.0, 34.7, -146.5)
	for nd: Node in g.find_children("hall roof*", "GeometryInstance3D", true, false):
		var roof := nd as GeometryInstance3D
		var bb := roof.get_aabb()
		corner = roof.global_transform * Vector3(bb.end.x - 0.25, bb.position.y, bb.end.z - 0.25)  # the roof's corner over the deck
		break
	return [
		["steps", _on(7.6, 1.2, 1.3), _on(6.5, -1.4, 0.0), 0],
		["sotdae", _on(-10.5, 2.2, 1.6), _on(-7.6, 5.4, 1.8), 0],
		["bamboo", _on(-1.5, 0.8, 1.6), _on(-3.4, -6.6, 2.2), 0],
		["mill", s * Vector3(-6.5, 1.4, 11.0), s * Vector3(-9.6, 0.2, 15.0), 0],
		["boat", s * Vector3(3.6, 1.6, 12.0), s * Vector3(6.8, -0.3, 15.3), 0],
		["chimes", corner + Vector3(1.6, -0.9, 1.9), corner + Vector3(0.0, -0.35, 0.0), 3],
		["vista-cairn", VistaTea.frame("soljae") * Vector3(1.9, 1.1, 0.6), VistaTea.frame("soljae") * Vector3(0.75, 0.25, -0.35), 0],
	]


func _process(_d: float) -> bool:
	n += 1
	if rec_from > 0 and (n - rec_from) % 3 == 0:
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, seq], 0.85)
		seq += 1
	var j: Dictionary = g.journey
	if n == 20:
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3, "phase": "", "hp": 6.0, "leaves": 6, "water": 6, "timber": 6, "bucket": "", "vistas": {"soljae": 1}}, true)
		j.erase("cairn")
		g.player.stage = 3
		g.player.won = true
		g._course_seen = true
		part = only if only != "" else "V"
		at = n
	if n < 21:
		return false
	var t := n - at
	match part:
		"V":
			var vs := _views()
			var i := t / 20
			if i >= vs.size():
				g.set_process(true)
				_next("S")
				return false
			var v: Array = vs[i]
			if v[0] == "chimes" and t % 20 == 1:
				_put(3, 0.0, -141.0, 0.0)  # his island, so the hall and its roof are the ones drawn
			if v[0] == "vista-cairn" and t % 20 == 1:
				_put(0, 0.0, 0.0, 0.0)
			_look(v[1], v[2], v[3])
			if t % 20 == 19:
				_shot(v[0])
		"S":  # 돌탑 by hand
			if t == 1:
				_put(0, 1.3, 3.3, PI * 0.8)  # beside the cairn (issue 10: PathProps.CAIRN, 0.5, 4.3); the lead has none
			if t == 40:
				_shot("cairn-0")
			for p: int in [50, 75, 100]:
				if t == p:
					root.get_node("Hud").press("use")
			if t == 130:
				_shot("cairn-3")
			if t == 131:
				_look(_on(-0.9, 5.7, 1.0), _on(0.5, 4.3, 0.4), 0)
			if t == 150:
				_shot("cairn-close")
				g.set_process(true)
				_next("C")
		"C":
			if t == 1:
				j.erase("cairn")
				j.leaves = 6
				j.water = 6
				j.timber = 6
				j.bucket = ""
				_put(0, 2.0 + 3.0, 1.6 + 4.0, PI)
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
				var from := all.find("숯 · 굽기")
				if from > 0:
					g.tour.tasks = all.slice(from) as Array[String]
				print(n, " planned ", all.size(), " -> ", g.tour.tasks)
			var key := "%s %s" % [g.tour.label, j.get("cairn", 0)]
			if key != last:
				print(n, " ", key)
				last = key
				if str(g.tour.label).begins_with("돌탑") and not once.has("cairn"):
					once["cairn"] = n
				if once.has("cairn") and not once.has("cairn_done") and int(j.get("cairn", 0)) >= 1:
					once["cairn_done"] = n
				if not once.has("cairn") and str(g.tour.label).begins_with("밤"):
					once["cairn_done"] = n  # the lead: no 돌탑 errand, the tour goes on to the night
			if once.has("cairn_done") and n == int(once["cairn_done"]) + 20:
				_shot("tour-cairn")
			if (once.has("cairn_done") and n == int(once["cairn_done"]) + 45) or t > 30 * 110:
				if t > 30 * 110:
					print("C timeout ", g.tour.label)
				_shot("after")
				part = "end"
		"end":
			if rec_from > 0:
				var fl := FileAccess.open(out + "/hud.json", FileAccess.WRITE)
				fl.store_string(JSON.stringify({"fps": 30, "frames": n - rec_from, "puts": log}))
				fl.close()
			print("path_props_capture done, seq ", seq)
			quit(0)
	return false
