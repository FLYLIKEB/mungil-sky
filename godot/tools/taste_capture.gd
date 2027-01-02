extends SceneTree
## systems/taste captures (390x844), round 3. A fresh save (taste lost), midday.
##  s1: 솔재's 찻자리, the tasteless cup (the cracked bowl, murky, seeping). s2: the same 찻자리 once 맑음 is back
##      (before/after of 솔재 at noon). d: after 산하's third meeting (j.castHeard.sanha = 3) the first water at
##      the 안개산 다원: the sky, his face, then the ferry in the bowl; the world clears near to far.
##  p: 회감 owed (j.taste.sweet), he walks up the pass behind the 다원 (Taste.HOEGAM_AT "pass").
##   timeout 900 run-slot.sh godot_quiet.sh --path . --resolution 390x844 --fixed-fps 30 --script res://tools/taste_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --tune=<abs tune json> --out=<dir> [--parts=s,d,p]
## <dir>: <part>-<what>.png, the two bowl pictures, and seq/NNNNNN.jpg (every 2nd frame of d and p).

var g: Node
var out := "/tmp/taste-cap"
var parts := "s,d,p"
var n := 0
var at := 0
var part := "setup"
var seq := 0
var rec := false
var shot_once := {}
var last := ""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--parts="):
			parts = a.substr(8)
	DirAccess.make_dir_recursive_absolute(out + "/seq")
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s-%s.png" % [out, part, name])
	print(n, " shot ", part, " ", name, " ", g.vista.state())


func _once(key: String, c: bool) -> void:
	if c and not shot_once.has(part + key):
		shot_once[part + key] = true
		_shot(key)


func _sit(k: String) -> void:
	var fr := VistaTea.frame(k)
	var p: Object = g.player
	p.ground = VistaTea.island_of(k)
	p.x = (fr * VistaTea.SIT).x
	p.z = (fr * VistaTea.SIT).z
	p.y = fr.origin.y
	p.heading = fr.basis.get_euler().y


func _next() -> void:
	for k: String in ["s1", "s2", "d", "p", "end"]:
		if k == "end" or (parts.contains(k.left(1)) and ["setup", "s1", "s2", "d", "p"].find(k) > ["setup", "s1", "s2", "d", "p"].find(part)):
			part = k
			at = n
			return


func _process(_d: float) -> bool:
	n += 1
	if rec and n % 2 == 0:
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, seq], 0.85)
		seq += 1
	var v: VistaTea = g.vista
	var j: Dictionary = g.journey
	if n == 20:
		j.merge({"build": 3, "style": "open", "finished": true, "introduced": true, "sharedTea": true, "promise": 3, "spring": true,
			"leaves": 12, "water": 6, "cups": 4, "phase": "", "hp": 6.0, "jar": {"stone": 2}, "hour": 12}, true)
		j.pet = {"tamed": true}
		j.guests = {"day": TearoomGuests.day(j), "queue": [], "log": []}
		j.taste = Taste.fresh()  # a new game's save (data/fresh_save.json)
		j.castHeard = {"sanha": 2}  # autoplay-story stage15's record: 산하 met twice, the water not yet
		g.player.stage = 3
		g.player.won = true
		g._course_seen = true
		_next()
	var now := "%s %s %s" % [part, v.stage, v.taste.state()]
	if now.get_slice("{", 0) != last:
		last = now.get_slice("{", 0)
		print(n, " ", now, " p ", snappedf(g.player.x, 0.1), ",", snappedf(g.player.z, 0.1), " hour ", (root.get_node("Daylight") as SkyState).hour)
	match part:
		"s1", "s2":
			if n == at + 1 and part == "s2":
				j.taste.clarity = 1  # 맑음 back (the other four still lost): 솔재 at noon after the first water
			if n == at + 130:
				_sit("soljae")
				print(part, " use ", v.use(g.player, j), " end ", v.end)
			_once("drink", v.busy() and v._age > 8.0)
			_once("view", v.busy() and v._age > 12.6)
			_once("look", v.busy() and v._age > VistaTea.DONE + 2.6)
			if n > at + 150 and not v.busy():
				_next()
		"d":
			if n == at + 1:
				j.taste.clarity = 0
				j.castHeard.sanha = 3  # 산하's third meeting heard: "첫 물이에요…"
			if n == at + 130:
				_sit(Taste.CLEAR_SPOT)
				print("d use ", v.use(g.player, j), " end ", v.end, " ready ", Taste.ready(j))
				rec = true
			var look := v._age - VistaTea.DONE if v.busy() else -1.0
			_once("pour", v.busy() and v._age > 5.6)
			_once("drink", v.busy() and v._age > 8.0)
			_once("clearing", v.busy() and v._age > VistaTea.VIEW + 1.2)
			_once("view", v.busy() and v._age > 12.8)
			_once("look-sky", look > 1.1)
			_once("look-face", look > Taste.num("taste.face") + 2.0)
			_once("look-ferry", look > Taste.num("taste.ferry") + 1.8)
			if look > Taste.num("taste.face") + 2.0 and not shot_once.has("dmirror"):
				shot_once["dmirror"] = true
				v.taste._mirror.get_texture().get_image().save_png("%s/d-mirror-tex.png" % out)
			if n > at + 150 and not v.busy():
				print("d done taste ", j.taste)
				rec = false
				_next()
		"p":
			var p: Object = g.player
			if n == at + 1:
				j.taste.sweet = 1  # the clear cup drunk (as part d leaves it)
				var w := TourCast.point(TourCast.PASS[5])  # past the trees at the pass's foot: the follow camera clear while 회감 spreads
				p.ground = 0
				p.x = w.x
				p.z = w.y
				p.y = Terrain.height(0, w.x, w.y) + 0.05
				rec = true
			if n > at + 20:
				var dir := (TourCast.point(TourCast.PASS[5]) - TourCast.point(TourCast.PASS[4])).normalized()  # on the same way up
				var c := cos(float(p.yaw))
				var s := sin(float(p.yaw))
				var ix := dir.x * c - dir.y * s
				var iz := dir.x * s + dir.y * c
				(root.get_node("GameInput")).set("touch_move", Vector2(ix, -iz) * 0.55)
			var t: Dictionary = v.taste.state()
			_once("before", n == at + 30)
			_once("hoegam-0.2", float(t.hoegam) >= 0.2)  # the warm light spreading out of him (Taste.HOEGAM_RISE)
			_once("hoegam-0.5", float(t.hoegam) >= 0.5)
			_once("hoegam", float(t.hoegam) > 2.4)
			if shot_once.has("phoegam") and not shot_once.has("off"):  # the same moment without 회감's light
				shot_once["off"] = n
				Taste.v["taste.warm"] = 0.0
			if shot_once.has("off") and n == int(shot_once["off"]) + 2:
				_shot("hoegam-off")
				Taste.v.erase("taste.warm")
			if (shot_once.has("off") and n > int(shot_once["off"]) + 60) or n > at + 30 * 14:
				print("p done ", t, " uv ", Anhaesan.uv(float(p.x), float(p.z)), " sweet ", j.taste.get("sweet"))
				(root.get_node("GameInput")).set("touch_move", Vector2.ZERO)
				rec = false
				_next()
		"end":
			print("taste_capture done, seq ", seq)
			quit(0)
	return false
