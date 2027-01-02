# New (gd-cast): 안개산, no original. anhaesan-script.md: 연이's house of six rooms on a misty tea mountain.
class_name Anhaesan
extends RefCounted
## A mountain spur that grows out of 솔재's summit to the north-west (bearing 148°, +X towards +Z):
## the approach climbs 10 m of tea terraces to a flat shelf for the 다원 (bundles/dawon-inn
## LAYOUT.md: flat x -10..10, z -15..19 around the building origin, the creek at z 13.5..16.5, uphill
## behind), then a steep path to the summit (구름문) and a west ledge (산길 신사).
## It is part of island 0: Terrain.radius(0) takes the wider of 솔재 and the spur, Terrain.height(0)
## blends into the spur outside 솔재's own rim (patches/systems_terrain.gd.patch). Inside the rim
## nothing changes, so the baked land, cliffs and every six-island check stay as they were.
## Drawn with the baked island land and cliff programs (light, fog, Toon, Biomes patch them the same).
## Walkable floors (the 다원's storeys and stairs) come from systems/cast/anhaesan.json.

const B := 148.0 * PI / 180.0
const U0 := 30.0
const U1 := 150.0
const FRONT := 70.0   # the shelf's front edge (LAYOUT z = +19)
const BACK := 104.0   # its back edge (LAYOUT z = -15)
const SHELF_U := 89.0  # the 다원 origin (LAYOUT x = z = 0)
const SHELF_Y := 48.0
const PEAK_U := 138.0
const PEAK_Y := 64.0
const SEA := -16.0
const DATA := "res://systems/cast/anhaesan.json"
const WALK := "res://data/dawon_walk.json"  # bundles/dawon-inn: the 다원's floors, stairs and walls
const INN_CODE := "res://systems/dawon/dawon_inn.gd"  # bundles/dawon-inn: DawonInn draws the 다원 (this only places it)
# The 다원's indoor views (clear_camera), LAYOUT 넷째 판 in the 다원 frame: [x0, x1, z0, z1, floor y]
const ROOMS := [[-8.0, -3.0, -6.0, 4.5, 0.6], [-3.0, 8.0, -6.0, 4.5, 0.6],   # 부엌, 마루
	[-7.0, -2.33, -4.5, 3.0, 4.0], [-2.33, 2.33, -4.5, 3.0, 4.0], [2.33, 7.0, -4.5, 3.0, 4.0],   # 산하, 무진, 다온
	[-6.0, -2.0, -3.5, 2.0, 7.4], [-2.0, 2.0, -3.5, 2.0, 7.4], [2.0, 6.0, -3.5, 2.0, 7.4]]   # 묵연, 소월, 빈 방
const GALLERIES := [[-8.0, 8.0, 4.5, 6.0, 0.6], [-7.0, 8.2, 3.0, 5.0, 4.0], [-6.0, 8.2, 2.0, 4.0, 7.4],   # 툇마루·회랑 and their bridges
	[-3.0, 8.2, -2.8, 3.0, 10.8]]   # the lookout and its bridge
const TOWER := [8.2, 12.2, -3.3, 5.0]  # the stair tower, open on the north, east and south
# night-gfx: what stands between the gallery camera and 문길 (dawon-inn make_dawon.py), by floor y * 10:
# [x, z, clearance] for the outer posts at the room edges (1층: also the porch posts; 2·3층: the stair tower's
# south-west post beside the bridges) and [z, first x, step, count] for the eave's string of small lanterns.
const GALLERY_POSTS := {
	6: [Vector3(-8.0, 5.9, 0.55), Vector3(-3.0, 5.9, 0.55), Vector3(2.5, 5.9, 0.55), Vector3(8.0, 5.9, 0.55), Vector3(-2.5, 8.25, 0.55), Vector3(2.5, 8.25, 0.55)],
	40: [Vector3(-7.0, 4.5, 0.55), Vector3(-2.33, 4.5, 0.55), Vector3(2.33, 4.5, 0.55), Vector3(7.0, 4.5, 0.55), Vector3(8.2, 5.0, 0.55)],
	74: [Vector3(-6.0, 3.5, 0.55), Vector3(-2.0, 3.5, 0.55), Vector3(2.0, 3.5, 0.55), Vector3(6.0, 3.5, 0.55), Vector3(8.2, 5.0, 0.55)],
}
const EAVE_STRING := {6: [7.17, -7.48, 1.64, 10], 40: [5.455, -6.5, 1.6, 9], 74: [4.315, -5.525, 1.55, 8]}  # 1층 skips |x| < 3.2 (the gate)
# Tune keys: [description, min, max, default].
const KEYS := {
	"npc.mist": ["안개산 안개 (산허리에 걸린 안개의 짙기, 0 = 없음)", 0.0, 2.0, 1.0],
	"npc.mistrise": ["안개 높이 (m, 안개가 걸리는 높이를 위아래로)", -10.0, 10.0, 0.0],
}

static var on := false  # attach() turns it on: headless checks (tour_check, flight_golden) keep the original 솔재
static var _walker: Anhaesan = null  # the instance whose stand() last ran (its floors)
static var _storey := -1e9  # the storey 문길 stands on (world y), -1e9 on the ground
static var _reach := PackedFloat32Array()

