# petting.js createPetting() kneelLegs/start/stop/update, bond.js createBond() canBond/act/update/stop/idlePet/birdGlance/besideWings, journey.js peacefulSpecies(), main.js pet()/greet() and the fox call.
class_name Petting
extends RefCounted
## Touching animals. The companion fox (손 내밀기 → 눈 맞추기 → 쓰다듬기, belly,
## play) is petting.js; every other animal (pets, hares, birds, other foxes,
## the island resident, the brook's fish) is bond.js. Run after Wildlife.update
## and the hero's pose, like main.js. Outside callers (automatic travel):
## pet(q, kind), greet(p, j), act(p, j, play), stop_bond(finished), start(q, kind),
## bond_state(), state(), target_name().

signal announced(text: String)  # main.js announce()
signal changed                  # main.js save()

const DOWN := Vector3(0, -1, 0)
# Greeting, response to touch, invitation to play, height of the back.
const HABITS := {
	"고양이": ["천천히 눈을 깜빡여요", "등을 손에 비벼요", "손끝 톡톡", 0.42],
	"강아지": ["손 냄새를 맡아요", "꼬리를 흔들어요", "앞발 내밀기", 0.51],
	"산토끼": ["귀를 쫑긋 세워요", "귀를 살포시 내려요", "깡충 뛰기", 0.32],
	"산새": ["고개를 갸웃해요", "깃을 부풀려요", "날갯짓", 0.29],
	"붉은여우": ["코를 가까이 대요", "눈을 가늘게 떠요", "꼬리 흔들기", 0.53],
	"늑대": ["고개를 낮춰요", "갈기를 손에 기대요", "놀이 인사", 1.08],
	"호랑이": ["천천히 눈을 감아요", "볼을 비벼요", "고개 따라 돌리기", 1.13],
	"표범": ["꼬리 끝을 말아요", "턱을 들어요", "손끝 쫓기", 1.0],
	"반달가슴곰": ["코를 들어 킁킁거려요", "어깨를 기울여요", "몸 흔들기", 1.25],
	"멧돼지": ["풀 냄새를 맡아요", "짧은 꼬리를 흔들어요", "코로 툭툭", 0.96],
	"물고기": ["손가락 곁으로 헤엄쳐 와요", "지느러미가 손을 스쳐요", "손 따라 헤엄치기", 0.0],
}
# journey.js waves: the first of each list is the island's resident.
const WAVES := [["늑대"], ["호랑이", "멧돼지", "늑대"], ["반달가슴곰", "표범", "호랑이"], [], ["멧돼지", "호랑이", "표범"], ["표범", "늑대", "반달가슴곰"]]

var space: FoxSpace
var wildlife: Wildlife
var fox: Wildlife.Animal
## B9 (enemy-skins.js createAnimal) draws the resident: render_resident(t, p, j, {x,y,z,hp,type}, den_y)
## returns its root; resident_pose(name, w, beat, lift, playing, t) bends its head/trunk/tail.
var render_resident: Callable
var resident_pose: Callable
## B6 spring-flight.js springFlight(bird, p, j, space) → Callable(t, dt) -> bool.
var spring_flight: Callable

# 문길's rig (character.js teaRig).
var avatar: Node3D
var pivot: Node3D
var torso: Node3D
var face: Node3D
var limbs: Array[Dictionary] = []  # {s, arm, leg, knee, pleats, sleeve, meshes}
var palm: Node3D
var wrist: Node3D
var fingers: Array[Node3D] = []

# petting.js
var _neck := Vector3.ZERO
var _brush := Vector3.ZERO
var _pelt: MeshInstance3D
var _standing: Mesh
var _resting: ArrayMesh
var _pelt_arrays: Array = []    # per surface: arrays of the standing pelt
var _pelt_index := PackedInt32Array()
var _neck_weights := PackedFloat64Array()
var _bent_at := 0.0
var _bent := PackedVector3Array()
var _hulls: Dictionary = {}     # MeshInstance3D -> PackedVector3Array (vertices that can be lowest)
var kind := ""
var age := 0.0
var player := 0
var hand_gap := -1.0
var who: Object = null
var arm: Node3D
var heading := 0.0
var facing := 0.0
var approach_time := 0.0
var origin := Vector3.ZERO
var fox_yaw := 0.0
var start_yaw: Variant = null
var base := Vector3.ZERO
var session: Variant = null
var fox_start := Vector3.ZERO

# main.js
var call_until := 0.0
var fox_blend := 0.0
var fox_view := ""
var pet_angle := 0.0
var _t := 0.0

# bond.js
var pets: Array[Wildlife.Animal] = []
var small: Array[Wildlife.Animal] = []
var resident := Wildlife.Animal.new()
var visitor := Wildlife.Animal.new()  # bond.js fish: underwater.js's visitor
var brook := Wildlife.Animal.new()
var target: Wildlife.Animal = null
var _bond_session: Variant = null
var pose: Dictionary = {}
var _arm: Node3D = null
var _cuff: Node3D = null
var _start := Vector3.ZERO
var _yaw := 0.0
var use_g := false
var bond_kind := ""
var bond_age := 0.0
var _elapsed := 0.0
var trust := 0
var bird_seat: Variant = null
var _farewell: Wildlife.Animal = null
var _flight: Variant = null
var _watching: Wildlife.Animal = null
var _rest_height := 0.0
var _glance := 0.0
var _gaze := 0.0
var _slot := false     # lily.js: #bond held the action slot at the end of the last frame
var _glanced := true  # the bake is 2.5 s into play: the first glance has run
var label := ""  # the bond / pet prompt text (B7's HUD shows it)


