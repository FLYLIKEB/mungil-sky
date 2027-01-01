# combat-space.js shape(), moveBody(), blocked(), combatStep(), leaveField(), waveSite(), battleView(), line for line.
class_name CombatSpace
extends RefCounted
## Bodies are capsule spines that slide out of island solids (fox-space.js
## field solids: {x, z, r, height}, heights relative to the turf), scenery
## boxes (scenery.js scenerySolids: {x, z, c, s, w, d, top, bottom}) and each
## other, and stay inside the coast.
## `space` is anything with solids(i) -> Array and view(i, a, b, eye) -> bool
## (fox-space.js createFoxSpace); see Combat.Field for the default.

## Radius, rear and forward spine endpoints, standing height.
## Coordinator: the muzzle must not enter 문길. combat-space.js leaves heads outside the
## support volume; the spine runs this much further forward for predators (hits still land: f.reach 2.6).
static var head := 0.25  # tiger stays reachable: body contact 2.09 < tour 2.15 (broken), cut 2.49, parry 2.24
const PROFILES := {
	"player": [0.29, 0.0, 0.0, 1.65], "fox": [0.26, -0.31, 0.42, 0.84],
	"표범": [0.43, -0.65, 0.96, 1.35], "호랑이": [0.49, -0.73, 1.06, 1.52],
	"멧돼지": [0.47, -0.58, 0.89, 1.22], "반달가슴곰": [0.57, -0.65, 0.92, 1.68],
	"늑대": [0.38, -0.6, 0.86, 1.23],
}

## scenery.js scenerySolids (bake manifest "solids").
static var scenery: Array = []
## Ephemeral collision data per foe, kept out of saves (JS WeakMap fields).
static var _fields: Array = []  # [[foe, solids], ...] matched with is_same


static func _n(v: Variant) -> float:
	return Tour._n(v)


static func distance(a: Variant, b: Variant) -> float:
	return Tour.distance(a, b)


static func _solids_of(f: Dictionary) -> Variant:
	for e: Array in _fields:
		if is_same(e[0], f):
			return e[1]
	return null


static func _set_solids(f: Dictionary, solids: Array) -> void:
	for e: Array in _fields:
		if is_same(e[0], f):
			e[1] = solids
			return
	_fields.append([f, solids])
	if _fields.size() > 16:  # restored saves make new foes; drop the oldest
		_fields.pop_front()


## shape(p, kind, yaw) → {p, r, h, nodes: [x0, z0, x1, z1, ...]}
static func shape(p: Variant, kind: Variant, yaw: float) -> Dictionary:
	var prof: Array = PROFILES.get(kind, PROFILES["player"])
	var r: float = prof[0]
	var rear: float = prof[1]
	var front: float = prof[2] + (head if kind != "player" and kind != "fox" else 0.0)
	var count := ceili((front - rear) / 0.27)
	var nodes := PackedFloat64Array()
	for i in count + 1:
		var s := rear + (front - rear) * i / (count if count else 1)
		nodes.append(sin(yaw) * s)
		nodes.append(cos(yaw) * s)
	return {"p": p, "r": r, "h": float(prof[3]), "nodes": nodes}


