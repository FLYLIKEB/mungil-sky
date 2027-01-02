extends Node
## ride-giant 시안 driver (web or desktop): the game with the cloud sea and a RideGiant at the 안개산 summit.
##   --ride=shots : (가) 운룡, (나) 근두운, each from far and from his back. Prints "SHOT <name>" and
##                  holds the frame HOLD s (the web recorder screenshots on that line).
##   --ride=demo [--look=dragon|cloud] : call, the sign in the clouds, the pass, the leap on, steering
##                  (turn, dive under, climb), the leap off into the game's glide. Prints "RIDE <step>".
##   --ride=check : the game's own RidePlay through its buttons: call, mount, steer out over the cloud
##                  sea, leap off far from every island; prints "RIDE CHECK ..." (the glide carries on).
##   --ride=tour  : ▷ 자동 with the 운룡 errand first (from 솔재's fire): walk up, call, ride, leap, land.
##                  Prints "RIDE TOUR ..." each change. Faster with --fixed-fps 30.
##   --ride=story --scene=glimpse|drink|dock|gate : one story place (ride_story.json) with the save set
##                  for it; prints "RIDE story-<step>".  --ride_stage=glimpse|drink|dock|open|gate sets
##                  the save for any mode (default open: the call works).
##   --ride=play  : no script: the game's own RidePlay (E / #use on the summit calls, jump near the
##                  back mounts, the stick steers, jump leaps off).
## Boot opens this instead of game/soljae.tscn when --ride is given (patches/boot.gd.patch).

const HOLD := 2.5

var game: Node
var giant: RideGiant
var sea: CloudSea
var summit := Vector3.ZERO
var mode := ""
var _clock := 0.0
var _cam_mode := ""  # "" game camera | ride | watch | far | fixed
var _fixed := Transform3D()
var _watch := Vector3.INF  # the waiting camera's own eye (the game moves cam every frame before this)
var _steer_script := Vector2.ZERO
var _frozen := false  # shots: the giant holds still between frames


func _ready() -> void:
	process_priority = 1000  # after the game: its camera, its hero
	mode = Probe.value("ride", "play")
	game = (load("res://game/soljae.tscn") as PackedScene).instantiate()
	add_child(game)
	var top := Anhaesan.world(Anhaesan.PEAK_U + 1.0, 0.0)
	summit = Vector3(top.x, Terrain.height(0, top.x, top.y), top.y)
	await _frames(10)
	var rp := game.get("ride") as RidePlay  # the game's own 운룡 (systems/ride/ride_play.gd)
	summit = rp.summit
	giant = rp.giant
	sea = rp.sea
	if not mode in ["play", "check", "tour", "story"]:
		rp.set_process(false)  # the script drives it here
	_set_stage(Probe.value("ride_stage", "open"))
	_stand()
	match mode:
		"shots":
			await _shots()
		"demo":
			await _demo()
		"check":
			await _check()
		"tour":
			await _tour()
		"story":
			await _story_run(Probe.value("scene", "glimpse"))
		"probe":  # heights along the 다원 creek and the spur (ride_story.json places)
			var st := Anhaesan.site()
			for x: int in [-10, -14, -18, -22, -26, -30, -34, 10, 14, 18, 22, 26, 30]:
				var w := st * Vector3(x, 0, 15)
				print("PROBE creek x=%d world=(%.1f,%.1f) uv=%s h=%.1f" % [x, w.x, w.z, Anhaesan.uv(w.x, w.z), Terrain.height(0, w.x, w.z)])
			for u: int in [60, 80, 104, 107, 110, 114, 118, 122, 130]:
				var row := ""
				for v: int in [-18, -14, -10, -6, 0, 6, 10, 14, 18]:
					var q := Anhaesan.world(u, v)
					row += "v%d:%.1f " % [v, Terrain.height(0, q.x, q.y)]
				print("PROBE u%d %s" % [u, row])
			get_tree().quit()
		"play":
			if Probe.value("watch") == "1":
				await _watch_play()


func _make(_kind: String) -> void:
	pass  # the game's RidePlay made it


## 문길 on the summit, the camera over his shoulder towards the cloud sea.
func _stand() -> void:
	var p: Player = game.player
	p.x = summit.x
	p.y = summit.y
	p.z = summit.z
	p.vx = 0.0
	p.vy = 0.0
	p.vz = 0.0
	p.ground = 0
	p.home = 0
	p.glide = false
	var look := atan2(giant.centre.x - summit.x, giant.centre.z - summit.z)
	p.yaw = look + PI
	p.heading = look
	p.pitch = 0.18


