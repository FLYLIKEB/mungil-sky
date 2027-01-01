# issue 10 (길과 풍경, no original function): what stands along the ways 문길 walks, so the wider map
# is not empty and the way reads without words. The Blender pieces (assets/path_props/blender/path_props.py):
#   돌탑 (he stacks it himself, one stone a press; on 솔재's open grass south of the path, and the tour adds one a
#   lap), 징검다리 (over 솔재's stream, north of the path), 솟대 (three poles by the old ferry's offering box, 옛 나루,
#   at the path out west), 대숲 (솔재's north side), 물레방아 and a moored 나룻배 (the 다원's creek),
#   풍경 (the hall's four eave corners, children of the roof: they show and hide with it).
# 석등 and 우물 are not here: the 다원 has both (built with the inn) and the hall garden has its stone lantern.
# 찻자리's record cairn (issue 3, spheres) is made of the same stones now.
# Everything is lit like the world (MakingStage.relight) and carries the common ink line (TeaTools.ink).
# The poles, culms, mill and cairn are boxes for him (player.solids) and circles for the animals (FoxSpace),
# 2 m or more from every 솔재 stop; the creek pieces stand where the 다원 already walls the water off.
class_name PathProps
extends Node3D

const DIR := "res://assets/path_props/path_%s.glb"
const ISLAND := 0
const CAIRN := Vector2(0.5, 4.3)  # 솔재, in the open grass south of the path, between the fire and the rim
const CAIRN_MAX := 7  # stones on the footing; the seventh is the cap
const REACH := 1.5  # m from the cairn's centre
const CLUMP_CLEAR := 1.5  # m: a bamboo clump hides while the camera is this close (its sprays reach ~1 m out)
const BARE := 1.2  # m round the cairn with no grass, so the footing and the stones show as he walks up
const STREAM := [Vector2(1.8, -2.7), Vector2(10.0, -0.5)]  # 솔재's stream, spring to rim (its centre line)
const STEPS_AT := 6.5  # x where the stones cross it
const SOTDAE := [Vector3(-8.0, 0.0, 5.1), Vector3(-8.6, 0.6, 5.7), Vector3(-7.5, -0.45, 5.8)]  # x, height change, z: by the old ferry's offering box (옛 나루), south of the path out west
const BAMBOO := [Vector3(-3.4, 0.0, -6.9), Vector3(-4.4, 1.2, -6.2), Vector3(-2.6, 2.3, -6.0), Vector3(-3.7, 3.9, -7.9)]  # x, turn, z: 솔재's north side, 5 m off the path
const MILL := Vector3(-9.6, 0.0, 15.0)  # in the 다원's frame (Anhaesan.site): the creek's west end, past the spout
const BOAT := Vector3(6.8, 0.0, 15.3)  # moored below the bridge, along the flow
const WATER := -0.35  # the creek's surface below the shelf (the 다원 frame's y)

var _cairn: Node3D
var _stones: Array[Node3D] = []
var _drop := 0.0  # the newest stone's settle (1 → 0)
var _wheel: Node3D
var _boat: Node3D
var _boat_y := 0.0
var _bamboo: Array[Node3D] = []
var _leaves: Array[Node3D] = []  # each clump's leaf mesh (flutters)
var _chimes: Array[Node3D] = []
var _t := 0.0


## tool_<name>.glb's sibling for this issue: lit like the world, inked like the people.
static func make(name: String, parent: Node3D, at := Vector3.ZERO, rot := Vector3.ZERO) -> Node3D:
	var n := (load(DIR % name) as PackedScene).instantiate() as Node3D
	n.name = "path_" + name
	n.position = at
	n.rotation = rot
	parent.add_child(n)
	MakingStage.relight(n, [])
	if n.is_inside_tree():
		TeaTools.ink(n)
	else:
		n.ready.connect(TeaTools.ink.bind(n), CONNECT_ONE_SHOT)  # ready: the parts are in the tree too (as TeaTools.make)
	return n


static func ground(x: float, z: float) -> Vector3:
	return Vector3(x, Terrain.height(ISLAND, x, z), z)


static func attach(baked: Node3D) -> PathProps:
	var p := PathProps.new()
	p.name = "길과 풍경 (issue 10)"
	baked.get_parent().add_child(p)
	p._build(baked)
	return p