func _init(baked: BakedScene, fox_space: FoxSpace, wild: Wildlife) -> void:
	space = fox_space
	wildlife = wild
	fox = wild.friend
	pets = wild.pets
	small = wild.animals.slice(1)
	resident.kind = "resident"
	resident.island = -1
	resident.root = Node3D.new()
	brook.kind = "brook"
	brook.name = "물고기"
	brook.island = -1
	brook.root = Node3D.new()
	visitor.kind = "visitor"
	visitor.name = "물고기"
	visitor.island = -1
	visitor.root = Node3D.new()
	var rigs: Array = baked.manifest.get("rigs", [])
	var node := func(id: Variant) -> Node3D: return baked.rig_nodes[int(id)] if id != null and int(id) >= 0 else null
	var tea: Dictionary = rigs[0].get("tea", {}) if not rigs.is_empty() else {}
	avatar = node.call(rigs[0].root) if not rigs.is_empty() else null
	pivot = node.call(tea.get("pivot"))
	torso = node.call(tea.get("torso"))
	face = node.call(tea.get("head"))
	for l: Dictionary in tea.get("limbs", []):
		var meshes: Array[Node3D] = []
		for n: Dictionary in baked.manifest.nodes:
			if int(n.parent) == int(l.arm) and n.type == "Mesh":
				meshes.append(baked.rig_nodes[int(n.id)])
		limbs.append({"s": float(l.s), "arm": node.call(l.arm), "leg": node.call(l.leg), "knee": node.call(l.knee),
			"pleats": node.call(l.pleats), "sleeve": node.call(l.sleeve), "meshes": meshes})
	for r: Dictionary in rigs:
		if r.name == "palm":
			palm = node.call(r.root)
		elif r.name == "wrist":
			wrist = node.call(r.root)
		elif r.name == "visitor":
			visitor.root = node.call(r.root)
			visitor.root.visible = false
	for n: Node3D in [pivot, torso, face, palm]:
		if n:
			n.rotation_order = EULER_ORDER_XYZ
	for l in limbs:
		for k: String in ["arm", "leg", "knee", "pleats"]:
			if l[k]:
				(l[k] as Node3D).rotation_order = EULER_ORDER_XYZ
	if palm:
		for c in palm.get_children():
			if c is Node3D and c.get_child_count() > 0:
				fingers.append(c)
		fingers = fingers.slice(2)  # palm pad, thumb, then the four fingers
		for f in fingers:
			f.rotation_order = EULER_ORDER_XYZ
		palm.visible = false
		wrist.visible = false
	_neck = fox.head.position
	_brush = fox.tail.position
	_pelt = _mesh_of(fox.pelt)
	_standing = _pelt.mesh
	_prepare_neck()


static func ss(x: float, mn: float, mx: float) -> float:  # three MathUtils.smoothstep
	if x <= mn:
		return 0.0
	if x >= mx:
		return 1.0
	x = (x - mn) / (mx - mn)
	return x * x * (3.0 - 2.0 * x)


static func mix(x: float, y: float, t: float) -> float:  # three MathUtils.lerp
	return (1.0 - t) * x + t * y


static func turn(from: float, to: float, w: float) -> float:
	return from + atan2(sin(to - from), cos(to - from)) * w


static func euler(x: float, y: float, z: float) -> Quaternion:  # three Euler 'XYZ'
	return Basis.from_euler(Vector3(x, y, z), EULER_ORDER_XYZ).get_rotation_quaternion()


static func _mesh_of(n: Node3D) -> MeshInstance3D:
	for c in n.get_children():
		if c is MeshInstance3D:
			return c
	return null


## petting.js kneelLegs(): fold the trailing cloth toward the shin as the raised knee bends.
static func kneel_legs(limb: Dictionary, weight: float) -> void:
	var s: float = limb.s
	(limb.leg as Node3D).rotation.x = (-0.21 if s > 0.0 else -0.87) * weight
	(limb.knee as Node3D).rotation.x = (1.76 if s > 0.0 else 1.95) * weight
	if s < 0.0 and limb.pleats:
		var pl: Node3D = limb.pleats
		pl.rotation.x = mix(pl.rotation.x, 0.62, weight)


# ---------------------------------------------------------------- petting.js

## The standing neck is high above the spine. Fold only this fox's nape
## forward when she lies down; the cached geometry belongs to all foxes.
func _prepare_neck() -> void:
	for s in _standing.get_surface_count():
		_pelt_arrays.append(_standing.surface_get_arrays(s))
		# Baked index has Godot's winding (two corners swapped); keep three's for normals.
		var idx: PackedInt32Array = _pelt_arrays[s][Mesh.ARRAY_INDEX]
		for k in range(0, idx.size() - 2, 3):
			_pelt_index.append_array([idx[k], idx[k + 2], idx[k + 1]])
	var src: PackedVector3Array = _pelt_arrays[0][Mesh.ARRAY_VERTEX]
	_neck_weights.resize(src.size())
	for i in src.size():
		_neck_weights[i] = ss(src[i].y, 235.0, 367.5) * ss(src[i].z, 20.0, 95.0)


func _fold_neck(amount: float) -> void:
	_pelt.mesh = _resting if amount and _resting else _standing
	if not amount or amount == _bent_at:
		return
	_bent_at = amount
	var src: PackedVector3Array = _pelt_arrays[0][Mesh.ARRAY_VERTEX]
	var bent := src.duplicate()
	for i in src.size():
		var f := amount * _neck_weights[i]
		# Round the projecting ruff inward so spine and shoulders share the floor.
		var x := src[i].x
		var y := src[i].y - 75.5 * f
		var excess := maxf(0.0, -(x * sin(2.56) + (y - 212.5) * cos(2.56)) - 81.5)
		bent[i] = Vector3(x + sin(2.56) * excess * amount, y + cos(2.56) * excess * amount, src[i].z + 57.0 * f)
	# three computeVertexNormals(): area-weighted face normals, normalised.
	var normals := PackedVector3Array()
	normals.resize(bent.size())
	for k in range(0, _pelt_index.size(), 3):
		var a := bent[_pelt_index[k]]
		var b := bent[_pelt_index[k + 1]]
		var c := bent[_pelt_index[k + 2]]
		var n := (c - b).cross(a - b)
		normals[_pelt_index[k]] += n
		normals[_pelt_index[k + 1]] += n
		normals[_pelt_index[k + 2]] += n
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var mesh := ArrayMesh.new()
	for s in _pelt_arrays.size():
		var arrays: Array = (_pelt_arrays[s] as Array).duplicate()
		arrays[Mesh.ARRAY_VERTEX] = bent
		arrays[Mesh.ARRAY_NORMAL] = normals
		var fmt: int = _standing.surface_get_format(s)
		var flags := 0
		for slot in 4:
			flags |= fmt & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + slot * Mesh.ARRAY_FORMAT_CUSTOM_BITS))
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		mesh.surface_set_material(s, _standing.surface_get_material(s))
	_resting = mesh
	_bent = bent
	_pelt.mesh = _resting