func _process(dt: float) -> void:
	if giant == null:
		return
	_clock += dt
	if mode in ["play", "check", "tour", "story"]:
		return  # RidePlay plays it (the game's own buttons)
	giant.steer = _steer_script
	giant.update(0.0 if _frozen else dt)
	sea.part(giant.spine, 7.5 if giant.look is RideDragonLook else 10.0)
	var hero: Node3D = game.get("hero")
	if giant.riding():
		hero.global_transform = Transform3D(Basis.from_euler(Vector3(giant.rider_tilt.x, giant.rider_yaw, giant.rider_tilt.z), EULER_ORDER_YXZ), giant.rider_at)
		giant.pose(game.get("rig") as HeroRig)
		if _cam_mode == "ride":
			giant.camera(game.get("cam") as Camera3D, dt, giant.cam_far)
	var cam := game.get("cam") as Camera3D
	match _cam_mode:
		"watch":  # from behind him, over the clouds toward the furrow and the back coming
			var b := giant.back().origin
			var out := ((giant.centre - summit) * Vector3(1, 0, 1)).normalized()
			var along := Vector3(-out.z, 0, out.x)
			var eye := summit + out * 10.0 + along * 16.0 + Vector3(0, 5.0, 0)  # out past the summit's edge, clear of its pines
			_watch = eye if _watch == Vector3.INF else _watch.lerp(eye, 1.0 - exp(-3.0 * dt))
			cam.global_position = _watch
			cam.look_at(summit.lerp(b, 0.6) + Vector3(0, -1.0, 0), Vector3.UP)
		"fixed":
			cam.global_transform = _fixed


func _leave() -> void:
	giant.leap_off()
	var p: Player = game.player
	p.yaw = p.heading + PI  # the game camera picks up from behind him
	p.pitch = 0.25


## Run the giant on (no frames drawn) until its back is `metres` from the summit on the pass.
func _skip_to_pass(metres: float) -> void:
	giant.call_to(summit)
	for i in 6000:
		giant.update(1.0 / 30.0)
		if giant.back().origin.distance_to(summit) < metres and giant.state == "come":
			return


func _shots() -> void:
	var p: Player = game.player
	var cam := game.get("cam") as Camera3D
	_make("dragon")
	_stand()
	giant.call_to(summit)
	for i in 6000:  # on the pass, the head going by him
		giant.update(1.0 / 30.0)
		if giant.state == "come" and (giant.head - summit).dot(_along()) > 14.0 and giant.head.distance_to(summit) < 40.0:
			break
	_frozen = true
	var out := Vector3(giant.centre.x - summit.x, 0, giant.centre.z - summit.z).normalized()
	var hf: Vector3
	var face: Vector3
	_frozen = false
	_cam_mode = ""
	for i in 3000:
		giant.update(1.0 / 30.0)
		if giant.reach(p) < RideGiant.REACH:
			break
	giant.mount(p)
	for i in 24:  # past the leap; he kneels on the back, right by the summit
		giant.update(1.0 / 30.0)
	_frozen = true
	var b := giant.back()
	var flat := Vector3(giant.forward.x, 0, giant.forward.z).normalized()
	var mid := giant.spine[giant.count / 2]  # the whole body from the cloud side, low: the back's waves against the sky
	_fixed = _look(mid + out * 95.0 + flat * 10.0 + Vector3(0, -1.0, 0), mid + flat * 8.0 + Vector3(0, 1.0, 0))
	await _hold("ryu-far")
	# size: from beside the back, him kneeling small on it, the head and neck ahead
	var side := b.basis.x * signf(b.basis.x.dot(out) + 1e-3)  # the cloud side, away from the summit
	_fixed = _look(b.origin + side * 26.0 + Vector3(0, 12.0, 0) - flat * 8.0, b.origin + flat * 4.0)
	await _hold("ryu-size")
	for i in 100:  # carried off the summit (its pines) out over the cloud sea
		giant.update(1.0 / 30.0)
	_cam_mode = "ride"
	giant.cam_far = 0.9
	giant.camera(cam, 0.0)
	await _frames(20)
	print("SHOT ryu-back")
	await get_tree().create_timer(HOLD).timeout
	b = giant.back()  # grip: his hands in the mane, his knees on the scales, from the side
	_fixed = _look(b.origin + b.basis.x * 2.6 + b.basis.z * 2.2 + b.basis.y * 1.2, b.origin + b.basis.y * 0.5 + b.basis.z * 0.35)  # a little ahead: his fists round the lock
	await _hold("ryu-grip")
	hf = (giant.spine[0] - giant.spine[1]).normalized()  # face: in front of the head, out over the clouds
	face = giant.spine[0] + hf * 4.0
	var hs := hf.cross(Vector3.UP).normalized()
	_fixed = _look(face + hf * 15.0 + hs * 7.0 + Vector3(0, 1.5, 0), face + Vector3(0, 0.6, 0))
	await _hold("ryu-face")
	_frozen = false
	print("RIDE SHOTS DONE")
	if not OS.has_feature("web"):
		get_tree().quit()


