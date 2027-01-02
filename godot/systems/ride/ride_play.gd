# New (ride-giant), no original: 운룡 in the game and in the story. Calling it from the 안개산 summit,
# riding it over the cloud sea, leaping off into the game's own glide; touch, sound, tune (ride.*),
# save, autoplay, and the four places it comes into the story (ride_story.json, MASTER.md 5장).
class_name RidePlay
extends Node
## Added by soljae (attach); runs after the game each frame (process_priority), so its camera and his
## kneeling pose sit over the game's own. The game hands it the two buttons it already has:
##   use (E / #use) on the summit calls (once it is open); the HUD shows a cloud-and-dragon mark there.
##   jump (Space / #jump) near the passing (or docked) back mounts, on the back leaps off (the game's
##   glide; Flight's far-from-islands rescue skips that glide until he lands: Player.ride_glide).
## On the back the stick steers: x turns, forward climbs, back dives under the clouds.
## Story (stage(), conditions and places in ride_story.json, no lines):
##   glimpse → its back skims the clouds as he climbs 안개산 (not to be ridden);
##   drink   → after 산하: down at the 다원 creek's fall to drink; near him it passes by and goes;
##   dock    → after 무진: its back against the rim by the path; his first ride opens the call (saved);
##   open    → called from the summit; gate: carry_to_gate() for the 구름문 sequence (autoplay's).
## Tour: the "운룡" errand (TourExt) calls tour_step each frame: to the summit (open) or the dock,
## then this plays it by itself: on, a ride out over the clouds and back, the leap off over 솔재.
## Save: journey.ride = {opened, rides, leaps} (the save's j), written with SaveStore after a ride.

const CALL_RANGE := 2.2   # m from the call spot (clear of 센리큐's reach, 1.9 m round his mat)
const NEAR_CAM := 45.0    # m: the back this close while it comes, the camera frames him and it
const SHOT := 4.0         # s a story scene holds the camera when it begins
const SAVE_KEY := "ride"
const STORY := "res://systems/ride/ride_story.json"

var game: Node
var giant: RideGiant
var sea := CloudSea.new()
var summit := Vector3.ZERO
var enabled := true
var cam_far := 1.25
var story: Dictionary = {}
var _auto := ""           # tour: "" | walk | wait | ride
var _auto_t := 0.0
var _path: Array[Vector2] = []
var _wind_t := 0.0
var _rose := false        # the rise sound played on this pass
var _eye := Vector3.INF
var _scene_cd := 0.0      # s until the next story scene may start
var _scene := ""          # the scene running: glimpse | drink | dock | gate
var _shot_t := 0.0        # s of story camera left
var _gate: Dictionary = {}  # carry_to_gate: {done: Callable}


static func attach(g: Node) -> RidePlay:
	var r := RidePlay.new()
	r.game = g
	r.name = "RidePlay"
	g.add_child(r)
	return r


func _ready() -> void:
	process_priority = 1000  # after the game: its camera, its hero
	story = JSON.parse_string(FileAccess.get_file_as_string(STORY))
	var top := Anhaesan.world(Anhaesan.PEAK_U + 1.5, 3.5)  # the summit mat's cloud side, beside 센리큐 (u 138, v 0)
	summit = Vector3(top.x, Terrain.height(0, top.x, top.y), top.y)
	var out := Anhaesan.world(Anhaesan.U1 + 60.0, 0.0)
	sea.setup(Vector3(out.x, CloudSea.TOP, out.y))
	_sea_c = Vector3(out.x, CloudSea.TOP, out.y)
	game.add_child(sea)
	giant = RideGiant.new()
	giant.setup(Vector3(out.x, CloudSea.TOP, out.y), RideDragonLook.new(_material()))
	_make_water()
	_skin({})
	game.add_child(giant)
	giant.mounted.connect(_mounted)
	giant.dismounted.connect(_dismounted)


## Tune (ride.* keys, systems/tune.gd).
func configure(v: Dictionary) -> void:
	enabled = float(v.get("ride.on", 1.0)) >= 0.5
	sea.visible = enabled
	giant.visible = enabled
	giant.ride_speed = float(v.get("ride.speed", RideGiant.RIDE_SPEED))
	giant.reach_m = float(v.get("ride.reach", RideGiant.REACH))
	cam_far = float(v.get("ride.cam", 1.25))
	var look := giant.look as RideDragonLook
	look.wave = float(v.get("ride.wave", 5.0))
	look.wave_len = float(v.get("ride.wave_len", 40.0))
	look.mane_sway = float(v.get("ride.mane", 1.0))
	_skin(v)
	if not enabled and giant.riding():
		giant.leap_off()


func riding() -> bool:
	return giant != null and giant.riding()


# ---------------------------------------------------------------- story
func _journey() -> Dictionary:
	return game.get("journey")


func _record() -> Dictionary:
	var j := _journey()
	return j.get(SAVE_KEY) if j.get(SAVE_KEY) is Dictionary else {}


func opened() -> bool:
	return bool(_record().get("opened", false))


## ride_story.json "after": every condition holds.
func _cond(c: Dictionary) -> bool:
	var j := _journey()
	for k: String in c:
		var v := str(c[k])
		match k:
			"cast_done":  # the meetings heard: the save's castHeard (id → count, autoplay stage15), so a reload keeps the stage
				var cast: Cast = game.get("cast")
				var heard: Variant = j.get("castHeard")
				var need := maxi(1, (cast.person(v).talk as Array).size()) if cast and not cast.person(v).is_empty() else 1
				var got := int((heard as Dictionary).get(v, 0)) if heard is Dictionary else (int(cast.progress.get(v, 0)) if cast else 0)
				if got < need:
					return false
			"duel":
				if not (j.get("duels") is Dictionary and (j.duels as Dictionary).get(v) == true):
					return false
			"flag":
				if not Tour._t(j.get(v)):
					return false
	return true


## autoplay-story stage18: the story's own time from acts.json "ride" when it has one, else ride_story.json "after".
func _after(scene: String) -> bool:
	return Acts.open(_journey(), "ride", scene) if Acts.has("ride", scene) else _cond(story[scene].after)