## Lowest point of a joint's meshes in the fox root's frame (the support point).
func _floor(n: Node3D) -> float:
	var inv := fox.root.global_transform.affine_inverse()
	var lo := INF
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var o: Node = stack.pop_back()
		stack.append_array(o.get_children())
		if not o is MeshInstance3D:
			continue
		var mi: MeshInstance3D = o
		var e := inv * mi.global_transform
		var ax := e.basis.x.y
		var ay := e.basis.y.y
		var az := e.basis.z.y
		var pts: PackedVector3Array = _vertices(mi)
		for v in pts:
			lo = minf(lo, ax * v.x + ay * v.y + az * v.z + e.origin.y)
	return lo


## The minimum of a linear function lies on the convex hull: use its vertices
## (a subset of the mesh's own) for rigid parts, all vertices for the pelt.
func _vertices(mi: MeshInstance3D) -> PackedVector3Array:
	if mi == _pelt:
		return _bent if _pelt.mesh == _resting else _pelt_arrays[0][Mesh.ARRAY_VERTEX]
	if not _hulls.has(mi):
		var shape := mi.mesh.create_convex_shape(true, false)
		_hulls[mi] = (shape as ConvexPolygonShape3D).points if shape else mi.mesh.get_faces()
	return _hulls[mi]


func _reset_pose() -> void:
	if arm:
		arm.scale = Vector3.ONE
		for m: Node3D in _limb_of(arm).meshes:
			m.visible = true
	palm.visible = false
	wrist.visible = false
	fox.tail.position = _brush
	_fold_neck(0.0)
	fox.body.position.x = 0.0
	fox.body.rotation.z = 0.0
	fox.head.position = _neck
	for leg in fox.legs:
		leg.rotation.z = 0.0
		leg.scale.y = 1.0
	hand_gap = -1.0


func _limb_of(a: Node3D) -> Dictionary:
	for l in limbs:
		if l.arm == a:
			return l
	return {}


func stop() -> void:
	if kind == "belly" or kind == "play":
		fox.body.rotation.x = 0.0
		fox.body.position.y = 0.0
		fox.head.rotation = Vector3.ZERO
		fox.tail.rotation = Vector3.ZERO
		for leg in fox.legs:
			leg.rotation.x = 0.0
	_reset_pose()
	kind = ""
	arm = null
	who = null
	age = 0.0
	player = 0


## petting.start(q, action): back, belly or play with the companion fox.
func start(q: Object, action := "back") -> bool:
	var root := fox.root
	if q == null or Wildlife.is_auto(q) or q.ground != fox.island or FoxSpace.distance(Wildlife.at(q), root.position) > 2.55 or \
			Vector2(q.vx, q.vz).length() > 2.7 or fox.alarm or not (action in ["back", "belly", "play"]):
		return false
	var spot := space.pose(q.ground, Wildlife.at(q), root.position, action)
	if spot.is_empty():
		return false
	if who == q and kind == action:
		age = minf(age, approach_time + 1.55)
		return true
	if who:
		stop()
	who = q
	kind = action
	age = 0.0
	origin = Wildlife.at(q)
	heading = spot.heading
	facing = spot.facing
	fox_yaw = root.rotation.y
	fox_start = root.position
	base = Vector3(spot.base.x, fox_start.y, spot.base.z)
	approach_time = 0.32 + 0.44 * FoxSpace.distance(fox_start, base)
	start_yaw = null
	session = null
	return true


