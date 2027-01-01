extends SceneTree
## issue 1, the real tour (390x844): a finished hall with 연이 waiting, 문길 a few steps off, 자동 여행 on.
## He walks to the fire, serves her, and the tour walks on (산길 탐방).
##   timeout 300 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/guest_tour_capture.gd -- --mode=play --grass=1 --trees=1 --out=<dir>
## <dir>: NN-<tour label>-<guest stage>.png at each change, seq/NNNNNN.jpg (every 3rd frame) and hud.json.

var g: Node
var out := "/tmp/iss1-tour"
var n := 0
var on_at := 0
var seq := 0
var log: Array = []
var last := ""
var k := 0
var trail_at := 0
var served := false


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out + "/seq")
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)
	root.get_node("Hud").connect("changed", func(id: String, prop: String, value: Variant) -> void:
		if on_at > 0:
			log.append([n - on_at, id, prop, value]))


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%02d-%s.png" % [out, k, name])
	k += 1


func _process(_d: float) -> bool:
	n += 1
	if n == 20:
		var j: Dictionary = g.journey
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3,
			"leaves": 12, "water": 12, "cups": 4, "phase": "", "hp": 6.0}, true)
		j.guests = {"day": TearoomGuests.day(j), "queue": [{"id": "yeoni", "mood": "tired"}], "log": []}
		var gs: TearoomGuests = g.guests
		gs._leave()
		gs._gap = 0.0
		var p: Object = g.player
		p.ground = 3
		p.x = 7.0
		p.y = 32.0
		p.z = -130.0
		p.heading = PI + 0.5
	if n == 60:
		on_at = n
		var st: Dictionary = root.get_node("Hud").get("state")
		for key: String in st:
			log.append([0, key.get_slice("|", 0), key.substr(key.find("|") + 1), st[key]])
		g._toggle_tour(true)
		print("plan ", g.tour.tasks)
	if on_at == 0:
		return false
	if (n - on_at) % 3 == 0:
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, seq], 0.85)
		seq += 1
	var gs: TearoomGuests = g.guests
	var now := "%s|%s|%s" % [g.tour.label, gs.stage, str(g.journey.get("phase", ""))]
	if now != last:
		print(n - on_at, " ", now, " cups ", g.journey.get("cups"), " p ", snappedf(g.player.x, 0.01), ",", snappedf(g.player.z, 0.01))
		last = now
		_shot(now.replace("|", "-").replace(" ", "_").replace("·", ""))
	if gs.stage != "":
		served = true
	if served and str(g.tour.label).begins_with("산길") and trail_at == 0:
		trail_at = n
	if (trail_at > 0 and n > trail_at + 150) or n - on_at > 3600:
		var f := FileAccess.open(out + "/hud.json", FileAccess.WRITE)
		f.store_string(JSON.stringify({"fps": 30, "frames": n - on_at, "puts": log}))
		f.close()
		print("guest_tour_capture done, seq ", seq, " served ", served, " trail ", trail_at > 0, " log ", (g.journey.guests as Dictionary).get("log"))
		quit(0)
	return false