## glimpse | drink | dock | open (MASTER.md 5장; each later one needs the one before it in the story).
func stage() -> String:
	if opened():
		return "open"
	if _after("dock"):
		return "dock"
	if _after("drink"):
		return "drink"
	return "glimpse"


## 구름문 (autoplay's sequence calls this once 센리큐 is named): the back comes to him wherever he
## stands, he is carried up and set down on the summit by the cloud gate; done() then.
func carry_to_gate(p: Player, done: Callable) -> bool:
	if not enabled or not _after("gate") or giant.riding():
		return false
	_gate = {"done": done}
	_scene = "gate"
	giant.call_to(Vector3(p.x, p.y, p.z))
	_rose = false
	return true


func _on_spur(p: Player) -> bool:
	return p.ground == 0 and Anhaesan.inside(p.x, p.z) and Anhaesan.uv(p.x, p.z).x > float(story.glimpse.spur_u)


func _at(uv: Array, lift := 0.0) -> Vector3:
	var w := Anhaesan.world(float(uv[0]), float(uv[1]))
	return Vector3(w.x, Terrain.height(0, w.x, w.y) + lift, w.y)


func _uv(u: float, v: float, y: float) -> Vector3:
	var w := Anhaesan.world(u, v)
	return Vector3(w.x, y, w.y)


## 1. A long back skimming the cloud top off the summit's flanks, then down again.
func _glimpse_route() -> Array[Vector3]:
	var top := CloudSea.TOP
	return [_uv(120, -48, top - 8.0), _uv(132, -30, top - 1.3), _uv(146, -6, top - 1.0), _uv(158, 20, top - 1.0), _uv(170, 40, top - 1.4), _uv(186, 56, top - 9.0)]


## 2. Down out of the sky to the creek's fall on the west rim, the body arcing back up behind.
func _drink_route() -> Array[Vector3]:
	var d: Array = story.drink.at_uv
	var at := _creek_point(_at(d, 1.1), 0.9)  # its head just over the creek's water, the muzzle in it when it bows
	var u := float(d[0])
	var v := float(d[1])
	return [_uv(u + 40, v - 90, 96.0), _uv(u - 20, v - 70, 90.0), _uv(u - 10, v - 30, at.y + 14.0), _uv(u, v - 9, at.y + 1.6), at]


## 산하's waterway (the 다원 creek, PathProps: x -10..10, z 13.5..16.5 in the 다원 frame, the water at WATER):
## the point of its middle line nearest q, lift above the water.
func _creek_point(q: Vector3, lift: float) -> Vector3:
	var site := Anhaesan.site()
	var l := site.affine_inverse() * q
	return site * Vector3(clampf(l.x, -9.0, 9.0), PathProps.WATER + lift, 15.0)


## The creek's water: the game's flowing water over its bed (the bed alone read as a blue board), and
## rings spreading from the muzzle while it drinks.
var _rings: Array[MeshInstance3D] = []


func _make_water() -> void:
	var site := Anhaesan.site()
	var sheet := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.0, 20.6)  # turned below: the streaks (UV y) run down the creek
	pm.subdivide_width = 3
	pm.subdivide_depth = 20
	sheet.mesh = pm
	sheet.material_override = WaterDraw.water_mat(Color(0.56, 0.8, 0.86), false)
	sheet.name = "ride creek water"
	game.add_child(sheet)
	sheet.global_transform = site * Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.0, PathProps.WATER + 0.15, 15.0))
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(1, 1, 1, 0.0)
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 3:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.92
		tm.outer_radius = 1.0
		tm.rings = 24
		tm.ring_segments = 3
		ring.mesh = tm
		ring.material_override = rm.duplicate()
		ring.visible = false
		game.add_child(ring)
		_rings.append(ring)


func _ripples(dt: float) -> void:
	var on := giant.state == "hold" and giant.holding == "drink" and (giant.look as RideDragonLook).dip > 0.5
	var mouth := _creek_point(giant.head + Vector3(giant.forward.x, 0.0, giant.forward.z).normalized() * 2.6, 0.17)
	for i in _rings.size():
		var ring := _rings[i]
		ring.visible = on
		if not on:
			continue
		var t := fmod(giant.hold_t * 0.55 + i / 3.0, 1.0)  # each ring 1.8 s out from the muzzle, three at once
		ring.global_transform = Transform3D(Basis().scaled(Vector3(0.4 + 2.6 * t, 0.05, 0.4 + 2.6 * t)), mouth)
		(ring.material_override as StandardMaterial3D).albedo_color.a = 0.55 * (1.0 - t) * smoothstep(0.0, 0.15, t)


## 2. Away past him: up along the rim beside him, then out over the clouds and under.
func _leave_route() -> Array[Vector3]:
	var d: Array = story.drink.at_uv
	var y := _at(d).y
	var u := float(d[0])
	var v := float(d[1])
	return [_uv(u + 3, v - 4, y + 4.0), _uv(u + 25, v - 6, y + 8.0), _uv(u + 60, v - 12, CloudSea.TOP - 1.0), _uv(150, -30, CloudSea.TOP - 9.0)]


## 3. In from the open air east of the path, the back laid beside the rim, the head towards the summit.
func _dock_route() -> Array[Vector3]:
	var fr := _dock_frame()
	var b: Vector3 = fr[0]
	var out: Vector3 = fr[1]
	var along: Vector3 = fr[2]
	var y := b.y
	var at := func(o: float, a: float, h: float) -> Vector3:
		var q := b + out * o + along * a
		return Vector3(q.x, h, q.z)
	return [at.call(70.0, -60.0, CloudSea.TOP - 4.0), at.call(30.0, -35.0, y), at.call(4.0, -14.0, y), at.call(0.0, 0.0, y), at.call(0.0, 24.0, y)]


## ride_story.json dock.stand_xz (one place, world x z): where he stands. The back lies 6.5 m off it
## towards where the ground falls away, the body along the rim, the head towards the summit.
func _dock_stand() -> Vector3:
	var xz: Array = story.dock.stand_xz
	return Vector3(float(xz[0]), Terrain.height(0, float(xz[0]), float(xz[1])), float(xz[1]))