func _fox_update(t: float, dt: float, p: Object, j: Dictionary, active: bool) -> void:
	if not who:
		return
	_reset_pose()
	var root := fox.root
	var body := fox.body
	var head := fox.head
	var tail := fox.tail
	var g: int = who.ground
	if not active or not avatar or (session != null and not is_same(session, j)) or Wildlife.is_auto(who) or g != fox.island or g < 0 or \
			float(j.get("slash", 0)) > 0.0 or float(j.get("dodge", 0)) > 0.0 or float(j.get("hurt", 0)) > 0.0 or Wildlife.truthy(j.get("phase")) or \
			Wildlife.truthy(Wildlife.foe(j, g).get("active")) or Vector2(who.vx, who.vz).length() > (2.9 if age < 0.12 else 1.15) or \
			FoxSpace.distance(Wildlife.at(who), origin) > 0.22 or not space.clear(g, Wildlife.at(who), base) or not space.clear(g, root.position, base):
		stop()
		return
	session = j
	player = 1 if who == p else 2
	if start_yaw == null:
		start_yaw = avatar.rotation.y
	age += dt
	var u := age - approach_time
	if u > 4.15:
		stop()
		return
	var arriving := ss(age, 0.08, approach_time)
	var kneel := ss(u, -0.1, 0.53) * (1.0 - ss(u, 3.54, 4.15))
	var raise := ss(u, -0.24, 0.22) * (1.0 - ss(u, 3.73, 4.15))
	var touch := ss(u, 0.23, 0.78) * (1.0 - ss(u, 3.24, 3.73))
	var tuck := ss(u, -0.08, 0.7) * (1.0 - ss(u, 3.3, 4.15)) if kind == "belly" else 0.0
	var roll := tuck * 2.56
	var play := touch if kind == "play" else 0.0
	# The raised hand leads each jump. Front paws settle before the next offer.
	var beat := fmod(maxf(0.0, u - 0.63), 1.32) if u < 3.27 else 0.0
	var cue := play * ss(beat, 0.0, 0.32) * (1.0 - ss(beat, 0.7, 1.08))
	var bow := play * (ss(beat, 0.07, 0.23) * (1.0 - ss(beat, 0.23, 0.32)) + 0.63 * ss(beat, 0.85, 0.96) * (1.0 - ss(beat, 0.96, 1.16)))
	var leap := clampf((beat - 0.32) / 0.56, 0.0, 1.0)
	var hop := play * 4.0 * leap * (1.0 - leap)
	var stride := sin(age * 14.0) * sin(arriving * PI) * minf(1.0, FoxSpace.distance(fox_start, base) * 2.0)
	avatar.rotation.y = turn(start_yaw, heading, ss(age, 0.0, 0.36))
	pivot.position.y = mix(0.83, 0.47, kneel)
	pivot.rotation.x = 0.0
	torso.rotation = Vector3(kneel * (0.51 + (0.16 * roll) / PI - 0.23 * play - 0.09 * cue), 0.07 * kneel, -0.04 * kneel)
	face.rotation = Vector3(kneel * (0.24 + 0.11 * play - hop * 0.24), kneel * (0.18 + 0.06 * sin(u * 5.0)), -0.04 * kneel)
	for limb in limbs:
		kneel_legs(limb, kneel)
		var la: Node3D = limb.arm
		la.rotation.x = -2.05 * raise if limb.s > 0.0 else -0.48 * kneel
		if limb.s > 0.0:
			arm = la
		elif kind == "play":
			la.rotation.x += 0.68 * kneel
	var at := fox_start.lerp(base, arriving)
	at.y = Terrain.height(fox.island, at.x, at.z) + 0.015
	root.position = at
	root.rotation.y = turn(fox_yaw, facing, ss(age, 0.0, approach_time + 0.45))
	# Roll around the spine, not the paws. Keep the muzzle clear of the ground.
	body.rotation = Vector3(-0.08 * hop + 0.06 * bow, 0.0, roll)
	body.position.x = 0.425 * sin(roll)
	body.position.y = 0.425 * (1.0 - cos(roll)) - 0.193 * tuck + 0.19 * hop - 0.05 * bow + 0.007 * sin(t * 4.0)
	head.position.x += 0.11 * sin(roll)
	head.position.y -= 0.198 * tuck
	head.rotation = Vector3(-0.15 - 0.25 * hop - 0.12 * cue, 0.4 * kneel * (1.0 - play), -0.59 * roll + 0.08 * sin(t * 4.0))
	tail.rotation = Vector3(0.16 + 0.28 * hop, sin(t * (13.0 if play else 8.0)) * 0.56, 0.0)
	for i in fox.legs.size():
		var sign := 1.0 if i % 2 else -1.0
		var leg := fox.legs[i]
		leg.scale.y = 1.0 - 0.18 * tuck - 0.14 * bow
		leg.rotation.x = sign * (0.42 * stride + 0.75 * tuck + 0.52 * hop + 0.15 * tuck * sin(t * 8.0 + i))
		leg.rotation.z = (-1.0 if i < 2 else 1.0) * (0.36 * tuck + 0.14 * hop)
	if tuck:
		_fold_neck(tuck)
		# The skull and brush rotate independently of the rib cage. The muzzle
		# faces up and the fluffed tail lies along the ground, beyond the hips.
		var inverse_body := body.quaternion.inverse()
		head.quaternion = head.quaternion.slerp(inverse_body * euler(-0.22 + 0.06 * sin(t * 4.0), 0.25, -0.48), tuck)
		tail.quaternion = tail.quaternion.slerp(inverse_body * euler(0.647, 0.27 + 0.24 * sin(6.0 * t), -0.09), tuck)
		head.position = _neck.lerp(Vector3(0.014, 0.454, 0.432), tuck)
		body.position.y = 0.425 * (1.0 - cos(roll))
		var lift := -_floor(fox.pelt) - 0.012
		# Lower the animal as she folds her legs, keeping the near side grounded.
		body.position.y += mix(maxf(lift, -_floor(body) - 0.012), lift, ss(tuck, 0.5, 0.93))
		for part: Node3D in [head, tail]:
			var delta := -_floor(part) - 0.011
			var correction := delta if delta > 0.0 else delta * ss(tuck, 0.37, 0.94)
			part.position += inverse_body * Vector3(0, correction, 0)
	arm.scale.x = 1.0 - 0.4 * raise
	arm.scale.z = 1.0 - 0.4 * raise
	if not touch:
		return
	# Cast onto the real animated fur mesh, including its rolled underside.
	# Solve in torso space to account for Jiwoo's non-uniform root scale.
	var goal := Vector3.ZERO
	var centre := Vector3.ZERO
	if play:
		# Nose at (0, 321, 286) relative to the head pivot in fox-model.js.
		centre = head.to_global(Vector3(0, -0.028, 0.242))
		goal = Vector3(0.143, 0.797 + 0.234 * cue, 0.597 - 0.04 * cue).rotated(Vector3.UP, heading) + avatar.position
		# Meet the nose with fingertips only during the crest, not on the way up.
		var nose := Vector3(-0.053 * sin(heading), 0.024, -0.053 * cos(heading)) + centre
		goal = goal.lerp(nose, ss(hop, 0.69, 0.97))
	else:
		centre = body.to_global(Vector3(0, 0.425, 0.012 + 0.122 * sin(5.3 * u)))
		centre.y += 0.78
		var hit: Variant = _ray_pelt(centre, DOWN)
		if hit == null:
			return
		goal = hit
		goal.y += 0.03
	var reach := torso.to_global(arm.position)
	var distance_to_hand := reach.distance_to(goal)
	# Leave room below the sleeve for a bent wrist and splayed fingertips.
	var cuff := goal.lerp(reach, 0.091 / maxf(0.1, distance_to_hand))
	cuff.y += 0.043
	var joint := torso.to_local(cuff) - arm.position
	arm.quaternion = arm.quaternion.slerp(Quaternion(DOWN, joint.normalized()), touch)
	arm.scale.y = mix(1.0, clampf(joint.length() / 0.409, 0.69, 1.57), touch)
	var hand := arm.to_global(Vector3(0, -0.476, 0))
	if touch > 0.03:
		for m: Node3D in _limb_of(arm).meshes:
			m.visible = false
		palm.visible = true
		wrist.visible = true
		palm.position = hand.lerp(goal, touch)
		palm.rotation = Vector3(0.025, heading + 0.13 * sin(u * 5.3), -0.07)
		for i in fingers.size():
			fingers[i].rotation.x = 0.14 + 0.105 * sin(u * 13.0 + i * 0.51)
		var end := arm.to_global(Vector3(0, -0.39, 0))
		wrist.position = end.lerp(palm.position, 0.5)
		wrist.scale.y = end.distance_to(palm.position) * 0.5 + 0.018
		wrist.quaternion = Quaternion(DOWN, (end - palm.position).normalized())
		hand_gap = palm.to_global(Vector3(0, -0.024, 0.053)).distance_to(centre) if play else palm.position.distance_to(goal)


