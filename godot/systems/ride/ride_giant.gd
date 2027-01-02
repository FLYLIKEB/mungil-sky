# New (ride-giant), no original: calling and riding a giant (운룡 or 근두운) in the 안개산 cloud sea.
class_name RideGiant
extends Node3D
## The ride, apart from how the giant looks. The giant is a head that swims a path and a body that
## follows the head's own trail (spine). A look (RideDragonLook, RideCloudLook, ...) is any Node3D
## child with pose(spine: PackedVector3Array, t: float) and the two values back_at (0..1 along the
## body, where he kneels) and back_lift (m above the spine there).
##   rest: it swims under the cloud sea, a back arc showing now and then.
##   call(at): a long parting runs through the clouds towards the caller, then the back passes by him,
##     close and a little below. Jump near it and he leaps on and grips (mount). Missed: it dives and
##     comes round again, no penalty.
##   ride: stick x turns, stick y dives under the clouds or climbs; jump leaps off into the game's
##     own flight (glide open).
##   swim(points, then, hold): a set route (the story's glimpse, the drink, the dock: RidePlay), then
##     rest, or hold: the head stays where the route ended, the body lying along it.
## After the leap Flight's 72 m rescue waits until he lands (Player.ride_glide, set by RidePlay).

signal mounted
signal dismounted

const CLOUD_Y := 50.0       # the cloud sea's top (CloudSea.TOP): the summit (64 m) stands 14 m out of it
const SPEED := 15.0         # m/s resting and passing
const RIDE_SPEED := 19.0
const REACH := 9.0          # m from the back point where a jump catches it
const LEAP := 0.7           # s of the leap onto the back

var look: Node3D
var length := 120.0
var count := 60
var state := "rest"         # rest | come | ride | swim (a set route, no rider) | hold (still, the head resting)
var holding := ""           # hold: "drink" (head down at the water) | "dock" (the back against the rim: he can get on)
var hold_t := 0.0           # s in hold
var _then := "rest"
var head := Vector3.ZERO
var forward := Vector3(0, 0, 1)
var trail := PackedVector3Array()  # head positions, newest first, every STEP m
var spine := PackedVector3Array()
var t := 0.0
var steer := Vector2.ZERO   # ride input: x turn, y climb (+ up)
var rider: Player
var rider_at := Vector3.ZERO   # where he kneels (world)
var rider_yaw := 0.0
var rider_tilt := Vector3.ZERO # bank and pitch of the back under him
var _route: Curve3D
var _route_d := 0.0
var _caller := Vector3.ZERO
var _leap := -1.0
var _leap_from := Vector3.ZERO
var _rest_a := 0.0
var _eye := Vector3.INF
var cam_far := 1.25  # the ride camera's distance (× 10 m behind, 5 m up)
var ride_speed := RIDE_SPEED  # tune ride.speed
var reach_m := REACH          # tune ride.reach
var centre := Vector3.ZERO  # the rest loop's centre (world, y = cloud)
const STEP := 0.5


func setup(at: Vector3, giant_look: Node3D) -> void:
	centre = at
	look = giant_look
	add_child(look)
	head = _rest_point(0.0)
	forward = (_rest_point(0.05) - head).normalized()
	trail.clear()
	for i in int(length / STEP) + 4:  # straight behind the head at the start
		trail.append(head - forward * STEP * i)
	_spine()


## The rest loop: a wide oval around the centre, mostly under the cloud top, the back breaking it.
## keep_from (RidePlay: him on foot): the loop bends round him at KEEP, so the body never sweeps past his walk camera.
var keep_from := Vector3.INF
const KEEP := 45.0
func _rest_point(a: float) -> Vector3:
	var q := centre + Vector3(cos(a) * 95.0, -6.0 + 4.5 * sin(a * 3.0), sin(a) * 70.0)
	if keep_from != Vector3.INF:
		var d := Vector2(q.x - keep_from.x, q.z - keep_from.z)
		if d.length() < KEEP:
			d = (d if d.length() > 0.1 else Vector2(centre.x - keep_from.x, centre.z - keep_from.z)).normalized() * KEEP
			q = Vector3(keep_from.x + d.x, q.y, keep_from.z + d.y)
	return q


func swim(points: Array[Vector3], then := "rest", hold := "") -> void:
	_route = Curve3D.new()
	_route.bake_interval = 1.0
	_route.add_point(head)
	for q: Vector3 in points:
		_route.add_point(q)
	_handles()
	_route_d = 0.0
	state = "swim"
	_then = then
	holding = hold
	hold_t = 0.0


func _handles() -> void:
	var n := _route.point_count
	for i in n:  # Catmull-Rom handles
		var a := _route.get_point_position(maxi(i - 1, 0))
		var b := _route.get_point_position(mini(i + 1, n - 1))
		_route.set_point_in(i, (a - b) / 6.0)
		_route.set_point_out(i, (b - a) / 6.0)


func call_to(at: Vector3) -> void:
	_caller = at
	state = "come"
	_make_pass()