func _dock_frame() -> Array:
	var st := _dock_stand()
	var out := Vector3(1, 0, 0)
	var low := INF
	for k in 24:
		var d := Vector3(cos(TAU * k / 24.0), 0.0, sin(TAU * k / 24.0))
		var h := Terrain.height(0, st.x + d.x * 9.0, st.z + d.z * 9.0) + Terrain.height(0, st.x + d.x * 16.0, st.z + d.z * 16.0)
		if h < low:
			low = h
			out = d
	var along := out.cross(Vector3.UP).normalized()
	if (st + along * 24.0).distance_to(summit) > (st - along * 24.0).distance_to(summit):
		along = -along
	var b := st + out * 6.5
	b.y = st.y + 0.3 - (giant.look as RideDragonLook).back_lift  # the back's top level with where he stands
	return [b, out, along]


func _story(p: Player, dt: float) -> void:
	_scene_cd -= dt
	var look := giant.look as RideDragonLook
	look.dip = move_toward(look.dip, 1.0 if giant.state == "hold" and giant.holding == "drink" else 0.0, dt)
	if giant.state == "hold":
		if _shot_t <= 0.0 and giant.hold_t < 0.1:
			_shot_t = SHOT  # it has arrived: a moment on it
		var me := Vector3(p.x, p.y, p.z)
		if giant.holding == "drink" and (giant.head.distance_to(me) < float(story.drink.leave_within) or giant.hold_t > float(story.drink.stay)):
			giant.swim(_leave_route(), "rest")  # the sword at his side: it goes past him
			_scene_cd = float(story.drink.cooldown)
		elif giant.holding == "dock" and (stage() != "dock" or giant.back().origin.distance_to(me) > float(story.dock.see) * 1.5):
			giant.swim(_glimpse_route(), "rest")
		return
	if giant.state != "rest" or _scene_cd > 0.0 or not _on_spur(p) or _settle > 0.0:
		return  # (not in his first seconds after a load or a warp: the start screen is him)
	var me := Vector3(p.x, p.y, p.z)
	match stage():
		"glimpse":
			giant.swim(_glimpse_route(), "rest")
			_scene = "glimpse"
			_scene_cd = float(story.glimpse.cooldown)
			_shot_t = 0.0
		"drink":
			if _at(story.drink.at_uv).distance_to(me) < float(story.drink.see):
				giant.swim(_drink_route(), "hold", "drink")
				_scene = "drink"
				_scene_cd = float(story.drink.cooldown)
		"dock":
			if _dock_stand().distance_to(me) < float(story.dock.see):
				giant.swim(_dock_route(), "hold", "dock")
				_scene = "dock"


# ---------------------------------------------------------------- buttons
## On the summit mat, the call open, nothing coming yet: the use button calls.
func can_call(p: Player) -> bool:
	return enabled and stage() == "open" and giant.state == "rest" and p.ground >= 0 and not p.riding \
		and Vector2(p.x - summit.x, p.z - summit.z).length() < CALL_RANGE and p.y > summit.y - 2.5


## The game's use press (_interact). True when it called.
func use(p: Player) -> bool:
	if not can_call(p):
		return false
	giant.call_to(Vector3(p.x, p.y, p.z))
	_rose = false
	_scene = ""
	_cue("ride_call")
	return true


## The back in jump reach: passing after a call, or docked.
func mountable(p: Player) -> bool:
	return enabled and p.ground >= 0 and (giant.state == "come" or (giant.state == "hold" and giant.holding == "dock")) and giant.reach(p) < giant.reach_m


## The game's jump press (_jump). True when it mounted or leapt off (the game's jump is skipped).
func jump(p: Player) -> bool:
	if not enabled:
		return false
	if giant.riding():
		_leave(p)
		return true
	if mountable(p):
		giant.mount(p)
		return true
	return false


func _leave(p: Player) -> void:
	giant.leap_off()
	p.ride_glide = true
	p.yaw = p.heading + PI  # the game camera picks up from behind him
	p.pitch = 0.25
	_cue("ride_leap")


func _mounted() -> void:
	_cue("ride_mount")
	if not opened():  # the first ride, off the rim: from now on it comes when called
		var r := _record()
		r["opened"] = true
		_journey()[SAVE_KEY] = r
		_save()


func _dismounted() -> void:
	var j := _journey()
	if j.is_empty():
		return
	var r := _record()
	r["rides"] = int(r.get("rides", 0)) + 1
	r["leaps"] = int(r.get("leaps", 0)) + 1
	j[SAVE_KEY] = r
	_save()


func _save() -> void:
	var saved: Dictionary = game.get("saved")
	if saved.get("data") is Dictionary and (saved.data as Dictionary).get("j") == _journey():
		var store := get_node_or_null(^"/root/SaveStore")  # autoload, looked up at run time (see _cue)
		if store:
			store.call(&"write", saved.data)  # SaveStore never overwrites a save changed under it


