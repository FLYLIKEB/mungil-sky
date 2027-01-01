extends SceneTree
## issue 6 captures (390x844): the 빈 다실 on island 3.
## A: each rebuild stage from the same spot in front of the hall (0 불탄 기둥 … 4 사람).
## C: the tour on island 3 with three timbers: 재건 walks to the fire and presses openHall three times;
##    each rise shows the hall from the path (dust, a resident walking in, the lamps fading up).
##   timeout 300 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/rebuild_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --out=<dir> [--part=A|C]
## <dir>: NN-<part>-<what>.png; for C also seq/NNNNNN.jpg (every 3rd frame) and hud.json (the HUD overlay).
## ponytail: A sets the stage by hand (rebuild_check checks the rules); C is the real tour.

var g: Node
var out := "/tmp/iss6-cap"
var only := ""
var n := 0
var k := 0
var part := ""
var at := 0
var seq := 0
var rec_from := 0
var log: Array = []
var once := {}
var last := ""
const AT := [[0, false], [1, false], [2, false], [3, false], [3, true]]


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
	print(n, " shot ", part, " ", name, " ", g.rebuild.state() if "rebuild" in g else "-")
	k += 1


func _put(x: float, z: float) -> void:
	var p: Object = g.player
	p.ground = 3
	p.x = x
	p.z = z
	p.y = Terrain.height(3, x, z)
	p.vx = 0.0
	p.vz = 0.0
	p.heading = PI


func _process(_d: float) -> bool:
	n += 1
	if rec_from > 0 and (n - rec_from) % 3 == 0:
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, seq], 0.85)
		seq += 1
	var j: Dictionary = g.journey
	var f: Dictionary = Tour.world.places[3].fire
	if n == 20:
		j.merge({"style": "open", "phase": "", "hp": 6.0, "leaves": 6, "water": 4}, true)
		g.player.stage = 3
		g.player.won = true
		g._course_seen = true
		part = "A" if only in ["", "A"] else only
		at = n
	if n < 21:
		return false
	var t := n - at
	match part:
		"A":
			var i := t / 60
			if i >= AT.size():
				part = "C" if only == "" else "end"
				at = n
				return false
			if t % 60 == 1:
				j.merge({"build": AT[i][0], "finished": AT[i][1], "introduced": AT[i][1], "phase": ""}, true)
				if "rebuild" in g:
					g.rebuild.stage = -1  # as after a load: no rise
				_put(float(f.x), float(f.z) + 7.0)
			if t % 60 == 55:
				_shot("stage%d" % (AT[i][0] + (1 if AT[i][1] else 0)))
		"C":
			if t == 1:
				j.merge({"build": 0, "finished": false, "introduced": false, "phase": "", "timber": 3}, true)
				if "rebuild" in g:
					g.rebuild.stage = -1
				_put(float(f.x) + 1.5, float(f.z) + 9.0)
				rec_from = n
				var st: Dictionary = root.get_node("Hud").get("state")
				for key: String in st:
					log.append([0, key.get_slice("|", 0), key.substr(key.find("|") + 1), st[key]])
			if t == 20:
				_shot("before")
			if t == 30:
				g._toggle_tour(true)
			if t > 30 and not once.has("planned") and not (g.tour.tasks as Array).is_empty():
				once["planned"] = true
				print(n, " planned ", g.tour.tasks)
			var b := int(j.get("build", 0))
			var now := "%s build %d phase %s" % [g.tour.label, b, j.get("phase", "")]
			if now != last:
				print(n, " ", now)
				last = now
				if b > 0 and not once.has(b):
					once[b] = n
			for s: int in [1, 2, 3]:
				if once.has(s) and n == int(once[s]) + 36:
					_shot("rise%d" % s)
			if once.has(3) and n == int(once[3]) + 150:
				_shot("after")
				part = "end"
			if t > 30 * 120:
				print("C timeout ", g.tour.label)
				part = "end"
		"end":
			if rec_from > 0:
				var fl := FileAccess.open(out + "/hud.json", FileAccess.WRITE)
				fl.store_string(JSON.stringify({"fps": 30, "frames": n - rec_from, "puts": log}))
				fl.close()
			print("rebuild_capture done, seq ", seq)
			quit(0)
	return false