## A pass: from where the head is, through the clouds toward him, the back grazing his ledge
## (REACH below and beside), then on and down again.
func _make_pass() -> void:
	var c := _caller
	var side := Vector3(centre.x - c.x, 0.0, centre.z - c.z).normalized()  # from him out over the clouds
	var along := Vector3(-side.z, 0.0, side.x)  # passes across his view
	_route = Curve3D.new()
	_route.bake_interval = 1.0
	var start := head
	var p1 := c - along * 110.0 + side * 30.0
	p1.y = CLOUD_Y - 7.0
	var p2 := c - along * 45.0 + side * 9.0
	p2.y = CLOUD_Y + 4.0
	var p3 := c + side * 7.0
	p3.y = c.y - 2.6
	var p4 := c + along * 55.0 + side * 12.0
	p4.y = c.y - 6.0
	var p5 := c + along * 120.0 + side * 40.0
	p5.y = CLOUD_Y - 9.0
	for p: Vector3 in [start, p1, p2, p3, p4, p5]:
		_route.add_point(p)
	_handles()
	_route_d = 0.0


## posed = false: far off, only the path moves (no bones, no mane).
func update(dt: float, posed := true) -> void:
	t += dt
	match state:
		"rest":
			_rest_a += dt * SPEED / 83.0
			_aim(_rest_point(_rest_a), dt, 1.2)
			_move(dt, SPEED)
		"come", "swim":
			var left := dt  # fixed 1/60 s steps: the path must not depend on the frame rate (web)
			while left > 0.0 and state in ["come", "swim"]:
				var h := minf(left, 1.0 / 60.0)
				left -= h
				_route_d += h * SPEED
				var len := _route.get_baked_length()
				if _route_d < len and state == "swim":  # on the curve itself: the body lies along the route (dock, drink)
					var q := _route.sample_baked(_route_d)
					if q.distance_to(head) > 1e-3:
						forward = (q - head).normalized()
						_move(1.0, q.distance_to(head))
				elif _route_d < len:
					_aim(_route.sample_baked(minf(_route_d + 6.0, len)), h, 3.0)
					_move(h, SPEED)
				elif state == "come":
					if rider == null:
						_make_pass()  # missed: round again
					else:
						state = "ride"
				else:
					state = _then
					if state == "rest":
						holding = ""
						_rest_a = atan2(head.z - centre.z, head.x - centre.x) / 1.0
		"hold":
			hold_t += dt
		"ride":
			var yaw := atan2(forward.x, forward.z) - steer.x * 0.55 * dt
			var pitch := asin(clampf(forward.y, -0.9, 0.9))
			var want := clampf(steer.y, -1.0, 1.0) * 0.42 + 0.06 * sin(t * 0.5)
			if head.y < CLOUD_Y - 10.0:
				want = maxf(want, 0.25)  # never too deep: he keeps his head above the clouds
			if head.y > 95.0:
				want = minf(want, -0.1)
			pitch += (want - pitch) * (1.0 - exp(-2.2 * dt))
			yaw += sin(t * 0.7) * 0.05 * dt
			forward = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
			_move(dt, ride_speed)
	_spine()
	if look and posed:
		look.call(&"pose", spine, t)
	_rider(dt)


func _aim(target: Vector3, dt: float, turn: float) -> void:
	var want := (target - head).normalized()
	forward = forward.slerp(want, 1.0 - exp(-turn * dt)).normalized()


func _move(dt: float, speed: float) -> void:
	var left := speed * dt
	while left > 0.0:
		var s := minf(left, STEP)
		head += forward * s
		left -= s
		trail[0] = head  # trail[0] rides with the head; a point is left behind each STEP from the last fixed one
		if trail.size() < 2 or head.distance_to(trail[1]) >= STEP:  # (not from trail[0]: small frames never reached STEP)
			trail.insert(0, head)
			if trail.size() > int(length / STEP) + 8:
				trail.resize(int(length / STEP) + 8)


func _spine() -> void:
	spine.resize(count + 1)
	var seg := length / count
	spine[0] = head
	var k := 1
	var prev := head
	var want := seg  # distance along the trail to the next point
	var walked := 0.0
	for i in trail.size():
		var q := trail[i]
		var ab := prev.distance_to(q)
		while k <= count and walked + ab >= want:
			spine[k] = prev.lerp(q, (want - walked) / maxf(ab, 1e-4))
			k += 1
			want += seg
		walked += ab
		prev = q
		if k > count:
			break
	for j in range(k, count + 1):
		spine[j] = spine[j - 1] - forward * seg


## The back point under him and his frame there.
func back() -> Transform3D:
	var f := clampf(float(look.get(&"back_at")), 0.02, 0.98) * count
	var i := int(f)
	var p := spine[i].lerp(spine[i + 1], f - i)
	var tan := (spine[maxi(i - 1, 0)] - spine[i + 1]).normalized()
	var side := tan.cross(Vector3.UP).normalized()
	var up := side.cross(tan).normalized()
	return Transform3D(Basis(-side, up, tan), p + up * float(look.get(&"back_lift")))


