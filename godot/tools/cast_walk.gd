extends Node
## gd-cast: walk 문길 from 솔재 up the 안개산 spur, over the 다원's bridge, through the yard to 연이's
## table on the 1F 마루, up the east stair tower to the 2nd floor and into 무진's, 산하's and 다온's
## rooms, up to 소월's and 묵연's rooms on the 3rd floor and over the lookout bridge to the lookout,
## with the touch stick only (as a player). At each room stop E must reach that room's person.
##   godot_quiet.sh --path . --resolution 390x844 res://tools/cast_walk.tscn -- --tune=<tune.json> [--out=<dir>]
## Prints one line per waypoint (reached or not, seconds, height over the 다원's ground) and
## "CAST WALK ok" or "CAST WALK FAIL"; with --out, a game-camera frame at the named stops.

const LIMIT := 40.0  # seconds per leg before it counts as stuck
# [name, where, shot(, the person E must reach there)]: where = Vector2(u, v) on the spur, or Vector3(x, y, z) in the 다원 frame (y = the floor expected)
var legs := [
	["spur root", Vector2(32.0, 0.0), false],
	["spur", Vector2(50.0, 0.0), false],
	["below the 다원", Vector3(0.0, NAN, 30.0), true],
	["gate", Vector3(0.0, 0.0, 19.5), false],
	["bridge", Vector3(0.0, 0.9, 15.0), true],
	["yard", Vector3(0.0, 0.0, 10.0), false],
	["front steps", Vector3(0.0, 0.6, 6.5), false],
	["1F gallery", Vector3(0.0, 0.6, 5.0), false],
	["maru east", Vector3(3.8, 0.6, 2.0), false],
	["yeoni's table", Vector3(3.6, 0.6, -0.6), true, "yeoni"],  # 1F 마루, east of the tea table (찻상 x 0.9~3.1, z -0.45~0.45)
	["maru front", Vector3(4.5, 0.6, 4.0), false],
	["east porch", Vector3(7.5, 0.6, 5.5), false],
	["porch east end", Vector3(11.1, 0.6, 5.5), false],
	["tower 1F landing", Vector3(11.15, 0.6, 3.0), false],
	["stair 1 foot", Vector3(11.15, 0.6, 1.3), true],
	["landing 1", Vector3(11.15, 2.3, -2.3), true],
	["landing 1 west", Vector3(9.25, 2.3, -2.3), true],
	["stair 2 top", Vector3(9.25, 4.0, 1.5), false],
	["landing 2", Vector3(9.25, 4.0, 4.0), true],
	["gallery bridge", Vector3(7.6, 4.0, 4.0), false],
	["2F gallery", Vector3(4.0, 4.0, 3.8), true],
	["mujin's door", Vector3(0.8, 4.0, 3.0), false],
	["mujin's room", Vector3(0.6, 4.0, -0.7), true, "mujin"],
	# back out to the tower, up to the 3rd floor (소월's room), then up to the lookout (LAYOUT 넷째 판)
	["mujin's door out", Vector3(0.8, 4.0, 3.2), false],
	["2F gallery west", Vector3(-2.0, 4.0, 3.5), false],
	["sanha's room", Vector3(-3.6, 4.0, -2.0), true, "sanha"],  # the first meeting (cast.json inn: true)
	["sanha's door out", Vector3(-3.2, 4.0, 3.2), false],
	["2F gallery east", Vector3(5.5, 4.0, 4.1), false],
	["daon's room", Vector3(3.6, 4.0, -2.0), true, "daon"],
	["daon's door out", Vector3(4.2, 4.0, 3.2), false],
	["2F bridge back", Vector3(7.6, 4.0, 4.0), false],
	["landing 2 east", Vector3(10.0, 4.0, 3.0), false],
	["stair 3 foot", Vector3(11.15, 4.0, 1.3), false],
	["stair 3 middle", Vector3(11.15, 4.74, 0.0), false],
	["landing 2 north", Vector3(11.15, 5.7, -2.3), false],
	["landing 2 north west", Vector3(9.25, 5.7, -2.3), false],
	["stair 4 middle", Vector3(9.25, 6.66, 0.0), true],
	["landing 3", Vector3(9.25, 7.4, 3.0), false],
	["3F bridge", Vector3(7.1, 7.4, 2.8), true],  # between its rails (z 2.0, 4.0) and the gallery's (z 3.6)
	["3F gallery", Vector3(3.0, 7.4, 2.8), true],
	["sowol's door", Vector3(0.6, 7.4, 2.4), false],
	["sowol's room", Vector3(0.2, 7.4, -0.8), true, "sowol"],
	["sowol's door out", Vector3(0.6, 7.4, 2.4), false],
	["mukyeon's door", Vector3(-3.2, 7.4, 2.6), false],
	["mukyeon's room", Vector3(-3.2, 7.4, -1.2), true, "mukyeon"],
	["mukyeon's door out", Vector3(-3.2, 7.4, 2.6), false],
	["3F gallery back", Vector3(3.0, 7.4, 2.8), false],
	["3F bridge back", Vector3(7.1, 7.4, 2.8), false],
	["landing 3 east", Vector3(10.0, 7.4, 3.0), false],
	["stair 5 foot", Vector3(11.15, 7.4, 1.3), false],
	["stair 5 middle", Vector3(11.15, 8.14, 0.0), true],
	["landing 3 north", Vector3(11.15, 9.1, -2.3), false],
	["landing 3 north west", Vector3(9.25, 9.1, -2.3), false],
	["stair 6 middle", Vector3(9.25, 10.06, 0.0), false],
	["landing 4", Vector3(9.25, 10.8, 2.0), false],
	["lookout bridge", Vector3(5.5, 10.8, 2.0), true],  # between its rails (z 1.0, 3.0)
	["lookout", Vector3(0.6, 10.8, -1.6), true],  # by the stool (7장 시작 0, -2.0); the centre post (0, 0.1) has no wall yet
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
		var near := 0.12 if leg.size() > 3 else 0.35  # a talk stop: all the way in (the reach is 1.9 m)
		while (Time.get_ticks_msec() - t0) / 1000.0 < LIMIT:
			var d := goal - Vector2(p.x, p.z)
			if d.length() < near:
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
		var who := str(leg[3]) if leg.size() > 3 else ""
		var talk_ok := who == "" or (game.cast != null and (game.cast as Cast).near(p) == who)  # E reaches the room's person
		ok = ok and level_ok and talk_ok
		if not ok:
			fails += 1
			print("WALK stuck at ", site.affine_inverse() * Vector3(p.x, p.y, p.z), " (the 다원 frame)")
		print("WALK %-18s %s %5.1fs  y over the 다원 ground %6.2f%s" % [leg[0], "ok  " if ok else "FAIL", (Time.get_ticks_msec() - t0) / 1000.0, rel, ("" if is_nan(floor_y) else " (floor %.2f)" % floor_y) + ("" if who == "" else " talk %s %s" % [who, "ok" if talk_ok else "OUT OF REACH"])])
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
