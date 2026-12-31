# fish.js mood()/createFish() update/state/brook, environment.js streams/bank.
class_name Fish
extends RefCounted
## Three fish in every stream and a small school that keeps a swimmer company.
## Plain animal reflex: a hand in the water draws them in, a still figure on
## the bank lets them drift closer, a running step or a jump scatters them.
## Draws through the bake's three instanced meshes (bake.cjs names them
## fish, fishRings, fishDrops). Players: x, y, z, vx, vy, vz, ground, optional swim.

signal cue(name: String)  # sound.cue('ripple')

const SEA := -15.0

class One:
	var stream := -1     # island of the brook, -1 for the sea school
	var island := -1
	var home := Vector3.ZERO
	var y := 0.0
	var size := 0.42
	var x := 0.0
	var z := 0.0
	var vx := 0.0
	var vz := 0.0
	var yaw := 0.0
	var fear := 0.0
	var phase := 0.0
	var slot := 0
	var fade := 0.0

var fishes: Array[One] = []
var school: Array[One] = []
var _mesh: MultiMesh
var _rings: MultiMesh
var _drops: MultiMesh
var _ripples: Array[Dictionary] = []
var _beads: Array[Dictionary] = []
var _ring := 0
var _bead := 0
var _company := 0.0
var _rest := 0.0
var _was_swim := false
var _last_kind := ""
var _nibble := 0.0
var _scatter_cue := false
var seen := {"gather": 0, "hand": 0, "flee": 0, "school": 0, "beside": 0.0, "nearest": INF}
static var _streams: Array[Dictionary] = []


## environment.js streams[i]: {spring, length, dx, dz}.
static func stream(i: int) -> Dictionary:
	if _streams.is_empty():
		for k in Terrain.ISLANDS.size():
			var a := Terrain.island(k)
			var spring := FoxSpace.place(k, "spring")
			var x := a.x + (-1.0 if k == 2 else 1.0) * (a.w - 0.12) - spring.x
			var z := a.z - spring.z
			var length := Vector2(x, z).length()
			_streams.append({"spring": spring, "length": length, "dx": x / length, "dz": z / length})
	return _streams[i]


static func bank(q: Vector3, s: Dictionary) -> float:
	var spring: Vector3 = s.spring
	var x := q.x - spring.x
	var z := q.z - spring.z
	var u := clampf(x * s.dx + z * s.dz, 0.0, s.length)
	return Vector2(x - s.dx * u, z - s.dz * u).length()


static func mood(gap: float, speed: float, fear: float, hand: bool) -> String:
	if fear > 0.0:
		return "flee"
	if hand:
		return "hand"
	if gap < 4.0 and speed > 6.0:
		return "startle"
	if gap < 4.6 and speed < 4.5:
		return "gather"
	return "idle"


func _init(baked: BakedScene) -> void:
	for i in Terrain.ISLANDS.size():
		var s := stream(i)
		var spring: Vector3 = s.spring
		for k: float in [0.3, 0.55, 0.8]:
			var f := One.new()
			f.stream = i
			f.island = i
			f.home = Vector3(spring.x + s.dx * s.length * k, 0, spring.z + s.dz * s.length * k)
			f.y = spring.y + 0.12
			f.x = f.home.x
			f.z = f.home.z
			f.phase = k * 9.0 + i
			fishes.append(f)
	for n in 7:
		var f := One.new()
		f.y = SEA
		f.size = 0.42 + 0.05 * (n % 3)
		f.phase = n * 1.7
		f.slot = n
		school.append(f)
		fishes.append(f)
	for k in 8:
		_ripples.append({"x": 0.0, "y": 0.0, "z": 0.0, "size": 0.0, "age": 9.0})
	for k in 18:
		_beads.append({"x": 0.0, "y": 0.0, "z": 0.0, "vx": 0.0, "vy": 0.0, "vz": 0.0, "fall": 0.0, "age": 9.0})
	_mesh = _find(baked, "fish")
	_rings = _find(baked, "fishRings")
	_drops = _find(baked, "fishDrops")
	# Continue from the bake: where each fish was drawn (size × fade for the school).
	# ponytail: velocity and fear are not in the bake; they start at rest.
	# Read the inst table itself: a headless RenderingServer keeps no MultiMesh transforms.
	var rec: Variant = null
	for d: Dictionary in baked.manifest.meshes:
		if d.get("name", "") == "fish" and d.has("inst"):
			rec = int(d.inst)
	var inst_file := "%s/inst/%d.bin" % [baked.dir, rec] if rec != null else ""
	if rec != null and FileAccess.file_exists(inst_file):  # packed .scn builds (web) have no raw bake folder
		var arr := Array(FileAccess.get_file_as_bytes(inst_file).to_float32_array())
		for k in mini(fishes.size(), int(baked.manifest.inst[rec].count)):
			var xf := BakedScene._matrix(arr, k * 16)
			var f := fishes[k]
			var s := xf.basis.get_scale().x
			if s <= 0.0:
				continue
			f.x = xf.origin.x
			f.z = xf.origin.z
			f.yaw = xf.basis.orthonormalized().get_euler().y  # drawn yaw, wiggle included
			if f.stream < 0:
				f.fade = s / f.size