## Raycaster.intersectObject(pelt): nearest hit on the (double-sided) fur.
func _ray_pelt(from: Vector3, dir: Vector3) -> Variant:
	var xf := _pelt.global_transform
	var inv := xf.affine_inverse()
	var o := inv * from
	var d := inv.basis * dir
	var faces := _pelt.mesh.get_faces()
	var best: Variant = null
	var near := INF
	for k in range(0, faces.size(), 3):
		var h: Variant = Geometry3D.ray_intersects_triangle(o, d, faces[k], faces[k + 1], faces[k + 2])
		if h == null:
			continue
		var w: Vector3 = xf * (h as Vector3)
		var dist := w.distance_to(from)
		if dist < near:
			near = dist
			best = w
	return best


func state() -> Dictionary:
	return {"kind": kind, "age": age, "player": player, "contact": hand_gap >= 0.0 and hand_gap < 0.025, "handGap": hand_gap}


# ---------------------------------------------------------------- main.js glue

## main.js pet(q, kind): call the fox from afar, or touch her when close.
func pet(q: Object, j: Dictionary, act := "back", tour := false) -> String:
	if q == null or Wildlife.truthy(j.get("phase")) or Wildlife.is_auto(q) or Wildlife.truthy(Wildlife.foe(j, q.ground).get("active")):
		return ""
	if wildlife.called_by or float(j.get("slash", 0)) > 0.0 or float(j.get("dodge", 0)) > 0.0 or float(j.get("hurt", 0)) > 0.0:
		return ""
	if act == "back" and wildlife.can_call(q, j) and not tour and (wildlife.hint(q, j) == "" or Vector2(q.vx, q.vz).length() > 0.5):
		# Stop a held pursuit at the call site. A fresh movement input still works.
		for a: String in ["move_forward", "move_back", "move_left", "move_right"]:
			Input.action_release(a)
		q.vx = 0.0
		q.vz = 0.0
		wildlife.call_fox(q)
		call_until = _t + 5.0
		var text := "여우가 다가옵니다 · 이동을 멈추고 기다리세요"
		announced.emit(text)
		return text
	if wildlife.hint(q, j) == "":
		announced.emit("솔재 샘 근처에서 G · 여우 부르기")
		return ""
	if not start(q, act):
		if not tour:
			announced.emit("바위와 벼랑에서 조금 떨어진 평지에서 불러 주세요")
		return ""
	var text := wildlife.interact(q, j)
	if text != "":
		pet_angle = 0.0
		announced.emit("배를 내밀고 꼬리를 흔듭니다" if act == "belly" else "손을 따라 폴짝 뜁니다" if act == "play" else text)
		changed.emit()
	return text


## main.js greet() (G): a nearby pet first, otherwise the fox.
func greet(p: Object, j: Dictionary, tour := false) -> String:
	if domestic() and not tour:
		act(p, j)
		return ""
	return pet(p, j, "back", tour)


## main.js: the call times out after 5 s, or turns into a touch on arrival.
func update_call(t: float, p: Object, j: Dictionary, active: bool) -> void:
	_t = t
	var caller := wildlife.called_by
	if not caller:
		return
	if not active or t > call_until or caller != p or not wildlife.can_call(caller, j):
		if active and t > call_until:
			announced.emit("장애물에서 떨어진 평지에서 다시 불러 주세요")
		wildlife.called_by = null
	elif FoxSpace.distance(Wildlife.at(caller), fox.root.position) < 1.45 and Vector2(caller.vx, caller.vz).length() < 0.2:
		wildlife.called_by = null
		pet(caller, j)


## One frame after wildlife: petting.update, the fox close-up, bond.update.
func update(t: float, dt: float, p: Object, j: Dictionary, cam: Camera3D, aspect: float, active := true) -> void:
	_t = t
	_fox_update(t, dt, p, j, active)
	if kind != "" and player == 1:
		fox_view = kind
	var closeup := kind != "" and player == 1 and active
	fox_blend = 0.0 if not active or p.ground < 0 or Wildlife.is_auto(p) else clampf(fox_blend + dt * (1.5 if closeup else -2.6), 0.0, 1.0)
	if fox_blend > 0.0 and cam:
		var f := fox.root.position
		if p.ground == fox.island and FoxSpace.distance(Wildlife.at(p), f) < 3.0:
			space.frame_fox(cam, aspect, p.ground, Wildlife.at(p), f, fox_view, pet_angle, ss(fox_blend, 0.0, 1.0))
	_bond_update(t, dt, p, j, cam, aspect, active and not wildlife.called_by and kind == "" and fox_blend == 0.0, wildlife.hint(p, j) != "", active)