## Consume the intended displacement in short pieces. Project just the
## inward component away. No stored impulse or spring on ordinary contact.
static func move_body(home: int, body: Dictionary, goal: Variant, solids: Array, others: Array) -> void:
	var p: Variant = body.p
	var r: float = body.r
	var h: float = body.h
	var nodes: PackedFloat64Array = body.nodes
	var n := maxi(1, ceili(distance(p, goal) / 0.12))
	var dx := (float(goal.x) - float(p.x)) / n
	var dz := (float(goal.z) - float(p.z)) / n
	var boxes := []
	for o: Dictionary in scenery:
		if absf(float(o.x) - float(p.x)) < 7.0 + n * 0.12 and absf(float(o.z) - float(p.z)) < 7.0 + n * 0.12:
			boxes.append(o)
	var a := Terrain.island(home)
	for _step in n:
		var x0: float = p.x
		var z0: float = p.z
		p.x = float(p.x) + dx
		p.z = float(p.z) + dz
		for iteration in 10:
			var hit := [0.00001, 0.0, 0.0]  # depth, pushX, pushZ
			var floor_y := Terrain.height(home, p.x, p.z)
			for k in range(0, nodes.size(), 2):
				var x: float = float(p.x) + nodes[k]
				var z: float = float(p.z) + nodes[k + 1]
				for o: Dictionary in solids:
					var orr: float = o.r
					if absf(x - float(o.x)) > orr + r or absf(z - float(o.z)) > orr + r:
						continue
					var base := Terrain.height(home, o.x, o.z)
					if floor_y >= base + float(o.height) or floor_y + h < base:
						continue
					_circle(hit, x - float(o.x), z - float(o.z), r + orr)
				for b: Dictionary in others:
					var bp: Variant = b.p
					if float(bp.y) >= floor_y + h or float(bp.y) + float(b.h) <= floor_y:
						continue
					var bn: PackedFloat64Array = b.nodes
					for m in range(0, bn.size(), 2):
						_circle(hit, x - float(bp.x) - bn[m], z - float(bp.z) - bn[m + 1], r + float(b.r))
				for o: Dictionary in boxes:
					if floor_y >= float(o.top) or floor_y + h <= float(o.bottom):
						continue
					var c: float = o.c
					var s: float = o.s
					var u := (x - float(o.x)) * c - (z - float(o.z)) * s
					var v := (x - float(o.x)) * s + (z - float(o.z)) * c
					var du := float(o.w) + r - absf(u)
					var dv := float(o.d) + r - absf(v)
					if minf(du, dv) <= hit[0]:
						continue
					hit[0] = minf(du, dv)
					var sx := (signf(u) if u != 0.0 else 1.0) if du < dv else 0.0
					var sz := 0.0 if du < dv else (signf(v) if v != 0.0 else 1.0)
					hit[1] = sx * c + sz * s
					hit[2] = sz * c - sx * s
				var edge := Terrain.gap(home, x, z) + r
				if edge > hit[0]:
					var dd := sqrt((x - a.x) * (x - a.x) + (z - a.z) * (z - a.z))
					if dd == 0.0:
						dd = 1.0
					hit[0] = edge
					hit[1] = (a.x - x) / dd
					hit[2] = (a.z - z) / dd
			if hit[0] <= 0.00001:
				break
			if iteration == 9:
				p.x = x0
				p.z = z0
				break
			p.x = float(p.x) + hit[0] * hit[1]
			p.z = float(p.z) + hit[0] * hit[2]
	p.y = Terrain.height(home, p.x, p.z)


static func _circle(hit: Array, x: float, z: float, radius: float) -> void:
	var d := sqrt(x * x + z * z)
	if radius - d <= hit[0]:
		return
	hit[0] = radius - d
	hit[1] = x / d if d else 1.0
	hit[2] = z / d if d else 0.0


## Is the line from the foe to p cut by scenery or a tall solid?
static func blocked(p: Variant, f: Dictionary) -> bool:
	var solids: Variant = _solids_of(f)
	if solids == null:
		return false
	var dx := float(p.x) - float(f.x)
	var dz := float(p.z) - float(f.z)
	var length := dx * dx + dz * dz
	if length == 0.0:
		length = 1.0
	for o: Dictionary in scenery:
		if maxf(float(f.y), float(p.y)) + 1.0 < float(o.bottom) or minf(float(f.y), float(p.y)) + 0.5 > float(o.top):
			continue
		var x := float(f.x) - float(o.x)
		var z := float(f.z) - float(o.z)
		if absf(x) > absf(dx) + 6.0 or absf(z) > absf(dz) + 6.0:
			continue
		var c: float = o.c
		var s: float = o.s
		var u := x * c - z * s
		var v := x * s + z * c
		var du := dx * c - dz * s
		var dv := dx * s + dz * c
		var w := float(o.w) + 0.08
		var d := float(o.d) + 0.08
		if absf(2.0 * u + du) <= 2.0 * w + absf(du) and absf(2.0 * v + dv) <= 2.0 * d + absf(dv) \
				and absf(u * dv - v * du) <= w * absf(dv) + d * absf(du):
			return true
	for o: Dictionary in solids:
		if float(o.height) < 0.58:
			continue
		var t := maxf(0.0, minf(1.0, ((float(o.x) - float(f.x)) * dx + (float(o.z) - float(f.z)) * dz) / length))
		var ex := float(f.x) + t * dx - float(o.x)
		var ez := float(f.z) + t * dz - float(o.z)
		if sqrt(ex * ex + ez * ez) < float(o.r) + 0.06:
			return true
	return false