## Stepping stone centres, across the stream at STEPS_AT (from bank to bank, 0.5 m apart).
static func steps() -> Array[Vector3]:
	var a: Vector2 = STREAM[0]
	var b: Vector2 = STREAM[1]
	var d := (b - a).normalized()
	var c := a + d * ((STEPS_AT - a.x) / d.x)
	var across := Vector2(-d.y, d.x)
	var out: Array[Vector3] = []
	var a1 := c - across * 1.4
	var b1 := c + across * 1.4
	var top := maxf(Terrain.height(ISLAND, a1.x, a1.y), Terrain.height(ISLAND, b1.x, b1.y))  # the banks: the stones stand proud of the water
	for k in 5:
		var q := c + across * (k - 2) * 0.5
		out.append(Vector3(q.x, top + 0.03, q.y))  # the tops 0.15 m up, dry over the stream's water
	return out


## The same things as circles for FoxSpace (island 0): x, z, radius, height. The animals walk round them.
static func circles() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for b: Dictionary in solids():
		out.append(Vector4(b.x, b.z, maxf(float(b.w), float(b.d)) + 0.1, float(b.top) - float(b.bottom) - 0.3))
	return out


## Oriented boxes for Obstacles.resolve_scenery (he goes round them).
static func solids() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c := ground(CAIRN.x, CAIRN.y)
	out.append({"x": c.x, "z": c.z, "c": 1.0, "s": 0.0, "w": 0.3, "d": 0.3, "bottom": c.y - 0.3, "top": c.y + 1.0})
	for s: Vector3 in SOTDAE:
		var g := ground(s.x, s.z)
		out.append({"x": g.x, "z": g.z, "c": 1.0, "s": 0.0, "w": 0.1, "d": 0.1, "bottom": g.y - 0.3, "top": g.y + 3.5})
	for b: Vector3 in BAMBOO:
		var g := ground(b.x, b.z)
		out.append({"x": g.x, "z": g.z, "c": 1.0, "s": 0.0, "w": 0.35, "d": 0.35, "bottom": g.y - 0.3, "top": g.y + 4.0})
	var m := Anhaesan.site() * MILL
	out.append({"x": m.x, "z": m.z, "c": 1.0, "s": 0.0, "w": 0.7, "d": 0.7, "bottom": m.y - 1.5, "top": m.y + 1.6})
	return out


func _build(baked: Node3D) -> void:
	if baked.has_method("set_uniform"):
		baked.call("set_uniform", &"grass_bare", Vector3(CAIRN.x, CAIRN.y, BARE))  # the meadow (GrassField) leaves a round bare patch at the cairn
	# 돌탑: the footing, and the stones already stacked (the save)
	_cairn = Node3D.new()
	_cairn.position = ground(CAIRN.x, CAIRN.y)
	add_child(_cairn)
	make("cairn_base", _cairn)
	# 징검다리
	var st := steps()
	for k in st.size():
		make("stepping", self, st[k], Vector3(0, 0.7 * k + 0.3, 0)).scale = Vector3.ONE * 1.2
	# 솟대
	for s: Vector3 in SOTDAE:
		var pole := make("sotdae", self, ground(s.x, s.z), Vector3(0, 2.6 + s.z * 0.6, 0))
		pole.scale = Vector3(1, 1.0 + s.y * 0.35, 1)
	# 대숲
	for b: Vector3 in BAMBOO:
		var clump := make("bamboo", self, ground(b.x, b.z), Vector3(0, b.y, 0))
		clump.scale = Vector3.ONE * (0.9 + 0.08 * b.y)
		_bamboo.append(clump)
		_leaves.append(clump.find_child("bamboo_leaves*", true, false) as Node3D)
	# 물레방아 and 나룻배 in the 다원's creek (the frame's +X runs along the water)
	var site := Anhaesan.site()
	var mill := Node3D.new()
	mill.transform = site * Transform3D(Basis(Vector3.UP, PI / 2), MILL + Vector3(0, WATER + 0.55, 0))
	add_child(mill)
	var frame := make("mill_frame", mill)
	var flowing := WaterDraw.water_mat(Color(0.62, 0.84, 0.9), false)  # the flume's water and the falling sheet move (the stream shader, by position: the glb has no UVs)
	flowing.set_shader_parameter("by_pos", 1)
	for mi: Node in frame.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		for i: int in (m.get_surface_count() if m else 0):
			var src := m.surface_get_material(i)
			if src and src.resource_name == "water":
				(mi as MeshInstance3D).set_surface_override_material(i, flowing)
	_wheel = make("mill_wheel", mill)
	_boat = make("boat", self)
	_boat.transform = site * Transform3D(Basis(Vector3.UP, 0.08), BOAT + Vector3(0, WATER, 0))
	_boat_y = _boat.position.y
	# 풍경: under the hall roof's four corners, children of the roof (they show and hide with it)
	for n: Node in baked.find_children("hall roof*", "GeometryInstance3D", true, false):
		var roof := n as GeometryInstance3D
		var bb := roof.get_aabb()
		for cx: float in [bb.position.x + 0.25, bb.end.x - 0.25]:
			for cz: float in [bb.position.z + 0.25, bb.end.z - 0.25]:
				var ch := make("chime", roof, Vector3(cx, bb.position.y + 0.02, cz))
				ch.scale = Vector3.ONE * 1.8  # a temple eave bell, readable from the deck
				_chimes.append(ch)
		break


