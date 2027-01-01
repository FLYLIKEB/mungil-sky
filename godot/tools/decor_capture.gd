extends SceneTree
## issue 7 captures (390x844): the 빈 다실 (built, lit) with what the journey brought home.
## A: the hall from the path, then the 꾸미기 view: bare, then scroll, flower and bowls one tap each, then
##    the other scroll. On the lead (no decor) the same moments show the bare hall.
## C: the tour on island 3: 꾸미기 · 다실 walks to the deck, opens the pictures and taps each place to the newest.
##   timeout 300 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/decor_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --out=<dir> [--part=A|C]
## <dir>: NN-<part>-<what>.png; for C also seq/NNNNNN.jpg (every 3rd frame) and hud.json (the HUD overlay).

var g: Node
var out := "/tmp/iss7-cap"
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
	var d: Variant = g.get("decor")
	print(n, " shot ", part, " ", name, " ", d.state(g.journey) if d != null else "-")
	k += 1


func _put(x: float, z: float, heading: float) -> void:
	var p: Object = g.player
	p.ground = 3
	p.x = x
	p.z = z
	p.y = Terrain.height(3, x, z)
	p.vx = 0.0
	p.vz = 0.0
	p.heading = heading


func _press(id: String) -> void:
	root.get_node("Hud").press(id)


static func piece(id: String, form: String, glaze: String, clay: String, shape: Array) -> Dictionary:
	var sh := {"height": shape[0], "wall": shape[1], "flare": shape[2], "warp": shape[3]}
	var p := {"id": id, "form": form, "clay": clay, "glaze": glaze, "dip": 1.3, "state": "on_shelf", "marks": [], "shape": sh}
	if form == "gaiwan":
		var a := func(part: String) -> Dictionary:
			var v: Array = PotteryMaking.AUTO_SHAPE[part]
			return {"height": v[0], "wall": v[1], "flare": v[2], "warp": v[3]}
		p.parts = {"body": sh, "lid": a.call("lid"), "saucer": a.call("saucer")}
	return p


func _process(_d: float) -> bool:
	n += 1
	if rec_from > 0 and (n - rec_from) % 3 == 0:
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, seq], 0.85)
		seq += 1
	var j: Dictionary = g.journey
	var f: Dictionary = Tour.world.places[3].fire
	if n == 20:
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3, "phase": "", "hp": 6.0,
			"memories": {"1": true, "4": true, "5": true}, "decor": {"flowers": ["0", "4"], "wall": "", "vase": "", "shelf": []}}, true)
		j.ware = {"pieces": [piece("w1", "chawan", "ash", "red", [0.45, 0.6, 0.35, 0.5]), piece("w2", "gaiwan", "clear", "white", [0.5, 0.3, 0.5, 0.1]),
			piece("w3", "cup", "iron", "mixed", [0.3, 0.4, 0.7, 0.3])]}
		g.player.stage = 3
		g.player.won = true
		g._course_seen = true
		part = "A" if only in ["", "A"] else only
		at = n
	if n < 21:
		return false
	var t := n - at
	var d: Variant = g.get("decor")
	match part:
		"A":
			if t == 1:
				_put(float(f.x), float(f.z) + 7.0, PI)
			if t == 50:
				_shot("hall-bare")
			if t == 52:
				_put(float(f.x) - 0.9, float(f.z) + 0.55, PI)
			if t == 60:
				_press("use")
			if t == 90:
				_shot("open-bare")
			for s: Array in [[100, "dcWall"], [130, "dcVase"], [160, "dcShelf"]]:
				if t == s[0]:
					_press(s[1])
			if t == 125:
				_shot("scroll")
			if t == 155:
				_shot("flower")
			if t == 200:
				_shot("bowls")
			if t == 205:
				_press("dcWall")
				_press("dcVase")
			if t == 240:
				_shot("changed")
			if t == 245:
				_press("dcClose")
				_put(float(f.x), float(f.z) + 7.0, PI)
			if t == 290:
				_shot("hall-set")
				part = "C" if only == "" else "end"
				at = n
		"C":
			if t == 1:
				j.decor = {"flowers": ["0", "4"], "wall": "", "vase": "", "shelf": []}
				_put(float(f.x) + 1.5, float(f.z) + 9.0, PI)
				rec_from = n
				var st: Dictionary = root.get_node("Hud").get("state")
				for key: String in st:
					log.append([0, key.get_slice("|", 0), key.substr(key.find("|") + 1), st[key]])
			if t == 20:
				_shot("before")
			if t == 30:
				g._toggle_tour(true)
				g.tour.route = 5
			if t > 30 and not once.has("planned") and not (g.tour.tasks as Array).is_empty():
				once["planned"] = true
				print(n, " planned ", g.tour.tasks)
			var now := "%s open %s" % [g.tour.label, d.busy() if d != null else "-"]
			if now != last:
				print(n, " ", now, " ", d.state(j) if d != null else "")
				last = now
				if d != null and d.busy() and not once.has("opened"):
					once["opened"] = n
				if d != null and not d.busy() and once.has("opened") and not once.has("closed"):
					once["closed"] = n
			if once.has("opened") and n == int(once["opened"]) + 60:
				_shot("tour-tapping")
			if once.has("closed") and n == int(once["closed"]) + 10:
				_shot("tour-done")
			if (once.has("closed") and n == int(once["closed"]) + 40) or t > 30 * 90 or (d == null and t == 30 * 25):
				if t > 30 * 90:
					print("C timeout ", g.tour.label)
				_shot("after")
				part = "end"
		"end":
			if rec_from > 0:
				var fl := FileAccess.open(out + "/hud.json", FileAccess.WRITE)
				fl.store_string(JSON.stringify({"fps": 30, "frames": n - rec_from, "puts": log}))
				fl.close()
			print("decor_capture done, seq ", seq)
			quit(0)
	return false