static func _finite(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))


static func _predator(f: Dictionary, p: Object) -> Dictionary:
	var yaw := float(f.angle) if (_n(f.get("wind")) > 0.0 or _n(f.get("swing")) > 0.0) and _finite(f.get("angle")) else atan2(p.x - float(f.x), p.z - float(f.z))
	return shape(f, f.get("type"), yaw)


## combatStep(space, p, q, j, dt): remember where everyone stood before the
## frame; the returned settle() replays the foe's and the walkers' moves
## through move_body. Call settle after the walkers stepped (main.js tick).
static func combat_step(space: Object, p: Object, q: Object, j: Dictionary, dt: float) -> Callable:
	var people: Array = []
	for a: Object in [p, q]:
		if a != null and int(a.ground) >= 0 and not Tour._t(a.get("auto")):
			people.append(a)
	var before: Array = []  # [[who, x, z, i], ...]
	for a: Object in people:
		var f := Journey.foe(j, int(a.ground))
		before.append([a, float(a.x), float(a.z), int(a.ground)])
		if Tour._t(f.get("hp")) or _n(f.get("exit")) > 0.0:
			before.append([f, float(f.x), float(f.z), int(a.ground)])
			_set_solids(f, space.solids(int(a.ground)))
	var find := func(who: Variant) -> Array:
		for e: Array in before:
			if is_same(e[0], who):
				return e
		return []
	return func() -> void:
		var seen: Array[int] = []
		for a: Object in people:
			var i := int(a.ground)
			if seen.has(i):
				continue
			seen.append(i)
			var f := Journey.foe(j, i)
			var old: Array = find.call(f)
			if not Tour._t(f.get("hp")) or not Tour._t(f.get("active")) or old.is_empty():
				continue
			var group: Array = []
			for b: Object in people:
				var e: Array = find.call(b)
				if int(b.ground) == i and int(e[3]) == i and not Tour._t(b.get("auto")):
					group.append(b)
			if group.is_empty():
				continue
			var obstacles: Array = space.solids(i)
			var players: Array = []
			for b: Object in group:
				players.append(shape(b, "player", 0.0))
			var enemy := _predator(f, p)
			var target: Object = group[0]
			for b: Object in group.slice(1):
				target = target if distance(target, f) < distance(b, f) else b
			var goal := {"x": float(f.x), "z": float(f.z)}
			# When the line is blocked, walk around the obstacle before winding up.
			if blocked(target, f) and not Tour._t(f.get("wind")) and not Tour._t(f.get("broken")) and not Tour._t(f.get("swing")):
				var theta := atan2(target.x - float(old[1]), target.z - float(old[2]))
				var side := 1.0 if int(_n(f.get("cycle"))) % 2 else -1.0
				goal.x = float(old[1]) + side * cos(theta) * dt * 2.5
				goal.z = float(old[2]) - side * sin(theta) * dt * 2.5
			f.x = old[1]
			f.z = old[2]
			var goals: Array = []
			for b: Object in group:
				goals.append({"x": float(b.x), "z": float(b.z)})
				var start: Array = find.call(b)
				b.x = start[1]
				b.z = start[2]
			move_body(i, enemy, goal, obstacles, players)
			for k in players.size():
				var rest: Array = [enemy]
				for m in players.size():
					if m != k:
						rest.append(players[m])
				move_body(i, players[k], goals[k], obstacles, rest)


