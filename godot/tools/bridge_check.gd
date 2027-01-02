extends SceneTree
## 끊긴 백합교 자리: the broken bridge loads inked and lit like the world; he walks from the meadow up the two steps along
## the deck and off the broken end, falls into the strait and swims; the piers stop the swimmer, the gap between them lets
## him through; from 이슬터 he climbs the far stair to the far end; the gap stays open both ways; the spears stand off the
## deck; the bridge is in no rebuild list. Prints the numbers for 운룡's dock and the 2-13 autoplay stand (REPORT).
##   godot --headless --path . --fixed-fps 60 --script res://tools/bridge_check.gd -- --mode=play
## Prints ok/FAIL lines and "bridge_check ok", exits 1 on any failure.

var fails := 0
var g: Node
var n := 0


func ok(c: bool, what: String) -> void:
	print(("ok   " if c else "FAIL ") + what)
	if not c:
		fails += 1


func _initialize() -> void:
	g = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	root.add_child(g)


func _put(p: Player, ground: int, along: float, across := 0.0) -> void:
	var w := BrokenBridge.world(across, along)
	p.ground = ground
	p.swim = false
	p.climb = false
	p.x = w.x
	p.z = w.z
	p.y = Terrain.height(ground, w.x, w.z)
	p.vx = 0.0
	p.vy = 0.0
	p.vz = 0.0


## Steps him with the stick pushed along the bridge (+1 towards 이슬터, -1 back); returns [along, y, ground, swim] per step.
## In the 390x844 frame by the field of view (a script run has no viewport for is_position_in_frustum).
func _seen(cam: Camera3D, at: Vector3) -> bool:
	var q := cam.global_transform.affine_inverse() * at
	var t := tan(deg_to_rad(cam.fov) * 0.5)
	return q.z < 0.0 and absf(q.y / -q.z) < t and absf(q.x / -q.z) < t * 390.0 / 844.0


func _walk(p: Player, dir: float, steps: int, across_aim := 0.0) -> Array:
	var d := BrokenBridge.world(0.0, 1.0) - BrokenBridge.world(0.0, 0.0)
	var s := BrokenBridge.world(1.0, 0.0) - BrokenBridge.world(0.0, 0.0)
	var out: Array = []
	for i: int in steps:
		var l := BrokenBridge.local(p.x, p.z)
		var v := Vector2(d.x, d.z) * dir + Vector2(s.x, s.z) * clampf(across_aim - l.x, -0.5, 0.5)
		v = v.normalized()
		Flight.step(p, 1.0 / 60.0, v.x, v.y)
		l = BrokenBridge.local(p.x, p.z)
		out.append([l.y, p.y, p.ground, p.swim, l.x])
	return out