func _along() -> Vector3:
	var out := Vector3(giant.centre.x - summit.x, 0, giant.centre.z - summit.z).normalized()
	return Vector3(-out.z, 0, out.x)


func _look(eye: Vector3, at: Vector3) -> Transform3D:
	return Transform3D.IDENTITY.translated(eye).looking_at(at, Vector3.UP)


func _hold(name: String) -> void:
	_cam_mode = "fixed"
	await _frames(20)
	print("SHOT " + name)
	await get_tree().create_timer(HOLD).timeout


func _demo() -> void:
	var p: Player = game.player
	_stand()
	_cam_mode = "watch"
	await _frames(20)
	print("RIDE call")
	giant.call_to(summit)
	for i in 6000:  # the long approach is mostly under the clouds: start it ~7 s out
		giant.update(1.0 / 30.0)
		if giant.back().origin.distance_to(summit) < 115.0:
			break
	await _wait(func() -> bool: return giant.reach(p) < RideGiant.REACH or giant.state != "come", 30.0)
	print("RIDE mount")
	giant.mount(p)
	await get_tree().create_timer(1.4).timeout
	_cam_mode = "ride"
	print("RIDE steer")
	await get_tree().create_timer(2.0).timeout
	_steer_script = Vector2(-1.0, 0.0)
	await get_tree().create_timer(2.5).timeout
	print("RIDE dive")
	_steer_script = Vector2(0.0, -1.0)
	await get_tree().create_timer(3.0).timeout
	print("RIDE rise")
	_steer_script = Vector2(0.0, 1.0)
	await get_tree().create_timer(3.0).timeout
	print("RIDE home")  # towards 솔재: leap off within its reach so the game's glide carries on
	var t0 := _clock
	while _clock - t0 < 30.0:
		var to := Vector3(-giant.head.x, 0, -giant.head.z)
		var want := atan2(to.x, to.z)
		var have := atan2(giant.forward.x, giant.forward.z)
		var d := wrapf(want - have, -PI, PI)
		_steer_script = Vector2(clampf(-d * 2.0, -1.0, 1.0), clampf((58.0 - giant.head.y) * 0.1, -1.0, 1.0))
		var b := giant.back().origin
		if Vector2(b.x, b.z).length() < 55.0:
			break
		await get_tree().process_frame
	print("RIDE leap")
	_cam_mode = ""
	_leave()
	await get_tree().create_timer(5.0).timeout
	print("RIDE DONE ground=%d glide=%s y=%.1f" % [p.ground, p.glide, p.y])
	if not OS.has_feature("web"):
		get_tree().quit()