## A defeated animal leaves the combat simulation immediately. Its short
## walk out uses the same collision footprints without affecting wave timing.
static func leave_field(p: Object, f: Dictionary, dt: float, i: int, other: Object) -> void:
	var stored: Variant = _solids_of(f)
	var solids: Array = stored if stored != null else []
	var people: Array = []
	for a: Object in [p, other]:
		if a != null and int(a.ground) == i:
			people.append(shape(a, "player", 0.0))
	if not _finite(f.get("exitYaw")):
		f.exitYaw = atan2(p.x - float(f.x), p.z - float(f.z))
		var away: float = f.exitYaw + PI
		var best := -INF
		for turn: float in [0.0, 0.68, -0.68, 1.3, -1.3, 1.85, -1.85]:
			var yaw := away + turn
			var trial := {"x": float(f.x), "y": float(f.y), "z": float(f.z)}
			move_body(i, shape(trial, f.get("type"), yaw), {"x": float(f.x) + sin(yaw) * 4.6, "z": float(f.z) + cos(yaw) * 4.6}, solids, people)
			var score := distance(trial, f) + 0.35 * distance(trial, p) - 0.25 * absf(turn)
			if score > best:
				best = score
				f.exitGoal = yaw
	f.exit = maxf(0.0, _n(f.get("exit")) - dt)
	var diff: float = _n(f.get("exitGoal")) - float(f.exitYaw)
	var turn := atan2(sin(diff), cos(diff))
	var speed := minf(1.0, (2.5 - float(f.exit)) * 3.0)
	f.exitYaw = float(f.exitYaw) + signf(turn) * minf(absf(turn), dt * 5.3 * speed)
	var stride := dt * 2.6 * speed * maxf(0.08, cos(turn))
	var yaw2: float = f.exitYaw
	move_body(i, shape(f, f.get("type"), yaw2), {"x": float(f.x) + stride * sin(yaw2), "z": float(f.z) + stride * cos(yaw2)}, solids, people)


## Idle animals can turn before the next combat step. Reserve the entire
## turning circle, even while the guide is taking the player off the island.
## fox: {island, x, z} or null.
static func wave_site(space: Object, i: int, site: Dictionary, type: String, people: Array, fox: Variant) -> Variant:
	var prof: Array = PROFILES[type]
	var radius: float = float(prof[0]) + maxf(-float(prof[1]), float(prof[2])) + 0.04
	var h: float = prof[3]
	var solids: Array = space.solids(i)
	for n in 65:
		var ring := ceilf(n / 16.0) * 0.9
		var angle := n * PI / 8.0
		var x := float(site.x) + ring * sin(angle)
		var z := float(site.z) + ring * cos(angle)
		var y := Terrain.height(i, x, z)
		if Terrain.gap(i, x, z) > -radius:
			continue
		var bad := false
		for o: Dictionary in solids:
			var base := Terrain.height(i, o.x, o.z)
			if sqrt((float(o.x) - x) ** 2 + (float(o.z) - z) ** 2) < radius + float(o.r) and y < base + float(o.height) and y + h > base:
				bad = true
				break
		if bad:
			continue
		for o: Dictionary in scenery:
			if y < float(o.top) and y + h > float(o.bottom) and absf((x - float(o.x)) * float(o.c) - (z - float(o.z)) * float(o.s)) < float(o.w) + radius \
					and absf((x - float(o.x)) * float(o.s) + (z - float(o.z)) * float(o.c)) < float(o.d) + radius:
				bad = true
				break
		if bad:
			continue
		for a: Variant in people:
			if a != null and sqrt((float(a.x) - x) ** 2 + (float(a.z) - z) ** 2) < radius + float(PROFILES.player[0]):
				bad = true
				break
		if bad:
			continue
		if fox is Dictionary and int(fox.get("island", -1)) == i and sqrt((float(fox.x) - x) ** 2 + (float(fox.z) - z) ** 2) < radius + float(PROFILES.fox[0]) + float(PROFILES.fox[2]):
			continue
		return {"x": x, "y": y, "z": z}
	return null