## Where the fingertips are (fish.js reads limbs[1].arm at y -0.46).
func hand_point() -> Vector3:
	return (limbs[1].arm as Node3D).to_global(Vector3(0, -0.46, 0)) if limbs.size() > 1 else Vector3.ZERO


# ---------------------------------------------------------------- bond.js

static func peaceful_species(i: int, f: Dictionary) -> String:
	if i < 0 or i >= WAVES.size():
		return ""
	var list: Array = WAVES[i]
	var ok: bool = not list.is_empty() and f.get("hp") != null and float(f.hp) == 0.0 and f.get("wave") != null and int(f.wave) == list.size() - 1 and \
		not Wildlife.truthy(f.get("hit")) and not Wildlife.truthy(f.get("exit")) and not Wildlife.truthy(f.get("active")) and \
		not Wildlife.truthy(f.get("wind")) and not Wildlife.truthy(f.get("swing"))
	return list[0] if ok else ""


static func can_bond(p: Object, j: Dictionary) -> bool:
	var f := Wildlife.foe(j, p.ground)
	for k: String in ["phase", "slash", "hurt", "dodge", "harvest"]:
		if Wildlife.truthy(j.get(k)):
			return false
	for k: String in ["active", "wind", "swing", "hit", "broken", "block"]:
		if Wildlife.truthy(f.get(k)):
			return false
	return not Wildlife.is_auto(p) and Vector2(p.vx, p.vz).length() < 0.65 and \
		(p.ground >= 0 or (p.get("swim") == true and p.y < -15.45))


func _reset_reach() -> void:
	if _arm:
		_arm.scale = Vector3.ONE
	if _cuff:
		_cuff.scale = Vector3.ONE
	_cuff = null


## On the near side of the wing display, walk around the player, never
## through the bird. Keep the same point until this invitation ends.
func _beside_wings(p: Object) -> Variant:
	if p.ground != 0 or fox.island != p.ground:
		return null
	var from := fox.root.position
	var side := atan2(from.x - p.x, from.z - p.z) - float(pose.heading)
	if sin(side) > -0.78:
		return null
	var angle := float(pose.heading) + PI + 0.22
	var seat := Vector3(p.x + 1.7 * sin(angle), 0, p.z + 1.7 * cos(angle))
	var tl := Vector3(p.x + 2.6 * sin(angle), 0, p.z + 2.6 * cos(angle))
	var dx := seat.x - from.x
	var dz := seat.z - from.z
	var k := clampf(((p.x - from.x) * dx + (p.z - from.z) * dz) / (dx * dx + dz * dz), 0.0, 1.0)
	if Vector2(from.x + dx * k - p.x, from.z + dz * k - p.z).length() < 0.95 or not space.safe(p.ground, seat) or \
			not space.clear(p.ground, from, seat) or not space.clear(p.ground, tl, Wildlife.at(p)):
		return null
	return seat


func stop_bond(finished := false) -> void:
	_farewell = target if finished and target and target.bird and target.island == 0 and bond_kind == "play" and trust == 2 and bond_age >= 0.83 else null
	_flight = null
	bird_seat = null
	_reset_reach()
	if _watching:
		_watching.head.position.y = _rest_height
	_watching = null
	if target and bond_kind != "":
		target.alarm = 0.0
		target.cooldown = 1.8
		if target.bird:
			target.body.scale = Vector3.ONE
	visitor.root.visible = false
	target = null
	_arm = null
	bond_kind = ""
	trust = 0
	bond_age = 0.0
	_elapsed = 0.0


## bond.act(p, j, play): greet → stroke (and play once trust is 2).
func act(p: Object, j: Dictionary, play := false) -> void:
	if not target or not is_same(_bond_session, j) or not can_bond(p, j) or (bond_kind != "" and bond_age < 0.8) or (play and trust < 2):
		return
	if target == resident and peaceful_species(p.ground, Wildlife.foe(j, p.ground)) != target.name:
		return
	var next := "play" if play else "greet" if bond_kind == "" and not trust else "stroke"
	var pos := target.root.position
	var next_pose := {"heading": _yaw} if target == visitor else space.pose(p.ground, Wildlife.at(p), pos, next)
	if next_pose.is_empty():
		return
	# A touch swimmer need not hit a second button during a one-second dive.
	if target == visitor:
		p.set("dive", 0.58)
	_flight = null
	_start = pos
	if target != visitor:
		_yaw = target.root.rotation.y
	pose = next_pose
	bond_kind = next
	bird_seat = _beside_wings(p) if play and target.bird and Wildlife.truthy(Wildlife.pet_of(j).get("tamed")) else null
	bond_age = 0.0
	trust = mini(2, trust + 1)
	if not j.get("animalTrust") is Dictionary:
		j.animalTrust = {}
	j.animalTrust[target.name] = trust
	var habit: Array = HABITS[target.name]
	announced.emit(target.name + " · " + str(habit[2 if play else 0 if bond_kind == "greet" else 1]) + "  " + str(trust) + "/2")
	changed.emit()


func _idle_pet(a: Wildlife.Animal, p: Object, t: float, dt: float) -> void:
	var pos := a.root.position
	var dog := a == pets[1]
	var gap := FoxSpace.distance(Wildlife.at(p), pos)
	var curious: bool = p.ground == 0 and FoxSpace.distance(Wildlife.at(p), a.home) < 3.6 and Vector2(p.vx, p.vz).length() < 0.65
	var dest := Wildlife.at(p) if curious else a.home
	var via: Variant = space.waypoint(0, pos, dest)
	var speed := 0.0
	if via != null and FoxSpace.distance(pos, dest) > ((1.12 if dog else 1.65) if curious else 0.07):
		var v: Vector3 = via
		var dir := atan2(v.x - pos.x, v.z - pos.z)
		a.root.rotation.y = turn(a.root.rotation.y, dir, minf(1.0, dt * 6.0))
		speed = minf(1.48 if dog else 0.84, FoxSpace.distance(pos, v) * 3.0) * maxf(0.0, cos(dir - a.root.rotation.y))
		var next := pos
		next.x += sin(a.root.rotation.y) * speed * dt
		next.z += cos(a.root.rotation.y) * speed * dt
		if space.safe(0, next) and space.clear(0, pos, next):
			a.root.position = next
	elif gap < 4.0:
		a.root.rotation.y = turn(a.root.rotation.y, atan2(p.x - pos.x, p.z - pos.z), minf(1.0, dt * 4.0))
	a.animate(t, speed, "", 0.0)


