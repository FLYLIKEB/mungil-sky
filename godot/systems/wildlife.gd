# wildlife.js createWildlife() wildlife()/spot/canCall/hint/interact, combat-space.js flank(), domestic.js animate().
class_name Wildlife
extends RefCounted
## Every animal of the bake (tools/ref/bake.cjs rigs[].animal): the companion
## fox (animals[0]), the hares, birds and foxes of each island, and the two
## pets of 솔재 (cat, dog), whose idle walk is bond.js idlePet (Petting.update).
## Players are any Object with x, y, z, vx, vz, ground (systems/player.gd);
## optional `auto`. j is the save's journey Dictionary (pet, phase, foes).
## Outside callers (automatic travel) use: spot(), can_call(), hint(),
## interact(), call_fox(), animals / pets, and Petting.act()/start().

class Animal:
	var kind := ""        # fox hare bird cat dog
	var name := ""        # bond.js habits name
	var fox := false
	var bird := false
	var island := 0
	var phase := 0.0
	var target := 0.0
	var alarm := 0.0
	var cooldown := 0.0
	var lift := 0.0
	var stride := 0.0
	var root: Node3D
	var body: Node3D
	var head: Node3D
	var tail: Node3D
	var eyes: Node3D
	var pelt: Node3D
	var legs: Array[Node3D] = []
	var knees: Array[Node3D] = []
	var ears: Array[Node3D] = []
	var wings: Array[Node3D] = []
	var home := Vector3.ZERO  # pets: their spot by the house
	var gait := 0.0          # domestic.js phase
	var last := 0.0          # domestic.js last

	## domestic.js animate(t, speed, kind, weight).
	func animate(t: float, speed := 0.0, act := "", weight := 0.0) -> void:
		var dog := kind == "dog"
		var unit := 0.00215 if dog else 0.00183
		var dt := minf(0.1, maxf(0.0, t - last))
		last = t
		var g := minf(1.0, speed * 2.0)
		var play := weight if act == "play" else 0.0
		var stroke := weight if act == "stroke" else 0.0
		var greet := weight if act == "greet" else 0.0
		gait += dt * minf(21.0, 5.0 + speed * (6.0 if dog else 8.0))
		var bounce := maxf(0.0, sin(t * 5.8)) * play
		var bow := play * maxf(0.0, -sin(t * 5.8)) if dog else 0.0
		var sp := sin(gait)
		body.position.y = unit * (166.0 + 1.3 * sin(t * 3.0) + g * (7.0 if dog else 4.0) * sp * sp + (47.0 if dog else 12.0) * bounce - 16.0 * bow)
		body.rotation.x = 0.16 * bow - 0.12 * bounce
		body.rotation.y = (0.045 if dog else 0.065) * g * sp
		head.rotation = Vector3(0.038 * sin(t * 2.4) + greet * 0.18 - 0.19 * stroke - 0.14 * bounce,
			0.095 * sin(t * 1.8) + 0.2 * stroke * sin(t * 4.0), greet * (0.29 if dog else -0.16) + stroke * 0.19 + 0.028 * sin(t * 2.0))
		eyes.scale.y = maxf(0.055, 1.0 - maxf(0.0, 1.0 - absf(fmod(t + 1.0, 4.8) - 2.4) * 9.0) - stroke * 0.92)
		tail.rotation.y = (0.17 + 0.58 * greet + 0.5 * play + 0.35 * stroke + 0.2 * g) * sin(t * 10.0) if dog else 0.31 * sin(t * 2.5) + 0.23 * stroke
		tail.rotation.x = 0.07 * sin(t * 7.0) if dog else 0.12 * sin(t * 2.0) + 0.65 * greet + 0.31 * stroke + 0.22 * play
		for i in ears.size():
			ears[i].rotation.x = -0.04 - 0.25 * stroke - 0.18 * pow(maxf(0.0, sin(t * 3.0 + i)), 18.0) + 0.09 * g * cos(gait)
			ears[i].rotation.z = (1.0 if i else -1.0) * (0.04 + 0.21 * stroke + 0.07 * greet)
		for i in legs.size():
			var a := gait + (PI if i % 2 else 0.0) + ((PI if dog else PI * 0.65) if i >= 2 else 0.0)
			var up := maxf(0.0, cos(a)) * g
			var reach := 1.17 * bounce if i == 1 and not dog else 0.0
			legs[i].rotation.x = -0.53 * g * sin(a) - 0.21 * up - reach + (-0.24 if i < 2 else 0.36) * bounce - 0.28 * bow
			knees[i].rotation.x = 0.49 * up + 0.48 * reach
			# Compensate for the shortening of a swinging limb on its stance beat.
			var a1 := legs[i].rotation.x
			var a2 := a1 + knees[i].rotation.x
			var base := 88.0 * cos(a1) + (2.0 if i < 2 else -21.0) * sin(a1) + 66.0 * cos(a2) + 22.0 * sin(a2)
			var planted := (base - 154.0) * g - g * (7.0 if dog else 4.0) * sp * sp
			legs[i].position.y = unit * (-4.0 + planted + 17.0 * up + (29.0 if i < 2 else -3.0) * bow)