# ---------------------------------------------------------------- frame
func _process(dt: float) -> void:
	if giant == null or not enabled:
		CameraClear.bodies = []
		return
	var p: Player = game.get("player")
	var here := Vector3(p.x, p.y, p.z)
	_settle = SETTLE if _last_me == Vector3.INF or here.distance_to(_last_me) > 30.0 or not _free_camera() else maxf(_settle - dt, 0.0)
	_last_me = here
	if p.ride_glide and (p.ground >= 0 or p.swim or p.climb):
		p.ride_glide = false  # landed: Flight's rescue rule is back
		p.auto = false  # stage20a: the tour's glide (auto) ends here too; Flight only clears it on a new island, and the leap lands on 솔재, where it left (the tour waited on it for good)
	var tour := game.get("tour") as Tour
	if giant.riding():
		if (_auto == "ride" and tour.running) or _scene == "gate":
			_auto_steer(p, dt)
		else:
			var gi := get_node_or_null(^"/root/GameInput")  # autoload, looked up at run time (see _cue)
			giant.steer = gi.call(&"move_vector") if gi else Vector2.ZERO
	else:
		giant.steer = Vector2.ZERO
		if not _journey().is_empty():
			_story(p, dt)
		if _scene == "gate" and giant.state == "come" and giant.reach(p) < giant.reach_m * 0.8:
			giant.mount(p)  # 구름문: it takes him up
			_auto_t = 0.0
		if tour.running and stage() == "dock" and giant.holding == "dock" and not tour.tasks.has("운룡"):
			tour.tasks.insert(mini(1, tour.tasks.size()), "운룡")  # autoplay: the docked back is the next errand
	var cam := game.get("cam") as Camera3D
	var near := cam.global_position.distance_to(giant.head) < 520.0 or giant.state != "rest"
	giant.update(dt, near)  # far off and resting: the path only, no pose
	if near:
		sea.part(giant.spine, 7.5)
	_sounds(p, dt)
	var hero: Node3D = game.get("hero")
	_shot_t -= dt
	_watch = _watch and _shot_t > 0.0
	var me := Vector3(p.x, p.y, p.z)
	_ripples(dt)
	giant.keep_from = Vector3.INF if giant.riding() else me  # its rest loop bends round him
	CameraClear.bodies = [] if giant.riding() or not giant.visible else _body_near(me, 40.0)  # his walk camera pulls in before it (the game calls CameraClear.apply next frame)
	_rode_t = _rode_t + dt if giant.riding() else 0.0
	var glimpsing := false
	if giant.riding():
		hero.global_transform = Transform3D(Basis.from_euler(Vector3(giant.rider_tilt.x, giant.rider_yaw, giant.rider_tilt.z), EULER_ORDER_YXZ), giant.rider_at)
		giant.pose(game.get("rig") as HeroRig)
		if _rode_t < TAKEOFF and _eye != Vector3.INF:  # the moment he gets on and it lifts away: him and its head, from a clear spot
			_view(cam, giant.rider_at, giant.head, dt)
			giant.set(&"_eye", _eye)  # the ride camera goes on from here
		else:
			giant.camera(cam, dt, cam_far)
			_lift_out(cam)
			_eye = Vector3.INF
			_pick_eye = Vector3.INF
	elif not _free_camera():
		_eye = Vector3.INF
		_pick_eye = Vector3.INF
	elif (giant.state == "come" and giant.head.distance_to(me) < NEAR_CAM * 2.5 and p.ground >= 0) \
			or (giant.state == "swim" and _scene == "dock" and giant.head.distance_to(me) < 90.0) \
			or (giant.state == "hold" and giant.holding == "dock"):
		_view(cam, me, giant.head, dt)  # coming, laid by the rim, waiting: him and its head together
	elif _watch and _shot_t > 0.0:  # set down by the gate: him, and it going
		_frame(cam, p, giant.head, dt, "beside")
	elif giant.state == "hold" and _shot_t > 0.0:
		if giant.holding == "drink":  # its head bowed to the water and the rings: from a clear spot
			var fw := Vector3(giant.forward.x, 0.0, giant.forward.z).normalized()
			var m := _creek_point(giant.head + fw * 2.6, 0.0)
			var e := _creek_eye(m, giant.head)
			if e == Vector3.INF:
				_view(cam, m - Vector3(0, 1.0, 0), giant.head + Vector3(0, 1.5, 0), dt, fw.cross(Vector3.UP), 16.0)  # from its side
			else:
				_eye = e if _eye == Vector3.INF or _eye.distance_to(e) > 20.0 else _eye.lerp(e, 1.0 - exp(-2.5 * dt))
				cam.global_position = _eye
				cam.look_at(m.lerp(giant.head, 0.15), Vector3.UP)
		else:
			_frame(cam, p, giant.back().origin, dt)
	elif giant.state == "swim" and _scene == "glimpse" and _glimpse_near(p) != Vector3.INF and _glimpse_seen < 5.0:
		_glimpse_seen += dt
		_frame(cam, p, _glimpse_near(p), dt, "high")
		glimpsing = true  # the controls step away while it passes
	else:
		_eye = Vector3.INF
	_hud_off(glimpsing)


const SETTLE := 8.0  # s of free play after a load or a warp before a story scene may start
var _settle := SETTLE
var _last_me := Vector3.INF
var _hud_hidden := false


func _hud_off(off: bool) -> void:
	if off == _hud_hidden:
		return
	_hud_hidden = off
	var h := get_node_or_null(^"/root/Hud")  # autoload, looked up at run time (see _cue)
	if h:
		h.call(&"put", "hud", "hidden", off)


const TAKEOFF := 3.5  # s after he gets on: still the two-shot, then the ride camera
var _rode_t := 0.0
var _pick_eye := Vector3.INF  # the spot _view chose
var _pick_t := 0.0
var _crowns: Array = []       # [centre, radii] of the tree crowns near the ride's places
var _crowns_done := false
var _sea_c := Vector3.ZERO  # the cloud sea's centre (its mask)


## Low over the creek itself, along it, at the muzzle on the water (the banks and the 다원's decks stay
## out of the line): the first clear of a few spots up- and downstream; INF when none is.
func _creek_eye(m: Vector3, head: Vector3) -> Vector3:
	if not _crowns_done:
		_crowns_done = true
		_gather_crowns()
	_near_solids(m, 30.0)
	var site := Anhaesan.site()
	var lx := (site.affine_inverse() * m).x
	var body := _body()
	for lift: float in [3.4, 2.4]:
		for dx: float in [9.0, -9.0, 12.0, -12.0, 6.0, -6.0]:
			var e := site * Vector3(clampf(lx + dx, -9.5, 9.5), PathProps.WATER + lift, 15.0)
			if e.distance_to(m) > 4.0 and _clear(e, m + Vector3(0, 0.6, 0), head, body):
				return e
	return Vector3.INF