var solids: Array = []   # scenery.js boxes for Obstacles (the 다원 walls come from anhaesan.json)
var crowns: Array = []   # ride-giant: the planted trees {x, y, z, h, r}, so a camera can keep out of their crowns
var inn: RefCounted = null  # DawonInn, when bundles/dawon-inn is in (set_mungil_lit for chapter 8)
var floors: Array = []   # [x0, x1, z0, z1, y at z0, y at z1] in the 다원 frame (data/dawon_walk.json)
var _frame_inv := Transform3D()
var _level := -1e9
# night-ui 19/20: each room's camera, by ROOMS index: [share of the way in from the corner to the aim, eye m over
# the floor, aim m over the floor, fov phone, fov wide, aim between the person (0) and 문길 (1), aim at the person
# cast.json seats there and pull in only while both fit the view (else the back-middle guess, as before)].
# Was [0, 2.6, 0.85, 68, 58, 0.7] for every room.
const ROOM_LOOK := [[0.15, 2.2, 1.0, 58.0, 52.0, 0.7, false], [0.4, 2.3, 0.8, 52.0, 46.0, 0.5, true],   # 부엌, 마루 (연이: 폭 11 m, she sits mid-room)
	[0.15, 2.2, 1.0, 58.0, 52.0, 0.7, false], [0.15, 2.2, 1.0, 58.0, 52.0, 0.7, false], [0.15, 2.2, 1.0, 58.0, 52.0, 0.7, false],   # 산하, 무진, 다온
	[0.15, 2.2, 1.0, 58.0, 52.0, 0.7, false], [0.15, 2.2, 1.0, 58.0, 52.0, 0.7, false], [0.15, 2.2, 1.0, 58.0, 52.0, 0.7, false]]   # 묵연, 소월, 빈 방
static var _inn_people: Array = []  # night-ui 20: cast.json's 다원 people [x, y, z] (the 다원 frame), for the room camera's aim
var _room_side := 1.0  # clear_camera: the room corner in use (-1 west, 1 east)
var _room_back := false  # clear_camera: 문길 at the door, the back corner in use (night-gfx)
var _post_dx := 0.0  # clear_camera: the gallery camera's sideways step off a post or lantern (night-gfx)
var _last_y := -1e9
var nodes: Array[Node3D] = []
var mist: Array[MeshInstance3D] = []
var _mist_mat: ShaderMaterial
var _t := 0.0


static func cb() -> float:
	return cos(B)


static func sb() -> float:
	return sin(B)


## Along the spur (u, from 솔재's centre) and across it (v, + = east / the tea spur side).
static func uv(x: float, z: float) -> Vector2:
	return Vector2(x * cos(B) + z * sin(B), -x * sin(B) + z * cos(B))


static func world(u: float, v: float) -> Vector2:
	return Vector2(u * cos(B) - v * sin(B), u * sin(B) + v * cos(B))


## The 다원 origin and the building's rotation.y (local +Z = the front, down towards 솔재).
static func site() -> Transform3D:
	var p := world(SHELF_U, 0.0)
	return Transform3D(Basis(Vector3.UP, atan2(-cos(B), -sin(B))), Vector3(p.x, SHELF_Y, p.y))


