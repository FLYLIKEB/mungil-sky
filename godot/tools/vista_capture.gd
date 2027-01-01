extends SceneTree
## issue 3 captures (390x844). A: the tour on 약초섬 walks to the rim's 찻자리, lays the mat, kneels, brews,
## pours, drinks and looks out, the companion fox beside him; then the lotus menu shows the stamp.
## B: E at the 솔재 and 돌샘 spots (the other two), then the rolled mat left at 약초섬.
##   timeout 400 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/vista_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --out=<dir>
## <dir>: NN-<part>-<what>.png, seq/NNNNNN.jpg (every 3rd frame) and hud.json.
## ponytail: A puts the tour straight on its 찻자리 errand (row 15 of the lap; vista_check checks the rows).

var g: Node
var out := "/tmp/iss3-cap"
var n := 0
var at := 0
var part := ""
var seq := 0
var log: Array = []
var k := 0
var last := ""
var rec_from := 0
var shot_once := {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out + "/seq")
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)
	root.get_node("Hud").connect("changed", func(id: String, prop: String, value: Variant) -> void:
		if rec_from > 0:
			log.append([n - rec_from, id, prop, value]))


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%02d-%s-%s.png" % [out, k, part, name])
	print(n, " shot ", part, " ", name, " ", g.vista.state(), " leaves ", g.journey.get("leaves"), " vistas ", g.journey.get("vistas"))
	k += 1


func _once(key: String, c: bool) -> void:
	if c and not shot_once.has(key):
		shot_once[key] = true
		_shot(key)


func _put(ground: int, pos: Vector3, heading: float) -> void:
	var p: Object = g.player
	p.ground = ground
	p.x = pos.x
	p.y = pos.y
	p.z = pos.z
	p.heading = heading


func _tour(on: bool) -> void:
	if g.tour.running != on:
		g._toggle_tour(on)


func _scene(v: VistaTea, tag: String) -> void:
	_once(tag + "lay", v.busy() and v._age > 0.8)
	_once(tag + "brew", v.busy() and v._age > 3.6)
	_once(tag + "pour", v.busy() and v._age > 5.4)
	_once(tag + "drink", v.busy() and v._age > 7.6)
	_once(tag + "view", v.busy() and v._age > 12.0)


func _process(_d: float) -> bool:
	n += 1
	if rec_from > 0 and (n - rec_from) % 3 == 0:
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, seq], 0.85)
		seq += 1
	var v: VistaTea = g.vista
	var j: Dictionary = g.journey
	if n == 20:
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3, "spring": true,
			"leaves": 12, "water": 6, "cups": 4, "phase": "", "hp": 6.0, "jar": {"stone": 2}}, true)
		j.pet = {"tamed": true}  # the companion fox
		j.guests = {"day": TearoomGuests.day(j), "queue": [], "log": []}
		g.player.stage = 3
		g.player.won = true
		g._course_seen = true
		var a := Terrain.island(4)
		_put(4, Vector3(a.x - 2.0, a.y, a.z + 1.0), 0.0)
		part = "A"
		at = n
	if n == 50:
		rec_from = n
		var st: Dictionary = root.get_node("Hud").get("state")
		for key: String in st:
			log.append([0, key.get_slice("|", 0), key.substr(key.find("|") + 1), st[key]])
	var now := "%s %s %s" % [part, g.tour.label, v.stage]
	if now != last:
		print(n, " ", now, " p ", snappedf(g.player.x, 0.1), ",", snappedf(g.player.y, 0.1), ",", snappedf(g.player.z, 0.1))
		last = now
	match part:
		"A":
			if n == at + 32:
				_tour(true)
				g.tour.route = 1
			if n > at + 32 and not shot_once.has("planned") and not (g.tour.tasks as Array).is_empty():
				shot_once["planned"] = true
				print(n, " planned ", g.tour.tasks)
				(g.tour.tasks as Array[String]).assign(["찻자리 · 약초섬 끝", "출발"])  # see the header
			_once("walk", n == at + 60)
			_scene(v, "")
			if VistaTea.visited(j).has("herb") and not v.busy() and not shot_once.has("done"):
				shot_once["done"] = n
				_tour(false)
			if shot_once.has("done"):
				var d := int(shot_once["done"])
				_once("after", n == d + 20)
				if n == d + 30:
					root.get_node("Hud").call("press", "lilyMenu")
				_once("stamps", n == d + 45)
				if n == d + 55:
					root.get_node("Hud").call("press", "heart")
					part = "B"
					at = n
			if n > at + 1500 and part == "A":
				print("A timeout ", g.tour.label, " ", v.state(), " skipped ", g.tour.ext.skipped if g.tour.ext else "no ext (run with --ext=1)")
				part = "B"
				at = n
		"B":
			var ids := ["soljae", "stone"]
			var i := (n - at) / 480
			if i == ids.size() and (n - at) % 480 < 60:
				if (n - at) % 480 == 1:
					var m := VistaTea.frame("herb") * Vector3(0.6, 0, -2.6)
					_put(4, m, VistaTea.frame("herb").basis.get_euler().y)  # the 약초섬 spot again: the rolled mat he left
				_once("herb-mark", (n - at) % 480 == 50)
				return false
			if i >= ids.size():
				var f := FileAccess.open(out + "/hud.json", FileAccess.WRITE)
				f.store_string(JSON.stringify({"fps": 30, "frames": n - rec_from, "puts": log}))
				f.close()
				print("vista_capture done, seq ", seq, " vistas ", j.get("vistas"))
				quit(0)
				return false
			var id: String = ids[i]
			var fr := VistaTea.frame(id)
			var t := (n - at) % 480
			if t == 1:
				var stand := fr * Vector3(0, 0, -1.2)
				_put(VistaTea.island_of(id), Vector3(stand.x, fr.origin.y, stand.z), fr.basis.get_euler().y)
			_once(id + "-spot", t == 50)
			if t == 60:
				g.player.x = (fr * VistaTea.SIT).x
				g.player.z = (fr * VistaTea.SIT).z
			if t == 70:
				print(id, " use ", v.use(g.player, j))
			_scene(v, id + "-")
	return false