## A player-like body for callers without systems/player.gd (replays, automatic travel).
class Actor:
	var x := 0.0
	var y := 0.0
	var z := 0.0
	var vx := 0.0
	var vy := 0.0
	var vz := 0.0
	var ground := 0
	var swim := false
	var dive := 0.0
	var auto := false


var animals: Array[Animal] = []  # wildlife.js animals (scene.userData.wildAnimals)
var pets: Array[Animal] = []     # bond.js pets: 고양이, 강아지
var friend: Animal
var space: FoxSpace
var called_by: Object = null     # wildlife.calledBy
var observing := false           # wildlife.observing
var making_seat := {}            # autoplay-story: {x, z, yaw} while tea, wheel or kiln making is open: the companion (or a fox close by) sits there and waits
## combat-space.js guardFox(space, i, pos, next, yaw, p, q, foe) for B9; until
## then the companion takes the plain step while a foe is active.
var guard_fox: Callable
## Unreleased web fix (mungil-yield work/wildlife.js yieldPath): a companion
## facing a walking traveller steps across the walking line instead of being
## walked through (gap while moving 0.150 → 1.249 m). Off = the original.
var yield_fix := false
var _sidestep_until := 0.0
var _last := 0.0
var _partner: Object = null
var _next_touch := 0.0
var _mood := "wander"
var _away := 0.0
var _session: Variant = null
var _refuge: Dictionary = {}     # combat-space.js refuge, per island


func _init(baked: BakedScene, fox_space: FoxSpace) -> void:
	space = fox_space
	var names := {"fox": "붉은여우", "hare": "산토끼", "bird": "산새", "cat": "고양이", "dog": "강아지"}
	for r: Dictionary in baked.manifest.get("rigs", []):
		var d: Variant = r.get("animal")
		if not d is Dictionary:
			continue
		var a := Animal.new()
		a.kind = d.kind
		a.name = names[a.kind]
		a.fox = a.kind == "fox"
		a.bird = a.kind == "bird"
		a.island = int(d.island)
		a.phase = float(d.phase)
		a.target = float(d.yaw)
		a.alarm = float(d.get("alarm", 0))
		a.cooldown = float(d.get("cooldown", 0))
		a.lift = float(d.get("lift", 0))
		a.stride = float(d.get("stride", 0))
		var n := func(id: Variant) -> Node3D: return baked.rig_nodes[int(id)] if int(id) >= 0 else null
		a.root = n.call(r.root)
		a.body = n.call(d.body)
		a.head = n.call(d.head)
		a.tail = n.call(d.tail)
		a.eyes = n.call(d.eyes)
		a.pelt = n.call(d.pelt)
		for id: Variant in d.legs:
			a.legs.append(n.call(id))
		for id: Variant in d.knees:
			a.knees.append(n.call(id))
		for id: Variant in d.ears:
			a.ears.append(n.call(id))
		for id: Variant in d.wings:
			a.wings.append(n.call(id))
		var joints: Array = [a.root, a.body, a.head, a.tail, a.eyes]
		for list: Array[Node3D] in [a.legs, a.knees, a.ears, a.wings]:
			joints.append_array(list)
		for node: Node3D in joints:
			if node:
				node.rotation_order = EULER_ORDER_XYZ  # three's default Euler order
		if d.home is Array:
			a.home = Vector3(d.home[0], d.home[1], d.home[2])
			pets.append(a)
		else:
			animals.append(a)
	friend = animals[0] if not animals.is_empty() else null