func _wait(done: Callable, limit: float) -> void:
	var t0 := _clock
	while not done.call() and _clock - t0 < limit:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check() -> void:
	var p: Player = game.player
	var rp := game.get("ride") as RidePlay
	var home := Vector3(p.x, p.y, p.z)
	print("RIDE CHECK can_call=%s" % rp.can_call(p))
	game.call(&"_interact")
	print("RIDE CHECK called state=%s" % giant.state)
	await _wait(func() -> bool: return giant.state == "come" and giant.reach(p) < giant.reach_m, 90.0)
	game.call(&"_jump")
	print("RIDE CHECK mounted=%s" % giant.riding())
	await get_tree().create_timer(2.0).timeout
	GameInput.touch_move = Vector2(0.0, 0.3)
	var t0 := _clock
	while _clock - t0 < 40.0:  # out over the clouds, away from every island
		var far := true
		for i in Terrain.ISLANDS.size():
			var a := Terrain.island(i)
			if Vector2(p.x - a.x, p.z - a.z).length() < 110.0:
				far = false
		if far:
			break
		var out := Vector3(giant.head.x - giant.centre.x, 0, giant.head.z - giant.centre.z)
		var want := atan2(giant.head.x, giant.head.z)  # away from 솔재 (the origin)
		var have := atan2(giant.forward.x, giant.forward.z)
		GameInput.touch_move = Vector2(clampf(-wrapf(want - have, -PI, PI) * 2.0, -1, 1), 0.2 if out.length() >= 0.0 else 0.0)
		await get_tree().process_frame
	GameInput.touch_move = Vector2.ZERO
	var at := Vector3(p.x, p.y, p.z)
	game.call(&"_jump")
	print("RIDE CHECK leapt riding=%s glide=%s ride_glide=%s at=%s" % [giant.riding(), p.glide, p.ride_glide, at])
	var rescued := false
	t0 = _clock
	while _clock - t0 < 6.0:
		if Vector3(p.x, p.y, p.z).distance_to(home) < 30.0 and p.ground >= 0:
			rescued = true
		await get_tree().process_frame
	var j: Dictionary = game.get("journey")
	print("RIDE CHECK after 6 s: ground=%d glide=%s y=%.1f moved=%.1f rescued=%s saved=%s" % [p.ground, p.glide, p.y, Vector3(p.x, p.y, p.z).distance_to(at), rescued, j.get("ride")])
	if not OS.has_feature("web"):
		get_tree().quit()


func _tour() -> void:
	var p: Player = game.player
	var tour := game.get("tour") as Tour
	Flight.reset(p, 0, 0)
	game.call(&"_toggle_tour", true)
	await _frames(3)
	var st := str(Probe.value("ride_stage", "open"))
	if st in ["glimpse", "drink"]:  # the early scenes come by themselves on the 안개산 errands (no 운룡 errand yet)
		await _tour_story(p, tour, st)
		return
	tour.tasks.assign(["운룡", "출발"])
	var seen := ""
	var rode := false
	var t0 := _clock
	while _clock - t0 < 200.0:
		var ph := _phase(p)
		if ph != seen:
			seen = ph
			print("RIDE tour-%s t=%.1f at=(%.0f, %.0f, %.0f) label=%s" % [ph, _clock - t0, p.x, p.y, p.z, tour.label])
		_fps(ph)
		rode = rode or giant.riding()
		if rode and not giant.riding() and p.ground >= 0:
			break
		await get_tree().process_frame
	await get_tree().create_timer(1.5).timeout
	_fps_report()
	print("RIDE TOUR DONE rode=%s ground=%d t=%.1f skipped=%s" % [rode, p.ground, _clock - t0, tour.ext.skipped.slice(-3) if tour.ext else []])
	if not OS.has_feature("web"):
		get_tree().quit()


## --ride=tour --ride_stage=glimpse|drink: the tour on its 안개산 errands; prints each story scene as it plays.
func _tour_story(p: Player, tour: Tour, st: String) -> void:
	var rp := game.get("ride") as RidePlay
	tour.tasks.assign(str(Probe.value("tasks", "만남 · 안개산,물 긷기 · 안개산,출발")).split(","))
	var t0 := _clock
	var was := ""
	var shown := false
	while _clock - t0 < float(Probe.value("secs", "300")):
		var now := "%s/%s/%s" % [rp._scene, giant.state, giant.holding]
		if now != was:
			was = now
			print("RIDE tour-story %s t=%.1f at=(%.0f, %.0f, %.0f) label=%s" % [now, _clock - t0, p.x, p.y, p.z, tour.label])
		shown = shown or (rp._scene == st and (st == "glimpse" and rp._glimpse_near(p) != Vector3.INF or giant.state == "hold"))
		if shown and giant.state == "rest":
			break
		await get_tree().process_frame
	print("RIDE TOUR-STORY DONE stage=%s shown=%s t=%.1f" % [st, shown, _clock - t0])
	if not OS.has_feature("web"):
		get_tree().quit()