static func _sm(x: float) -> float:
	var t := clampf(x, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func half_width(u: float, side: float) -> float:
	var base := 20.0 + 4.0 * _sm((u - 50.0) / 20.0) - 11.0 * _sm((u - 108.0) / 30.0)
	if side > 0.0:  # east: the tea spur
		base += 13.0 * exp(-pow((u - 74.0) / 13.0, 2.0)) + 2.5 * sin(0.19 * u + 0.7) + 1.5 * sin(0.43 * u)
	else:  # west: the shrine ledge below the peak
		base += 7.0 * exp(-pow((u - 118.0) / 8.0, 2.0)) + 2.2 * sin(0.23 * u + 2.1) + 1.2 * sin(0.51 * u + 1.0)
	var tip := sqrt(clampf((U1 - u) / 14.0, 0.0, 1.0))
	return base * tip * _sm((u - U0) / 6.0) + 0.001


static func inside(x: float, z: float) -> bool:
	var q := uv(x, z)
	return q.x > U0 and q.x < U1 and absf(q.y) < half_width(q.x, signf(q.y) if q.y != 0.0 else 1.0)


static func crest(u: float) -> float:
	if u < FRONT - 3.0:
		return 38.0 + (SHELF_Y - 38.0) * _sm((u - 44.0) / (FRONT - 47.0))
	if u < BACK + 3.0:
		return SHELF_Y
	if u < PEAK_U:
		return SHELF_Y + (PEAK_Y - SHELF_Y) * _sm((u - BACK - 3.0) / (PEAK_U - BACK - 3.0))
	return PEAK_Y - 6.0 * _sm((u - PEAK_U - 3.0) / 10.0)


## 0 on the crest and the shelf, 1 at the rim; tea terraces in between.
static func _shape(u: float, v: float) -> Vector3:
	var w := half_width(u, 1.0 if v >= 0.0 else -1.0)
	var q := absf(v) / w
	var flat := 13.0 / w if u >= FRONT - 3.0 and u <= BACK + 3.0 else 0.08
	if u >= PEAK_U - 4.0 and u <= PEAK_U + 3.0:
		flat = maxf(flat, 5.0 / w)  # the summit: room for 센리큐's mat and the cloud gate
	var s := _sm((q - flat) / (1.0 - flat))
	var terrace := _sm((q - flat - 0.05) / 0.15) * (1.0 - _sm((u - BACK) / 6.0)) * (1.0 if v > 0.0 else 1.0 - _sm((u - 60.0) / 8.0))  # east: the tea spur; west: only the approach
	return Vector3(q, s, terrace)


static func ext(x: float, z: float) -> float:
	var p := uv(x, z)
	var u := p.x
	var sh := _shape(u, p.y)
	var h := crest(u) - 11.0 * pow(sh.y, 1.3)
	if sh.z > 0.0:
		var step := 1.1
		var f := h / step - floorf(h / step)
		var hq := floorf(h / step) * step + step * _sm((f - 0.75) / 0.25)
		h += (hq - h) * 0.7 * sh.z
	var cz := SHELF_U - u  # LAYOUT z
	if cz > 12.5 and cz < 17.5 and absf(p.y) < 30.0:
		h -= 0.6 * _sm((cz - 12.5) / 1.0) * _sm((17.5 - cz) / 1.0)
	h += 0.25 * sin(0.21 * x + 0.17 * z) * _sm((sh.x - 0.2) / 0.3)
	return h


## Terrain.height(0) after 솔재's own formula: the spur outside 솔재's rim, 8 m to blend.
static func lift(x: float, z: float, h0: float) -> float:
	if not on or not inside(x, z):
		return h0
	var g := Vector2(x, z).length() - Terrain.radius0(0, atan2(z, x))
	if g <= 0.0:
		return h0
	var h := h0 + (ext(x, z) - h0) * _sm(g / 8.0)
	if _walker and _storey > -1000.0:  # 문길 is on a storey of the 다원: that floor is his ground (Flight.step and the walls see it)
		var f := _walker.floor_at(x, z, _storey)
		if not is_nan(f) and f > h:
			return f
	return h


## Terrain.radius(0): the spur's outline seen from 솔재's centre (0 where the spur is not).
static func reach(angle: float) -> float:
	if not on:
		return 0.0
	if _reach.is_empty():
		_reach.resize(1440)
		for k in 1440:
			var a := k * TAU / 1440.0
			var best := 0.0
			var d := cos(a - B)
			if d > 0.5:
				var r := U1 / d + 2.0
				while r > U0:  # from outside in: the first point inside
					if inside(r * cos(a), r * sin(a)):
						var lo := r
						var hi := r + 2.0
						for i in 12:
							var m := (lo + hi) * 0.5
							if inside(m * cos(a), m * sin(a)):
								lo = m
							else:
								hi = m
						best = lo
						break
					r -= 2.0
			_reach[k] = best
	var f := fposmod(angle, TAU) / TAU * 1440.0
	var i0 := int(f) % 1440
	return lerpf(_reach[i0], _reach[(i0 + 1) % 1440], f - floorf(f))


## The surface a walker stands on: land, or a floor of the 다원 near the level it was on
## (data/dawon_walk.json "walk": flat floors and stair ramps in the 다원 frame).
func stand(p: Variant) -> void:
	var ground := float(p.y)
	# off the 다원's floors, "near" is measured from where he was a frame ago: the creek dips the
	# ground under the bridge's foot faster than the ramp leaves it
	var ref := _level if _level > -1000.0 else maxf(ground, _last_y)
	var best := floor_at(float(p.x), float(p.z), ref)
	if is_nan(best) or best < ground - 0.02:
		_level = -1e9  # off the floors (or they are under the ground here)
	else:
		if best > ground + 0.02:
			p.y = best
		_level = best  # also when lift() already stood him on it
	_last_y = float(p.y)
	_walker = self
	_storey = _level


## The 다원 floor at (x, z) nearest the height ref (within 0.9 m: a storey, or a stair ramp climbed
## step by step, also over a long frame; storeys are 1.7 m apart), in world metres; NAN where there is none.
func floor_at(x: float, z: float, ref: float) -> float:
	var l := _frame_inv * Vector3(x, 0.0, z)
	var base := site().origin.y
	var best := NAN
	for f: Array in floors:
		if l.x < float(f[0]) or l.x > float(f[1]) or l.z < float(f[2]) or l.z > float(f[3]):
			continue
		var y := base + lerpf(float(f[4]), float(f[5]), clampf((l.z - float(f[2])) / maxf(0.001, float(f[3]) - float(f[2])), 0.0, 1.0))
		if absf(y - ref) < 0.9 and (is_nan(best) or absf(y - ref) < absf(best - ref)):
			best = y
	return best

static func attach(b: BakedScene, draw_inn := true) -> Anhaesan:
	var land := _find_material(b, func(i: int, md: Dictionary) -> bool:
		var n := b.mesh_nodes[i] as MeshInstance3D
		if n == null or n.mesh == null or str(md.name) != "":
			return false
		var bb := n.transform * n.get_aabb()
		return bb.size.x > 40.0 and bb.size.x < 80.0 and bb.has_point(Vector3(-20.0, bb.position.y + 1.0, 10.0)))
	var cliff := _find_material(b, func(_i: int, md: Dictionary) -> bool: return str(md.name) == "절벽과 담쟁이")
	var props := _find_material(b, func(_i: int, md: Dictionary) -> bool: return str(md.name) == "home-details-merchant")
	if land == null or cliff == null:
		push_warning("Anhaesan: the island land or cliff program was not found; 안개산 is off")
		on = false
		return null
	on = true
	_reach = PackedFloat32Array()
	var t0 := Time.get_ticks_msec()
	var a := Anhaesan.new()
	var root := Node3D.new()
	root.name = "안개산"
	b.get_parent().add_child(root)  # beside the bake: Toon.install treats whatever is inside it as scenery or people by name
	var ground := a._land()
	var mi := MeshInstance3D.new()
	mi.name = "안개산 땅"
	mi.mesh = ground[0]
	mi.material_override = land
	mi.layers = 1 | BakedScene.SHADOW_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_instance_shader_parameter(&"receiveShadow", true)
	root.add_child(mi)
	var wall := MeshInstance3D.new()
	wall.name = "안개산 절벽"
	wall.mesh = ground[1]
	wall.material_override = cliff
	wall.layers = 1
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.set_instance_shader_parameter(&"receiveShadow", true)
	root.add_child(wall)
	a.nodes.append_array([mi, wall])
	a._tea(root)
	a._load_layout(root, props if props else land)
	if draw_inn:
		a._inn(b)
	a._mist(root)
	print("Anhaesan ", {"ms": Time.get_ticks_msec() - t0, "solids": a.solids.size(), "floors": a.floors.size()})
	return a


static func _find_material(b: BakedScene, test: Callable) -> ShaderMaterial:
	for i: int in b.mesh_nodes:
		var md: Dictionary = b.manifest.meshes[i]
		if test.call(i, md):
			var n := b.mesh_nodes[i] as MeshInstance3D
			if n and n.mesh:
				return n.mesh.surface_get_material(0) as ShaderMaterial
	return null


## The land (a u-v grid clipped to the outline, skipping 솔재's own ground) and the cliff skirt.
func _land() -> Array:
	var rows := int((U1 - U0) / 0.6) + 1
	var cols := 72
	var pos := PackedVector3Array()
	var col := PackedColorArray()
	var keep := PackedByteArray()
	for r in rows:
		var u := U0 + r * 0.6
		var we := half_width(u, 1.0)
		var ww := half_width(u, -1.0)
		for c in cols + 1:
			var f := float(c) / cols
			var v := -ww + (we + ww) * f
			var p := world(u, v * 0.999)
			var h := Terrain.height(0, p.x, p.y)
			pos.append(Vector3(p.x, h - 0.03, p.y))
			col.append(_colour(u, v, h, p))
			var g := p.length() - Terrain.radius0(0, atan2(p.y, p.x))
			keep.append(1 if g > -2.5 else 0)
	var idx := PackedInt32Array()
	for r in rows - 1:
		for c in cols:
			var i := r * (cols + 1) + c
			var quad := [i, i + 1, i + cols + 1, i + cols + 2]
			if keep[quad[0]] + keep[quad[1]] + keep[quad[2]] + keep[quad[3]] == 0:
				continue
			idx.append_array([i, i + cols + 1, i + 1, i + 1, i + cols + 1, i + cols + 2])
	var land := _mesh(pos, col, idx)
	# cliff skirt along both rims and around the tip, where the rim is outside 솔재
	var wpos := PackedVector3Array()
	var wcol := PackedColorArray()
	var widx := PackedInt32Array()
	var rim: Array[int] = []
	for r in rows:
		rim.append(r * (cols + 1) + cols)
	for c in range(cols, -1, -1):
		rim.append((rows - 1) * (cols + 1) + c)
	for r in range(rows - 1, -1, -1):
		rim.append(r * (cols + 1))
	var levels := 7
	var prev := -1
	for k in rim.size():
		var i: int = rim[k]
		var top := pos[i]
		var o := Vector2(top.x, top.z)
		var out := (o - world(uv(o.x, o.y).x, 0.0)).normalized()
		var start := wpos.size()
		for j in levels + 1:
			var t := float(j) / levels
			var y := lerpf(top.y + 0.02, SEA, t)
			var bulge := 0.9 * sin(t * PI) * (1.0 + 0.5 * sin(o.x * 0.7 + j)) - 1.6 * t * t
			var nx := sin(o.x * 0.9 + o.y * 0.4 + j * 1.7) * 0.5
			wpos.append(Vector3(o.x + out.x * (bulge + nx), y, o.y + out.y * (bulge + nx)))
			var ivy := 1.0 - _sm((t - 0.05) / 0.25)
			var rock := Color(0.09, 0.10, 0.09).lerp(Color(0.16, 0.15, 0.12), 0.5 + 0.5 * sin(j * 2.3 + o.x))
			wcol.append(rock.lerp(Color(0.16, 0.26, 0.05), ivy * (0.6 + 0.4 * sin(o.y * 1.3))))
		if prev >= 0 and keep[i] == 1 and keep[rim[k - 1]] == 1:
			for j in levels:
				var a0 := prev + j
				var b0 := start + j
				widx.append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])
		prev = start
	return [land, _mesh(wpos, wcol, widx, true)]