func _process(_dt: float) -> bool:
	n += 1
	if n < 12:
		return false
	g.set_process(false)
	var b: BrokenBridge = g.get("bridge")
	ok(b != null and BrokenBridge.on, "BrokenBridge is attached to 솔재 and its decks are on")
	# inked and lit
	var parts := 0
	var inked := 0
	var lit := 0
	var names := []
	for mi: Node in b.find_children("*", "MeshInstance3D", true, false):
		if mi.name == &"toon hull":
			continue
		parts += 1
		names.append(str(mi.name))
		var h := mi.get_node_or_null("toon hull") as MeshInstance3D
		if h and h.material_override is ShaderMaterial and (h.material_override as ShaderMaterial).shader.code.contains("toon_ink"):
			inked += 1
		var pm := (mi as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial
		if pm and pm.shader == MakingStage.PROP_SHADER:
			lit += 1
	ok(parts >= 12 and inked == parts and lit == parts, "broken_bridge.glb: %d parts, %d inked, %d lit (%s)" % [parts, inked, lit, ", ".join(names)])
	ok(b._sway.size() >= 7, "%d banners and cut ropes move in the wind" % b._sway.size())
	# the decks in Terrain
	var worst := 0.0
	for k: int in 30:
		var a := -0.4 + k * 0.22
		var w := BrokenBridge.world(0.0, a)
		worst = maxf(worst, absf(Terrain.height(0, w.x, w.z) - (BrokenBridge.DECK_Y if a <= 6.4 else BrokenBridge.DECK_Y - 0.1 - 0.12 * (a - 6.4))))
		if Terrain.gap(0, w.x, w.z) > 0.0:
			worst = 99.0
	ok(worst < 0.6, "the 솔재 deck holds from the steps to the broken end (worst %.2f m off the slabs)" % worst)
	var open := true
	for k: int in 16:
		var a := BrokenBridge.NEAR_WALK + 0.1 + k * 0.28
		var w := BrokenBridge.world(0.0, a)
		if a < BrokenBridge.FAR_WALK - 0.05 and (Terrain.gap(0, w.x, w.z) <= 0.0 or Terrain.gap(1, w.x, w.z) <= 0.0):
			open = false
	ok(open, "the gap %.1f .. %.1f m along is open (nobody walks across)" % [BrokenBridge.NEAR_WALK, BrokenBridge.FAR_WALK])
	var e := BrokenBridge.world(0.0, BrokenBridge.STAIR_END - 0.1)
	var land := Terrain.height0(1, e.x, e.z)
	var stair := BrokenBridge.DECK_Y - 0.66 * (BrokenBridge.STAIR_END - 0.1 - BrokenBridge.STAIR)
	ok(Terrain.gap(1, e.x, e.z) - BrokenBridge.deck_gap(1, e.x, e.z) < 0.0 and absf(stair - land) < 0.7, "the far stair comes down onto 이슬터 (%.2f stair, %.2f ground)" % [stair, land])
	# the walk off the end
	var p: Player = g.player
	_put(p, 0, -4.0)
	var path := _walk(p, 1.0, 60 * 12)
	var jump := 0.0
	var last_on := -9.0
	var fell := -1
	var swam := -1
	for i: int in path.size():
		var r: Array = path[i]
		if int(r[2]) == 0:
			last_on = float(r[0])
			if i > 0 and int(path[i - 1][2]) == 0:
				jump = maxf(jump, absf(float(r[1]) - float(path[i - 1][1])))
		if fell < 0 and int(r[2]) < 0:
			fell = i
		if swam < 0 and bool(r[3]):
			swam = i
	ok(jump < 0.2, "along the deck his feet never jump (%.3f m per step at most)" % jump)
	ok(last_on > BrokenBridge.NEAR_WALK - 0.6 and last_on <= BrokenBridge.NEAR_WALK + 0.3, "he walks out to the last plank (%.2f m along) before it lets him go" % last_on)
	ok(fell > 0 and swam > fell, "he falls off the broken end (step %d) and swims in the strait (step %d)" % [fell, swam])
	# a run off the end at the fastest tune (tune_house: hero.speed 1.15): he must not carry over the gap onto the far planks
	var was := Tune.speed
	for sp: float in [1.15, 1.6]:
		Tune.speed = sp
		_put(p, 0, 3.0)
		var run := _walk(p, 1.0, 60 * 8)
		var landed_far := false
		for r: Array in run:
			if int(r[2]) == 1:
				landed_far = true
		ok(not landed_far and bool(run[run.size() - 1][3]), "running off the end at speed %.2f he drops into the strait, not onto the far planks" % sp)
	Tune.speed = was
	# the swimmer and the piers
	var s0 := BrokenBridge.world(0.0, 10.0)
	for pier: Array in BrokenBridge.PIERS:
		if float(pier[0]) > 15.0:
			continue
		var c := BrokenBridge.world(0.0, float(pier[0]))
		p.swim = true
		p.ground = -1
		p.y = -15.9
		var from := BrokenBridge.world(7.0, float(pier[0]))  # from the open sea (+X): 이슬터's cliff stands a metre off the stump's -X face
		p.x = from.x
		p.z = from.z
		p.vx = 0.0
		p.vz = 0.0
		var inside := false
		var dir := Vector2(c.x - from.x, c.z - from.z).normalized()
		for i: int in 60 * 6:
			Flight.step(p, 1.0 / 60.0, dir.x, dir.y)
			var l := BrokenBridge.local(p.x, p.z)
			if absf(l.x) < float(pier[1]) - 0.05 and absf(l.y - float(pier[0])) < float(pier[2]) - 0.05:
				inside = true
		ok(not inside and p.swim, "the swimmer goes round the pier at %.1f m along, not through it" % float(pier[0]))
	p.swim = true
	p.ground = -1
	p.y = -15.9
	var f2 := BrokenBridge.world(8.0, 7.9)  # from the open sea under the deck towards the strait (이슬터's cliff is some 4 m past the -X edge here)
	p.x = f2.x
	p.z = f2.z
	var crossed := false
	for i: int in 60 * 5:
		var d2 := (BrokenBridge.world(-7.0, 7.9) - BrokenBridge.world(7.0, 7.9)).normalized()
		Flight.step(p, 1.0 / 60.0, d2.x, d2.z)
		if BrokenBridge.local(p.x, p.z).x < -2.8:
			crossed = true
	ok(crossed, "between the near pier and the stump he swims under the bridge from the sea into the strait (%s)" % str(s0))
	# from 이슬터 up the stair to the far end
	_put(p, 1, BrokenBridge.STAIR_END + 1.2)
	var back := _walk(p, -1.0, 60 * 10)
	var far_last := 99.0
	var top := -99.0
	for r: Array in back:
		if int(r[2]) == 1:
			far_last = minf(far_last, float(r[0]))
			top = maxf(top, float(r[1]))
	ok(absf(top - BrokenBridge.DECK_Y) < 0.3 and far_last < BrokenBridge.FAR_WALK + 0.6 and far_last >= BrokenBridge.FAR_WALK - 0.3, "from 이슬터 he climbs the stair to the far end (top %.2f, last plank %.2f m along)" % [top, far_last])
	# the spears off the deck; not rebuilt
	var sp := BrokenBridge.local(WarTraces.SPEARS.x, WarTraces.SPEARS.z)
	var head := BrokenBridge.world(0.0, -2.0)
	var away := Vector2(WarTraces.SPEARS.x - head.x, WarTraces.SPEARS.z - head.z).length()
	ok(away > 8.0 and sp.y < BrokenBridge.VIEW_FROM, "the spears stand away down the path, %.1f m from the bridgehead's steps (no 묵념 by the bridge)" % away)
	# the camera by the bridgehead: he walks up from the meadow with the camera looking at the ground; it turns to the bridge
	var cam: Camera3D = g.cam
	_put(p, 0, -12.0)
	p.yaw = BrokenBridge.TURN  # the boom in front of him, looking back at the meadow
	p.pitch = 0.9
	for i: int in 60 * 7:
		if BrokenBridge.local(p.x, p.z).y < 1.5:  # up the steps and onto the deck, then he stands
			_walk(p, 1.0, 1)
		b.frame_camera(p, 1.0 / 60.0)
		p.place_camera(cam, 390.0 / 844.0)
	var fwd := -cam.global_transform.basis.z
	var along := BrokenBridge.world(0.0, 1.0) - BrokenBridge.world(0.0, 0.0)
	var tower := BrokenBridge.world(0.0, 13.6, -1.0)
	var gap := BrokenBridge.world(0.0, 9.5, -1.5)
	ok(fwd.dot(along) > 0.85 and fwd.y > -0.4 and _seen(cam, tower) and _seen(cam, gap), "at the bridgehead the camera looks along the bridge: the gap and the far tower in frame (forward·along %.2f, down %.2f, tower %s, gap %s)" % [fwd.dot(along), fwd.y, _seen(cam, tower), _seen(cam, gap)])
	# the faller past the far tower and the swimmer at its foot: the camera stays out of the stone
	var inside := 0
	for pos: Array in [[0.0, 12.2, -8.0, false], [0.0, 12.6, -44.9, true], [-1.0, 10.0, -44.9, true], [3.6, 5.8, -44.9, true]]:
		var w := BrokenBridge.world(float(pos[0]), float(pos[1]), float(pos[2]))
		p.x = w.x
		p.z = w.z
		p.y = w.y
		p.ground = -1
		p.swim = bool(pos[3])
		for yy: float in [0.0, 1.2, 2.4, -1.2, 3.0]:
			p.yaw = BrokenBridge.TURN + PI + yy
			p.place_camera(cam, 390.0 / 844.0)
			b.clear_camera(cam, p)
			if BrokenBridge._in_stone(BrokenBridge.stone(), cam.global_position, 0.0):
				inside += 1
	p.swim = false
	ok(inside == 0, "falling past the tower and swimming at the piers' feet the camera is never inside the stone (%d of 20 inside)" % inside)
	# a drag takes it back: he turns the camera away and it stays where he put it for a while
	_put(p, 0, 2.0)
	for i: int in 60 * 4:  # past the 3 s the stone test's yaw changes held it off
		b.frame_camera(p, 1.0 / 60.0)
	p.yaw += 1.2
	var mine := p.yaw
	for i: int in 60:
		b.frame_camera(p, 1.0 / 60.0)
	ok(absf(angle_difference(mine, p.yaw)) < 0.01, "after a drag the camera stays where the player put it")
	var rebuild := FileAccess.get_file_as_string("res://systems/rebuild/rebuild_view.gd")
	ok(not rebuild.contains("bridge") and not rebuild.contains("BrokenBridge"), "RebuildView has no bridge stage (never rebuilt)")
	# the numbers for the REPORT
	var st := BrokenBridge.stand_point()
	var mid := BrokenBridge.gap_middle()
	var near_tip := BrokenBridge.world(0.0, BrokenBridge.NEAR_WALK)
	var far_tip := BrokenBridge.world(0.0, BrokenBridge.FAR_WALK)
	print("REPORT stand (2-13) world ", st, " heading ", BrokenBridge.TURN, " uv ", Anhaesan.uv(st.x, st.z))
	print("REPORT gap middle world ", mid, " uv ", Anhaesan.uv(mid.x, mid.z))
	print("REPORT near tip ", near_tip, " uv ", Anhaesan.uv(near_tip.x, near_tip.z), " far tip ", far_tip, " uv ", Anhaesan.uv(far_tip.x, far_tip.z))
	print("REPORT bridge axis in uv: ", Anhaesan.uv(far_tip.x, far_tip.z) - Anhaesan.uv(near_tip.x, near_tip.z))
	print("bridge_check ok" if fails == 0 else "bridge_check FAIL %d" % fails)
	quit(1 if fails > 0 else 0)
	return true