static func pace(who: Object) -> float:
	return Vector2(who.vx, who.vz).length() if who else 0.0


static func at(who: Object) -> Vector3:
	return Vector3(who.x, who.y, who.z)


static func is_auto(who: Object) -> bool:
	return who != null and who.get("auto") == true


## JavaScript truthiness of a JSON value.
static func truthy(v: Variant) -> bool:
	match typeof(v):
		TYPE_NIL:
			return false
		TYPE_BOOL:
			return v
		TYPE_INT:
			return v != 0
		TYPE_FLOAT:
			return v != 0.0 and not is_nan(v)
		TYPE_STRING, TYPE_STRING_NAME:
			return v != ""
	return true


static func foe(j: Dictionary, i: int) -> Dictionary:
	var foes: Variant = j.get("foes")
	if foes is Array and i >= 0 and i < (foes as Array).size() and foes[i] is Dictionary:
		return foes[i]
	return {}


static func pet_of(j: Dictionary) -> Dictionary:
	return j.pet if j.get("pet") is Dictionary else {}


func _move_home(index: int, x: float, z: float) -> void:
	var home := Terrain.island(index)
	friend.island = index
	friend.root.position = Vector3(home.x + x, home.y + 0.015, home.z + z)
	friend.alarm = 0.0
	friend.cooldown = 0.0
	_away = 0.0


## yieldPath(space, i, pos, p, dt): the side step, or null.
func _yield_path(i: int, pos: Vector3, p: Object, dt: float) -> Variant:
	var speed := pace(p)
	if not speed > 0.65 or not dt:
		return null
	var x: float = p.vx / speed
	var z: float = p.vz / speed
	var dx: float = pos.x - p.x
	var dz: float = pos.z - p.z
	var ahead := dx * x + dz * z
	var side := dz * x - dx * z
	if ahead < -0.35 or ahead > minf(2.6, 1.2 + speed * 0.32) or absf(side) > 1.24:
		return null
	var preferred := -1.0 if side < 0.0 else 1.0
	for sign: float in [preferred, -preferred]:
		if sign != preferred and absf(side) > 0.3:
			break
		var d := 1.34 * sign - side
		var goal := Vector3(pos.x - z * d, 0, pos.z + x * d)
		var brush := Vector3(goal.x - z * sign * 0.8, 0, goal.z + x * sign * 0.8)
		if space.safe(i, goal) and space.safe(i, brush) and space.clear(i, pos, brush):
			return goal
	return null


