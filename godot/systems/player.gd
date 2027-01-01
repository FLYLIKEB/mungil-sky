class_name Player
extends RefCounted
## The walker of flight.js step()/action() and main.js's input, heading and
## orbit camera, with the original numbers. flight.js step() itself (winds,
## tricks, rescue, swimming/diving, climbing, porches, automatic travel) lives
## in systems/flight.gd. Not yet ported: residents' repel and clearView.

var x := 0.0
var y := 30.0
var z := 0.0
var vx := 0.0
var vy := 0.0
var vz := 0.0
var ground := 0   # island index, -1 in the air
var home := 0
var glide := false
var queued := false
var start := Vector3(0, 30, 0)
# flight.js reset() fields
var stage := 0
var dest := 1
var auto := false
var boost := false
var leaving := false
var return_inland := -1  # null/false/true as -1/0/1
var rescue_wind := false
var lifting := false
var won := false
var swim := false
var climb := false
var wall := -1
var dive := 0.0
var grip := 0.0
var splash_age := -1.0
var cinematic := true  # main.js p = { cinematic: true }: falling to the sea swims
# flight.js manoeuvre()
var folded := false
var can_bank := false
var caught_jet := false
var plunge := 0.0
var surge := 0.0
var bank := 0.0
var trick_time := 0.0
var trick_chain := 0
var trick := ""
var open_at := -1.0
var clock := 0.0
var diving := false  # main.js keys.has('Space') while swimming
var riding := false  # ride-giant: on a giant's back, RideGiant places him; no flight step
var ride_glide := false  # ride-giant: gliding after the leap off the giant; Flight's far-off rescue waits until he lands
var solids: Array = []  # scenery.js oriented boxes (bake manifest.solids)
var obstacles: Obstacles  # main.js boundaries(): residents, pines, the house (null: the house only)

# main.js view state
var yaw := 0.0
var pitch := 0.28
var zoom := 1.0
var range_ := 5.3
var heading := 0.0  # hero.root.rotation.y


func speed() -> float:
	return Vector2(vx, vz).length()


## main.js $('jump').onclick: Space / the jump button.
func action() -> void:
	auto = false
	if glide and clock - open_at < 0.5:
		return
	Flight.action(self)
	if glide:
		open_at = clock


## main.js play loop: keys/stick → direction relative to the camera (or the
## porch), stepped at 1/120 s. Returns the first flight event, like the loop.
## travel: main.js tour vector, already in world x/z (used as is, never turned by the camera or porch).
func update(dt: float, move: Vector2, travel: Variant = null) -> String:
	clock += dt
	if riding:
		return ""
	if swim and diving and dive > 0.0:
		dive = maxf(0.58, dive)
	var ix := move.x
	var iz := -move.y
	if (ix != 0.0 or iz != 0.0) and not swim and not climb:
		auto = false
	var n := maxf(1.0, Vector2(ix, iz).length())
	var site := Flight.home(ground)
	var direction: float = site.angle if Flight.porch(site, self) else yaw
	var c := cos(direction)
	var s := sin(direction)
	var event := ""
	var d := dt
	while d > 0.0:
		var open := glide
		event = Flight.step(self, minf(d, 1.0 / 120.0), float(travel.x) if travel != null else (ix * c + iz * s) / n, float(travel.z) if travel != null else (iz * c - ix * s) / n)
		_boundaries()
		if not open and glide:
			open_at = clock
		if event != "":
			break
		d -= 1.0 / 120.0
	if speed() > 0.1:
		var want := atan2(vx, vz)
		heading += atan2(sin(want - heading), cos(want - heading)) * (1.0 - exp(-14.0 * dt))
	range_ += ((5.3 if ground >= 0 else 7.4) - range_) * (1.0 - exp(-4.0 * dt))
	return event


## main.js boundaries(): the house's walls and porch steps (residents: B5).
func _boundaries() -> void:
	if obstacles:
		obstacles.boundaries(self)
		return
	if ground < 0:
		return
	var site := Flight.home(ground)
	if not site.is_empty() and Flight.dist(x, z, site.x, site.z) < 5.0:
		_resolve_scenery()
		y = Flight.walk_height(site, self, Terrain.height(ground, x, z))


