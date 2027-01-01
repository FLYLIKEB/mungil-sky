extends SceneTree
## 끊긴 백합교 자리 captures (390x844).
## V: the bridge from the open sea, from the strait, from the flight pad; along the deck from the meadow; the broken end
##    and the gap (2-13); the banner; the boat's view between the piers; the stump and the sunken deck; from the far stair.
## W: he walks it by the stick from the meadow: up the steps, along the deck, off the last plank, into the strait.
##   timeout 600 godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/bridge_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --tune=res://data/tune_house.json --out=<dir> [--part=V|W]
## <dir>: NN-<part>-<what>.png; for W also seq/NNNNNN.jpg (every 3rd frame: the flicker check).

var g: Node
var out := "/tmp/br/cap"
var only := ""
var part := ""
var n := 0
var at := 0
var k := 0
var seq := 0
var rec := false

const V := [  # name, eye (across, along, up from the deck), aim
	["sea", Vector3(36.0, 6.0, 9.0), Vector3(0.0, 10.0, -16.0)],
	["strait", Vector3(-32.0, 2.0, 4.0), Vector3(0.0, 10.0, -20.0)],
	["pad", Vector3(-4.55, -3.56, 1.7), Vector3(0.0, 9.8, -1.5)],
	["head", Vector3(0.6, -4.2, 1.6), Vector3(0.0, 9.0, 0.2)],
	["end", Vector3(0.9, 5.6, 1.5), Vector3(0.0, 13.0, -1.2)],
	["gap", Vector3(4.0, 9.6, 6.0), Vector3(0.0, 9.9, -42.0)],
	["banner", Vector3(2.0, 4.6, 1.7), Vector3(-1.75, 6.2, 1.9)],
	["boat", Vector3(14.0, 7.8, -43.0), Vector3(0.0, 8.0, -36.0)],
	["stump", Vector3(-7.5, 12.5, -42.2), Vector3(0.0, 10.0, -41.0)],
	["far", Vector3(0.4, 21.6, -2.6), Vector3(0.0, 6.0, -0.4)],
]


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--part="):
			only = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out + "/seq")
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%02d-%s-%s.png" % [out, k, part, name])
	var p: Object = g.player
	var l := BrokenBridge.local(p.x, p.z)
	print(n, " shot ", part, " ", name, " along ", snappedf(l.y, 0.01), " across ", snappedf(l.x, 0.01), " y ", snappedf(p.y, 0.01), " ground ", p.ground, " swim ", p.swim)
	k += 1


func _look(eye: Vector3, aim: Vector3) -> void:
	g.set_process(false)
	var cam: Camera3D = g.cam
	cam.global_position = eye
	cam.look_at(aim, Vector3.UP)
	root.get_node("Daylight").call("apply", g.view, eye, aim, 0)


func _put(along: float) -> void:
	var p: Object = g.player
	var w := BrokenBridge.world(0.0, along)
	p.ground = 0
	p.x = w.x
	p.z = w.z
	p.y = Terrain.height(0, w.x, w.z)
	p.vx = 0.0
	p.vz = 0.0
	p.heading = BrokenBridge.TURN
	p.yaw = atan2(-sin(BrokenBridge.TURN), -cos(BrokenBridge.TURN))  # Player.update: forward = (-sin yaw, -cos yaw)


func _process(_d: float) -> bool:
	n += 1
	if rec and n % 3 == 0:
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, seq], 0.85)
		seq += 1
	if n == 20:
		(g.journey as Dictionary).merge({"introduced": true, "sharedTea": true, "hp": 6.0}, true)
		g.player.stage = 3
		g.player.won = true
		part = only if only != "" else "V"
		at = n
		_put(-1.0)
	if n < 21:
		return false
	var t := n - at
	match part:
		"V":
			var i := t / 20
			if t % 20 == 1 and i < V.size():
				var v: Array = V[i]
				var e: Vector3 = v[1]
				var a: Vector3 = v[2]
				_look(BrokenBridge.world(e.x, e.y, e.z), BrokenBridge.world(a.x, a.y, a.z))
			if t % 20 == 0 and i >= 1 and i <= V.size():
				_shot(str(V[i - 1][0]))
			if i > V.size():
				g.set_process(true)
				part = "W" if only == "" else "end"
				at = n
		"W":
			if t == 1:
				_put(-4.5)
				g.set_process(true)
				rec = true
			if t == 10:
				Input.action_press("move_forward")
			for s: int in [30, 60, 90, 110, 125, 140, 160, 200]:
				if t == s:
					_shot("walk-%03d" % s)
			if t == 200:
				Input.action_release("move_forward")
			if t == 260:
				_shot("swim")
				rec = false
				part = "end"
		"end":
			print("bridge_capture done ", k, " shots")
			quit()
	return false