## combat-space.js flank(): null means "follow the leader itself".
func flank(i: int, pos: Vector3, leader: Vector3, f: Dictionary) -> Variant:
	if not float(f.get("exit", 0)) > 0.0 and (not truthy(f.get("hp")) or not truthy(f.get("active"))):
		return null
	var fp := Vector3(f.x, 0, f.z)
	var heading := atan2(leader.x - fp.x, leader.z - fp.z)
	var lane: float = f.angle if truthy(f.get("wind")) and f.get("style") == "rush" else heading
	var ok := func(point: Vector3) -> bool:
		var x := point.x - fp.x
		var z := point.z - fp.z
		return FoxSpace.distance(point, leader) > 1.65 and FoxSpace.distance(point, leader) < 4.5 and \
			Vector2(x, z).length() > 2.45 and absf(x * cos(lane) - z * sin(lane)) > 1.75 and space.safe(i, point)
	var prior: Variant = _refuge.get(i)
	if prior != null and ok.call(prior):
		return prior
	var best: Variant = null
	var cost := INF
	for angle: float in [1.38, -1.38, 0.95, -0.95, 1.9, -1.9]:
		var point := Vector3(leader.x + sin(heading + angle) * 2.8, 0, leader.z + cos(heading + angle) * 2.8)
		var d := FoxSpace.distance(pos, point)
		if d < cost and ok.call(point) and space.waypoint(i, pos, point) != null:
			best = point
			cost = d
	_refuge[i] = best
	return best if best != null else pos