## scenery.js resolveScenery(): push out of each oriented box.
func _resolve_scenery() -> void:
	Obstacles.resolve_scenery(solids, self)


func _reset() -> void:
	Flight.reset(self, stage, home)


## main.js orbit(): the walking camera, the porch camera and clearView().
func place_camera(cam: Camera3D, aspect: float) -> void:
	cam.fov = 48.0 if Tune.fov <= 0.0 else Tune.fov
	var site := Flight.home(ground)
	var local := Flight.site_local(site, x, z) if not site.is_empty() and Flight.dist(x, z, site.x, site.z) < 6.5 else Vector2.INF
	var lane: bool = local != Vector2.INF and site.room and absf(local.x) < 1.8 and local.y >= 4.0 and local.y < 6.3
	if Flight.porch(site, self) or lane:
		var u := local.x
		var v := local.y
		var room := v < 1.12 or (v < 2.1 and absf(u) > 0.85)
		var at := Flight.site_at(site, -1.65 if u > 0.65 else 1.65, 1.94) if room else (Flight.site_at(site, -2.4, 6.02) if int(site.i) == 0 else Flight.site_at(site, 0.6, v + 3.35)) if lane else Flight.site_at(site, 0.0, minf(v + 2.5, 6.0))
		var aim := Flight.site_at(site, u * 0.55 + (0.15 if site.table != null else 0.0) if room else u, v * 0.45 - 0.21 if room else v - 0.8)
		var sy: float = site.y
		cam.fov = (68.0 if aspect < 0.85 else 58.0) if Tune.fov <= 0.0 else Tune.fov
		cam.look_at_from_position(Vector3(at.x, sy + (2.74 if room else 1.75 if lane else 2.04), at.y), Vector3(aim.x, sy + ((1.47 if aspect < 0.85 else 1.15) if room else 0.91), aim.y), Vector3.UP)
		return
	# orbit()'s range and pitch are its own arguments: swimming changes them for this frame only.
	var rng := range_
	var pit := pitch
	if swim:
		rng = 3.25
		pit = 0.03 if y < -16.6 else maxf(0.13, pit)
	if climb:
		rng = 4.0
		pit = 0.13
	var survey := 0.0 if swim or climb else smoothstep(0.90, 1.28, pit)
	var r := rng * (1.38 if aspect < 0.8 else 1.0) * zoom * (1.0 + survey * 7.0) * Tune.cam_distance
	var focus := y + 1.15 + maxf(0.0, 1.0 - zoom) * 0.48
	var eye := Vector3(x + r * sin(yaw) * cos(pit), focus + r * sin(pit) + Tune.cam_height, z + r * cos(yaw) * cos(pit))
	if swim:
		var w := Flight.water_target(x, z)
		var dx: float = w.dx
		var dz: float = w.dz
		if float(w.distance) < 3.5:
			var tangent := sin(yaw) * dz - cos(yaw) * dx
			var angle := atan2(-dx, -dz) - (-1.0 if tangent < 0.0 else 1.0) * maxf(0.8, minf(1.44, absf(tangent) * 1.6))
			eye = Vector3(x + sin(angle) * 3.1, focus + 0.7, z + cos(angle) * 3.1)
		elif Terrain.gap(w.index, eye.x, eye.z) < 1.6:
			eye = Vector3(x - dx * 3.0, focus + 0.7, z - dz * 3.0)
		if y < -16.6:
			eye.y = y + 1.15 + sin(clampf(pit, -0.12, 0.24)) * 1.8
	eye = _clear_view(eye, focus)
	var near := minf(NEAR, r * cos(pit) * 0.6)  # a short zoom is his own choice, not a wall
	if not swim and Vector2(eye.x - x, eye.z - z).length() < near:
		# autoplay-story: a wall or the slope right behind pulled the boom into his body (after a duel the yaw is
		# the duel's shot, not the walk): swing round to the nearest clear side and keep that yaw.
		var back := heading + PI  # behind the way he faces first, then round from there
		for k: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6]:
			var a := back + k * 0.5
			var e2 := _clear_view(Vector3(x + r * sin(a) * cos(pit), focus + r * sin(pit) + Tune.cam_height, z + r * cos(a) * cos(pit)), focus)
			if Vector2(e2.x - x, e2.z - z).length() >= near:
				yaw = a
				eye = e2
				break
	cam.look_at_from_position(eye, Vector3(x, focus, z), Vector3.UP)


