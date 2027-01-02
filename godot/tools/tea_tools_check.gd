extends SceneTree
## issue 9 (차 도구): the eight Blender tools load, carry the common ink line, fit 문길's hand, keep the
## measures the scenes were built on, and stand in the game (찻자리, spring, 숯가마, 약초섬, the guests' whisk).
##   godot --headless --path . --script res://tools/tea_tools_check.gd -- --mode=play
## Prints ok/FAIL lines and "tea_tools_check ok", exits 1 on any failure.

var fails := 0
var g: Node
var n := 0


func ok(c: bool, what: String) -> void:
	print(("ok   " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _meshes(t: Node) -> Dictionary:
	var out := {}
	for mi: Node in t.find_children("*", "MeshInstance3D", true, false):
		if mi.name != &"toon hull":
			out[str(mi.name)] = mi
	return out


## Extent along `axis` of the vertices whose y lies in [lo, hi] (the part of a mesh a hand closes round).
func _span(mi: MeshInstance3D, axis: int, lo: float, hi: float) -> float:
	var a := INF
	var b := -INF
	for s in mi.mesh.get_surface_count():
		for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if v.y >= lo and v.y <= hi:
				a = minf(a, v[axis])
				b = maxf(b, v[axis])
	return b - a


func _tip(mi: MeshInstance3D) -> Vector3:  # the vertex furthest to -X (the kettle's spout)
	var best := Vector3(INF, 0, 0)
	for s in mi.mesh.get_surface_count():
		for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if v.x < best.x:
				best = v
	return best


func _initialize() -> void:
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)


func _process(_d: float) -> bool:
	n += 1
	if n < 12:
		return false
	# the tools themselves
	var bench := Node3D.new()
	root.add_child(bench)
	var hand := (load("res://assets/garden/hand.glb") as PackedScene).instantiate()
	var hm := hand.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var a := INF
	var b := -INF
	for s in hm.mesh.get_surface_count():
		for v: Vector3 in hm.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if v.z > 0.0 and v.z < 0.09:  # the palm and thumb (hand.glb: fingers along +z, the sleeve along -z)
				a = minf(a, v.x)
				b = maxf(b, v.x)
	var palm := b - a
	hand.free()
	ok(palm > 0.06 and palm < 0.11, "his hand (hand.glb) %.3f m across the palm" % palm)
	var parts := {}
	for name: String in TeaTools.NAMES:
		ok(ResourceLoader.exists(TeaTools.DIR % name), "tool_%s.glb is in the game" % name)
		var t := TeaTools.make(name, bench)
		var m := _meshes(t)
		var inked := 0
		for k: String in m:
			var h := (m[k] as Node).get_node_or_null("toon hull") as MeshInstance3D
			if h and h.material_override is ShaderMaterial and (h.material_override as ShaderMaterial).shader.code.contains("toon_ink"):
				inked += 1
			var pm := (m[k] as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
			ok(pm != null and pm.shader == MakingStage.PROP_SHADER, "%s/%s is lit like the world (the prop shader)" % [name, k])
		ok(m.size() > 0 and inked == m.size(), "%s: every part has the ink shell (%d/%d)" % [name, inked, m.size()])
		parts[name] = m
	# 문길's hand
	var bail: MeshInstance3D = parts.kettle.kettle_bail
	var grip := bail.get_aabb().size.z  # props-tripo: the bail swings in the spout's plane (X), as a real tetsubin's
	ok(grip >= 0.016 and grip <= 0.03, "kettle bail grip %.3f m thick: a hand closes round it (1.6-3 cm)" % grip)
	ok(bail.get_aabb().size.x >= palm, "kettle bail %.3f m across >= his hand %.3f m" % [bail.get_aabb().size.x, palm])
	var bar: MeshInstance3D = parts.bucket.bucket_bar
	ok(bar.get_aabb().size.y >= 0.016 and bar.get_aabb().size.y <= 0.03 and bar.get_aabb().size.x >= 2.0 * palm, "bucket bar %.3f m thick, %.3f m long: room for his hand" % [bar.get_aabb().size.y, bar.get_aabb().size.x])
	var handle := _span(parts.whisk.whisk, 0, -0.01, 0.1)
	ok(handle >= 0.012 and handle <= 0.03, "whisk handle %.3f m: held in the fingers" % handle)
	var basket: MeshInstance3D = parts.basket.basket
	ok(basket.get_aabb().size.y < 0.3 and basket.get_aabb().size.x > 2.0 * palm, "basket %.2f x %.2f m: carried by its loops" % [basket.get_aabb().size.x, basket.get_aabb().size.y])
	# the measures the scenes were built on
	var tip := _tip(parts.kettle.kettle)
	ok(absf(tip.x + 0.2) < 0.02 and absf(tip.y - 0.06) < 0.03, "kettle spout tip %s where 찻자리's pour stream starts (-0.2, 0.06, 0)" % tip)
	var body: AABB = (parts.bucket.bucket as MeshInstance3D).get_aabb()
	ok(absf(body.size.y - 0.35) < 0.02 and absf(body.size.x - 0.3) < 0.03, "bucket %.2f x %.2f m: the old bucket's size (the water disc, the carry)" % [body.size.x, body.size.y])
	var dome: AABB = (parts.kiln.kiln_dome as MeshInstance3D).get_aabb()
	ok(dome.size.x > 2.0 and dome.size.x < 2.4, "kiln dome %.2f m across: CharcoalKiln.solid's round (he walks round it)" % dome.size.x)
	bench.free()
	# in the game
	var names := {}
	for t: Node in g.find_children("tool_*", "", true, false):
		if t.get_parent().name == t.name:
			continue  # the glb's own root inside a made tool
		names[str(t.name)] = int(names.get(str(t.name), 0)) + 1
	print("     in the game: ", names)
	for k: String in ["tool_brazier", "tool_kettle", "tool_kiln", "tool_yoke", "tool_bucket"]:
		ok(names.has(k), "%s stands in the game" % k)
	ok(int(names.get("tool_basket", 0)) >= 2, "a basket at the 숯가마 and one by the 약초섬 tea bush")
	ok(int(names.get("tool_seedling", 0)) == 3, "three seedlings by the tea bush")
	# the whisk: in his hand only while he whisks
	var f3: Dictionary = Tour.world.places[3].fire
	var brew := BrewStage.new()
	g.add_child(brew)
	brew.setup(Vector3(float(f3.x), float(f3.y), float(f3.z)), g.baked)
	brew.set_ware({})
	var seen := {}
	for ph: String in ["heat", "steep", "whisk", "pour"]:
		brew.update({"phase": ph, "clock": 1.0, "tea": "matcha", "heat": 80}, 1.0 / 30.0, brew.body(), Vector3.RIGHT)
		seen[ph] = brew.whisk.visible
	ok(seen.whisk and not seen.heat and not seen.steep and not seen.pour, "the whisk shows only in the whisk phase %s" % seen)
	var rim := brew.table().y
	var wy := brew.whisk.global_position.y
	ok(wy > rim and wy - 0.085 < rim + 0.12, "the whisk stands in the bowl (handle %.2f m above the table)" % (wy - rim))
	brew.queue_free()
	print("tea_tools_check ok" if fails == 0 else "tea_tools_check FAILED (%d)" % fails)
	quit(1 if fails > 0 else 0)
	return true