## wildlife(t, p, q, j, birdSeat): one frame of every wild animal.
func update(t: float, p: Object, q: Object, j: Dictionary, bird_seat: Variant = null) -> void:
	if not is_same(_session, j):
		_session = j
		_sidestep_until = 0.0
		_next_touch = 0.0
		called_by = null
		_move_home(0, -1.9, -4.5)
	_partner = q
	var pet := pet_of(j)
	var tamed := truthy(pet.get("tamed"))
	var leader: Object = q if pet.get("owner") == 2.0 and q else p
	var dt := maxf(0.0, minf(0.08, t - _last))
	_last = t
	# Wait on the departure island until the traveller has actually landed.
	if tamed and leader.ground >= 0 and leader.ground != friend.island:
		_away += dt
		if _away > 0.42:
			var home := Terrain.island(leader.ground)
			var yaw := atan2(leader.x - home.x, leader.z - home.z) + 0.68
			var arrival := space.landing(leader.ground, at(leader), yaw)
			_move_home(leader.ground, arrival.x - home.x, arrival.z - home.z)
	else:
		_away = 0.0
	for a in animals:
		var root := a.root
		var home := Terrain.island(a.island)
		var pos := root.position
		var dp := INF if p == null else (at(p) - pos).length_squared()
		var dq := INF if q == null else (at(q) - pos).length_squared()
		var nearest: Object = p if dp < dq else q
		root.visible = minf(dp, dq) < 48.0 * 48.0
		if not root.visible:
			continue
		a.cooldown -= dt
		a.alarm = maxf(0.0, a.alarm - dt)
		var close := sqrt(minf(dp, dq))
		var companion := a == friend and tamed
		# Stage the companion on the same cut as the seated host. The normal
		# follower takes over from this spot as soon as the ceremony ends.
		var tea: bool = companion and truthy(j.get("phase")) and j.get("phase") != "build" and \
			leader.ground == a.island and p.ground == a.island
		var seat := space.tea_seat(a.island, at(leader)) if tea else making_seat if (companion or a.fox) and leader.ground == a.island and close < 12.0 else {}
		if tea and seat.is_empty():
			root.visible = false
			continue
		var cautious := a == friend and not companion
		var caller: Object = called_by if cautious else null
		if caller:
			a.alarm = 0.0
		var calm: bool = nearest != null and pace(nearest) < 0.65 and nearest.ground == a.island
		var shy := not a.bird and not a.fox
		var startled := false
		if a.bird:
			startled = close < 2.25
		elif cautious:
			startled = close < 1.65 and pace(nearest) > 6.0 and not truthy(pet.get("trust"))
		elif shy:
			startled = close < 1.0 or (close < 2.8 and pace(nearest) > 3.0)
		else:
			startled = close < 3.1
		if not caller and not companion and nearest and a.cooldown <= 0.0 and startled:
			a.target = atan2(pos.x - nearest.x, pos.z - nearest.z)
			a.alarm = 1.02 if cautious else 1.78
			a.cooldown = 3.6 if cautious else 2.37
		var alert := a.alarm > (0.77 if cautious else 1.53)
		var run := a.alarm > 0.0 and not alert
		var walk := a.alarm == 0.0 and sin(t * 0.88 + a.phase) > 0.08
		var follow_speed := 0.0
		var watching := false
		if a.alarm == 0.0:
			a.target = a.phase + sin(t * 0.59 + a.phase) * 1.65 + t * 0.31
		var x := pos.x - home.x
		var z := pos.z - home.z
		var radius := Vector2(x, z).length()
		if not seat.is_empty():
			pos.x = seat.x
			pos.z = seat.z
			a.target = seat.yaw
			root.rotation.y = a.target
			run = false
			walk = false
			watching = true
		elif caller:
			var gap := FoxSpace.distance(at(caller), pos)
			a.target = atan2(caller.x - pos.x, caller.z - pos.z)
			follow_speed = minf(4.2, maxf(0.0, gap - 1.0) * 4.0)
			run = follow_speed > 3.0
			walk = not run and follow_speed > 0.0
		elif companion:
			var landed: bool = leader.ground == a.island
			var gap := Vector2(leader.x - pos.x, leader.z - pos.z).length() if landed else 0.0
			if landed:
				a.target = atan2(leader.x - pos.x, leader.z - pos.z)
				if gap > 1.6:  # night-gfx: heel 0.9 m to one side, not on his track: behind him on a run the fox stood on the follow camera's line and hid him
					var side := Vector2(leader.z - pos.z, pos.x - leader.x) / gap * 0.9
					a.target = atan2(leader.x + side.x - pos.x, leader.z + side.y - pos.z)
			follow_speed = minf(11.0, maxf(0.0, gap - 1.28) * 2.55)
			if follow_speed < 0.28:
				follow_speed = 0.0
			run = follow_speed > 3.0
			walk = not run and follow_speed > 0.0
			watching = landed and not run and not walk
		elif a.alarm == 0.0 and ((cautious and close < 4.5) or (shy and calm and close < 5.0)):
			a.target = atan2(nearest.x - pos.x, nearest.z - pos.z)
			walk = calm and close > (1.55 if shy else 1.75) and (not shy or sin(t * 2.0 + a.phase) > -0.32)
			watching = not walk
		elif cautious and a.alarm == 0.0 and Vector2(x + 1.9, z + 4.5).length() > 2.2:
			a.target = atan2(-1.9 - x, -4.5 - z)
			walk = true
		var following: Object = caller if caller else (leader if seat.is_empty() and companion and leader.ground == a.island else null)
		var yielding: Variant = null
		if following:
			var goal := at(following)
			var goal_is_following := true
			if companion:
				var refuge: Variant = flank(a.island, pos, goal, foe(j, a.island))
				if refuge != null:
					goal = refuge
					goal_is_following = false
			var wait := bird_seat != null and companion and goal_is_following and not is_auto(leader) and \
				pace(leader) < 0.65 and space.clear(a.island, pos, bird_seat)
			var via: Variant = null
			var via_is_following := false
			if yield_fix and companion and goal_is_following and not wait and not truthy(j.get("phase")) and not is_auto(leader) and not observing:
				yielding = _yield_path(a.island, pos, leader, dt)
			if yielding != null:
				_sidestep_until = t + 0.4
				via = yielding
			elif wait:
				via = bird_seat if FoxSpace.distance(pos, bird_seat) > 0.08 else null
			else:
				via = space.waypoint(a.island, pos, goal)
				via_is_following = via != null and goal_is_following and via == goal
			if via == null:
				follow_speed = 0.0
				run = false
				walk = false
				watching = true
			elif not via_is_following:
				var v: Vector3 = via
				a.target = atan2(v.x - pos.x, v.z - pos.z)
				follow_speed = minf(6.5, FoxSpace.distance(pos, v) / dt) if yielding != null else minf(4.2, FoxSpace.distance(pos, v) * 5.0)
				run = follow_speed > 3.0
				walk = not run and follow_speed > 0.2
				watching = not run and not walk
		if a == friend:
			_mood = "call" if caller else "alert" if alert else "flee" if a.alarm else "run" if run else "walk" if walk else "watch" if watching else "wait"
		# Turn along the rim before reaching it, and skirt the tea hut and fire.
		if not caller and not companion and radius > home.w - 2.3 and sin(a.target) * x + cos(a.target) * z > 0.0:
			a.target = atan2(-x, -z) + (1.0 if sin(a.phase) > 0.0 else -1.0) * 0.92
		if not companion and a.island == 3 and z < -2.3 and absf(x) < 4.5:
			a.target = 0.72 if x > 0.0 else -0.72
		if not caller and not companion and a.island != 3 and (x - 2.0) * (x - 2.0) + (z - 1.6) * (z - 1.6) < 1.65:
			a.target = atan2(x - 2.0, z - 1.6)
		var delta := a.target - root.rotation.y
		var turned := atan2(sin(delta), cos(delta)) * minf(1.0, dt * (13.0 if a.alarm or companion or caller else 3.0))
		if yield_fix and companion and t < _sidestep_until and seat.is_empty() and not truthy(foe(j, a.island).get("active")):
			turned = clampf(turned, -9.0 * dt, 9.0 * dt)
		root.rotation.y += turned
		var speed := 0.0
		if companion or caller:
			speed = follow_speed * (1.0 if yielding != null else maxf(0.0, cos(delta)))
		elif run:
			speed = 4.4 if a.bird else 3.64 if a.fox else 3.03
		elif walk:
			speed = 0.61 if a.fox else 0.42
		a.stride += dt * (5.0 + minf(17.0, speed * 2.7) if companion or caller else 15.0 if run else 8.0)
		var beat := sin(a.stride)
		var hop := maxf(0.0, beat)
		var step := speed * dt * (1.0 if a.fox or (a.bird and run) else hop * PI)
		var direction := a.target if following else root.rotation.y
		var next := Vector3(pos.x + sin(direction) * step, pos.y, pos.z + cos(direction) * step)
		var f := foe(j, a.island)
		if seat.is_empty() and companion and leader.ground == a.island and (truthy(f.get("active")) or float(f.get("exit", 0)) > 0.0) and guard_fox.is_valid():
			pos = guard_fox.call(space, a.island, pos, next, root.rotation.y, p, q, f)
		elif a != friend or ((yielding == null or space.safe(a.island, next)) and space.clear(a.island, pos, next)):
			pos.x = next.x
			pos.z = next.z
		var limit := Terrain.radius(a.island, atan2(pos.z - home.z, pos.x - home.x)) if companion or caller else home.w
		var bound := maxf(1.0, Vector2(pos.x - home.x, pos.z - home.z).length() / (limit - 1.06))
		pos.x = home.x + (pos.x - home.x) / bound
		pos.z = home.z + (pos.z - home.z) / bound
		pos.y = Terrain.height(a.island, pos.x, pos.z) + 0.015
		root.position = pos
		a.lift += ((1.45 + 0.23 * sin(t * 4.0) if a.bird and run else 0.0) - a.lift) * minf(1.0, dt * 4.0)
		var body_y := 0.006 * sin(t * 3.0 + a.phase)
		if speed:
			body_y = (0.069 if run else 0.023) * beat * beat if a.fox else hop * (0.23 if run else 0.084)
		a.body.position.y = a.lift + body_y
		a.body.rotation.x = -0.12 * beat if run else 0.0
		var hr := Vector3.ZERO
		hr.x = -0.39 if alert else (-0.05 + beat * 0.066 if speed else 0.17 + 0.24 * sin(t * 2.2 + a.phase))
		hr.y = 0.03 * beat if speed else 0.44 * sin(t * 1.8 + a.phase)
		var tr := Vector3(0.36 if run else 0.11 * sin(t * 3.0 + a.phase), sin(t * (8.0 if run else 3.0) + a.phase) * (0.38 if a.fox else 0.1), a.tail.rotation.z)
		if watching:
			hr.x = -0.28 + 0.055 * sin(t * 3.0 + a.phase)
			hr.y = 0.06 * sin(t * 2.0 + a.phase)
		hr.z = sin(t * 1.8 + a.phase) * 0.15 if watching else 0.0
		if a == friend and (companion or t < _next_touch):
			var happy := t < _next_touch or watching
			tr.y = sin(t * (12.0 if happy else 6.0)) * (0.79 if happy else 0.4)
			tr.x = 0.53 if happy else 0.33
			if t < _next_touch:
				hr.z = 0.28 * sin((_next_touch - t) * 3.7)
		var watched := a == friend and observing
		if a.fox:
			# The resting brush hangs low even while the fox greets its companion.
			tr.x = 0.25 if run else 0.045 + 0.032 * sin(t * 2.3 + a.phase)
			tr.y *= 0.63
			hr.x *= 0.48
			hr.z *= 0.6
			if watched:
				hr = Vector3(0.017 + 0.016 * sin(t * 2.0), 0.034 * sin(t * 1.6), 0.018 * sin(t))
				tr = Vector3(0.012 + 0.012 * sin(t * 2.0), 0.09 * sin(t * 1.9), 0.0)
		a.head.rotation = hr
		a.tail.rotation = tr
		for i in a.ears.size():
			var ex := 0.04 if alert else (-0.91 + 0.18 * beat if run else -0.23 + 0.09 * sin(t * 3.0 + i + a.phase) - 0.31 * pow(maxf(0.0, sin(t * 2.38 + a.phase + i)), 16.0))
			var ez := (-1.0 if i else 1.0) * (0.1 if alert else 0.27 + 0.08 * sin(t * 2.6 + i))
			if a.fox and not run:
				ex *= 0.22 if watched else 0.53
				ez *= 0.78
			a.ears[i].rotation.x = ex
			a.ears[i].rotation.z = ez
		for i in a.legs.size():
			var sign := (1.0 if i % 2 else -1.0) if run or not a.fox else (1.0 if i == 0 or i == 3 else -1.0)
			a.legs[i].rotation.x = sign * beat * (0.81 if run else 0.36) if speed else 0.0
		for i in a.wings.size():
			a.wings[i].rotation.z = (1.0 if i else -1.0) * (1.39 + 1.02 * sin(t * 28.0) if a.lift > 0.08 else 0.04)


