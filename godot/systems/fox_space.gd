# fox-space.js createFoxSpace() and frameFox(), scenery.js sceneryHit(), journey.js places.
class_name FoxSpace
extends RefCounted
## Obstacles in world coordinates, heights relative to the turf. Data comes
## from tools/ref/animals.cjs data (the original's own solids, baked/animals/space.json).
## Points are Vector3 (x, y, z); only the eye tests read y.
## A hit is Vector3(x, z, r); NONE (r < 0) means clear.
## The scenery boxes are kept sorted by x so a query only visits the boxes the
## original's own reject test (|x| > |dx| + 6) would keep, in the same order.

const NONE := Vector3(0, 0, -1)
const PLAY_SPOT := Vector2(1.27, 0.65)

var _solids: Array[PackedFloat64Array] = []  # per island: x, z, r, height
var _trees: Array[PackedInt32Array] = []     # per island: solid index of each tree
var _box := PackedFloat64Array()             # scenery: x z c s w d top bottom raised (9)
var _over := PackedFloat64Array()            # scenery overhead (canopy), same layout
var _box_x := PackedFloat64Array()           # sorted x of each box, for the window
var _box_order := PackedInt32Array()
var calls := 0                               # obstacle() calls (performance probe)


func _init(path: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for list: Array in d.islands:
		var s := PackedFloat64Array()
		var trees := PackedInt32Array()
		for o: Dictionary in list:
			if bool(o.tree):
				trees.append(s.size() / 4)
			s.append_array([float(o.x), float(o.z), float(o.r), float(o.height)])
		_solids.append(s)
		_trees.append(trees)
	_box = _pack(d.scenery)
	_over = _pack(d.overhead)
	var xs: Array = []
	for k in _box.size() / 9:
		xs.append([_box[k * 9], k])
	xs.sort()
	for e: Array in xs:
		_box_x.append(e[0])
		_box_order.append(e[1])
	for i in _solids.size():
		set_rock(i, Terrain.island(i).x - 1.93, Terrain.island(i).z + (2.4 if i == 4 else -0.44))


static func _pack(list: Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for b: Dictionary in list:
		out.append_array([b.x, b.z, b.c, b.s, b.w, b.d, b.top, b.bottom, 1.0 if b.raised else 0.0])
	return out


## environment.js rolling rock (zones()[i].rock), solid 0 of every island.
func set_rock(i: int, x: float, z: float) -> void:
	_solids[i][0] = x
	_solids[i][1] = z


## world.js trees: a felled tree is 0.48 m, a standing one 5 m.
func set_felled(i: int, n: int, felled: bool) -> void:
	_solids[i][_trees[i][n] * 4 + 3] = 0.48 if felled else 5.0


## journey.js places[i]: fire, spring, den.
static func place(i: int, what: String) -> Vector3:
	var a := Terrain.island(i)
	var o := Vector2(-4.4, -1)
	if what == "fire":
		o = Vector2(0, -4.8) if i == 3 else Vector2(2, 1.6)
	elif what == "spring":
		o = Vector2(3, -1) if i == 3 else Vector2(2, -2.6)
	return Vector3(a.x + o.x, a.y, a.z + o.y)


static func offset(p: Vector3, angle: float, r: float) -> Vector3:
	return Vector3(p.x + r * sin(angle), 0, p.z + r * cos(angle))


static func distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## issue 10: a new thing standing on island i (x, z, radius, height) that the animals walk round and the
## camera's eye tests see, after the original's list (its indices, the rocks and trees, stay as they were).
func add_solid(i: int, x: float, z: float, r: float, height: float) -> void:
	_solids[i].append_array([x, z, r, height])


func solids(i: int) -> PackedFloat64Array:
	return _solids[i]


func obstacle(i: int, a: Vector3, b: Vector3, pad: float, eye := false, exit := false) -> Vector3:
	calls += 1
	var s := _solids[i]
	var dx := b.x - a.x
	var dz := b.z - a.z
	var length := dx * dx + dz * dz
	if length == 0.0:
		length = 1.0
	for k in range(0, s.size(), 4):
		var x := s[k] - a.x
		var z := s[k + 1] - a.z
		var r := s[k + 2] + pad
		var u := maxf(0.0, minf(1.0, (x * dx + z * dz) / length))
		var d2 := (x - u * dx) * (x - u * dx) + (z - u * dz) * (z - u * dz)
		if d2 >= r * r:
			continue
		# Old saves and free walking can leave a foot inside a baked rock.
		# Permit only a strictly outward path from an existing overlap.
		if exit and x * dx + z * dz < 0.0:
			continue
		if eye:
			var entry := maxf(0.0, u - sqrt((r * r - d2) / length))
			if a.y + entry * (b.y - a.y) > Terrain.height(i, s[k], s[k + 1]) + s[k + 3] + pad:
				continue
		return Vector3(s[k], s[k + 1], s[k + 2])
	if eye or length > 1.0:
		var n := ceili(sqrt(length) * 2.0)
		for k in range(1, n):
			var x := a.x + dx * k / n
			var z := a.z + dz * k / n
			var outside := Terrain.gap(i, x, z) > -0.27
			if (not outside and a.y + (b.y - a.y) * k / n < Terrain.height(i, x, z) + pad) if eye else outside:
				return Vector3(x, z, 0.6)
	return scenery_hit(a, b, pad, eye)


## scenery.js sceneryHit(p, eye, pad, camera, canopy = true) → Vector3(x, z, r), t in last_t.
var last_t := 1.0
func scenery_hit(p: Vector3, eye: Vector3, pad: float, camera := false, canopy := true) -> Vector3:
	var focus := p.y
	var t := 1.0
	var hit := NONE
	var dx := eye.x - p.x
	var dy := eye.y - focus
	var dz := eye.z - p.z
	# Boxes with |p.x - b.x| <= |dx| + 6, in their original order.
	var lo_x := _box_x.bsearch(p.x - absf(dx) - 6.0, true)
	var hi_x := _box_x.bsearch(p.x + absf(dx) + 6.0, false)
	var picks := _box_order.slice(lo_x, hi_x)
	picks.sort()
	var n_over := _over.size() / 9 if camera and canopy else 0
	for q in picks.size() + n_over:
		var list := _box if q < picks.size() else _over
		var o := (picks[q] if q < picks.size() else q - picks.size()) * 9
		if not camera and list[o + 8] > 0.5:
			continue
		var x := p.x - list[o]
		var z := p.z - list[o + 1]
		if absf(x) > absf(dx) + 6.0 or absf(z) > absf(dz) + 6.0:
			continue
		var c := list[o + 2]
		var sn := list[o + 3]
		var w := list[o + 4]
		var d := list[o + 5]
		var span := _slab(x * c - z * sn, dx * c - dz * sn, -w - pad, w + pad, Vector2(0, t))
		if span.x > span.y:
			continue
		span = _slab(x * sn + z * c, dx * sn + dz * c, -d - pad, d + pad, span)
		if span.x > span.y:
			continue
		if camera:
			span = _slab(focus, dy, list[o + 7], list[o + 6] + 0.13, span)
			if span.x > span.y or not span.x > 0.0:
				continue
		t = span.x
		hit = Vector3(list[o], list[o + 1], Vector2(w, d).length())
	last_t = t
	return hit


## One slab of scenery.js: narrows (lo, hi); lo > hi means missed.
static func _slab(offset_: float, change: float, mn: float, mx: float, span: Vector2) -> Vector2:
	if absf(change) < 1e-6:
		return span if offset_ >= mn and offset_ <= mx else Vector2(1, 0)
	var a := (mn - offset_) / change
	var k := (mx - offset_) / change
	return Vector2(maxf(span.x, minf(a, k)), minf(span.y, maxf(a, k)))


func safe(i: int, p: Vector3, edge := 0.85) -> bool:
	return Terrain.gap(i, p.x, p.z) <= -edge and obstacle(i, p, p, 0.24).z < 0.0


func clear(i: int, a: Vector3, b: Vector3) -> bool:
	return obstacle(i, a, b, 0.22).z < 0.0


func _blocked(i: int, a: Vector3, b: Vector3, pad: float) -> bool:
	return obstacle(i, a, b, pad).z >= 0.0


## Where 문길 kneels and how the animal turns: {base, heading, facing} or {}.
func pose(ground: int, q: Vector3, fox: Vector3, kind: String) -> Dictionary:
	if ground < 0 or ground >= _solids.size():
		return {}
	var i := ground
	if not safe(i, q) or not safe(i, fox, 0.55) or _blocked(i, q, fox, 0.22):
		return {}
	var angle := atan2(fox.x - q.x, fox.z - q.z)
	for turn: int in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
		var heading := angle + turn * PI / 8.0
		var base := offset(q, heading, PLAY_SPOT.x if kind == "play" else PLAY_SPOT.y)
		if not safe(i, base, 1.08) or _blocked(i, q, base, 0.24) or _blocked(i, fox, base, 0.24):
			continue
		var facing := heading + (PI - 0.25 if kind == "play" else PI / 2.0)
		var nose := offset(base, facing, 0.63)
		var tail := offset(base, facing, -0.82)
		if _blocked(i, tail, nose, 0.22) or _blocked(i, q, nose, 0.18):
			continue
		return {"base": base, "heading": heading, "facing": facing}
	return {}


## Follow a short tangent around a blocked line. Never steer the player.
## Returns the target itself when clear, a stepping point, or null.
func waypoint(i: int, from: Vector3, target: Vector3) -> Variant:
	var hit := obstacle(i, from, target, 0.24)
	if hit.z < 0.0:
		return target
	if not safe(i, target, 0.35):
		return null
	var best: Variant = null
	var cost := INF
	var angle := atan2(target.x - from.x, target.z - from.z)
	var h := Vector3(hit.x, 0, hit.y)
	for side: int in [-1, 1]:
		for scale: float in [1.0, 1.5, 2.2, 3.2]:
			var point := offset(h, angle + side * PI / 2.0, (hit.z + 0.36) * scale)
			var length := distance(from, point) + distance(point, target)
			if length >= cost or not safe(i, point, 1.1) or _blocked(i, from, point, 0.23) or _blocked(i, point, target, 0.23):
				continue
			best = point
			cost = length
	if best != null:
		return best
	# A corner or cluster can hide the far side of the first obstacle.
	# Search for a visible stepping stone that clears the next corner too.
	for len: float in [1.3, 2.5, 4.0]:
		for turn: int in [1, -1, 2, -2, 3, -3, 4, -4, 5, -5]:
			var point := offset(from, angle + turn * PI / 8.0, len)
			if safe(i, point, 1.1) and not _blocked(i, from, point, 0.23) and not _blocked(i, point, target, 0.23):
				return point
	return null


func clearing(i: int, p: Vector3) -> Variant:
	var a := Terrain.island(i)
	var inward := atan2(a.x - p.x, a.z - p.z)
	for len: float in [1.7, 2.6, 3.6]:
		for turn: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5]:
			var point := offset(p, inward + turn * PI / 8.0, len)
			if safe(i, point, 1.6) and not _blocked(i, point, point, 0.75) and obstacle(i, p, point, 0.28, false, true).z < 0.0:
				return point
	return null


## The tea camera sweeps from the front to the right of the hearth.
## Keep the full resting pose clear, including the brush and the nose.
func tea_seat(i: int, leader: Vector3) -> Dictionary:
	var fire := place(i, "fire")
	for xz: Vector2 in [Vector2(-1.9, 1.45), Vector2(-2.3, 0), Vector2(2.5, -1.5), Vector2(-1.9, 2.8)]:
		var seat := Vector3(fire.x + xz.x, 0, fire.z + xz.y)
		if distance(seat, leader) < 1.05 or not safe(i, seat, 1.2):
			continue
		var yaw := atan2(0.66 - xz.x, -0.52 - xz.y)
		if not _blocked(i, offset(seat, yaw, -0.9), offset(seat, yaw, 0.68), 0.29):
			return {"x": seat.x, "z": seat.z, "yaw": yaw}
	return {}


func landing(i: int, target: Vector3, yaw: float) -> Vector3:
	var a := Terrain.island(i)
	var home := Vector3(a.x, a.y, a.z)
	for r: float in [a.w - 2.0, a.w * 0.55, 2.0]:
		for n in 16:
			var point := offset(home, yaw + n * PI / 8.0, r)
			if safe(i, point, 1.1) and not _blocked(i, point, target, 0.28):
				return point
	return home


func view(i: int, a: Vector3, b: Vector3, eye: Vector3) -> bool:
	return obstacle(i, a, eye, 0.15, true).z < 0.0 and obstacle(i, b, eye, 0.16, true).z < 0.0


## frameFox(): sweep around the subjects instead of lerping through their
## heads. Tests the actual interpolated eye, including a dragged orbit.
func frame_fox(cam: Camera3D, aspect: float, ground: int, p: Vector3, fox: Vector3, kind: String, angle: float, blend: float, observing := false) -> void:
	var play := kind == "play"
	var belly := kind == "belly"
	var hearth := ground == 0 and distance(p, Vector3(0, 0, 0)) < 1.5
	var eye := cam.position
	var x := (p.x + fox.x) / 2.0
	var z := (p.z + fox.z) / 2.0
	var start := atan2(eye.x - x, eye.z - z)
	var goal := atan2(fox.x - p.x, fox.z - p.z) + (-1.18 if play else 0.39 if hearth else 0.88 if belly else 0.94) + angle
	var theta := start + atan2(sin(goal - start), cos(goal - start)) * blend
	var range_ := (2.55 if play else 2.34) * maxf(1.0, (1.18 if play else 0.94) / aspect)
	var r := Vector2(eye.x - x, eye.z - z).length() * (1.0 - blend) + range_ * blend
	var height := maxf(p.y + 1.0, eye.y * (1.0 - blend) + (fox.y + (1.04 if play else 1.06 if belly else 1.75 if hearth else 1.34)) * blend)
	var a := Vector3(p.x, p.y + 0.75, p.z)
	var b := Vector3(fox.x, fox.y + (0.31 if belly else 0.43), fox.z)
	if observing and view(ground, a, b, eye):
		return
	for lift: float in [0.0, 1.1, 2.6, 4.0]:
		for turn: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7, 8]:
			var yaw := theta + turn * PI / 8.0
			var span := r / (1.0 + lift * 0.3)
			var e := Vector3(x + span * sin(yaw), height + lift, z + span * cos(yaw))
			if view(ground, a, b, e):
				cam.look_at_from_position(e, Vector3(x, p.y + 1.15 + ((0.65 if play else 0.57) - 1.15) * blend, z), Vector3.UP)
				return
	cam.look_at_from_position(Vector3(x, p.y + 4.5, z + 0.1), Vector3(x, p.y + 0.5, z), Vector3.UP)