static func _mesh(pos: PackedVector3Array, col: PackedColorArray, idx: PackedInt32Array, both := false) -> ArrayMesh:
	var nor := PackedVector3Array()
	nor.resize(pos.size())
	for i in range(0, idx.size(), 3):
		var n := (pos[idx[i + 2]] - pos[idx[i]]).cross(pos[idx[i + 1]] - pos[idx[i]])
		for k in 3:
			nor[idx[i + k]] += n
	for i in nor.size():
		nor[i] = nor[i].normalized() if nor[i].length() > 0.0 else Vector3.UP
		if nor[i].y < 0.0 and not both:
			nor[i] = -nor[i]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nor
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


## Linear vertex colours in the bake's range (솔재's summit grass is about 0.48, 0.48, 0.13).
func _colour(u: float, v: float, h: float, p: Vector2) -> Color:
	var sh := _shape(u, v)
	var n := 0.5 + 0.5 * sin(p.x * 0.37 + p.y * 0.23) * cos(p.y * 0.51 - p.x * 0.11)
	var grass := Color(0.46, 0.47, 0.12).lerp(Color(0.33, 0.42, 0.10), n)
	var c := grass
	if sh.z > 0.2:  # tea terraces: dark tea green treads, earth risers
		var step := 1.1
		var f := h / step - floorf(h / step)
		var tea := Color(0.16, 0.27, 0.06).lerp(Color(0.22, 0.33, 0.08), n)
		var riser := Color(0.28, 0.19, 0.09)
		c = c.lerp(tea if f < 0.62 else riser, sh.z * 0.85)
	if u >= FRONT - 2.0 and u <= BACK + 2.0 and sh.x * half_width(u, 1.0 if v >= 0.0 else -1.0) < 11.0:
		c = c.lerp(Color(0.40, 0.33, 0.20).lerp(Color(0.46, 0.40, 0.26), n), 0.7)  # the yard: packed earth
	var path := _path_v(u)
	if absf(v - path) < 1.0 and (u < FRONT or u > BACK):
		c = c.lerp(Color(0.43, 0.32, 0.17), 0.8 * (1.0 - _sm((absf(v - path) - 0.6) / 0.4)))
	if h > 57.0:  # the bare summit: grey stone and moss
		c = c.lerp(Color(0.26, 0.26, 0.22).lerp(Color(0.22, 0.30, 0.10), n), _sm((h - 57.0) / 4.0) * 0.8)
	return c