## A camera for him and its head together: a spot from where both sit in the frame and nothing (the
## ground, a tree's crown, its own body) stands between; re-chosen a few times a second or when blocked.
func _view(cam: Camera3D, me: Vector3, head: Vector3, dt: float, face := Vector3.ZERO, wide := 8.0) -> void:
	var a := me + Vector3(0, 1.0, 0)
	if not _crowns_done:
		_crowns_done = true
		_gather_crowns()
	var body := _body()
	_pick_t -= dt
	if _pick_eye == Vector3.INF or _pick_t <= 0.0 or not _clear(_pick_eye, a, head, body):
		_pick_t = 0.3
		_pick_eye = _best_eye(cam, a, head, body, face, wide)
	if _eye == Vector3.INF or _eye.distance_to(_pick_eye) > 35.0:
		_eye = _pick_eye
	else:
		_eye = _eye.lerp(_pick_eye, 1.0 - exp(-2.5 * dt))
		if not _clear(_eye, a, head, body):  # gliding through something: go straight there
			_eye = _pick_eye
	cam.global_position = _eye
	cam.look_at(a.lerp(head, 0.45), Vector3.UP)


func _best_eye(cam: Camera3D, a: Vector3, b: Vector3, body: Array, face := Vector3.ZERO, wide := 8.0) -> Vector3:
	var c := a.lerp(b, 0.5)
	var sep := maxf(a.distance_to(b), wide)
	var to := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var yaw0 := atan2(to.x, to.z) if to.length() > 0.5 else 0.0
	var best := Vector3.INF
	var score := -INF
	_near_solids(c, sep + 50.0)
	for k in 16:
		var yaw := yaw0 + PI + TAU * k / 16.0  # k = 0: from behind him, looking past him to it
		var dir := Vector3(sin(yaw), 0.0, cos(yaw))
		for dist: float in [sep * 0.5 + 4.0, sep * 0.5 + 7.0, sep * 0.8 + 6.0, sep * 1.3 + 9.0]:  # the first two: over his shoulder
			for h: float in [0.06, 0.18, 0.42, 0.75]:  # low ones stay under the cloud sheets at a rim
				var e := c + dir * dist + Vector3(0, dist * h, 0)
				e.y = maxf(e.y, Terrain.height(0, e.x, e.z) + 2.0)
				if not _framed(cam, e, a, b) or not _clear(e, a, b, body):
					continue
				var sc := (e.distance_to(b) - e.distance_to(a)) * 0.25  # him nearer than it
				if _misty(e, a, b):
					sc -= 8.0  # washed white: only when nothing clear frames them
				sc -= absf(atan2(e.y - c.y, Vector2(e.x - c.x, e.z - c.z).length()) - 0.38) * 6.0  # about 20° down
				sc -= dist * 0.12  # as close as it goes: him readable on the phone
				if face != Vector3.ZERO:
					sc += absf(dir.dot(face)) * 5.0  # along this axis (the head's side), so it doesn't hide what it touches
				if _pick_eye != Vector3.INF:
					sc -= e.distance_to(_pick_eye) * 0.08  # stay put if it still works
				if sc > score:
					score = sc
					best = e
	if best == Vector3.INF:  # nothing clear: high over him
		best = a + Vector3(0, sep + 12.0, 0) - Vector3(to.x, 0.0, to.z).normalized() * 6.0
	return best


## Both in the picture (a margin inside the edges; portrait on the phone).
func _framed(cam: Camera3D, e: Vector3, a: Vector3, b: Vector3) -> bool:
	var f := (a.lerp(b, 0.45) - e).normalized()
	var r := f.cross(Vector3.UP).normalized()
	var u := r.cross(f)
	var vp := cam.get_viewport().get_visible_rect().size if cam.get_viewport() else Vector2(390, 844)
	var ty := tan(deg_to_rad(cam.fov) * 0.5) * 0.82
	var tx := ty * vp.x / maxf(vp.y, 1.0)
	for q: Vector3 in [a, b]:
		var d := q - e
		var z := d.dot(f)
		if z < 3.0 or absf(d.dot(r)) / z > tx or absf(d.dot(u)) / z > ty:
			return false
	return true


## No ground, crown or body on the lines from e to him (a) and to its head (b), and e not in any of them.
func _clear(e: Vector3, a: Vector3, b: Vector3, body: Array) -> bool:
	if _blocked(e, body, 0.0):
		return false
	for end: Array in [[a, 1.2], [b, 3.6]]:  # stop short of him (on its back) and of the head (in its body)
		var q: Vector3 = end[0]
		var d := e.distance_to(q)
		var n := clampi(int(d / 2.5), 4, 14)
		for i in range(1, n):
			var s := e.lerp(q, float(i) / n)
			if s.distance_to(q) < float(end[1]):
				break
			if _blocked(s, body, 0.0):
				return false
	return true


## Seen through the cloud sea (the eye in it, or a line to him or it crossing a sheet where it shows).
func _misty(e: Vector3, a: Vector3, b: Vector3) -> bool:
	if _in_cloud(e):
		return true
	for q: Vector3 in [a, b]:
		for y: float in [CloudSea.TOP, CloudSea.TOP - 3.2]:  # where the line crosses the sheet's height
			if (e.y - y) * (q.y - y) < 0.0 and _in_cloud(e.lerp(q, (e.y - y) / (e.y - q.y))):
				return true
	return false


## In the cloud sea's two sheets (y TOP and TOP - 3.2) over open air where they show (cloud_sea.gd's mask):
## a line through them turns the picture white.
func _in_cloud(q: Vector3) -> bool:
	if not (enabled and sea and sea.visible) or q.y > CloudSea.TOP + 1.5 or q.y < CloudSea.TOP - 4.7:
		return false
	if Terrain.height(0, q.x, q.z) > q.y - 0.5:
		return false
	var u := q.x * -0.848 + q.z * 0.530  # cloud_sea.gd spur_dir
	return smoothstep(112.0, 140.0, u) * (1.0 - smoothstep(0.7 * 260.0, 260.0, Vector2(q.x - _sea_c.x, q.z - _sea_c.z).length())) > 0.15


