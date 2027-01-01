extends SceneTree
## issue 4 captures (390x844). The tour on 솔재 with the hall built and no spare timber: 숯 · 나무 fells a pine,
## 숯 · 굽기 carries the log into the kiln, lights it, the smoke thins from white to blue, the door is sealed and
## opened and the charcoal goes into the basket; then 차 한 잔 heats the cup on a piece of it.
##   timeout 400 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/charcoal_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --out=<dir>
## <dir>: NN-<what>.png, seq/NNNNNN.jpg (every 3rd frame from frame 50) and hud.json (Hud puts, for the overlay
## and tools use-check). Prints the frame the 숯 button shows.
## ponytail: the tour is put straight on the 숯 errands and a cup (row 9 of the lap; charcoal_check checks the rows).

var g: Node
var out := "/tmp/iss4-cap"
var n := 0
var seq := 0
var log: Array = []
var k := 0
var last := ""
var rec_from := 0
var shot_once := {}
var button := -1


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out + "/seq")
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)
	root.get_node("Hud").connect("changed", func(id: String, prop: String, value: Variant) -> void:
		if rec_from > 0:
			log.append([n - rec_from, id, prop, value])
		if id == "use" and prop == "attr:data-short" and value == "숯" and button < 0:
			button = n - rec_from
			print(n, " 숯 button at hud frame ", button))


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%02d-%s.png" % [out, k, name])
	print(n, " shot ", name, " ", g.charcoal.state(), " timber ", g.journey.get("timber"), " charcoal ", g.journey.get("charcoal"), " coal ", g.journey.get("coal"))
	k += 1


func _once(key: String, c: bool) -> void:
	if c and not shot_once.has(key):
		shot_once[key] = true
		_shot(key)


func _process(_d: float) -> bool:
	n += 1
	if rec_from > 0 and (n - rec_from) % 3 == 0:
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, seq], 0.85)
		seq += 1
	var c: CharcoalKiln = g.charcoal
	var j: Dictionary = g.journey
	if n == 20:
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3, "spring": true,
			"leaves": 12, "water": 6, "cups": 4, "phase": "", "hp": 6.0, "timber": 0}, true)
		(j.foes as Array)[0].hp = 0  # 솔재's wolf beaten earlier in the lap (the chop waits while a foe is up)
		g.player.stage = 3
		g.player.won = true
		g._course_seen = true
		var a := CharcoalKiln.frame() * Vector3(2.5, 0, 4.0)
		var p: Object = g.player
		p.ground = 0
		p.x = a.x
		p.y = Terrain.height(0, a.x, a.z)
		p.z = a.z
	if n == 50:
		rec_from = n
		var st: Dictionary = root.get_node("Hud").get("state")
		for key: String in st:
			log.append([0, key.get_slice("|", 0), key.substr(key.find("|") + 1), st[key]])
	var now := "%s %s %s" % [g.tour.label, c.stage, j.get("phase", "")]
	if now != last:
		print(n, " ", now, " p ", snappedf(g.player.x, 0.1), ",", snappedf(g.player.z, 0.1), " timber ", j.get("timber"))
		last = now
	if n == 52:
		g._toggle_tour(true)
	if n > 52 and not shot_once.has("planned") and not (g.tour.tasks as Array).is_empty():
		shot_once["planned"] = true
		print(n, " planned ", g.tour.tasks)
		(g.tour.tasks as Array[String]).assign(["숯 · 나무", "숯 · 굽기", "차 한 잔", "출발"])  # see the header
		g.tour.tea = "green"
	_once("walk", n == 90)
	_once("felled", int(j.get("timber", 0)) >= 1 and not c.busy())
	_once("load", c.busy() and c._age > 1.6)
	_once("fire", c.busy() and c._age > 5.0)
	_once("smoke", c.busy() and c._age > 8.2)
	_once("seal", c.busy() and c._age > 10.6)
	_once("basket", c.busy() and c._age > 13.4)
	_once("hearth-coal", bool(j.get("coal", false)) and str(j.get("phase", "")) == "heat" and float(j.get("clock", 0)) > 1.2)
	if shot_once.has("hearth-coal") and str(j.get("phase", "")) == "" and not shot_once.has("done"):
		shot_once["done"] = n
	if shot_once.has("done") and n == int(shot_once["done"]) + 20 or n > 30 * 150:
		_once("after", true)
		var f := FileAccess.open(out + "/hud.json", FileAccess.WRITE)
		f.store_string(JSON.stringify({"fps": 30, "frames": n - rec_from, "puts": log, "button": button}))
		f.close()
		print("charcoal_capture done, seq ", seq, " skipped ", g.tour.ext.skipped if g.tour.ext else "no ext", " j ", {"timber": j.get("timber"), "charcoal": j.get("charcoal"), "build": j.get("build")})
		quit(0)
	return false