static func _find(baked: BakedScene, name: String) -> MultiMesh:
	var n := baked.find_child(name, true, false)
	return (n as MultiMeshInstance3D).multimesh if n is MultiMeshInstance3D else null


## Under the surface the droplets become rising air beads.
func ripple(x: float, y: float, z: float, size := 0.5, splash := 0, bubbles := false) -> void:
	if not bubbles:
		_ripples[_ring % 8].merge({"x": x, "y": y, "z": z, "size": size, "age": 0.0}, true)
		_ring += 1
	for n in splash:
		var a := n * 2.4 + x
		_beads[_bead % 18].merge({"x": x, "y": y, "z": z, "vx": cos(a) * 0.6, "vy": 1.4 + 0.3 * (n % 3), "vz": sin(a) * 0.6, "age": 0.0, "fall": -1.2 if bubbles else 4.5}, true)
		_bead += 1


static func _put(mm: MultiMesh, k: int, pos: Vector3, yaw: float, scale: float) -> void:
	if mm and k < mm.instance_count:
		mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), pos))


## fish(t, dt, p, bond.state(), hero): `hand` is the hero's fingertips (Petting.hand_point()).
func update(t: float, dt: float, p: Object, bond: Dictionary, hand_tip: Vector3, hero_yaw := 0.0) -> void:
	var swim: bool = p.get("swim") == true
	var speed := Vector2(p.vx, p.vz).length()
	var touching: bool = bond.get("name") == "물고기" and str(bond.get("kind", "")) != ""
	var hand := hand_tip
	if touching and not swim and p.ground >= 0:
		# The fingertips dip at the bank; the fish answer in the open water beside them.
		var s := stream(p.ground)
		var sp: Vector3 = s.spring
		var u: float = (hand.x - sp.x) * s.dx + (hand.z - sp.z) * s.dz
		var across := clampf((hand.x - sp.x) * -s.dz + (hand.z - sp.z) * s.dx, -0.36, 0.36)
		hand = Vector3(sp.x + s.dx * u - s.dz * across, sp.y + 0.1, sp.z + s.dz * u + s.dx * across)
	if touching and bond.kind != _last_kind:
		cue.emit("ripple")
		var under: bool = swim and p.y < -16.6
		ripple(hand.x, hand.y if under else (SEA + 0.01 if swim else hand.y), hand.z, 0.4, 6, under)
	_last_kind = bond.kind if touching else ""
	if touching:
		_nibble -= dt
		if _nibble < 0.0:
			_nibble = 1.1
			if not swim or p.y > -16.6:
				ripple(hand.x, SEA + 0.01 if swim else hand.y, hand.z, 0.22)
	# The school joins a swimmer for a while, drifts off, and returns later.
	if swim and not _was_swim and _rest <= 0.0:
		_company = 16.0
		for n in school.size():
			var f := school[n]
			f.x = p.x + 5.0 * cos(n)
			f.z = p.z + 5.0 * sin(n)
			f.vx = 0.0
			f.vz = 0.0
			f.fear = 0.0
	_was_swim = swim
	if _company > 0.0:
		_company -= dt
		if _company <= 0.0 or not swim:
			_company = 0.0
			_rest = 24.0
	_rest = maxf(0.0, _rest - dt)
	var deep: bool = p.y < -16.6
	var index := 0
	var startled: One = null
	seen = {"gather": 0, "hand": 0, "flee": 0, "school": 0, "beside": 0.0, "nearest": INF}
	for f in fishes:
		var sea := f.stream < 0
		var live: bool = (_company > 0.0 or f.fade > 0.0) if sea else (f.island == p.ground or Vector2(f.x - p.x, f.z - p.z).length() < 60.0)
		f.fade = clampf(f.fade + (-dt if sea and _company <= 0.0 else dt) * 0.8, 0.0, 1.0)
		if not live or (sea and f.fade <= 0.0):
			_put(_mesh, index, Vector3.ZERO, 0.0, 0.0)
			index += 1
			continue
		var gap := Vector2(f.x - p.x, f.z - p.z).length()
		var near: bool = swim if sea else p.ground == f.island
		f.fear = maxf(0.0, f.fear - dt)
		var m := mood(gap, 0.0 if sea else speed, f.fear, touching and (sea or str(bond.kind) != "")) if near else "idle"
		if m == "startle" or (not sea and near and float(p.vy) > 3.0 and gap < 4.0):
			f.fear = 2.4
			startled = f
			m = "flee"
		if seen.has(m):
			seen[m] += 1
		if sea:
			seen.school += 1
			seen.beside = maxf(seen.beside, gap)
		else:
			seen.nearest = minf(seen.nearest, gap)
		var swirl := t * (0.9 if sea else 1.6) + f.phase
		var gx := 0.0
		var gz := 0.0
		var pace := 0.0
		if m == "flee":
			var d := maxf(0.01, gap)
			gx = f.x + ((f.x - p.x) / d) * 3.0
			gz = f.z + ((f.z - p.z) / d) * 3.0
			pace = 3.2
		elif m == "hand":
			var r := 0.5 + 0.12 * (f.slot % 3) if sea else 0.28
			gx = hand.x + r * cos(swirl * 1.4)
			gz = hand.z + r * sin(swirl * 1.4)
			pace = 1.4
		elif sea:
			# Swim alongside, a little behind and to the side, never in front of the face.
			var side := (1.0 if f.slot % 2 else -1.0) * (0.9 + 0.3 * (f.slot >> 1))
			var heading := atan2(p.vx, p.vz) if speed > 0.4 else hero_yaw
			var back := -0.4 - 0.35 * (f.slot >> 1)
			gx = p.x + side * cos(heading) + back * sin(heading) + 0.2 * sin(swirl)
			gz = p.z - side * sin(heading) + back * cos(heading) + 0.2 * cos(swirl)
			pace = maxf(1.5, speed + minf(4.0, gap * 2.0))
		elif m == "gather":
			# Hold in the open water a little to the side of the figure on the bank, on their own side.
			var s := stream(f.stream)
			var sp: Vector3 = s.spring
			var near_u: float = (p.x - sp.x) * s.dx + (p.z - sp.z) * s.dz
			var home_u: float = (f.home.x - sp.x) * s.dx + (f.home.z - sp.z) * s.dz
			var u := near_u + (0.9 if home_u > near_u else -0.9)
			gx = sp.x + s.dx * u + 0.3 * cos(swirl)
			gz = sp.z + s.dz * u + 0.3 * sin(swirl)
			pace = 0.7
		else:
			var s := stream(f.stream)
			gx = f.home.x + 0.5 * s.dx * sin(swirl * 0.4)
			gz = f.home.z + 0.5 * s.dz * sin(swirl * 0.4)
			pace = 0.45
		var dx := gx - f.x
		var dz := gz - f.z
		var dd := Vector2(dx, dz).length()
		var w := 1.0 - exp(-3.0 * dt)
		var v := minf(pace, dd * 2.0)
		f.vx += ((dx / dd * v if dd else 0.0) - f.vx) * w
		f.vz += ((dz / dd * v if dd else 0.0) - f.vz) * w
		f.x += f.vx * dt
		f.z += f.vz * dt
		if not sea:
			# Stay inside the wet strip of the stream bed.
			var s := stream(f.stream)
			var sp: Vector3 = s.spring
			var u := clampf((f.x - sp.x) * s.dx + (f.z - sp.z) * s.dz, 0.2, s.length - 0.2)
			var across := clampf((f.x - sp.x) * -s.dz + (f.z - sp.z) * s.dx, -0.48, 0.48)
			f.x = sp.x + s.dx * u - s.dz * across
			f.z = sp.z + s.dz * u + s.dx * across
		var moving := Vector2(f.vx, f.vz).length()
		if moving > 0.05:
			var want := atan2(-f.vz, f.vx)
			f.yaw += atan2(sin(want - f.yaw), cos(want - f.yaw)) * minf(1.0, dt * 6.0)
		# At the surface only the backs and fins break the water beside the swimmer.
		var y: float = ((p.y + 0.35 + 0.15 * sin(swirl)) if deep else SEA - 0.05 + 0.025 * sin(swirl * 1.3)) if sea else f.y
		if m == "hand" and sea and deep:
			y = hand.y - 0.05 + 0.04 * sin(swirl * 2.0)
		_put(_mesh, index, Vector3(f.x, y, f.z), f.yaw + 0.18 * sin(t * (4.0 + moving * 3.0) + f.phase), f.size * (f.fade * (0.6 if deep else 1.0) if sea else 1.0))
		if _mesh and _mesh.use_colors:
			_mesh.set_instance_color(index, Color(1, 1, 1))
		index += 1
	if startled and not _scatter_cue:
		ripple(startled.x, startled.y + 0.01, startled.z, 0.6)
		cue.emit("ripple")
	_scatter_cue = startled != null
	for k in _ripples.size():
		var r := _ripples[k]
		r.age += dt
		var a := maxf(0.0, 1.0 - r.age / 1.3)
		_put(_rings, k, Vector3(r.x, r.y, r.z), 0.0, r.size * (0.3 + r.age * 1.1) if a else 0.0)
		_show(_rings, k, a)
	for k in _beads.size():
		var r := _beads[k]
		r.age += dt
		var a := maxf(0.0, 1.0 - r.age / 0.7)
		r.vy -= r.fall * dt
		r.x += r.vx * dt
		r.y += r.vy * dt
		r.z += r.vz * dt
		_put(_drops, k, Vector3(r.x, r.y, r.z), 0.0, 1.0 if a else 0.0)
		_show(_drops, k, a)


static func _show(mm: MultiMesh, k: int, a: float) -> void:
	if mm and mm.use_colors and k < mm.instance_count:
		mm.set_instance_color(k, Color(0.55 * a, 0.75 * a, 0.72 * a))


func state() -> Dictionary:
	return seen.duplicate()