## Distance from him to the back (the jump window).
func reach(p: Player) -> float:
	return back().origin.distance_to(Vector3(p.x, p.y, p.z))


func mount(p: Player) -> void:
	rider = p
	p.riding = true
	if state == "hold":  # off the rim: straight on under him
		state = "ride"
		holding = ""
	_leap = 0.0
	_leap_from = Vector3(p.x, p.y, p.z)
	mounted.emit()


## Leap off: the game's own glide from here, carried by the giant's speed.
func leap_off() -> void:
	if rider == null:
		return
	var p := rider
	var b := back()
	rider = null
	p.riding = false
	p.x = b.origin.x
	p.y = b.origin.y + 1.2
	p.z = b.origin.z
	p.vx = forward.x * ride_speed * 0.6
	p.vz = forward.z * ride_speed * 0.6
	p.vy = 7.0
	p.ground = -1
	p.glide = true
	p.open_at = p.clock
	p.heading = atan2(forward.x, forward.z)
	state = "rest"
	_rest_a = atan2(head.z - centre.z, head.x - centre.x)
	dismounted.emit()


func _rider(dt: float) -> void:
	if rider == null:
		return
	var b := back()
	var at := b.origin
	if _leap >= 0.0:  # the arc from his ledge onto the back
		_leap += dt
		var k := clampf(_leap / LEAP, 0.0, 1.0)
		at = _leap_from.lerp(b.origin, k * k * (3.0 - 2.0 * k)) + Vector3(0, 3.2 * sin(PI * k), 0)
		if k >= 1.0:
			_leap = -1.0
	rider_at = at
	rider_yaw = atan2(b.basis.z.x, b.basis.z.z)
	rider_tilt = Vector3(asin(clampf(-b.basis.z.y, -1, 1)), 0.0, asin(clampf(b.basis.x.y, -1, 1)))
	var p := rider
	p.x = at.x
	p.y = at.y
	p.z = at.z
	p.vx = 0.0
	p.vy = 0.0
	p.vz = 0.0
	p.glide = false
	p.swim = false
	p.climb = false
	p.ground = 0  # pose_state idle under the kneel (Player.update is off while riding)
	p.heading = rider_yaw


func riding() -> bool:
	return rider != null


## Kneeling and gripping the mane (after HeroRig.update; vista_tea.gd pose() bones).
func pose(rig: HeroRig) -> void:
	if rider == null or rig == null or rig.pivot == null:
		return
	var b := 1.0 if _leap < 0.0 else clampf(_leap / LEAP, 0.0, 1.0)
	rig.pivot.position.y = lerpf(rig.pivot.position.y, 0.3, b)
	rig.pivot.rotation = rig.pivot.rotation.lerp(Vector3(0.62, 0, 0), b)  # low, leaning into the wind
	for l: Dictionary in rig.limbs:
		var s := float(l.s)
		(l.leg as Node3D).rotation = (l.leg as Node3D).rotation.lerp(Vector3(-PI / 2, 0, s * 0.1), b)
		(l.knee as Node3D).rotation = (l.knee as Node3D).rotation.lerp(Vector3(3.0, 0, 0), b)
		var pl := l.pleats as Node3D
		pl.rotation = pl.rotation.lerp(Vector3(1.1, 0, 0), b)
		pl.scale = Vector3.ONE.lerp(Vector3(1.0, 0.55, 1.0), b)
		var arm := l.arm as Node3D
		var hand := Vector3(s * 0.08, 0.3 + 0.02 * sin(t * 3.0 + s), 0.48)  # both fists round the grip lock, chest high
		arm.quaternion = arm.quaternion.slerp(HeroRig._arc_q(HeroRig.DOWN, (hand - arm.position).normalized()), b)
	rig.head.rotation.x = lerpf(rig.head.rotation.x, -0.5, b)  # chin up, eyes ahead past the horns
	if look.has_method(&"grip"):  # the grip lock runs up between his fists
		var fists := Vector3.ZERO
		for l: Dictionary in rig.limbs:
			fists += (l.arm as Node3D).global_transform * Vector3(0, -0.45, 0)
		look.call(&"grip", fists * 0.5 if b >= 1.0 else Vector3.INF)


## Behind and above him, the body running on ahead and behind (far enough to feel its size).
func camera(cam: Camera3D, dt: float, far := 1.0) -> void:
	var b := back()
	var flat := Vector3(forward.x, 0.0, forward.z).normalized()
	var eye := b.origin - flat * 10.0 * far + Vector3(0, 6.5 * far, 0)
	var at := b.origin + flat * 16.0 + Vector3(0, 0.5, 0)
	var k := 1.0 - exp(-5.0 * dt) if dt > 0.0 else 1.0
	_eye = _eye.lerp(eye, k) if _eye.distance_to(eye) < 25.0 else eye  # kept here: the game moves cam every frame before this
	cam.global_position = _eye
	cam.look_at(at, Vector3.UP)