func _blocked(q: Vector3, body: Array, pad: float) -> bool:
	if q.y < Terrain.height(0, q.x, q.z) + 0.5:
		return true
	for cr: Array in _crowns:
		var o: Vector3 = cr[0]
		var r: Vector3 = cr[1]
		var d := q - o
		if absf(d.x) < r.x and absf(d.z) < r.z and (d.x / r.x) ** 2 + (d.y / r.y) ** 2 + (d.z / r.z) ** 2 < 1.0:
			return true
	for bp: Array in body:
		if q.distance_to(bp[0]) < float(bp[1]) + 0.8 + pad:
			return true
	var ah: Variant = game.get(&"anhaesan")
	if ah != null:  # the 다원's decks and bridges (walkable floors, not boxes): the deck and its railing
		for ref: float in [q.y, q.y - 1.5]:  # (floor_at finds a floor within 0.9 m of ref)
			var fy: float = ah.floor_at(q.x, q.z, ref)
			if not is_nan(fy) and q.y > fy - 0.6 and q.y < fy + 2.4:  # (a camera never stands on a deck)
				return true
	for b: Dictionary in _solids:  # railings, walls, trunks (the map's boxes)
		var ox := q.x - float(b.x)
		var oz := q.z - float(b.z)
		var c: float = b.get("c", 1.0)
		var sn: float = b.get("s", 0.0)
		if absf(ox * c - oz * sn) < float(b.w) + 0.3 and absf(ox * sn + oz * c) < float(b.d) + 0.3 \
				and q.y > float(b.get("bottom", -INF)) - 0.3 and q.y < float(b.get("top", INF)) + 0.3:
			return true
	return false


var _solids: Array = []  # the map's boxes near the shot (player.solids), gathered per pick


func _near_solids(c: Vector3, r: float) -> void:
	_solids.clear()
	var pl: Object = game.get("player")
	for b: Dictionary in (pl.get("solids") as Array if pl else []):
		if absf(float(b.x) - c.x) < r and absf(float(b.z) - c.z) < r and b.has("top"):
			_solids.append(b)


## Its body as drawn (the wave), every few rings: [point, radius].
func _body() -> Array:
	var out: Array = []
	var look := giant.look as RideDragonLook
	var pts: PackedVector3Array = look._wave_spine if look._wave_spine.size() == giant.spine.size() else PackedVector3Array(giant.spine)
	var n := pts.size()
	for i in range(0, n, 2):
		out.append([pts[i], RideDragonLook.radius(float(i) / maxf(n - 1, 1))])
	return out


## Its body within r of him as CameraClear spheres (the head's spheres wider: horns and mane).
func _body_near(me: Vector3, r: float) -> Array:
	var out: Array = []
	for bp: Array in _body():
		var c: Vector3 = bp[0]
		if c.distance_to(me) < r + 4.0:
			out.append([c, float(bp[1]) + (2.0 if c.distance_to(giant.head) < 5.0 else 0.3)])
	return out


## The ride camera never inside its body (the wave lifts the back round it): up until clear.
func _lift_out(cam: Camera3D) -> void:
	var body := _body()
	var e := cam.global_position
	var k := 0
	while k < 8 and _blocked(e, body, 0.6):
		e.y += 1.5
		k += 1
	if k > 0:
		cam.global_position = e
		giant.set(&"_eye", e)
		cam.look_at(giant.back().origin + Vector3(Vector3(giant.forward.x, 0, giant.forward.z).normalized() * 16.0) + Vector3(0, 0.5, 0), Vector3.UP)


## The crowns round the ride's places, once: 안개산's planted trees (Anhaesan.crowns) and the baked groves.
func _gather_crowns() -> void:
	var raw: Array = []
	var an: Object = game.get("anhaesan")
	if an and an.get("crowns") is Array:
		raw.append_array(an.get("crowns"))
	var baked: Object = game.get("baked")
	if baked:
		for g: Dictionary in ((baked.get("manifest") as Dictionary).get("obstacles", {}) as Dictionary).get("groves", []):
			raw.append_array(g.get("trees", []))
	for tr: Dictionary in raw:
		var h := float(tr.get("h", 6.0))
		var r := float(tr.get("r", 2.0))
		_crowns.append([Vector3(float(tr.x), float(tr.y) + 0.68 * h, float(tr.z)), Vector3(r + 0.5, 0.39 * h + 0.6, r + 0.5)])


## No talk, tea, making, held moment or spar has the camera.
func _free_camera() -> bool:
	var turn: Variant = game.get("turn")
	return str(game.get("mode")) == "play" and (game.get("_talk") as Array).is_empty() and game.get("garden") == null \
		and not bool(game.call(&"_held")) and str(_journey().get("phase", "")) == "" \
		and (turn == null or str((turn as Object).get("phase")) == "")  # stage20: not over a duel (its story shot swung the spar into the clouds as a greeting ended)


## The glimpse's back at the cloud top within 110 m of him (the camera holds on it its first 5 s).
var _glimpse_seen := 0.0
var _watch := false  # the gate set-down shot is on


func _glimpse_near(p: Player) -> Vector3:
	var me := Vector3(p.x, p.y, p.z)
	var best := Vector3.INF
	for i in range(0, giant.spine.size(), 4):
		var q := giant.spine[i]
		if q.y > CloudSea.TOP - 2.5 and q.distance_to(me) < 110.0 and (best == Vector3.INF or q.distance_to(me) < best.distance_to(me)):
			best = q
	return best