## environment.js warnAnimals(i, z, foe, j): a predator, a rolling stone,
## a burning tree, a charged stream or a running neighbour starts a chain
## reaction. The tame fox keeps its owner-following behaviour. B3's zones call
## this after their update (rock = x, z, vx, vz; burning = the tree's position
## or null; charge = the stream is charged), only while a player is on island i.
func warn(i: int, rock: Vector4, f: Dictionary, burning: Variant, charge: bool, j: Dictionary) -> void:
	var tamed := truthy(pet_of(j).get("tamed"))
	for a in animals:
		if a.island != i or a.cooldown > 0.0 or a.alarm > 0.0 or (a == friend and tamed):
			continue
		var pos := a.root.position
		var scare: Variant = null
		if truthy(f.get("hp")) and truthy(f.get("active")) and FoxSpace.distance(pos, Vector3(f.x, 0, f.z)) < 4.5:
			scare = Vector3(f.x, 0, f.z)
		elif Vector2(rock.z, rock.w).length() > 2.0 and FoxSpace.distance(pos, Vector3(rock.x, 0, rock.y)) < 3.7:
			scare = Vector3(rock.x, 0, rock.y)
		elif burning != null and FoxSpace.distance(pos, burning) < 4.1:
			scare = burning
		elif charge and Fish.bank(pos, Fish.stream(i)) < 1.85:
			scare = Fish.stream(i).spring
		else:
			for b in animals:
				if b != a and b.island == i and b.alarm > 0.8 and FoxSpace.distance(b.root.position, pos) < 2.9:
					scare = b.root.position
					break
		if scare != null:
			var sc: Vector3 = scare
			a.target = atan2(pos.x - sc.x, pos.z - sc.z)
			a.alarm = 1.6
			a.cooldown = 4.4


