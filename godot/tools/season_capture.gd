extends SceneTree
## issue 5 captures (390x844).
## A: 솔재 on a clear, a misty, a rainy and a snowy garden day. B: the 약초섬 bush in spring (with the first flush
## waiting), summer, autumn and winter. C: the tour on 약초섬 on the first day of spring: 다원 · 따기 · 재래종
## picks the first flush (the making opens in watch mode), 제다 · 녹차 makes it, 차 한 잔 brews green from the new
## can (the flavour ends with the leaf's phrase), then 출발 flies on; three flights
## were already counted, so the landing makes the next garden day (a misty morning).
##   timeout 500 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/season_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --out=<dir> [--part=A|B|C]
## <dir>: NN-<part>-<what>.png; for C also seq/NNNNNN.jpg (every 3rd frame) and hud.json (the overlay, tools/use-check).
## ponytail: the garden day is set by hand for A and B (the calendar is TeaSeason's; season_check checks it).

var g: Node
var out := "/tmp/iss5-cap"
var only := ""
var n := 0
var k := 0
var part := ""
var at := 0
var seq := 0
var rec_from := 0
var log: Array = []
var shot_once := {}
var last := ""
const DAYS_A := [0, 1, 2, 9]
const DAYS_B := [0, 4, 7, 10]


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
	print(n, " shot ", part, " ", name, " day ", TeaSeason.day_of(g.journey), " ", g.weather_view.state())
	k += 1


func _put(ground: int, x: float, z: float) -> void:
	var p: Object = g.player
	p.ground = ground
	p.x = x
	p.z = z
	p.y = Terrain.height(ground, x, z)
	p.vx = 0.0
	p.vz = 0.0


func _next(p: String) -> void:
	part = p
	at = n


func _process(_d: float) -> bool:
	n += 1
	if rec_from > 0 and (n - rec_from) % 3 == 0:
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, seq], 0.85)
		seq += 1
	var j: Dictionary = g.journey
	if n == 20:
		GardenState.fill(j)
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3, "spring": true, "herbs": true,
			"leaves": 12, "water": 6, "cups": 4, "phase": "", "hp": 6.0}, true)
		g.player.stage = 3
		g.player.won = true
		g._course_seen = true
		_next("A" if only in ["", "A"] else only)
	if n < 21:
		return false
	var t := n - at
	match part:
		"A":
			var i := t / 60
			if i >= DAYS_A.size():
				_next("B" if only == "" else "end")
				return false
			if t % 60 == 1:
				j.garden.day = DAYS_A[i]
				_put(0, -2.5, 3.0)
			if t % 60 == 50:
				_shot("day%d-%s" % [DAYS_A[i], TeaSeason.weather(DAYS_A[i])])
		"B":
			var i := t / 60
			if i >= DAYS_B.size():
				_next("C" if only == "" else "end")
				return false
			if t % 60 == 1:
				j.garden.day = DAYS_B[i]
				var b := TeaMaking.wild_bush(j)
				b.flush = DAYS_B[i]
				b.erase("picked")
				var w := MakingStage.ground("bush")
				_put(4, w.x + 0.55, w.z - 1.3)
			if t % 60 == 50:
				_shot("bush-day%d-%s" % [DAYS_B[i], TeaSeason.season(DAYS_B[i])])
		"C":
			if t == 1:
				j.garden.day = 12
				j.garden.flights = 3
				j.garden.batch = null
				var b := TeaMaking.wild_bush(j)
				b.flush = 11
				b.picked = 2
				var a := Terrain.island(4)
				_put(4, a.x - 2.0, a.z + 1.0)
				rec_from = n
				var st: Dictionary = root.get_node("Hud").get("state")
				for key: String in st:
					log.append([0, key.get_slice("|", 0), key.substr(key.find("|") + 1), st[key]])
			if t == 30:
				g._toggle_tour(true)
				g.tour.route = 1
			if t > 30 and not shot_once.has("planned") and not (g.tour.tasks as Array).is_empty():
				shot_once["planned"] = true
				print(n, " planned ", g.tour.tasks)
				(g.tour.tasks as Array[String]).assign(["다원 · 따기 · 재래종", "제다 · 녹차", "차 한 잔", "출발"])
				g.tour.tea = "green"  # the cup from the new can (its first-flush phrase after the flavour)
			var gm: Object = g.garden
			var mk: Object = gm.get("making") if gm != null else null
			var kind := str(mk.call("kind")) if mk != null else ""
			var now := "%s %s day %d w %s" % [g.tour.label, kind, TeaSeason.day_of(j), g.weather_view.weather]
			if now != last:
				print(n, " ", now, " ground ", g.player.ground)
				last = now
			for s: String in ["pick", "spread", "fix", "roll", "dry"]:
				if kind == s and not shot_once.has(s) and float(mk.get("progress")) > 0.5:
					shot_once[s] = true
					_shot("make-" + s)
			if str(j.get("flavor", "")) != "" and not shot_once.has("flavor"):
				shot_once["flavor"] = true
				print(n, " flavor: ", j.flavor)
			if TeaSeason.day_of(j) == 13 and not shot_once.has("landed"):
				shot_once["landed"] = n
				print(n, " landed: day 13, ", g.weather_view.state(), " pantry ", j.pantry)
			if shot_once.has("landed") and n == int(shot_once["landed"]) + 45:
				_shot("landed-day13-mist")
				_next("end")
			if t > 30 * 240:
				print("C timeout ", g.tour.label, " skipped ", g.tour.ext.skipped if g.tour.ext else "")
				_next("end")
		"end":
			if rec_from > 0:
				var f := FileAccess.open(out + "/hud.json", FileAccess.WRITE)
				f.store_string(JSON.stringify({"fps": 30, "frames": n - rec_from, "puts": log}))
				f.close()
			print("season_capture done, seq ", seq)
			quit(0)
	return false
