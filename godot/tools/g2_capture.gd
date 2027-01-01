# New (G2 capture tool): runs a demo scene and saves its 390x844 3D view as PNG frames, window kept small.
extends SceneTree
## tools/g2_quiet.sh 600 --fixed-fps 24 --script res://tools/g2_capture.gd -- --scene=res://ui/pottery_demo.tscn[,more.tscn]
##     --out=/tmp/g2/cap --every=0 --total=60[,60] [demo args: --auto=1 --form=gaiwan ...]
## --every=0 saves every frame (a recording: ffmpeg -framerate 24 -i f%05d.png), else one frame per `every` seconds.
## tools/g2_quiet.sh keeps the 195x422 window unfocused in a corner of the built-in display: the 3D view renders into
## ThreeView's own SubViewport at 390x844 (content scale 0.5), which is what is saved.

func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.split("=", true, 1)[1]
	return d


func _initialize() -> void:
	var scenes := _arg("scene", "res://ui/pottery_demo.tscn").split(",")
	var totals := _arg("total", "30").split(",")
	var out := _arg("out", "/tmp/g2/cap")
	var every := float(_arg("every", "0"))
	for i: int in scenes.size():
		await _run(scenes[i], float(totals[mini(i, totals.size() - 1)]), "%s/%d" % [out, i] if scenes.size() > 1 else out, every)
	quit()


## One scene: frames of ThreeView's SubViewport (390x844 at content scale 0.5 in the 195x422 window).
func _run(scene: String, total: float, out: String, every: float) -> void:
	var demo: Node = load(scene).instantiate()
	root.add_child(demo)
	await process_frame
	root.content_scale_factor = 0.5
	var view: Node = demo.get("view")
	view.call("_resize")
	DirAccess.make_dir_recursive_absolute(out)
	var t := 0.0
	var next := 0.0
	var n := 0
	var sv: SubViewport = view.get("viewport")
	while t < total:
		await process_frame
		var dt := 1.0 / 24.0 if every == 0.0 else root.get_process_delta_time()  # run with --fixed-fps 24
		t += dt
		if t + 1e-6 < next:
			continue
		next = t + every
		RenderingServer.force_draw()
		sv.get_texture().get_image().save_png("%s/f%05d.png" % [out, n])
		n += 1
	print("CAPTURE ", scene, " ", n, " frames ", sv.size)
	demo.queue_free()
	await process_frame
	await process_frame
