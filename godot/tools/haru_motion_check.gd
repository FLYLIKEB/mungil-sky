extends SceneTree
## char-future-girl: headless check of HaruMotion on 하루's parts file and the time machine's parts file.
##   godot --headless --path . --script res://tools/haru_motion_check.gd -- --haru=<haru_uniform_parts.glb> --tm=<timemachine_parts.glb>
##   --seated=1 for haru_uniform_riding_parts.glb: seated, the skirt has no part of its own and stays still (passes when none is found)
func _load(path: String) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		return null
	var n := Node3D.new()
	n.add_child(doc.generate_scene(st))
	root.add_child(n)
	return n

func _init() -> void:
	var bad := 0
	var args := {}
	for a: String in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var h := _load(args.get("haru", ""))
	var t := _load(args.get("tm", ""))
	if h == null or t == null:
		print("HARU MOTION no files")
		quit(1)
		return
	var hm := HaruMotion.attach(h)
	hm.walk = 1.0
	var tm := HaruMotion.attach(t)
	var skirt0: Transform3D = hm._skirt.transform if hm._skirt else Transform3D()
	var g0: Basis = tm._gears[0].transform.basis if tm._gears.size() > 0 else Basis()
	for i in 30:
		hm._process(1.0 / 30.0)
		tm._process(1.0 / 30.0)
	if args.has("seated"):
		if hm._skirt:
			bad += 1
		print("seated: skirt part ", "none (still, as meant)" if hm._skirt == null else "found (unexpected)")
	elif hm._skirt == null or hm._skirt.transform.is_equal_approx(skirt0):
		bad += 1
		print("skirt: missing or not moving")
	else:
		print("skirt sways, pivot y ", snappedf(hm._pivot.y, 0.01), " angle ", snappedf(hm._skirt.transform.basis.get_euler().z, 0.001))
	if tm._gears.size() != 4 or tm._gears[0].transform.basis.is_equal_approx(g0):
		bad += 1
		print("gears: ", tm._gears.size(), " not turning")
	else:
		print("gears turn: ", tm._gears.size())
	if tm._steam.size() != 2:
		bad += 1
	print("steam emitters: ", tm._steam.size())
	var still_hidden := true
	for n: Node in t.find_children("tm_steam_still*", "Node3D", true, false):
		still_hidden = still_hidden and not (n as Node3D).visible
	print("still puffs hidden: ", still_hidden)
	if not still_hidden:
		bad += 1
	print("HARU MOTION ", "ok" if bad == 0 else "%d bad" % bad)
	quit(0 if bad == 0 else 1)