## The walking path's line across the spur (a lazy zigzag up the steep part).
static func _path_v(u: float) -> float:
	if u < FRONT:
		return 2.5 * sin((u - 44.0) * 0.18)
	if u < BACK:
		return 0.0
	return 3.5 * sin((u - BACK) * 0.32)


## Tea bushes on the terrace treads (the garden's Blender bush).
func _tea(root: Node3D) -> void:
	var scene := load("res://assets/garden/tea_bush.glb") as PackedScene
	if scene == null:
		return
	var src := scene.instantiate()
	var meshes := src.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return
	var bush := meshes[0] as MeshInstance3D
	var mesh := bush.mesh.duplicate() as Mesh
	var dummy := MeshInstance3D.new()
	dummy.mesh = mesh
	MakingStage.relight(dummy, [] as Array[ShaderMaterial])
	for s in mesh.get_surface_count():
		mesh.surface_set_material(s, dummy.get_surface_override_material(s))
	var spots: Array[Transform3D] = []
	var u := U0 + 14.0
	while u < BACK:
		var v := -30.0
		while v < 40.0:
			var jitter := Vector2(sin(u * 12.9 + v * 7.1), cos(u * 5.3 - v * 3.7)) * 0.25
			var p := world(u + jitter.x, v + jitter.y)
			if inside(p.x, p.y) and Vector2(p.x, p.y).length() > Terrain.radius0(0, atan2(p.y, p.x)) + 2.0:
				var sh := _shape(u, v)
				var h := Terrain.height(0, p.x, p.y)
				var f := h / 1.1 - floorf(h / 1.1)
				if sh.z > 0.6 and f > 0.12 and f < 0.5 and absf(v - _path_v(u)) > 1.6 and sh.x < 0.93:
					var k := 0.75 + 0.2 * sin(u * 3.1 + v)
					spots.append(Transform3D(Basis(Vector3.UP, u * 1.7 + v).scaled(Vector3(k, k * 0.8, k)), Vector3(p.x, h - 0.02, p.y)))
			v += 1.25
		u += 1.1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "안개산 차나무"
	mmi.multimesh = mm
	mmi.layers = 1 | BakedScene.SHADOW_LAYER
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	nodes.append(mmi)
	print("Anhaesan tea bushes ", spots.size())
	src.free()
	dummy.free()


## Pines, firs and a few zelkovas on the flanks and old pines round the summit (TreeGrove.add_trees),
## not on the terraces, the shelf, the path or the summit mat. Trunks join the solids.
func plant(grove: TreeGrove) -> void:
	if grove == null:
		return
	var list: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270102
	var taken: Array[Vector2] = []
	var u := U0 + 16.0
	while u < U1 - 4.0:
		var v := -40.0
		while v < 45.0:
			var uu := u + rng.randf_range(-1.2, 1.2)
			var vv := v + rng.randf_range(-1.2, 1.2)
			var p := world(uu, vv)
			var roll := rng.randf()
			v += 3.2
			if not inside(p.x, p.y) or p.length() < Terrain.radius0(0, atan2(p.y, p.x)) + 3.0:
				continue
			var sh := _shape(uu, vv)
			var shelf := uu > FRONT - 6.0 and uu < BACK + 5.0 and absf(vv) < 17.0
			var summit := uu > PEAK_U - 7.0 and uu < PEAK_U + 4.0 and absf(vv) < 7.0
			if shelf or summit or sh.z > 0.35 or absf(vv - _path_v(uu)) < 3.0 or sh.x > 0.9 or sh.x < 0.25:
				continue
			var high := uu > BACK
			var dens := 0.38 if high else 0.3
			if roll > dens or taken.any(func(t: Vector2) -> bool: return t.distance_to(p) < 4.2):
				continue
			var kind := "fir" if high and rng.randf() < 0.55 else "pine" if rng.randf() < 0.8 else "zelkova"
			var a := rng.randf()
			var age := "old" if a < 0.15 else "young" if a < 0.45 else "adult"
			var sz: Array = ({"pine": {"old": [11.0, 3.9], "adult": [6.0, 2.1], "young": [3.6, 1.25]},
				"zelkova": {"old": [10.5, 4.0], "adult": [6.3, 2.4], "young": [4.5, 1.7]},
				"fir": {"old": [12.0, 2.6], "adult": [6.5, 1.4], "young": [4.6, 1.0]}}[kind] as Dictionary)[age]  # biomes.gd TREE_SIZE
			var k := rng.randf_range(0.85, 1.15)
			var y := Terrain.height(0, p.x, p.y)
			list.append({"kind": kind, "age": age, "x": p.x, "y": y - 0.15, "z": p.y, "h": float(sz[0]) * k, "r": float(sz[1]) * k, "maple": 0, "start": 0, "end": 0})
			crowns.append({"x": p.x, "y": y - 0.15, "z": p.y, "h": float(sz[0]) * k, "r": float(sz[1]) * k})  # ride-giant
			taken.append(p)
			solids.append({"x": p.x, "z": p.y, "c": 1.0, "s": 0.0, "w": 0.3, "d": 0.3, "bottom": y - 0.5, "top": y + 3.0})
		u += 3.2
	grove.add_trees(list)
	print("Anhaesan planted ", list.size(), " trees")


