extends SceneTree
## world.js updateWorld() / sky-light.js golden: SkyState against the original's
## uploaded values at the four T-key hours (tools/golden/sky_hours.json).
##   godot --headless --path . --script res://tools/sky_check.gd [-- --bake=<dir>]

const TOL := 2e-3


func _init() -> void:
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/golden/sky_hours.json"))
	var sky := SkyState.new()
	var worst := 0.0
	var fails := 0
	for h: String in g.hours:
		var o: Dictionary = g.hours[h]
		sky.set_hour(float(h))
		sky.compute(float(o.player.y), true)
		var rows := {
			"hemi_sky": [sky.hemi_sky, o.hemi_sky], "hemi_ground": [sky.hemi_ground, o.hemi_ground],
			"hemi_intensity": [sky.hemi_intensity, o.hemi_intensity], "sun_color": [sky.sun_color, o.sun_color],
			"sun_intensity": [sky.sun_intensity, o.sun_intensity], "sun_offset": [sky.sun_offset, o.sun_offset],
			"shadow_radius": [sky.shadow_radius, o.shadow_radius], "fog_color": [sky.fog_color, o.fog_color],
			"fog_near": [sky.fog_near, o.fog_near], "fog_far": [sky.fog_far, o.fog_far], "night": [sky.night, o.night],
			"warmth": [sky.warmth, o.warmth], "midsummer": [sky.noon, o.midsummer], "sun_dir": [sky.sun_dir, o.sun_dir],
			"horizon": [sky.horizon, o.horizon], "zenith": [sky.zenith, o.zenith], "glow": [sky.glow, o.glow],
			"leaf_slope": [sky.leaf_slope, o.leaf_slope], "cloud0": [sky.cloud_colors[0], o.cloud_colors[0]],
			"cloud1": [sky.cloud_colors[1], o.cloud_colors[1]], "lantern": [sky.lantern, o.lantern_emissive],
			"tint": [sky.atmosphere_tint(0), o.tint],
		}
		if o.iron != null:
			rows["iron"] = [sky.night, o.iron]
		for k: String in rows:
			var d := _diff(rows[k][0], rows[k][1])
			worst = maxf(worst, d)
			if d > TOL:
				fails += 1
				print("FAIL %s %s godot=%s original=%s (%.5f)" % [h, k, rows[k][0], rows[k][1], d])
	var t0 := Time.get_ticks_usec()
	for i in 50:
		sky.compute(30.0, true)
	print("compute() %.2f ms each (128-px sky map)" % ((Time.get_ticks_usec() - t0) / 50000.0))
	print("sky golden: %d hours, worst %.6f, %d fail" % [g.hours.size(), worst, fails])
	quit(1 if fails > 0 else 0)


func _diff(a: Variant, b: Variant) -> float:
	if a is float or a is int:
		return absf(float(a) - float(b))
	var arr: Array = b
	var v: Array = []
	if a is Vector2:
		v = [a.x, a.y]
	elif a is Vector3:
		v = [a.x, a.y, a.z]
	var d := 0.0
	for i in v.size():
		d = maxf(d, absf(float(v[i]) - float(arr[i])) / (60.0 if absf(float(arr[i])) > 2.5 else 1.0))  # sun_offset: relative to its length 60
	return d
