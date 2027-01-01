extends Node
## gd-cast: walk 문길 from 솔재 up the 안개산 spur, over the 다원's bridge, through the yard, up the
## east stair tower to the 2nd floor and into 무진's room, with the touch stick only (as a player).
##   godot_quiet.sh --path . --resolution 390x844 res://tools/cast_walk.tscn -- --tune=<tune.json> [--out=<dir>]
## Prints one line per waypoint (reached or not, seconds, height over the 다원's ground) and
## "CAST WALK ok" or "CAST WALK FAIL"; with --out, a game-camera frame at the named stops.

const LIMIT := 40.0  # seconds per leg before it counts as stuck
# [name, where, shot]: where = Vector2(u, v) on the spur, or Vector3(x, y, z) in the 다원 frame (y = the floor expected)
var legs := [
	["spur root", Vector2(32.0, 0.0), false],
	["spur", Vector2(50.0, 0.0), false],
	["below the 다원", Vector3(0.0, NAN, 30.0), true],
	["gate", Vector3(0.0, 0.0, 19.5), false],
	["bridge", Vector3(0.0, 0.9, 15.0), true],
	["yard", Vector3(0.0, 0.0, 10.0), false],
	["front steps", Vector3(0.0, 0.6, 6.5), false],
	["1F gallery", Vector3(0.0, 0.6, 5.0), false],
	["east porch", Vector3(8.8, 0.6, 5.0), false],
	["tower 1F landing", Vector3(8.8, 0.6, 3.0), false],  # between the tower's posts (x 8.32..9.28 at z 4)
	["landing east", Vector3(10.0, 0.6, 3.0), false],
	["stair 1 foot", Vector3(10.0, 0.6, 1.6), true],
	["landing 1", Vector3(10.0, 2.3, -1.0), true],
	["landing 1 west", Vector3(8.8, 2.3, -1.0), true],
	["stair 2 top", Vector3(8.8, 4.0, 2.2), false],
	["landing 2", Vector3(9.0, 4.0, 3.5), true],
	["gallery bridge", Vector3(7.6, 4.0, 3.5), false],  # 1 m between its railings: the walker has z 3.29..3.71
	["2F gallery", Vector3(4.0, 4.0, 3.8), true],
	["mujin's door", Vector3(0.8, 4.0, 3.0), false],
	["mujin's room", Vector3(0.9, 4.0, -0.4), true],
]
var game: Node
var out := ""
var fails := 0


func _ready() -> void:
	out = Probe.value("out")
	game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	add_child(game)
	for i in 20:
		await get_tree().process_frame
	var p: Player = game.player
	var start := Anhaesan.world(26.0, 0.0)
	p.x = start.x
	p.z = start.y
	p.y = Terrain.height(0, start.x, start.y)
	var site := Anhaesan.site()
	for leg: Array in legs:
		var where: Variant = leg[1]
		var goal := Vector2.ZERO
		var floor_y := NAN
		if where is Vector2:
			goal = Anhaesan.world((where as Vector2).x, (where as Vector2).y)
		else:
			var w := site * Vector3((where as Vector3).x, 0.0, (where as Vector3).z)
			goal = Vector2(w.x, w.z)
			floor_y = (where as Vector3).y
		var t0 := Time.get_ticks_msec()
		var ok := false
		while (Time.get_ticks_msec() - t0) / 1000.0 < LIMIT:
			var d := goal - Vector2(p.x, p.z)
			if d.length() < 0.35:
				ok = true
				break
			var f := Vector2(-sin(p.yaw), -cos(p.yaw))  # where the camera looks (Player.place_camera: eye at +sin/cos yaw)
			var r := Vector2(-f.y, f.x)
			var w := d.normalized()
			GameInput.touch_move = Vector2(w.dot(r), w.dot(f)) * (1.0 if d.length() > 1.2 else 0.45)
			await get_tree().process_frame
		GameInput.touch_move = Vector2.ZERO
		var rel := p.y - site.origin.y
		var level_ok := is_nan(floor_y) or absf(rel - floor_y) < 0.3
		ok = ok and level_ok
		if not ok:
			fails += 1
			print("WALK stuck at ", site.affine_inverse() * Vector3(p.x, p.y, p.z), " (the 다원 frame)")
		print("WALK %-18s %s %5.1fs  y over the 다원 ground %6.2f%s" % [leg[0], "ok  " if ok else "FAIL", (Time.get_ticks_msec() - t0) / 1000.0, rel, "" if is_nan(floor_y) else " (floor %.2f)" % floor_y])
		if bool(leg[2]) and out != "":
			for i in 40:
				await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			DirAccess.make_dir_recursive_absolute(out)
			img.save_png("%s/walk-%s.png" % [out, str(leg[0]).replace(" ", "-").replace("'", "")])
		if not ok:
			break
	print("CAST WALK ", "ok" if fails == 0 else "FAIL")
	get_tree().quit(0 if fails == 0 else 1)