## anhaesan.json: props (Blender GLBs in assets/cast, placed in the 다원 frame or the world),
## walls for Obstacles and floors for stand().
func _load_layout(root: Node3D, mat: ShaderMaterial) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not data is Dictionary:
		return
	var frame := site()
	_frame_inv = frame.affine_inverse()
	var has_walk := FileAccess.file_exists(WALK)
	for pr: Dictionary in data.get("props", []):
		if pr.has("inn") and bool(pr.inn) != has_walk:
			continue
		var scene := load("res://assets/cast/%s.glb" % str(pr.model)) as PackedScene
		if scene == null:
			continue
		var n := scene.instantiate() as Node3D
		n.name = str(pr.get("name", pr.model))
		var xf := _place(frame, pr)
		n.transform = xf
		root.add_child(n)
		_dress(n, mat)
		nodes.append(n)
		if pr.has("solid"):  # [half length, half depth, top]: a box Obstacles and the camera see
			var sb: Array = pr.solid
			var a := xf.basis.get_euler().y
			solids.append({"x": xf.origin.x, "z": xf.origin.z, "c": cos(a), "s": sin(a), "w": float(sb[0]), "d": float(sb[1]),
				"bottom": xf.origin.y - 0.3, "top": xf.origin.y + float(sb[2])})
	if has_walk:  # bundles/dawon-inn make_dawon.py: [name, x0, x1, z0, z1, y0, y1, axis] and [name, x0, x1, z0, z1, bottom, top]
		var walk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WALK))
		var ang := frame.basis.get_euler().y
		for w: Array in walk.get("walls", []):
			var c := frame * Vector3((float(w[1]) + float(w[2])) * 0.5, 0.0, (float(w[3]) + float(w[4])) * 0.5)
			solids.append({"x": c.x, "z": c.z, "c": cos(ang), "s": sin(ang), "w": (float(w[2]) - float(w[1])) * 0.5, "d": (float(w[4]) - float(w[3])) * 0.5,
				"bottom": frame.origin.y + float(w[5]), "top": frame.origin.y + float(w[6])})
		for f: Array in walk.get("walk", []):
			var y0 := float(f[5])
			var y1 := float(f[6])
			var axis := str(f[7]) if f.size() > 7 else ""
			floors.append([float(f[1]), float(f[2]), float(f[3]), float(f[4]), y1 if axis == "-z" else y0, y0 if axis == "-z" else y1])


## {x, y, z, angle} in the 다원 frame ("site": true, the default) or {u, v, angle} on the spur
## (y from the ground) or the world ("world": true).
static func _place(frame: Transform3D, e: Dictionary) -> Transform3D:
	var ang := float(e.get("angle", 0.0))
	if e.has("u"):
		var p := world(float(e.u), float(e.v))
		return Transform3D(Basis(Vector3.UP, ang), Vector3(p.x, Terrain.height(0, p.x, p.y) + float(e.get("y", 0.0)), p.y))
	if bool(e.get("world", false)):
		return Transform3D(Basis(Vector3.UP, ang), Vector3(float(e.x), float(e.y), float(e.z)))
	return frame * Transform3D(Basis(Vector3.UP, ang), Vector3(float(e.x), float(e.get("y", 0.0)), float(e.z)))


static func _dress(n: Node, mat: ShaderMaterial) -> void:
	if n.name == &"toon hull":
		return
	var kids := n.get_children()
	var mi := n as MeshInstance3D
	if mi and mi.mesh:
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, mat)
		mi.set_instance_shader_parameter(&"receiveShadow", true)
		mi.layers = 1 | BakedScene.SHADOW_LAYER
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Toon._add_hull(mi)
	for k: Node in kids:
		_dress(k, mat)


## Mist: soft sheets that hang on the slopes, drift and breathe; they fade where they meet
## the ground and near the camera, so nothing is hidden up close.
func _mist(root: Node3D) -> void:
	var sh := Shader.new()
	sh.code = MIST
	_mist_mat = ShaderMaterial.new()
	_mist_mat.shader = sh
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var spots: Array = []  # [u, v, height above the crest (negative: down the flank), width]
	for k in 18:
		var u := 48.0 + k * 5.6 + 3.0 * sin(k * 2.7)
		var side := 1.0 if k % 2 == 0 else -1.0
		var v := side * (half_width(u, side) * (0.75 + 0.35 * sin(k * 1.9)))
		spots.append([u, v, -4.0 - 5.0 * absf(sin(k * 1.3)), 16.0 + 8.0 * absf(sin(k * 0.9))])
	for i in spots.size():
		var e: Array = spots[i]
		var m := MeshInstance3D.new()
		m.name = "안개산 안개 %d" % i
		m.mesh = quad
		m.material_override = _mist_mat
		var p := world(float(e[0]), float(e[1]))
		m.position = Vector3(p.x, crest(float(e[0])) + float(e[2]), p.y)
		m.scale = Vector3(float(e[3]), float(e[3]) * 0.28, 1.0)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = 1
		m.set_instance_shader_parameter(&"seed", float(i) * 1.37)
		root.add_child(m)
		mist.append(m)


