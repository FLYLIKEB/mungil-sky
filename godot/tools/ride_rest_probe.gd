extends SceneTree
## ride-giant v6: 문길 stood at the 안개산 host (the look-0 start screen's cast.host) for 150 s: does the 운룡's
## body cross the line from his chest to the walk camera? Prints the rest loop's land/nearest and a line every 5 s.
var g: Node
var n := 0
var rp: Node = null
var blocked := 0
var closest := 1e9
var lens := 0  # frames with its body within 10 m of the camera (the screen covered)
var first_glimpse := -1.0


func _initialize() -> void:
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)


func _stand() -> void:
	var q: Dictionary = (g.cast as Cast).person("host")
	var at: Vector3 = q.at
	var a := float((q.node as Node3D).global_rotation.y) if q.get("node") is Node3D else 0.0
	var p: Object = g.player
	p.ground = 0
	p.x = at.x + sin(a) * 1.4
	p.z = at.z + cos(a) * 1.4
	p.y = at.y + 0.6
	p.heading = a


func _process(_dt: float) -> bool:
	n += 1
	if n == 60:
		for c in g.get_children():
			if c.get_script() and str(c.get_script().resource_path).ends_with("ride_play.gd"):
				rp = c
		_stand()
		var gi: RideGiant = rp.giant
		var land := 0
		for i in 360:
			var w := gi._rest_point(TAU * i / 360.0)
			if Terrain.height(0, w.x, w.z) > w.y - 3.0:
				land += 1
		print("PROBE centre=%s him=%s rest-loop-over-land=%d/360" % [gi.centre, Vector3(g.player.x, g.player.y, g.player.z), land])
	if n > 60 and n < 60 + 30 * 60:
		var gi: RideGiant = rp.giant
		var p: Object = g.player
		var chest := Vector3(p.x, p.y + 1.15, p.z)
		var eye := (g.cam as Camera3D).global_position
		var hit := false
		var sp := gi.spine
		for i in range(0, sp.size(), 2):
			var c: Vector3 = sp[i]
			var v := eye - chest
			var u := clampf((c - chest).dot(v) / maxf(v.length_squared(), 1e-4), 0.0, 1.0)
			if (chest + v * u).distance_to(c) < RideDragonLook.radius(float(i) / maxf(sp.size() - 1, 1)) + 0.3:
				hit = true
		if hit:
			blocked += 1
		for i in range(0, sp.size(), 4):
			if (sp[i] as Vector3).distance_to(eye) < 10.0:
				lens += 1
				break
		if first_glimpse < 0.0 and gi.state == "swim":
			first_glimpse = (n - 60) / 30.0
		closest = minf(closest, gi.head.distance_to(chest))
		if (n - 60) % 150 == 0:
			print("PROBE t=%.0f state=%s head-to-him=%.1f boom=%.1f blocked-frames=%d lens-frames=%d" % [(n - 60) / 30.0, gi.state, gi.head.distance_to(chest), eye.distance_to(chest), blocked, lens])
	if n == 60 + 30 * 60:
		print("PROBE DONE blocked-frames=%d lens-frames=%d of %d closest-head=%.1f first-swim-at=%.1fs" % [blocked, lens, 30 * 60, closest, first_glimpse])
		return true
	return false
