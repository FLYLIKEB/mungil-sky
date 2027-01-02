extends SceneTree
## props-tripo captures (390x844). The same script runs on the lead's copy (the old boxes) for "now".
## Fixed cameras, the same hour on both sides:
##   lantern: the hall garden's 석등 with 문길 beside it, wide and close, at 15:00 and at 20:10 (lit)
##   hearth:  솔재's camp hearth (차솥) close, the hall's hearth wide (15:00); post: 솔재's lantern post (15:00, 20:10)
## (화로 · 주전자 · 물통 side by side and in use: tools/tea_tools_capture.gd --part=L and --part=B on both sides)
##   timeout 600 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/props_tripo_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --tune=res://data/tune_house.json --out=<dir>
## <dir>/<name>.png, plus <name>-f1/-f2.png two frames later (for flicker checks).

var g: Node
var out := "/tmp/props-cap"
var n := 0
var shots: Array = []
var i := -1
var at := 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)


func _fire(k: int) -> Vector3:
	var f: Dictionary = Tour.world.places[k].fire
	return Vector3(float(f.x), float(f.y), float(f.z))


func _put(ground: int, p: Vector3, heading: float) -> void:
	var pl: Object = g.player
	pl.ground = ground
	pl.x = p.x
	pl.z = p.z
	pl.y = Terrain.height(ground, p.x, p.z)
	pl.vx = 0.0
	pl.vz = 0.0
	pl.heading = heading


func _plan() -> void:
	var hall := _fire(3)
	var lan := hall + Vector3(-3.3, 0.0, -0.3)
	var f0 := _fire(0)
	var hearth := f0 + Vector3(-0.41, 0.0, 0.0)
	# [name, hour, ground, hero at, heading, eye, target]
	for h: Array in [[15.0, "day"], [20.1, "dusk"]]:
		shots.append(["lantern-wide-" + h[1], h[0], 3, lan + Vector3(1.5, 0, 0.1), -PI * 0.5, lan + Vector3(0.9, 1.45, 3.1), lan + Vector3(0.3, 0.75, 0)])
		shots.append(["lantern-close-" + h[1], h[0], 3, lan + Vector3(1.5, 0, 0.1), -PI * 0.5, lan + Vector3(0.45, 1.15, 1.55), lan + Vector3(0, 0.7, 0)])
	shots.append(["hearth-kama", 15.0, 0, f0 + Vector3(1.6, 0, 1.4), PI, hearth + Vector3(0.75, 0.95, 1.25), hearth + Vector3(0, 0.5, 0)])
	shots.append(["hall-hearth", 15.0, 3, hall + Vector3(1.6, 0, 1.6), PI, hall + Vector3(0.6, 1.6, 3.4), hall + Vector3(-0.9, 0.6, -0.6)])
	# the paper-lantern post beside 솔재's camp (the shade kept, the wood remade), by day and lit
	var post := f0 + Vector3(1.25, 0.0, 1.25)
	shots.append(["post-day", 15.0, 0, f0 + Vector3(0.2, 0, 2.2), PI * 0.5, post + Vector3(1.1, 1.35, 1.7), post + Vector3(0, 0.85, 0)])
	shots.append(["post-dusk", 20.1, 0, f0 + Vector3(0.2, 0, 2.2), PI * 0.5, post + Vector3(1.1, 1.35, 1.7), post + Vector3(0, 0.85, 0)])


func _process(_d: float) -> bool:
	n += 1
	var j: Dictionary = g.journey
	if n == 20:
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3, "phase": "", "hp": 6.0}, true)
		g.player.stage = 3
		g.player.won = true
		g._course_seen = true
		_plan()
	if n < 21:
		return false
	if i < 0 or n - at > 48:
		i += 1
		at = n
		if i >= shots.size():
			return true
		var s: Array = shots[i]
		_put(int(s[2]), s[3], float(s[4]))
		root.get_node("Daylight").call("set_hour", float(s[1]))
	var s: Array = shots[i]
	var t := n - at
	if t == 24:
		g.set_process(false)
	if t >= 24:
		var cam: Camera3D = g.cam
		var eye: Vector3 = s[5]
		var aim: Vector3 = s[6]
		cam.global_position = eye
		cam.look_at(aim, Vector3.UP)
		root.get_node("Daylight").call("set_hour", float(s[1]))
		root.get_node("Daylight").call("apply", g.view, eye, aim, int(s[2]))
	if t == 44:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
		print(n, " shot ", s[0])
	if t == 46:
		root.get_texture().get_image().save_png("%s/%s-f2.png" % [out, s[0]])
	if t == 47:
		g.set_process(true)
	return false