## Where the ride is, for prints and the speed table.
func _phase(p: Player) -> String:
	var rp := game.get("ride") as RidePlay
	if giant.riding():
		return "ride"
	if p.ride_glide:
		return "glide"
	if giant.state == "come":
		return "near" if giant.back().origin.distance_to(Vector3(p.x, p.y, p.z)) < RidePlay.NEAR_CAM else "wait"
	return rp._auto if rp._auto != "" else "walk" if mode == "tour" else "stand"


var _dts := {}  # phase -> frame times (ms)


func _fps(ph: String) -> void:
	if not _dts.has(ph):
		_dts[ph] = []  # (a plain Array: a packed one here would be appended to as a copy)
	(_dts[ph] as Array).append(get_process_delta_time() * 1000.0)


func _fps_report() -> void:
	for ph: String in _dts:
		var a := (_dts[ph] as Array)
		if a.size() < 10:
			continue
		var b := a.duplicate()
		b.sort()
		print("RIDEFPS %s frames=%d median_ms=%.1f p90_ms=%.1f worst_ms=%.1f fps=%.0f" % [ph, b.size(), b[b.size() / 2], b[int(b.size() * 0.9)], b[b.size() - 1], 1000.0 / b[b.size() / 2]])


## --ride=play on the web: state prints for the touch test (tools/ride_web.cjs touch).
func _watch_play() -> void:
	var p: Player = game.player
	await _frames(30)
	print("RIDE ready can_call=%s" % (game.get("ride") as RidePlay).can_call(p))
	var seen := ""
	var rode := false
	var t0 := _clock
	var left := -1.0
	while _clock - t0 < 180.0:
		var ph := _phase(p)
		if giant.state == "come" and giant.reach(p) < giant.reach_m:
			ph = "reach"
		if ph != seen:
			seen = ph
			print("RIDE play-%s t=%.1f" % [ph, _clock - t0])
		_fps(ph)
		rode = rode or giant.riding()
		if rode and not giant.riding() and left < 0.0:
			left = _clock
		if left > 0.0 and _clock - left > 6.0:
			break
		await get_tree().process_frame
	_fps_report()
	print("RIDE PLAY DONE rode=%s ground=%d glide=%s y=%.1f" % [rode, p.ground, p.glide, p.y])


## The save and the session as the story would leave them (only for these test runs).
func _set_stage(st: String) -> void:
	var j: Dictionary = game.get("journey")
	var cast: Cast = game.get("cast")
	var full := func(id: String) -> void:
		if cast and not cast.person(id).is_empty():
			cast.progress[id] = (cast.person(id).talk as Array).size()
	j.erase("ride")
	j.erase("introduced")
	if cast:
		cast.progress.erase("sanha")
		cast.progress.erase("mujin")
	if j.get("duels") is Dictionary:
		(j.duels as Dictionary).erase("mujin")
	if st in ["drink", "dock", "open", "gate"]:
		full.call("sanha")
	if st in ["dock", "open", "gate"]:
		full.call("mujin")
		if not j.get("duels") is Dictionary:
			j["duels"] = {}
		(j.duels as Dictionary)["mujin"] = true
	if st in ["open", "gate"]:
		j["ride"] = {"opened": true}
	if st == "gate":
		j["introduced"] = true
	print("RIDE-STAGE %s -> %s" % [st, (game.get("ride") as RidePlay).stage()])
	if cast and Probe.value("reload", "") == "1":  # the session's memory gone, only the save's castHeard left
		var linked := j.get("castHeard") is Dictionary and is_same(cast.progress, j.castHeard)
		var keep := cast.progress
		cast.progress = {}
		print("RIDE-RELOAD linked=%s castHeard=%s stage=%s" % [linked, j.get("castHeard"), (game.get("ride") as RidePlay).stage()])
		cast.progress = keep


func _put(w: Vector3, face: Vector3) -> void:
	var p: Player = game.player
	p.x = w.x
	p.y = w.y
	p.z = w.z
	p.vx = 0.0
	p.vy = 0.0
	p.vz = 0.0
	p.ground = 0
	p.home = 0
	p.glide = false
	p.heading = atan2(face.x - w.x, face.z - w.z)
	p.yaw = p.heading + PI
	p.pitch = 0.2