func set_mist(amount: float, rise: float) -> void:
	if _mist_mat:
		_mist_mat.set_shader_parameter(&"amount", amount)
	for m in mist:
		m.visible = amount > 0.0
		if not m.has_meta(&"y0"):
			m.set_meta(&"y0", m.position.y)
		m.position.y = float(m.get_meta(&"y0")) + rise


func update(dt: float, p: Variant) -> void:
	_t += dt
	for i in mist.size():
		var m := mist[i]
		m.position.x += sin(_t * 0.05 + i) * dt * 0.35
		m.position.z += cos(_t * 0.04 + i * 1.3) * dt * 0.35
	if not floors.is_empty():
		stand(p)


const MIST := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform float amount = 1.0;
uniform vec3 tint : source_color = vec3(0.93, 0.95, 0.96);
instance uniform float seed = 0.0;

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5453);
	float b = fract(sin(dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7))) * 43758.5453);
	float c = fract(sin(dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	float d = fract(sin(dot(i + vec2(1.0, 1.0), vec2(127.1, 311.7))) * 43758.5453);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	// face the camera around Y
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 sx = right * length(MODEL_MATRIX[0].xyz);
	vec3 sy = vec3(0.0, length(MODEL_MATRIX[1].xyz), 0.0);
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 w = c + sx * VERTEX.x + sy * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float edge = 1.0 - smoothstep(0.35, 1.0, length(q * vec2(1.0, 1.15)));
	float t = TIME * 0.02 + seed;
	float cloud = n2(UV * vec2(5.0, 2.0) + vec2(t, seed)) * 0.6 + n2(UV * vec2(11.0, 4.0) - vec2(t * 1.7, 0.0)) * 0.4;
	float a = edge * smoothstep(0.42, 0.9, cloud) * 0.17 * amount;  // thin enough that the 다원 and the spur read through it (side view)
	float scene = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 ndc = vec4(vec3(SCREEN_UV, scene) * 2.0 - 1.0, 1.0);
#else
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, scene, 1.0);
#endif
	vec4 v = INV_PROJECTION_MATRIX * ndc;
	float behind = -v.z / v.w - (-VERTEX.z);
	a *= smoothstep(0.0, 6.0, behind);        // soft where it meets the ground
	a *= smoothstep(6.0, 22.0, -VERTEX.z);    // thin near the camera: never hides 문길 or a face
	ALBEDO = tint;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""


## The 다원 itself is bundles/dawon-inn's DawonInn (systems/dawon/dawon_inn.gd: its meshes under the
## bake with the baked building program). This only puts it on site(), when that file is in;
## attach(b, false) when the game drew it already (their probe switch --dawon=1 does that on its own).
func _inn(b: BakedScene) -> void:
	if not ResourceLoader.exists(INN_CODE):
		return
	inn = (load(INN_CODE) as GDScript).call("attach", b, site(), false)

## After Player.place_camera(): the 다원's indoor views, like the houses' room camera (Player.place_camera's
## porch branch). In a room: high in the corner across from 문길, looking down at him and the room
## (the seated person at the back); at the door, from the back corner. On a front gallery or its bridge:
## from the open air in front, above his head. In the stair tower: from the open east side.
## The talk portrait is not this (soljae.gd's talk branch comes first).
## night-ui 20: the angle across between 문길 and the room's person, seen from the eye.
static func _apart(eye: Vector3, me: Vector3, who: Vector2) -> float:
	return absf(Vector2(me.x - eye.x, me.z - eye.z).angle_to(who - Vector2(eye.x, eye.z)))


static func _people_in_inn() -> Array:
	if _inn_people.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://systems/cast/cast.json"))
		for q: Dictionary in (data as Dictionary).get("people", []) if data is Dictionary else []:
			if bool(q.get("inn", false)) and bool(q.get("site", false)):
				_inn_people.append(Vector3(float(q.x), float(q.y), float(q.z)))  # ponytail: the first spot only, not "later"
	return _inn_people


func clear_camera(cam: Camera3D, p: Variant) -> void:
	if floors.is_empty():
		return
	var me := _frame_inv * Vector3(float(p.x), float(p.y), float(p.z))  # the 다원 frame
	var frame := _frame_inv.affine_inverse()
	var eye := Vector3.INF
	var aim := Vector3(me.x, me.y + 1.0, me.z)
	for r: Array in ROOMS:
		if me.x > r[0] and me.x < r[1] and me.z > r[2] and me.z < r[3] and absf(me.y - float(r[4])) < 1.0:
			var cx := (float(r[0]) + float(r[1])) * 0.5
			# the front corner that keeps 문길 and the room's person (at the back, about the middle) apart on screen
			var who := Vector2(cx, float(r[2]) + 1.2)
			var look: Array = ROOM_LOOK[ROOMS.find(r)]
			for q: Vector3 in _people_in_inn() if bool(look[6]) else []:  # night-ui 20: the room's own person, where cast.json sits them (연이 is mid-room, not at the back)
				if q.x > r[0] and q.x < r[1] and q.z > r[2] and q.z < r[3] and absf(q.y - float(r[4])) < 1.0:
					who = Vector2(q.x, q.z)
			var best := -1.0
			# night-gfx: at the door (the front 1.8 m) a front corner is right over him and he drops out of the
			# picture (3층 방, 폭 5.5 m): then the back corner, as the comment above says
			_room_back = me.z > float(r[3]) - (2.2 if _room_back else 1.8)
			var cz := float(r[2]) + 0.3 if _room_back else float(r[3]) - 0.3
			for side: float in [-1.0, 1.0]:
				var c := Vector2(cx + side * ((float(r[1]) - float(r[0])) * 0.5 - 0.35), cz)
				var apart := absf((Vector2(me.x, me.z) - c).angle_to(who - c)) + (0.14 if side == _room_side else 0.0)
				if apart > best:
					best = apart
					eye = Vector3(c.x, float(r[4]) + 2.6, c.y)
					_room_side = side
			aim = Vector3(lerpf(who.x, me.x, float(look[5])), float(r[4]) + 0.85, lerpf(who.y, me.z, float(look[5]))) if not _room_back else Vector3(me.x, float(r[4]) + 0.9, me.z)
			var vp := cam.get_viewport().get_visible_rect().size if cam.get_viewport() else Vector2(390, 844)
			cam.fov = float(look[3] if vp.x / maxf(1.0, vp.y) < 0.85 else look[4])
			# night-ui 19/20: in from the corner and down, so the two fill the middle and the rafters only touch the top;
			# only as far in as both stay inside the middle 55% of the view's width (a phone sees ~30° across)
			var wide := 2.0 * atan(tan(deg_to_rad(cam.fov) * 0.5) * vp.x / maxf(1.0, vp.y))
			var k := float(look[0])
			while bool(look[6]) and k > 0.0 and _apart(eye.lerp(aim, k), me, who) > wide * 0.55:
				k -= 0.05
			eye = eye.lerp(aim, maxf(k, 0.0))
			eye.y = float(r[4]) + float(look[1])
			aim.y = float(r[4]) + float(look[2])
			break
	if eye == Vector3.INF:
		if me.x > TOWER[0] and me.x < TOWER[1] and me.z > TOWER[2] and me.z < TOWER[3] and me.y > 0.4 and me.y < 11.0:
			# a flight is seen from the end it climbs away from, over the landing below him: the west lane
			# (climbing south) and the north landings from the open north face, the rest from the south
			var ex := me.x + (1.5 * signf(me.x - 10.2 + 0.001) if absf(me.x - 10.2) < 0.8 else 0.0)  # off the north face's middle post
			if me.z < TOWER[2] + 2.0 or (me.x < 10.2 and me.z < 1.0):
				eye = Vector3(ex, me.y + 1.2, TOWER[2] - 2.4)
			else:
				eye = Vector3(me.x, me.y + 1.2, minf(TOWER[3] + 2.4, me.z + 5.0))
				eye.x = _by_posts(eye.x, eye.z, me, [Vector3(TOWER[0], TOWER[3], 0.55), Vector3(TOWER[1], TOWER[3], 0.55)])  # night-gfx: the south corner posts
			aim = Vector3(me.x, me.y + 0.9, me.z)
		else:
			for g: Array in GALLERIES:
				if me.x > g[0] and me.x < g[1] and me.z > g[2] and me.z < g[3] and absf(me.y - float(g[4])) < 1.0:
					if float(g[4]) > 10.0 and me.x < 3.0:  # on the lookout: inside its front rail, under its roof (posts stand outside)
						eye = Vector3(minf(me.x + 2.0, 2.7), me.y + 1.9, minf(me.z + 2.0, 2.7))
						cam.fov = 66.0
					else:
						eye = Vector3(me.x, me.y + 2.4, float(g[3]) + 2.8)
						if float(g[4]) < 1.0 and absf(me.x) < 3.0:  # night-gfx: under the front porch, inside its posts (z 8.25) and below its beams (y 3.0)
							eye = Vector3(me.x, me.y + 1.9, 7.9)
						eye.x = _by_posts(eye.x, eye.z, me, _gallery_blocks(int(round(float(g[4]) * 10.0))))  # night-gfx: not through a post or a lantern
					break
	if eye == Vector3.INF:
		return
	cam.look_at_from_position(frame * eye, frame * aim, Vector3.UP)


## night-gfx: the camera's x (it looks from ez toward -z at him) moved sideways, by the least 0.2 m step up to
## 2.2 m, until the line to him passes every block ([x, z, clearance] in the 다원 frame) between them. A block
## nearly on his own z is left alone: beside him, it cannot hide him. The last side is kept while it is clear,
## and the move eases in (no jump as he walks past a post).
func _by_posts(ex: float, ez: float, me: Vector3, blocks: Array) -> float:
	var want := ex + _post_dx
	if not _clear_line(want, ez, me, blocks):
		want = ex
		for step in range(1, 12):
			if _clear_line(ex + 0.2 * step, ez, me, blocks):
				want = ex + 0.2 * step
				break
			if _clear_line(ex - 0.2 * step, ez, me, blocks):
				want = ex - 0.2 * step
				break
	_post_dx = lerpf(_post_dx, want - ex, 0.15)
	return ex + _post_dx


static func _clear_line(x: float, ez: float, me: Vector3, blocks: Array) -> bool:
	for b: Vector3 in blocks:
		if b.y < ez and b.y > me.z:
			var k := (ez - b.y) / (ez - me.z)  # how far along eye -> him the block's z is
			if k < 0.92 and absf(x + (me.x - x) * k - b.x) < b.z:
				return false
	return true


static func _gallery_blocks(fl: int) -> Array:
	var out: Array = (GALLERY_POSTS.get(fl, []) as Array).duplicate()
	var e: Array = EAVE_STRING.get(fl, [])
	for k in (int(e[3]) if not e.is_empty() else 0):
		var x := float(e[1]) + float(e[2]) * k
		if fl != 6 or absf(x) >= 3.2:
			out.append(Vector3(x, float(e[0]), 0.4))
	return out