func stones(j: Dictionary) -> int:
	return int(j.get("cairn", 0))


func _sync(j: Dictionary) -> void:
	while _stones.size() < mini(stones(j), CAIRN_MAX):
		var k := _stones.size()
		var s := make("cairn_stone" if k % 2 == 0 else "cairn_stone_b", _cairn, Vector3(0.02 * sin(k * 2.3), stone_y(k), 0.02 * cos(k * 1.7)), Vector3(0, k * 1.9, 0.04 * sin(k * 3.1)))
		s.scale = Vector3.ONE * stone_scale(k)
		_stones.append(s)


## The k-th stacked stone: each a little smaller, resting flush on the one below (the stones are 0.07 m high).
static func stone_scale(k: int) -> float:
	return 1.05 - 0.08 * k


static func stone_y(k: int) -> float:
	var y := 0.2
	for i in k:
		y += 0.07 * stone_scale(i)
	return y


static func near(p: Object) -> bool:
	return int(p.get("ground")) == ISLAND and Vector2(float(p.get("x")) - CAIRN.x, float(p.get("z")) - CAIRN.y).length() < REACH


func can_stack(p: Object, j: Dictionary) -> bool:
	return near(p) and stones(j) < CAIRN_MAX and _drop <= 0.0


## #use / E beside the cairn: one more stone, dropped from his hands onto the top.
func use(p: Object, j: Dictionary) -> bool:
	if not can_stack(p, j):
		return false
	j.cairn = stones(j) + 1
	_sync(j)
	_drop = 1.0
	var audio := get_tree().root.get_node_or_null("Audio") if is_inside_tree() else null
	if audio:
		audio.call("cue", "lid")  # an existing click, as issue 8's lantern (the sound is chosen last, by a person)
	return true


## The tour: one press at the cairn, one stone a lap, until the cap is on.
static func spot(j: Dictionary, home: int) -> Variant:
	if home != ISLAND or int(j.get("cairn", 0)) >= CAIRN_MAX:
		return null
	return {"x": CAIRN.x + 0.9, "z": CAIRN.y + 0.6, "act": "use"}


func update(dt: float, j: Dictionary) -> void:
	_t += dt
	_sync(j)
	if _drop > 0.0 and not _stones.is_empty():
		_drop = maxf(0.0, _drop - dt * 3.0)
		var s: Node3D = _stones[-1]
		var k := _stones.size() - 1
		s.position.y = stone_y(k) + 0.35 * _drop * _drop
	if _wheel:
		_wheel.rotation.x = -_t * 0.9
	if _boat:
		_boat.position.y = _boat_y + 0.025 * sin(_t * 1.3)
		_boat.rotation.z = 0.02 * sin(_t * 0.9)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	for i in _bamboo.size():
		var c: Node3D = _bamboo[i]
		if cam:  # the follow camera passing through a clump's leaves would fill the screen green: that clump steps aside
			var o := cam.global_position - c.global_position
			c.visible = Vector2(o.x, o.z).length() > CLUMP_CLEAR or o.y > 5.0
		var gust := 0.6 + 0.4 * sin(_t * 0.23 + i)
		c.rotation.x = 0.03 * gust * sin(_t * 0.8 + i * 1.3)
		c.rotation.z = 0.024 * gust * sin(_t * 0.6 + i * 2.1)
		var lv: Node3D = _leaves[i]
		if lv:  # the leaves flutter on top of the sway
			lv.rotation.x = 0.008 * sin(_t * 2.9 + i * 0.7)
			lv.rotation.z = 0.008 * sin(_t * 3.4 + i * 1.9)
	for i in _chimes.size():
		var h: Node3D = _chimes[i]
		h.rotation.x = 0.16 * sin(_t * 1.7 + i) * (0.6 + 0.4 * sin(_t * 0.31 + i * 2.0))
		h.rotation.z = 0.1 * sin(_t * 1.3 + i * 1.7)
