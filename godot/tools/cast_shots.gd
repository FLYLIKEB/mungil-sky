extends Node
## gd-cast captures (window run, godot_quiet.sh):
##   --path . --resolution 390x844 res://tools/cast_shots.tscn -- --mode=play --tune=<json> --out=<dir> [--only=potter,monk]
## Per person in cast.json (and --baked=<name> for a baked resident): front, three-quarter and
## the place (the game camera standing 4 m away).
## --spots=name:x,y,z[:turn];... (the 다원 frame): 문길 stands there facing the back (-Z, turned by turn radians) with the game's own camera.

var game: Node
var out := ""
var _cam := Transform3D()
var _override := false


func _ready() -> void:
	process_priority = 1000
	out = Probe.value("out")
	game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	add_child(game)
	await _frames(20)
	var cam := game.cam as Camera3D
	var only := Probe.value("only").split(",", false)
	var list: Array = []
	var c: Cast = game.cast
	for q: Dictionary in c.people:
		if only.is_empty() or only.has(q.id):
			list.append({"id": q.id, "at": q.at, "angle": q.angle, "h": float(q.face) * float(q.scale) * 1.5 / 1.55, "node": q.node})
	for n: String in Probe.value("baked").split(",", false):
		var node := _find(game.baked, n)
		if node:
			list.append({"id": n, "at": node.global_position, "angle": node.global_rotation.y, "h": 1.5, "node": node})
	for e: Dictionary in list:
		print("AT ", e.id, " ", e.at, " angle ", e.angle)
	if Probe.value("people") == "0":
		list = []
	for e: Dictionary in list:
		var at: Vector3 = e.at
		var h: float = e.h
		var a: float = e.angle
		var p: Player = game.player
		for view: String in ["front", "q34", "place", "talk", "wide"]:
			# close-ups: 문길 3.5 m out, behind the camera, so the person turns as in play;
			# place and wide: where a player stands to talk (npc.talk reach 1.9 m), a little aside
			var talk := Probe.value("talk_at").split_floats(",") if Probe.args.has("talk_at") else PackedFloat64Array([1.4, 1.0])  # --talk_at=out,aside
			var off := Vector2(3.5, 0.0) if view == "front" or view == "q34" else Vector2(talk[0], talk[1])
			p.x = at.x + sin(a) * off.x + cos(a) * off.y
			p.z = at.z + cos(a) * off.x - sin(a) * off.y
			p.y = at.y
			if game.get("anhaesan"):
				(game.anhaesan as Anhaesan)._level = at.y  # a jump, not a walk up the stairs: start on the person's storey
			p.yaw = atan2(p.x - at.x, p.z - at.z) + (float(Probe.value("yaw_off")) if Probe.args.has("yaw_off") else 0.5)  # the game camera behind 문길, off the line so he does not hide the person
			var yaw := a + (0.0 if view == "front" else 0.75 if view == "q34" else 0.45)
			var dist := 1.55 * h / 1.5 if view != "wide" else 7.0
			var eye := at + Vector3(sin(yaw) * dist, h * (0.82 if view != "wide" else 2.6), cos(yaw) * dist)
			var look := at + Vector3(0, h * (0.78 if view != "wide" else 0.5), 0)
			_override = view != "place" and view != "talk"  # the place and talk shots are the game's own camera
			if view == "talk":  # talk (E) from the place spot: the lead's talk portrait on cast.spot(), the talk box on
				p.yaw = atan2(p.x - at.x, p.z - at.z)
				game.call("_interact")
			cam.fov = 40.0 if view == "front" or view == "q34" else 55.0 if view == "wide" else cam.fov
			_cam = Transform3D.IDENTITY.looking_at(look - eye, Vector3.UP).translated(eye)
			await _frames(45)  # the finish pass blurs the edges for a while after a jump (speed blur)
			_save("%s/%s-%s.png" % [out, e.id, view])
			if view == "talk":
				game.call("_bye")
	for v: String in Probe.value("views").split(";", false):  # name:ex,ey,ez:lx,ly,lz[:fov]
		var parts := v.split(":")
		var e := parts[1].split_floats(",")
		var l := parts[2].split_floats(",")
		_override = true
		cam.fov = float(parts[3]) if parts.size() > 3 else 55.0
		cam.far = 2000.0
		_cam = Transform3D.IDENTITY.looking_at(Vector3(l[0], l[1], l[2]) - Vector3(e[0], e[1], e[2]), Vector3.UP).translated(Vector3(e[0], e[1], e[2]))
		var p: Player = game.player  # out of the picture: 3 m behind the camera
		var back := Vector2(e[0] - l[0], e[2] - l[2]).normalized() * 3.0
		p.x = e[0] + back.x
		p.z = e[2] + back.y
		p.y = Terrain.height(0, p.x, p.z)
		await _frames(14)
		_save("%s/%s.png" % [out, parts[0]])
	for v: String in Probe.value("spots").split(";", false):  # name:x,y,z[:turn] in the 다원 frame: 문길 there, the game's camera
		var parts := v.split(":")
		var at := parts[1].split_floats(",")
		var site := Anhaesan.site()
		var w := site * Vector3(at[0], at[1], at[2])
		var p: Player = game.player
		p.x = w.x
		p.y = w.y
		p.z = w.z
		if game.get("anhaesan"):
			(game.anhaesan as Anhaesan)._level = w.y
		var face := site.basis * Vector3(0, 0, -1).rotated(Vector3.UP, float(parts[2]) if parts.size() > 2 else 0.0)  # toward the back (-Z) by default
		p.yaw = atan2(-face.x, -face.z)
		_override = false
		await _frames(45)
		_save("%s/%s.png" % [out, parts[0]])
	print("CAST SHOTS DONE")
	get_tree().quit()


func _find(n: Node, name: String) -> Node3D:
	if n.name == name and n is Node3D:
		return n
	for k: Node in n.get_children():
		var f := _find(k, name)
		if f:
			return f
	return null


func _process(_dt: float) -> void:
	if _override and game:
		(game.cam as Camera3D).global_transform = _cam


func _frames(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw


func _save(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)
	print("SHOT ", path)