## Him and it: from behind and above him (over the summit pines), him in front, it beyond.
func _frame(cam: Camera3D, p: Player, target: Vector3, dt: float, how := "") -> void:
	var me := Vector3(p.x, p.y, p.z)
	var to := Vector3(target.x - me.x, 0.0, target.z - me.z)
	to = to.normalized() if to.length() > 0.5 else Vector3(0, 0, 1)
	var side := to.cross(Vector3.UP).normalized()
	var far := smoothstep(12.0, 40.0, Vector2(target.x - me.x, target.z - me.z).length())  # far (glimpse): low over his shoulder, on it
	var eye := me - to * lerpf(5.5, 4.0, far) + side * 0.8 + Vector3(0, lerpf(6.5, 2.0, far), 0)
	var at := me.lerp(target, lerpf(0.3, 1.0, far)) + Vector3(0, 0.2, 0)
	if how == "high":  # glimpse: broadside and high over the cloud sea, on the middle of what shows above it
		var up: Array[Vector3] = []
		for k in range(0, giant.spine.size(), 3):
			if giant.spine[k].y > CloudSea.TOP - 2.5 and giant.spine[k].distance_to(me) < 140.0:
				up.append(giant.spine[k])
		if up.size() >= 2:
			var mid := Vector3.ZERO
			for q: Vector3 in up:
				mid += q / up.size()
			var along := up[0] - up[up.size() - 1]
			var s := Vector3(along.x, 0.0, along.z).normalized().cross(Vector3.UP).normalized()
			if s.dot(me - mid) > 0.0:  # from out over the cloud sea, looking back at it against the mountain: no pines in the way
				s = -s
			var span := maxf(along.length(), 20.0)
			eye = mid + s * clampf(span * 0.9, 45.0, 80.0) + Vector3(0, 12.0, 0)  # the whole risen length across the frame
			var path: Array = Array(giant.spine)
			path.append_array(_glimpse_route())
			for k in 6:  # not where its body is or will swim: it passes at a distance, never across the lens
				var near := INF
				for i in range(0, path.size(), 4):
					near = minf(near, (path[i] as Vector3).distance_to(eye))
				if near >= 28.0:
					break
				eye += s * 12.0 + Vector3(0, 5.0, 0)
			at = mid
			me = at
	elif how == "side":  # drinking: side on to its head bowed to the water, from his side of it
		var fwd := Vector3(giant.forward.x, 0.0, giant.forward.z).normalized()
		var s := fwd.cross(Vector3.UP).normalized()
		if s.dot(me - target) < 0.0:
			s = -s
		eye = target + s * 9.0 + fwd * 3.0 + Vector3(0, 4.5, 0)  # beside its face, a little ahead: the head bowed at the channel's end
		at = target - Vector3(0, 0.6, 0)
		me = at  # keep the clear line to its head, not to him
	elif how == "beside":  # just off its back: its body runs through behind him, so from the side
		eye = me + to * 7.0 + side * 4.0 + Vector3(0, 2.5, 0)  # ahead of him, looking back at him under its passing body
		at = me + Vector3(0, 1.0, 0)
	for k in 10:  # up until nothing of the ground stands between the eye and him or it
		var clear := true
		for i in range(1, 13):
			for q: Vector3 in [eye.lerp(at, i / 12.0), eye.lerp(me + Vector3(0, 1.0, 0), i / 12.0)]:
				clear = clear and q.y > Terrain.height(0, q.x, q.z) + 0.6
		if clear and eye.y > Terrain.height(0, eye.x, eye.z) + 1.5:
			break
		eye.y += 2.5
	_eye = eye if _eye == Vector3.INF else _eye.lerp(eye, 1.0 - exp(-4.0 * dt))
	cam.global_position = _eye
	cam.look_at(at, Vector3.UP)


func _sounds(p: Player, dt: float) -> void:
	if giant.state == "swim" and _scene != "":
		_rose = _rose and giant.state == "swim"
	if (giant.state == "come" or giant.state == "swim") and not _rose and giant.head.y > CloudSea.TOP - 1.0 and giant.head.distance_to(Vector3(p.x, p.y, p.z)) < 140.0:
		_rose = true
		_cue("ride_rise")  # it breaks the clouds
	if giant.state == "rest":
		_rose = false
		_glimpse_seen = 0.0
	if giant.riding():
		_wind_t -= dt
		if _wind_t <= 0.0:
			_wind_t = 2.1
			_cue("ride_wind")


# ---------------------------------------------------------------- tour
## TourAnimals.ride_ready: an errand for the tour now (the call is open, or the back is docked).
func tour_ready() -> bool:
	return enabled and (stage() == "open" or (stage() == "dock" and (giant.holding == "dock" or _scene_cd <= 0.0)))  # stage22: at the dock stage the tour walks up to the spur itself (the back comes there; it waited for him to pass by, 2-13 stood 230-330 s)


## TourExt "운룡": {x, z} to walk, {} while it plays by itself, null when it cannot (or is over).
func tour_step(p: Player, _j: Dictionary, dt: float) -> Variant:
	if not enabled:
		return null
	_auto_t += dt
	var dock := stage() == "dock"
	match _auto:
		"":
			_auto = "walk"
			_auto_t = 0.0
			_path = TourCast.path(p, 5)  # the 다원 yard, then round the building and up the spur path
			for w: Variant in TourCast.PASS:
				_path.append(TourCast.point(w))
			if dock:
				var s: Vector3 = _dock_stand()
				_path.append(Vector2(s.x, s.z))
			else:
				var u := 110.0
				while u < Anhaesan.PEAK_U:
					_path.append(Anhaesan.world(u, Anhaesan._path_v(u)))
					u += 3.0
				_path.append(Vector2(summit.x, summit.z))
			return {}
		"walk":
			while not _path.is_empty() and _path[0].distance_to(Vector2(p.x, p.z)) < (1.2 if _path.size() == 1 else 0.6):
				_path.pop_front()
				_auto_t = 0.0
			if _path.is_empty():
				if dock or use(p):
					_auto = "wait"
					_auto_t = 0.0
					return {}
				return _end()
			if _auto_t > 12.0:  # one leg this long: blocked
				return _end()
			var d := _path[0] - Vector2(p.x, p.z)
			var v := d.normalized() * (1.0 if d.length() > 1.2 else 0.5)
			return {"x": v.x, "z": v.y}
		"wait":
			if mountable(p) and (dock or giant.reach(p) < giant.reach_m * 0.8):
				jump(p)
				_auto = "ride"
				_auto_t = 0.0
			elif giant.state == "come" or giant.state == "hold":
				var b := giant.back().origin
				var v := Vector2(b.x - p.x, b.z - p.z)  # face it
				if v.length() > 0.1:
					p.heading = atan2(v.x, v.y)
			elif _auto_t > 60.0:
				return _end()
			return {}
		"ride":
			if not giant.riding():
				return _end()
			return {}
	return _end()