## wildlife.spot(j)
func spot(j: Dictionary) -> Dictionary:
	var pet := pet_of(j)
	var pos := friend.root.position
	return {"x": pos.x, "y": pos.y, "z": pos.z, "yaw": friend.root.rotation.y, "island": friend.island,
		"trust": int(pet.get("trust", 0)), "tamed": truthy(pet.get("tamed")), "owner": int(pet.get("owner", 1)), "state": _mood}


## Calling is available from the spring and spawn. Keep close-only actions local.
func can_call(who: Object, j: Dictionary) -> bool:
	return who != null and not is_auto(who) and not truthy(pet_of(j).get("tamed")) and who.ground == 0 and \
		friend.island == 0 and FoxSpace.distance(at(who), friend.root.position) <= 8.0 and not truthy(foe(j, 0).get("active"))


## main.js pet(): G away from the fox calls her (callUntil = t + 5 is the caller's).
func call_fox(who: Object) -> void:
	called_by = who


func hint(who: Object, j: Dictionary) -> String:
	var pos := friend.root.position
	if who == null or who.ground != friend.island or friend.alarm or Vector2(who.x - pos.x, who.z - pos.z).length() > 2.5:
		return ""
	if truthy(pet_of(j).get("tamed")):
		return "여우 쓰다듬기"
	return ["여우에게 손 내밀기", "여우와 눈 맞추기", "여우 쓰다듬기"][int(pet_of(j).get("trust", 0))]


