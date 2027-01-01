extends SceneTree
## issue 1 captures (390x844): the guest seated in each state, the cup pictures, reactions, one recording.
##   timeout 240 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/guest_capture.gd -- --mode=play --grass=1 --trees=1 --out=<dir>
## <dir>: sit-<mood>.png, overview.png, choose.png (game only; the HTML row comes from hud-overlay.cjs),
## react-<reaction>.png, brew-<loop>-<phase>.png, seq/NNNNNN.jpg (every 2nd frame of the served loop) and hud.json (Hud puts for the overlay).

var g: Node
var out := "/tmp/iss1-cap"
var n := 0
var step := 0
var at := 0
var shots: Array = [["yeoni", "tired"], ["mujin", "cold"], ["sowol", "sad"], ["mukyeon", "excited"]]
var loops: Array = [["sowol", "sad", "auto", "smile"], ["yeoni", "tired", "auto", "ease"], ["mujin", "cold", "green", "nod"]]
var loop := 0
var rec := false
var seq := 0
var log: Array = []
var rec_from := 0
var brew_shots := {}


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a == "--quick":  # one served loop (백차, steep and pour), no seated stills
			shots = [shots[0]]
			loops = [loops[1]]
	DirAccess.make_dir_recursive_absolute(out + "/seq")
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)
	root.get_node("Hud").connect("changed", func(id: String, prop: String, value: Variant) -> void:
		if rec:
			log.append([n - rec_from, id, prop, value]))


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
	print("shot ", name, " ", g.guests.state())


func _seat(who: String, mood: String) -> void:
	var gs: TearoomGuests = g.guests
	g.journey.guests.queue = [{"id": who, "mood": mood}]
	gs._leave()
	gs._gap = 0.0


func _place() -> void:
	var p: Object = g.player
	p.ground = 3
	p.x = 0.9
	p.y = 32.0
	p.z = -141.0
	p.heading = PI + 0.15


func _process(_d: float) -> bool:
	n += 1
	if rec and n % 2 == 0:
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, seq], 0.85)
		seq += 1
	var gs: TearoomGuests = g.guests if g.get("guests") else null
	match step:
		0:
			if n == 20:
				var j: Dictionary = g.journey
				j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3,
					"leaves": 12, "water": 12, "cups": 4, "phase": "", "hp": 6.0}, true)
				j.guests = {"day": TearoomGuests.day(j), "queue": [], "log": []}
				_place()
				step = 1
				at = n
		1:  # each state, seated: the follow view once, then the guest framing (menu open, no HTML on desktop)
			if n == at + 1:
				_seat(shots[0][0], shots[0][1])
				_place()
			if n == at + 70 and shots.size() == 4:
				_shot("overview")
			if n == at + 80:
				gs.open(false, g.journey)
			if n == at + 140:
				_shot("sit-" + str(shots[0][1]))
				gs.close_menu()
				shots.pop_front()
				at = n
				if shots.is_empty():
					step = 2
		2:  # served loops: seated → cup pictures → brew (the tea service, auto) → reaction
			var L: Array = loops[loop]
			if n == at + 1:
				if loop == 0:
					rec = true
					rec_from = n
					var st: Dictionary = root.get_node("Hud").get("state")
					for k: String in st:
						log.append([0, k.get_slice("|", 0), k.substr(k.find("|") + 1), st[k]])
				_seat(L[0], L[1])
				_place()
			if n == at + 50:
				gs.open(L[2] == "auto", g.journey)
			if n == at + 80 and loop == 0:
				_shot("choose")
			var ph := str(g.journey.get("phase", ""))
			if gs.stage == "brew" and ph in ["heat", "steep", "whisk", "pour"] and not brew_shots.has(str(loop) + ph) and float(g.journey.get("clock", 0.0)) > 0.6:
				brew_shots[str(loop) + ph] = true
				_shot("brew-%d-%s" % [loop, ph])
			if n == at + 90 and L[2] != "auto":
				gs.pressed("gt_" + str(L[2]), g.journey)
			if gs.stage == "react" and gs._age >= (1.3 if L[3] != "nod" else 1.0) and gs._age < 1.34 + (0.0 if L[3] != "nod" else -0.3):
				_shot("react-" + gs.reaction)
			if gs.stage == "react" and gs._age > 7.5 or (gs.stage == "stay"):
				if loop == 0:
					rec = false
					var f := FileAccess.open(out + "/hud.json", FileAccess.WRITE)
					f.store_string(JSON.stringify({"fps": 30, "frames": n - rec_from, "puts": log}))
					f.close()
				loop += 1
				at = n
				if loop >= loops.size():
					step = 3
			if n > at + 900:
				print("loop timeout ", L, " ", gs.state(), " phase ", g.journey.get("phase"))
				loop += 1
				at = n
				if loop >= loops.size():
					step = 3
		3:
			print("guest_capture done, seq ", seq)
			quit(0)
	return false