func _end() -> Variant:
	_auto = ""
	_auto_t = 0.0
	return null


## The tour's ride: out over the clouds with a turn, one dive under and back up, then home to 솔재 and
## the leap off over it (the tour's flight takes the glide from there). 구름문: straight up to the
## summit and set down by the gate.
func _auto_steer(p: Player, dt: float) -> void:
	_auto_t += dt
	if _scene == "gate":
		_steer_to(_at(story.gate.drop_uv, 5.0), 0.0)
		var d: Vector3 = _at(story.gate.drop_uv)
		if Vector2(giant.back().origin.x - d.x, giant.back().origin.z - d.z).length() < 14.0 or _auto_t > 60.0:
			giant.leap_off()
			p.x = d.x
			p.y = d.y
			p.z = d.z
			p.vx = 0.0
			p.vy = 0.0
			p.vz = 0.0
			p.glide = false
			p.ground = 0
			_scene = ""
			_watch = true
			_shot_t = SHOT
			var done: Callable = _gate.get("done", Callable())
			_gate = {}
			if done.is_valid():
				done.call()
		return
	var s := Vector2.ZERO
	if _auto_t < 4.0:
		s = Vector2(0.0, 0.2)
	elif _auto_t < 8.0:
		s = Vector2(-0.8, 0.0)
	elif _auto_t < 10.5:
		s = Vector2(0.0, -1.0)  # under the clouds
	elif _auto_t < 13.0:
		s = Vector2(0.0, 1.0)
	else:
		var home := Flight.isle(0)
		_steer_to(home + Vector3(0, 26.0, 0), 0.0)
		var b := giant.back().origin
		if Vector2(b.x - home.x, b.z - home.z).length() < 55.0 or _auto_t > 45.0:
			p.dest = 0
			_leave(p)
			_auto = ""
		return
	giant.steer = s


func _steer_to(at: Vector3, _unused: float) -> void:
	var want := atan2(at.x - giant.head.x, at.z - giant.head.z)
	var have := atan2(giant.forward.x, giant.forward.z)
	var d := wrapf(want - have, -PI, PI)
	giant.steer = Vector2(clampf(-d * 2.0, -1.0, 1.0), clampf((at.y - giant.head.y) * 0.1, -1.0, 1.0))


## The game's lit Lambert with vertex colours (the 안개산 props'): smooth light like the land it lives in.
func _material() -> Material:
	var src: ShaderMaterial = Anhaesan._find_material(game.get("baked"), func(_i: int, md: Dictionary) -> bool: return str(md.name) == "home-details-merchant")
	if src == null:
		src = (game.get("hero_parts") as HeroParts)._material()
	var m := src.duplicate() as ShaderMaterial
	var sh := Shader.new()
	sh.code = src.shader.code.replace("cull_back", "cull_disabled") \
		.replace("directLight.color *= komorebi_block(t3_komorebi);", "").replace("komorebi_open(t3_komorebi, ", "(") \
		.replace("varying vec4 vColor;", "varying vec4 vColor;\n" + SKIN_DECL) \
		.replace("vColor.rgb *= color;", "vColor.rgb *= color;\n\tryu_w = 1.0 - COLOR.a;") \
		.replace("diffuseColor *= vColor;", "diffuseColor *= vColor;\n" + SKIN_FRAG)
	# (no komorebi: it flies far above the crowns; render/komorebi projects leaf pools down through any height)
	m.shader = sh
	_mat = m
	return m


## The hide (vertex alpha 0 in ryu.py): its baked shade, dark scale rim → back → flank → belly, is mapped
## onto four tunable colours (ride.color_*), so it never reads as the grass hill it lies beside.
const SKIN_SRC := ["3f5a47", "4d6f57", "86ad93", "dcd3b2"]  # ryu.py SCALE_EDGE, BACK, FLANK, BELLY
const SKIN_DEF := ["1d3f4c", "2f6c78", "72a9a6", "f0e4c2"]  # deep jade-teal, lighter flank, warm ivory belly
const SKIN_DECL := """varying float ryu_w;
uniform vec3 ryu_c0; uniform vec3 ryu_c1; uniform vec3 ryu_c2; uniform vec3 ryu_c3;
uniform vec4 ryu_l; uniform float ryu_mix = 1.0;"""
const SKIN_FRAG := """	{
		float l = dot(diffuseColor.rgb, vec3(0.2126, 0.7152, 0.0722));
		vec3 g = mix(ryu_c0, ryu_c1, smoothstep(ryu_l.x, ryu_l.y, l));
		g = mix(g, ryu_c2, smoothstep(ryu_l.y, ryu_l.z, l));
		g = mix(g, ryu_c3, smoothstep(ryu_l.z, ryu_l.w, l));
		diffuseColor.rgb = mix(diffuseColor.rgb, g, clamp(ryu_w, 0.0, 1.0) * ryu_mix);
	}"""
var _mat: ShaderMaterial


func _skin(v: Dictionary) -> void:
	if _mat == null:
		return
	var l := Vector4.ZERO
	for i in 4:
		var src := Color.html(SKIN_SRC[i]).srgb_to_linear()
		l[i] = src.r * 0.2126 + src.g * 0.7152 + src.b * 0.0722
		var c := Color.from_string(str(v.get("ride.color_" + ["edge", "back", "flank", "belly"][i], SKIN_DEF[i])), Color.html(SKIN_DEF[i])).srgb_to_linear()
		_mat.set_shader_parameter("ryu_c%d" % i, Vector3(c.r, c.g, c.b))
	_mat.set_shader_parameter("ryu_l", l)
	_mat.set_shader_parameter("ryu_mix", float(v.get("ride.color_mix", 1.0)))


## Audio is an autoload: looked up at run time so tool scripts (--script, no autoload names) still compile.
func _cue(n: String) -> void:
	var au := get_node_or_null(^"/root/Audio")
	if au:
		au.call(&"cue", n)