## battleView(camera, p, f, space, dt): lift the camera over the duel until
## both fighters are clear. `state` is this camera's memory ({} = none).
## keep (stage17, the sword melted): the soothing is framed in the tour too, from the approach to the walk-out.
static func battle_view(cam: Camera3D, state: Dictionary, p: Object, f: Variant, space: Object, dt: float, keep := false) -> void:
	var on: bool = f is Dictionary and (Tour._t(f.get("hp")) or (keep and Tour._t(f.get("exit")))) and (keep or (Tour._t(f.get("active")) and not Tour._t(p.get("auto"))))
	if not on or distance(p, f) > (9.0 if keep else 6.0):
		state.clear()
		return
	var g := int(p.ground)
	var eye := cam.global_position
	var a := Vector3(p.x, p.y + 0.73, p.z)
	var b := Vector3(f.x, Terrain.height(g, f.x, f.z) + 0.68, f.z)
	var x := (a.x + b.x) / 2.0
	var z := (a.z + b.z) / 2.0
	var y := (a.y + b.y) / 2.0
	var clear := func(e: Vector3) -> bool: return space.view(g, a, b, e)
	if keep:  # a steady side-on shot of both, clear to their feet (else the other side, else raised); eased, not cut
		var line := atan2(b.x - a.x, b.z - a.z)
		var feet := func(e: Vector3) -> bool: return clear.call(e) and space.view(g, a - Vector3(0.0, 0.55, 0.0), b - Vector3(0.0, 0.5, 0.0), e)
		var r := maxf(4.6, Vector2(b.x - a.x, b.z - a.z).length() * 1.3 + 2.8)
		if not state.has("yaw"):
			var now := atan2(eye.x - x, eye.z - z)
			var left := line + PI / 2.0 + 0.35  # swung a little behind 문길 (towards line + PI)
			var right := line - PI / 2.0 - 0.35
			state.yaw = left if absf(angle_difference(now, left)) < absf(angle_difference(now, right)) else right
		if Tour._t(f.get("exit")) and state.has("at"):  # walking off: the eye keeps its place (moving as 문길 moves) and stays on him; the animal goes out of the shot
			if not state.has("stay"):
				state.stay = a
			var moved: Vector3 = a - (state.stay as Vector3)
			cam.look_at_from_position((state.at as Vector3) + moved, a.lerp(b, 0.25 * clampf(1.0 - moved.length() / 3.0, 0.0, 1.0)), Vector3.UP)
			return
		var want := Vector3.ZERO
		var found := false
		var sides: Array[float] = [float(state.yaw), float(state.yaw) + PI + (-0.7 if angle_difference(line, float(state.yaw)) < 0.0 else 0.7)]
		if state.get("flip", false):
			sides.reverse()
		for side: float in sides:
			var up := 0.0
			while up <= 3.2:
				var e := Vector3(x + sin(side) * r, y + 1.8 + up, z + cos(side) * r)
				if feet.call(e):
					want = e
					found = true
					state.flip = side != float(state.yaw)  # keep to the side that worked: no swinging round each frame
					break
				up += 0.4
			if found:
				break
		if not found:
			want = Vector3(x + sin(float(state.yaw)) * r, y + 5.0, z + cos(float(state.yaw)) * r)
		var at: Vector3 = want if not state.has("at") else (state.at as Vector3).lerp(want, 1.0 - exp(-dt * 3.0))
		state.at = at
		state.i = g
		state.lift = 0.0
		cam.look_at_from_position(at, Vector3(x, y, z), Vector3.UP)
		return
	var old := state.duplicate()
	if (old.is_empty() or float(old.lift) < 0.015) and clear.call(eye) and Vector2(eye.x - p.x, eye.z - p.z).length() > 2.4:
		state.clear()
		return
	var radius := maxf(4.3, Vector2(eye.x - p.x, eye.z - p.z).length())
	var yaw := atan2(eye.x - p.x, eye.z - p.z)
	var rise := maxf(1.8, eye.y - y)
	var desired: float = float(old.lift) * exp(-dt * 2.6) if not old.is_empty() and int(old.i) == g else 0.0
	var blend := minf(1.0, desired * 4.0)
	var lift := desired
	while lift <= 1.05:
		var rr := radius * maxf(0.08, 1.0 - lift)
		var e := Vector3(x + sin(yaw) * rr, y + rise + lift * 3.6, z + cos(yaw) * rr)
		if lift == desired and not old.is_empty() and blend < 1.0 and clear.call(eye):
			e = eye + (e - eye) * blend
			if clear.call(e):
				cam.look_at_from_position(e, Vector3(p.x + (x - p.x) * blend, p.y + 1.15 + (y - p.y - 1.15) * blend, p.z + (z - p.z) * blend), Vector3.UP)
				state.merge({"i": g, "lift": lift}, true)
				return
		if not clear.call(e) and lift < 1.0:
			lift += 0.05
			continue
		cam.look_at_from_position(e, Vector3(x, y, z), Vector3.UP)
		state.merge({"i": g, "lift": lift}, true)
		break