## fish.js scene.userData.brook(p): nearest point of the island's stream.
func _brook_target(p: Object) -> Wildlife.Animal:
	if p.ground < 0:
		return null
	var s := Fish.stream(p.ground)
	if Fish.bank(Wildlife.at(p), s) > 1.45:
		return null
	var spring: Vector3 = s.spring
	var u := clampf((p.x - spring.x) * s.dx + (p.z - spring.z) * s.dz, 0.4, s.length - 0.4)
	brook.island = p.ground
	brook.root.position = Vector3(spring.x + s.dx * u, spring.y, spring.z + s.dz * u)
	return brook


func _bond_update(t: float, dt: float, p: Object, j: Dictionary, cam: Camera3D, aspect: float, allowed: bool, fox_near: bool, active_hud: bool) -> void:
	_reset_reach()
	var i: int = p.ground
	var name := peaceful_species(i, Wildlife.foe(j, i))
	if not is_same(_bond_session, j):
		stop_bond()
		_bond_session = j
		for a in pets:
			a.root.position = a.home
	var bondable := can_bond(p, j)
	if bond_kind != "" and (not allowed or not bondable or target.island != i or bond_age > 6.0 or (target == resident and name != target.name) or \
			(target != visitor and (not space.safe(i, pose.base) or not space.clear(i, Wildlife.at(p), pose.base)))):
		stop_bond(bond_age > 6.0 and allowed and bondable)
	if _farewell and allowed and bondable and spring_flight.is_valid():
		_flight = spring_flight.call(_farewell, p, j, space)
	_farewell = null
	if _flight != null and (not allowed or not (_flight as Callable).call(t, dt)):
		_flight = null
	if name == "":
		resident.island = -1
	else:
		var den := FoxSpace.place(i, "den")
		var home := den
		if not space.safe(i, den):
			var c: Variant = space.clearing(i, den)
			if c != null:
				home = Vector3((c as Vector3).x, den.y, (c as Vector3).z)
		var pos := resident.root.position
		if resident.island != i:
			pos = home
		elif bond_kind == "" or target != resident:
			var next: Variant = space.waypoint(i, pos, home)
			if next != null:
				var w := minf(1.0, dt / maxf(0.01, FoxSpace.distance(next, pos)))
				pos.x = mix(pos.x, (next as Vector3).x, w)
				pos.z = mix(pos.z, (next as Vector3).z, w)
		resident.root.position = pos
		resident.name = name
		resident.island = i
	for a in pets:
		a.root.visible = FoxSpace.distance(Wildlife.at(p), a.home) < 48.0
		if a.root.visible and (bond_kind == "" or a != target):
			_idle_pet(a, p, t, dt)
	if bond_kind == "":
		target = null
		if allowed and bondable and p.get("swim") == true:
			target = visitor
			_yaw = atan2(cam.position.x - p.x, cam.position.z - p.z) - 1.1 if cam else avatar.rotation.y
		elif allowed and bondable:
			var best := 4.1
			var list: Array[Wildlife.Animal] = []
			list.append_array(pets)
			list.append_array(small)
			if name != "":
				list.append(resident)
			for a in list:
				if a.island != i or a.alarm > 0.0:
					continue
				var gap := FoxSpace.distance(Wildlife.at(p), a.root.position)
				if gap >= best or (a.knees.size() > 0 and gap > 2.6) or space.pose(i, Wildlife.at(p), a.root.position, "back").is_empty():
					continue
				target = a
				best = gap
			if not target:
				target = _brook_target(p)
			if target and target.kind == "brook" and space.pose(i, Wildlife.at(p), target.root.position, "back").is_empty():
				target = null
		var at: Variant = j.get("animalTrust")
		trust = int((at as Dictionary).get(target.name, 0)) if target and at is Dictionary else 0
	if bond_kind == "":
		use_g = target != null and pets.has(target) and not fox_near
	label = ""
	if target:
		label = target.name + " · " + ("잠수해 만나기" if target == visitor and bond_kind == "" and p.y >= -16.6 else "손 내밀기" if not trust else "살짝 만지기" if target.name == "물고기" else "쓰다듬기")
	if name != "" and render_resident.is_valid():
		var r: Variant = render_resident.call(t, p, j, {"x": resident.root.position.x, "y": resident.root.position.y, "z": resident.root.position.z, "hp": 1, "type": name}, FoxSpace.place(i, "den").y)
		if r is Node3D:
			resident.root = r
	_bird_glance(p, dt)
	# lily.update at the end of main.js's frame: bond is primary while it shows,
	# unless the fox close-up or observing takes the layout. Brook fish yield to
	# the stream's own action (earth, B7).
	_slot = active_hud and target != null and not use_g and kind == ""
	if bond_kind == "":
		return
	bond_age += dt
	_elapsed += dt
	var a := target
	var pos := a.root.position
	var wet := a == visitor
	var big := a == resident
	var hare := a.name == "산토끼"
	var playing := bond_kind == "play"
	var w := ss(bond_age, 0.0, 0.83)
	var reach := ss(_elapsed, 0.0, 0.7)
	var beat := sin(t * 5.0)
	var lift := maxf(0.0, beat)
	avatar.rotation.y = turn(avatar.rotation.y, pose.heading, reach)
	var height: float = HABITS[a.name][3]
	_arm = limbs[1].arm
	if wet:
		# Extend the palm past the swimmer's head and let the visitor track the fingertips.
		var side := 0.38 + (0.3 if playing else 0.06) * beat
		var g := Vector3(side, 0.67 + 0.09 * cos(t * 5.0), 1.04).rotated(Vector3.UP, pose.heading) + avatar.position
		g = torso.to_local(g) - _arm.position
		_arm.quaternion = Quaternion(DOWN, g.normalized())
		g = _arm.to_global(Vector3(0, -0.46, 0))
		a.root.visible = true
		a.root.scale = Vector3.ONE * 0.57
		a.root.rotation.y = float(pose.heading) - PI / 2.0 + 0.35 * beat
		g.y -= 0.14 + (0.08 * lift if playing else 0.0)
		g.x += sin(pose.heading) * (1.0 - reach) * 2.0
		g.z += cos(pose.heading) * (1.0 - reach) * 2.0
		a.root.position = g
		return
	var crouch := reach * (0.09 if big else 1.0)
	pivot.position.y -= 0.37 * crouch
	torso.rotation.x += 0.51 * crouch
	face.rotation.x += 0.22 * reach
	for limb in limbs:
		kneel_legs(limb, crouch)
	pos = Vector3(mix(_start.x, pose.base.x, w), p.y, mix(_start.z, pose.base.z, w))
	pos.y = Terrain.height(i, pos.x, pos.z)
	a.root.position = pos
	a.root.rotation.y = turn(_yaw, pose.facing, w)
	if a.knees.size() > 0:
		a.animate(t, sin(PI * w) * 1.4, bond_kind, w)
	elif big:
		if resident_pose.is_valid():
			resident_pose.call(name, w, beat, lift, playing, t)
	elif a.kind != "brook":
		a.alarm = 0.0
		a.cooldown = 2.0
		a.body.position.y = lift * (0.46 if a.bird else 0.21) * w if playing else 0.0
		a.head.rotation = Vector3(-0.12, 0.13 * beat, 0.17 * w)
		if a.bird:
			a.body.position.y += a.lift * (1.0 - w)
			a.body.scale = Vector3.ONE * (1.0 + (0.0 if playing else 0.06 * w))
			for n in a.wings.size():
				a.wings[n].rotation.z = (1.0 if n else -1.0) * (1.0 + sin(t * 20.0) if playing else 0.07)
		elif a.fox:
			a.tail.rotation.y = 0.7 * sin(t * 9.0)
		else:
			for ear in a.ears:
				ear.rotation.x = 0.0 if bond_kind == "greet" else (-0.72 + 0.17 * beat) * w
	# Leave room for the larger residents while retaining the shared visibility test.
	if cam and a.kind != "brook":
		space.frame_fox(cam, aspect, i, Wildlife.at(p), pos, bond_kind, -0.37 if playing else -0.46 if hare else 0.68, reach * (0.63 if big else 1.0))
	var goal := pos
	if playing:
		goal = goal.lerp(avatar.position, 0.2 if big else 0.43)
	goal.y += height + 0.02 + (0.13 * lift if playing else 0.0)
	goal.x += sin(pose.facing) * (0.14 + 0.11 * beat)
	goal.z += cos(pose.facing) * (0.14 + 0.11 * beat)
	if hare and not playing:
		# Follow the outer edge as the ear folds. Gather the cloth independently
		# so that the palm keeps its full size and remains visible at the cuff.
		var stroke := w if bond_kind == "stroke" else 0.0
		var h := 0.085 + 0.026 * beat * stroke
		goal = a.ears[1].to_global(Vector3(0.137 - 0.036 * stroke, h, -0.014))
		_cuff = limbs[1].sleeve
		_cuff.scale = Vector3(1.0 - 0.44 * reach, 1.0 - 0.045 * reach, 1.0 - 0.48 * reach)
	goal = torso.to_local(goal) - _arm.position
	_arm.scale.y = mix(1.0, clampf(goal.length() / (0.476 if hare and not playing else 0.47), 0.52 if hare else 0.75, 1.48), reach)
	_arm.quaternion = _arm.quaternion.slerp(Quaternion(DOWN, goal.normalized()), reach)