const NEAR := 1.1  # m: the boom never ends closer to him than this (level), or it sits inside his coat


## main.js clearView(): raise the boom over a hillside, shorten it at a cliff.
func _clear_view(eye: Vector3, focus: float) -> Vector3:
	var dx := eye.x - x
	var dz := eye.z - z
	var steps := maxi(4, ceili(Vector2(dx, dz).length() / 0.25))
	for i in range(1, steps + 1):
		var u := float(i) / steps
		var px := x + dx * u
		var pz := z + dz * u
		for k in Terrain.ISLANDS.size():
			var a := Terrain.island(k)
			if absf(px - a.x) > 70.0 or absf(pz - a.z) > 70.0 or Terrain.gap(k, px, pz) > 0.32:
				continue
			var floor_y := Terrain.height(k, px, pz) + 0.36
			if focus + (eye.y - focus) * u >= floor_y:
				continue
			var lift := (floor_y - focus) / u
			if lift < 8.0:
				eye.y = focus + lift
			else:
				if i < steps * 0.45:
					var away := atan2(x - a.x, z - a.z)
					return Vector3(x + sin(away) * 4.0, focus + 2.1, z + cos(away) * 4.0)
				return eye.lerp(Vector3(x, focus, z), 1.0 - float(i - 1) / steps)
	return _avoid_scenery(eye, focus)


## scenery.js avoidScenery()/sceneryHit(camera, no canopy): pull in before a wall.
func _avoid_scenery(eye: Vector3, focus: float) -> Vector3:
	var t := 1.0
	var hit := false
	var dx := eye.x - x
	var dy := eye.y - focus
	var dz := eye.z - z
	for b: Dictionary in solids:
		var ox := x - float(b.x)
		var oz := z - float(b.z)
		if absf(ox) > absf(dx) + 6.0 or absf(oz) > absf(dz) + 6.0:
			continue
		var c: float = b.c
		var s: float = b.s
		var span := Vector2(0.0, t)
		span = _slab(span, ox * c - oz * s, dx * c - dz * s, -float(b.w) - 0.1, float(b.w) + 0.1)
		if span.x > span.y:
			continue
		span = _slab(span, ox * s + oz * c, dx * s + dz * c, -float(b.d) - 0.1, float(b.d) + 0.1)
		if span.x > span.y:
			continue
		span = _slab(span, focus, dy, float(b.bottom), float(b.top) + 0.13)
		if span.x <= span.y and span.x > 0.0:
			t = span.x
			hit = true
	if hit:
		return eye.lerp(Vector3(x, focus, z), 1.0 - maxf(0.075, t - 0.035))
	return eye


## sceneryHit() slab: narrow [lo, hi]; an empty span (lo > hi) is a miss.
static func _slab(span: Vector2, offset: float, change: float, lo_v: float, hi_v: float) -> Vector2:
	if absf(change) < 1e-6:
		return span if offset >= lo_v and offset <= hi_v else Vector2(1.0, 0.0)
	var a := (lo_v - offset) / change
	var k := (hi_v - offset) / change
	return Vector2(maxf(span.x, minf(a, k)), minf(span.y, maxf(a, k)))


## character.js state for hero.update().
func pose_state() -> String:
	if ground >= 0 or (swim and y >= -15.45):
		return "run" if speed() > 0.25 else "idle"
	return "glide" if glide else "dive"