func _story_run(scene: String) -> void:
	var p: Player = game.player
	var rp := game.get("ride") as RidePlay
	_set_stage({"glimpse": "glimpse", "drink": "drink", "dock": "dock", "gate": "gate"}[scene])
	var t0 := _clock
	match scene:
		"glimpse":
			_put(rp._at([126.0, 8.0]), rp._uv(150, -6, CloudSea.TOP))
			await _wait(func() -> bool: return giant.state == "swim", 10.0)
			print("RIDE story-glimpse-start t=%.1f" % (_clock - t0))
			await _wait(func() -> bool: return rp._glimpse_near(p) != Vector3.INF, 40.0)
			await get_tree().create_timer(1.0).timeout
			print("RIDE story-glimpse-seen t=%.1f back=%s" % [_clock - t0, rp._glimpse_near(p)])
			print("RIDE glimpse-cam %s me=%s seen=%.1f state=%s scene=%s" % [(game.get("cam") as Camera3D).global_position, Vector3(p.x, p.y, p.z), rp._glimpse_seen, giant.state, rp._scene])
			await _wait(func() -> bool: return giant.state == "rest", 60.0)
			print("RIDE story-glimpse-gone t=%.1f can_call=%s" % [_clock - t0, rp.can_call(p)])
		"drink":
			var d: Vector3 = rp._creek_point(rp._at(rp.story.drink.at_uv), 0.0)  # where it drinks (the creek)
			var st := rp._at([74.0, -4.0])
			var away := Vector3(st.x - d.x, 0.0, st.z - d.z).normalized()
			st = Vector3(d.x + away.x * 22.0, 0.0, d.z + away.z * 22.0)
			st.y = Terrain.height(0, st.x, st.z)
			_put(st, d)
			await _wait(func() -> bool: return giant.state == "hold", 60.0)
			print("RIDE story-drink-arrived t=%.1f head=%s state=%s" % [_clock - t0, giant.head, giant.state])
			await get_tree().create_timer(3.0).timeout
			print("RIDE story-drink-drinking t=%.1f" % (_clock - t0))
			print("RIDE drink-cam %s head=%s fwd=%s" % [(game.get("cam") as Camera3D).global_position, giant.head, giant.forward])
			GameInput.touch_move = Vector2(0, 1)  # he walks up to it
			await _wait(func() -> bool: return giant.state != "hold", 20.0)
			GameInput.touch_move = Vector2.ZERO
			print("RIDE story-drink-passing t=%.1f state=%s can_call=%s" % [_clock - t0, giant.state, rp.can_call(p)])
			await get_tree().create_timer(2.5).timeout
			print("RIDE story-drink-past t=%.1f" % (_clock - t0))
		"dock":
			var sp: Vector3 = rp._dock_stand()
			_put(sp, rp._dock_frame()[0])
			await _wait(func() -> bool: return giant.state == "hold", 60.0)
			print("RIDE story-dock-arrived t=%.1f reach=%.1f back=%s me=%s head=%s len=%.0f" % [_clock - t0, giant.reach(p), giant.back().origin, Vector3(p.x, p.y, p.z), giant.head, giant.length])
			print("RIDE dock-cam %s pick=%s" % [(game.get("cam") as Camera3D).global_position, rp._pick_eye])
			await get_tree().create_timer(3.0).timeout
			print("RIDE dock-cam %s pick=%s" % [(game.get("cam") as Camera3D).global_position, rp._pick_eye])
			print("RIDE story-dock-waiting t=%.1f mountable=%s" % [_clock - t0, rp.mountable(p)])
			game.call(&"_jump")
			await get_tree().create_timer(2.0).timeout
			print("RIDE story-dock-mounted t=%.1f riding=%s opened=%s" % [_clock - t0, giant.riding(), rp.opened()])
			await get_tree().create_timer(3.0).timeout
			print("RIDE story-dock-riding t=%.1f" % (_clock - t0))
		"gate":
			var done := [false]
			_put(rp._at([110.0, 8.0]), rp._at([120.0, 20.0]))
			print("RIDE story-gate-ask ok=%s" % rp.carry_to_gate(p, func() -> void: done[0] = true))
			await _wait(func() -> bool: return giant.riding(), 90.0)
			print("RIDE story-gate-on t=%.1f" % (_clock - t0))
			await _wait(func() -> bool: return done[0], 90.0)
			print("RIDE story-gate-down t=%.1f at=(%.1f, %.1f, %.1f) ground=%d" % [_clock - t0, p.x, p.y, p.z, p.ground])
	print("RIDE STORY DONE %s" % scene)
	if not OS.has_feature("web"):
		get_tree().quit()
