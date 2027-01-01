extends SceneTree
## issue 2 captures (390x844). A: the tour at 돌샘 walks to the spout, draws (one hand in the stream) and
## walks on with the bucket. B: the tour at the hall with the bucket: pours into the jar at the hearth, then
## serves 연이 with 돌샘물. C: E at the 안개산 creek and summit spouts (the other two waters).
##   timeout 400 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/water_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --out=<dir>
## <dir>: NN-<part>-<what>.png, seq/NNNNNN.jpg (every 3rd frame) and hud.json.
## ponytail: A puts the tour straight on its 물 긷기 · 돌샘 errand (the 8th landing of a lap; tour_ext_check plans it).

var g: Node
var out := "/tmp/iss2-cap"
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
	print(n, " shot ", part, " ", name, " ", g.water.state(), " bucket ", g.journey.get("bucket"), " jar ", g.journey.get("jar"))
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


func _process(_d: float) -> bool:
	n += 1
	if rec_from > 0 and (n - rec_from) % 3 == 0:
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, seq], 0.85)
		seq += 1
	var w: WaterDraw = g.water
	var j: Dictionary = g.journey
	if n == 20:
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3, "spring": true,
			"leaves": 12, "water": 4, "cups": 4, "phase": "", "hp": 6.0}, true)
		j.guests = {"day": TearoomGuests.day(j), "queue": [], "log": []}
		g.player.stage = 3
		g.player.won = true
		g._course_seen = true  # the course's end screen is not this capture's
		var s := WaterDraw.source("stone")
		_put(5, s * Vector3(2.0, 0, 7.0), s.basis.get_euler().y + PI)
		part = "A"
		at = n
	if n == 50:
		rec_from = n
		var st: Dictionary = root.get_node("Hud").get("state")
		for key: String in st:
			log.append([0, key.get_slice("|", 0), key.substr(key.find("|") + 1), st[key]])
	var now := "%s %s %s|%s" % [part, g.tour.label, g.water.stage, g.guests.stage]
	if now != last:
		print(n, " ", now, " p ", snappedf(g.player.x, 0.1), ",", snappedf(g.player.y, 0.1), ",", snappedf(g.player.z, 0.1), " bucket ", g.journey.get("bucket"))
		last = now
	match part:
		"A":
			if n == at + 32:
				_tour(true)
				g.tour.route = 7
			if n > at + 32 and not shot_once.has("planned") and not (g.tour.tasks as Array).is_empty():
				shot_once["planned"] = true
				print(n, " planned ", g.tour.tasks)
				(g.tour.tasks as Array[String]).assign(["물 긷기 · 돌샘", "출발"])  # see the header
			_once("walk", n == at + 40)
			_once("draw-start", w.stage == "draw" and w._age > 0.2)
			_once("draw-hand-in-stream", w.stage == "draw" and w._age > 1.0)
			_once("draw-full", w.stage == "draw" and w._age > 2.4)
			if str(j.get("bucket", "")) != "" and not shot_once.has("done"):
				shot_once["done"] = n
			if shot_once.has("done"):
				_once("carry", n == int(shot_once["done"]) + 25)
				if n == int(shot_once["done"]) + 60:
					_tour(false)
					j.guests = {"day": TearoomGuests.day(j), "queue": [{"id": "yeoni", "mood": "tired"}], "log": []}
					var gs: TearoomGuests = g.guests
					gs._leave()
					gs._gap = 0.0
					_put(3, Vector3(7.0, 32.0, -130.0), PI + 0.5)
					part = "B"
					at = n
			if n > at + 900 and part == "A":
				print("A timeout ", g.tour.label, " ", w.state(), " skipped ", g.tour.ext.skipped if g.tour.ext else "no ext (run with --ext=1)")
				part = "B"
				at = n
		"B":
			if n == at + 20:
				_tour(true)
			_once("walk-in", n == at + 30)
			_once("pour", w.stage == "pour" and w._age > 1.0)
			var gs: TearoomGuests = g.guests
			_once("brew-steep", gs.stage == "brew" and str(j.get("phase", "")) == "steep" and float(j.get("clock", 0.0)) > 1.0)
			_once("react", gs.stage == "react" and gs._age > 1.3)
			if gs.stage == "react" and gs._age > 3.0 or n > at + 1500:
				_tour(false)
				print("B end cupWater ", j.get("cupWater"), " jar ", j.get("jar"), " water ", j.get("water"), " log ", j.guests.log)
				part = "C"
				at = n
		"C":
			var kinds := ["creek", "snow"]
			var i := (n - at) / 200
			if i >= kinds.size():
				var f := FileAccess.open(out + "/hud.json", FileAccess.WRITE)
				f.store_string(JSON.stringify({"fps": 30, "frames": n - rec_from, "puts": log}))
				f.close()
				print("water_capture done, seq ", seq)
				quit(0)
				return false
			var kind: String = kinds[i]
			var s := WaterDraw.source(kind)
			var t := (n - at) % 200
			if t == 1:
				j.bucket = ""
				var stand := s * Vector3(0, 0, 0.75)
				_put(0, Vector3(stand.x, s.origin.y, stand.z), s.basis.get_euler().y + PI)
			_once(kind + "-spout", t == 75)
			if t == 80:
				print(kind, " use ", w.use(g.player, j), " y ", g.player.y, " src ", s.origin)
			_once(kind + "-hand-in-stream", w.stage == "draw" and w._age > 1.0)
	return false
