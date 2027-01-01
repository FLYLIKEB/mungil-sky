extends SceneTree
## char-future-girl v3: 하루's arrival (systems/haru). Marks the caption "map" read on 솔재 and records what follows.
##   timeout 300 godot_quiet.sh --path . --resolution 780x1688 --fixed-fps 30 --script res://tools/haru_capture.gd -- --mode=play --ext=1 --grass=1 --trees=1 --out=<dir> [--auto=1] [--skip=<s>] [--seen=map,war]
## <dir>: seq/NNNNNN.jpg every frame of the scene, NN-<beat>.png stills, log.txt (age, her and his place, the tour).
## --auto=1: the tour runs first (it must wait and go on after). --skip=<s>: a touch at <s> s into the scene.
## --seen=a,b: captions already read (an old save that read several: one arrival, all marked).

var g: Node
var out := "/tmp/haru-cap"
var tour := false
var skip := -1.0
var seen := "map"
var n := 0
var began := -1
var k := 0
var log: PackedStringArray = []
var stills := [0.6, 2.2, 3.6, 4.9, 5.6, 6.4, 7.4, 8.4, 9.4, 10.2]
var after := 0


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a == "--auto=1":
			tour = true
		if a.begins_with("--skip="):
			skip = float(a.substr(7))
		if a.begins_with("--seen="):
			seen = a.substr(7)
	DirAccess.make_dir_recursive_absolute(out + "/seq")
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)


func _process(_dt: float) -> bool:
	n += 1
	var h: Object = g.get("haru")
	if n == 20:
		var p: Object = g.player
		log.append("eye %.3f" % h.eye_h if h else "no haru")
		log.append("start %.2f %.2f %.2f ground %d haruSeen %s" % [p.x, p.y, p.z, p.ground, str(g.journey.get("haruSeen"))])
		if tour:
			g._toggle_tour(true)
	if n == (120 if tour else 25):
		for id in seen.split(","):
			g.narrative.seen[id] = true  # the caption read (narrative: journey.storySeen)
		log.append("marked %s, tour %s" % [seen, str(g.tour.running)])
	if h == null:
		return n > 60
	if began < 0 and h.busy():
		began = n
		log.append("begin frame %d scene %s spot %s tour %s label %s" % [n, h.scene_id, str(h._spot), str(g.tour.running), g.tour.label])
	if began >= 0 and h.busy():
		var age: float = h.age
		if skip >= 0.0 and age >= skip and not h._touched:
			h.touched()
			log.append("touch at %.2f" % age)
		if n % 3 == 0:
			var p: Object = g.player
			log.append("age %.2f kettle %.2f machine %s haru %s vis %s me %.2f %.2f tour %s held %s" % [age, h.kettle, str(h._body.global_position), str(h._haru.global_position), str(h._haru.visible), p.x, p.z, str(g.tour.running), str(g._held())])
		root.get_texture().get_image().save_jpg("%s/seq/%06d.jpg" % [out, n - began], 0.85)
		if k < stills.size() and age >= stills[k]:
			root.get_texture().get_image().save_png("%s/%02d-%.1fs.png" % [out, k, stills[k]])
			k += 1
	if began >= 0 and not h.busy():
		after += 1
		if after == 1:
			var p: Object = g.player
			log.append("end frame %d (%.2f s) haruSeen %s landed %s haru %s me %.2f %.2f tour %s" % [n, (n - began) / 30.0, str(g.journey.get("haruSeen")), str(h.landed), str(h._haru.global_position), p.x, p.z, str(g.tour.running)])
		if after == 45:
			root.get_texture().get_image().save_png("%s/zz-after.png" % out)
		if after == 150:
			var p: Object = g.player
			log.append("after 5 s: me %.2f %.2f tour %s label %s busy %s" % [p.x, p.z, str(g.tour.running), g.tour.label, str(h.busy())])
			_save_log()
			return true
	if n > 2400:
		log.append("timeout: never began")
		_save_log()
		return true
	return false


func _save_log() -> void:
	var f := FileAccess.open(out + "/log.txt", FileAccess.WRITE)
	f.store_string("\n".join(log))
	f.close()
	print("HARU CAPTURE DONE ", out)