## Wildlife restores the feeding pose each frame. Only glance up once per
## opportunity, after the action bar has chosen between the bird and other uses.
## lily.js gives #bond the action slot at the end of a frame, so the glance
## reads last frame's slot. ponytail: the petal dialog (B7) is taken as closed.
func _bird_glance(p: Object, dt: float) -> void:
	var bird: Wildlife.Animal = target if bond_kind == "" and target and target.bird and target.lift < 0.08 and target.cooldown <= 0.0 and _slot else null
	if _watching != bird:
		if _watching:
			_watching.head.position.y = _rest_height
		_watching = bird
		if bird:
			_rest_height = bird.head.position.y
		_glance = 0.0
		_gaze = 0.0
		if _glanced and bird:
			_glance = 1.25
		_glanced = false
	if not bird or _glance >= 1.25:
		return
	_glance += dt
	var w := ss(_glance, 0.0, 0.22) * (1.0 - ss(_glance, 0.85, 1.25))
	var r := bird.root
	var toward := atan2(p.x - r.position.x, p.z - r.position.z)
	var yaw := turn(r.rotation.y, toward, 1.0) - r.rotation.y
	_gaze += clampf(clampf(yaw, -1.45, 1.45) - _gaze, -dt * 7.0, dt * 7.0)
	var head := bird.head.rotation
	bird.head.position.y = _rest_height + 0.043 * w
	bird.head.quaternion = Basis.from_euler(Vector3(mix(head.x, -0.45, w), mix(head.y, _gaze, w), 0.44 * w), EULER_ORDER_YXZ).get_rotation_quaternion()


func diving() -> bool:
	return target == visitor and bond_kind != ""


func domestic() -> bool:
	return use_g and target != null


func target_name() -> String:
	return target.name if target else ""


func bond_state() -> Dictionary:
	return {"name": target.name if target else "", "kind": bond_kind, "trust": trust, "age": bond_age}
