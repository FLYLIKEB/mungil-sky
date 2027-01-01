extends SceneTree
## issue 8 captures (390x844) on 솔재 after dark. The same script runs on the lead (no night play) for "now".
## A: at the camp's lantern post: the post, one tap (the lanterns go out), another (lit again); then out on the
##    grass, the fireflies round him.
## B: 달맞이 차 at the 솔재 rim (touch): kneeling, the sip, the last shot (the moon on the new side).
## C: the tour from 밤 · 등롱 (its earlier 솔재 errands are cut here only, to keep the run short): it turns the
##    hour to 저녁, puts the lanterns out and lights them, sits for 달맞이 차, then gives the day back.
##   timeout 400 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/night_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --out=<dir> [--part=A|B|C]
## <dir>: NN-<part>-<what>.png; for C also seq/NNNNNN.jpg (every 3rd frame) and hud.json (the HUD overlay).

var g: Node
var out := "/tmp/iss8-cap"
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


func _day() -> Node:
	return root.get_node("Daylight")


func _state() -> String:
	var nt: Variant = g.get("night")
	var v: Variant = g.get("vista")
	return "%s %s %s" % [_day().call("label"), nt.state(g.journey) if nt != null else "-", v.state() if v != null else "-"]


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%02d-%s-%s.png" % [out, k, part, name])
	print(n, " shot ", part, " ", name, " ", _state())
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


func _press(id: String) -> void:
	root.get_node("Hud").press(id)


func _process(_d: float) -> bool:
	n += 1
	if rec_from > 0 and (n - rec_from) % 3 == 0:
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, seq], 0.85)
		seq += 1
	var j: Dictionary = g.journey
	var f: Dictionary = Tour.world.places[0].fire
	var fx := float(f.x)
	var fz := float(f.z)
	if n == 20:
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3, "phase": "", "hp": 6.0, "leaves": 4, "water": 4}, true)
		j.erase("lanterns")
		j.erase("moons")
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
			if t == 1 and only == "A":  # the HUD log for the touch check (the post's #use)
				rec_from = n
			if t == 1:
				_day().call("set_hour", 20.1)
				_put(fx + 0.55, fz + 0.75 + 1.2, PI * 0.75)  # in front of the post, looking at it
			if t == 4:
				g.player.vx = -0.4  # a step, so the follow camera comes round behind him
			if t == 30:
				_put(fx + 0.55, fz + 0.75, PI * 0.75)
			if t == 70:
				_shot("post")
				_press("use")
			if t == 130:
				_shot("out")
				_press("use")
			if t == 190:
				_shot("lit")
				var mid := (VistaTea.frame("soljae") * VistaTea.SIT).lerp(Vector3(fx, 0, fz), 0.45)
				_put(mid.x, mid.z, VistaTea.frame("soljae").basis.get_euler().y + PI)
			if t == 260:
				_shot("fireflies")
			if t == 320:
				_shot("fireflies-walk")
				part = "B" if only == "" else "end"
				at = n
		"B":
			var sit := VistaTea.frame("soljae") * VistaTea.SIT
			if t == 1:
				_day().call("set_hour", 20.1)
				_put(sit.x, sit.z, VistaTea.frame("soljae").basis.get_euler().y)
			if t == 20:
				_press("use")
				at = n - 20
				once["b"] = n
			if once.has("b"):
				var s := (n - int(once["b"])) / 30.0
				if absf(s - 3.5) < 0.017:
					_shot("kneel")
				if absf(s - 7.6) < 0.017:
					_shot("sip")
				if absf(s - 11.8) < 0.017:
					_shot("view")
				if s > VistaTea.DONE + 0.5:
					once.erase("b")
					part = "C" if only == "" else "end"
					at = n
		"C":
			if t == 1:
				_day().call("set_hour", 12.0)
				j.erase("lanterns")
				j.erase("moons")
				j.leaves = 4
				j.water = 4
				_put(fx + 3.0, fz + 4.0, PI)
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
				var from := all.find("밤 · 등롱") if all.has("밤 · 등롱") else all.find("제다 · 이어 하기")  # the lead: the same place in the list
				if from > 0:
					g.tour.tasks = all.slice(from) as Array[String]
				print(n, " planned ", all, " -> ", g.tour.tasks)
			var now := "%s | %s" % [g.tour.label, _state()]
			var key := "%s %s %s" % [g.tour.label, _day().call("label"), str(g.get("night").busy()) + str(g.vista.busy()) if g.get("night") != null else str(g.vista.busy())]
			if key != last:
				print(n, " ", now)
				last = key
				if g.tour.label == "밤 · 등롱" and not once.has("lamp"):
					once["lamp"] = n
				if g.vista.busy() and not once.has("moon"):
					once["moon"] = n
				if once.has("moon") and not g.vista.busy() and not once.has("moon_done"):
					once["moon_done"] = n
			if once.has("lamp") and g.get("night") != null and g.night.busy() and not once.has("lamp_off"):
				once["lamp_off"] = n
			if once.has("lamp_off") and n == int(once["lamp_off"]) + 30:
				_shot("tour-out")
			if once.has("lamp_off") and n == int(once["lamp_off"]) + 100:
				_shot("tour-lit")
			if once.has("moon") and n == int(once["moon"]) + 30 * 7:
				_shot("tour-moon-sip")
			if once.has("moon") and n == int(once["moon"]) + 30 * 12:
				_shot("tour-moon-view")
			if (once.has("moon_done") and n == int(once["moon_done"]) + 45) or t > 30 * 100 or (g.get("night") == null and t == 30 * 40):
				if t > 30 * 100:
					print("C timeout ", g.tour.label)
				_shot("after")
				part = "end"
		"end":
			if rec_from > 0:
				var fl := FileAccess.open(out + "/hud.json", FileAccess.WRITE)
				fl.store_string(JSON.stringify({"fps": 30, "frames": n - rec_from, "puts": log}))
				fl.close()
			print("night_capture done, seq ", seq)
			quit(0)
	return false