## wildlife.interact(who, j): raises j.pet trust; returns the announcement.
func interact(who: Object, j: Dictionary) -> String:
	if j.is_empty() or hint(who, j) == "":
		return ""
	var pet := pet_of(j)
	if _last < _next_touch and not truthy(pet.get("tamed")):
		_next_touch = _last + 0.85
		return ""
	_next_touch = _last + 0.85
	var trust := mini(3, int(pet.get("trust", 0)) + 1)
	var bonded := truthy(pet.get("tamed"))
	j.pet = {"trust": trust, "tamed": trust == 3, "owner": 2 if who == _partner else 1}
	if bonded:
		return ("지우" if who == _partner else "문길") + " 곁으로 여우가 다가옵니다"
	return ["", "여우가 손 냄새를 맡습니다 · 1/3", "여우가 가만히 눈을 감습니다 · 2/3", "마음을 연 붉은여우가 여행을 함께합니다 · 3/3"][trust]


## One trace row (tools/ref/animals.cjs sample()): rounded like the original's.
func trace_row(p: Object, j: Dictionary) -> Dictionary:
	var r := func(v: float) -> float: return roundf(v * 1e5) / 1e5
	var node := func(o: Node3D) -> Array: return [r.call(o.position.x), r.call(o.position.y), r.call(o.position.z), r.call(o.rotation.x), r.call(o.rotation.y), r.call(o.rotation.z)]
	var wild: Array = []
	for a in animals:
		wild.append(node.call(a.root) + [1 if a.root.visible else 0, r.call(a.alarm), r.call(a.cooldown)] + node.call(a.body) + node.call(a.head) + node.call(a.tail))
	var tame: Array = []
	for a in pets:
		tame.append(node.call(a.root) + [1 if a.root.visible else 0] + node.call(a.head))
	return {"p": [r.call(p.x), r.call(p.y), r.call(p.z), r.call(p.vx), r.call(p.vz), p.ground], "wild": wild, "pets": tame,
		"pet": j.get("pet"), "trust": j.get("animalTrust"), "fox": spot(j), "hint": hint(p, j)}


## Continue from the bake: wildlife.js `last` and the running session.
func start(t: float, j: Dictionary) -> void:
	_last = t
	_session = j
