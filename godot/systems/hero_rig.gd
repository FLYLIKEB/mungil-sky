# character.js update() + traceBlade(), expression.js bindFace(), companion.js update()
class_name HeroRig
extends RefCounted
## Poses a baked character.js hero (문길 or 지우) every frame with the
## original formulas, on the rig nodes baked_scene.gd built from manifest.nodes.
## update(t, dt, state, j) and express(mood, mouth, dt) take the original's
## arguments; j uses character.js keys (speed, swim, climb, slash, combo, ...).

const CAPACITY := 22  # character.js traceBlade history
const DOWN := Vector3(0, -1, 0)
const FORWARD := Vector3(0, 0, 1)
# expression.js moods (brow height, inner brow slope, lid aperture, corner lift, gaze, jaw): data/actors/mungil.json
# "moods" (actor-studio: the 인물관 edits them; ActorFix.mood gives the owner's values when saved).
const REST := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
# expression.js profiles (the two character.js heroes): eye plane, lip, half width, strength.
const PROFILES := {"문길": [0.0, -0.132, 0.049, 1.0], "지우": [0.0, -0.132, 0.049, 0.89]}

var companion := false  # character.js: root.name === '지우' (shifted clock)
var is_rust := false    # setOutfit(): the rust and ember cuts
var root: Node3D
var pivot: Node3D
var torso: Node3D
var head: Node3D
var sheath: Node3D
var hilt: Node3D
var sword: Node3D
var unarmed := false  # autoplay-story (stage16, 8장): the sword melted: no scabbard on the belt, no blade in the hand
var cup: Node3D
var flower: Node3D
var pendant: Node3D  # companion.js jade drop (지우 only)
var eyes: Array[Node3D] = []
var skirts: Array[Node3D] = []
var limbs: Array[Dictionary] = []  # {s, arm, leg, knee, pleats, sleeve}

var _arc: MeshInstance3D
var _arc_node: Node3D  # the three Mesh node whose visibility traceBlade sets
var _arc_mat: ShaderMaterial
var _arc_arrays: Array = []
var _arc_pos := PackedVector3Array()
var _arc_col := PackedColorArray()
var _strip := PackedInt32Array()       # three's winding (normals)
var _godot_strip := PackedInt32Array() # Godot's winding
var _tips := PackedVector3Array()
var _inners := PackedVector3Array()
var _times := PackedFloat32Array()
var _samples := 0
var _last_cut := 1.0
var _attack := 1
var _stroke := 0.0
var _reach := 0.0

var _profile: Array = []
var _faces: Array[Dictionary] = []  # {mesh, arrays, flags, rest: PackedVector3Array, rows: PackedFloat32Array}
var _pose: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _active := false

var _kids: Dictionary = {}  # node id -> child ids (manifest order = three order)
var actor := "mungil"  # actor-studio: data/actors/<actor>.json (joints, states, moods) and its ActorFix layer
var _joints: Dictionary = {}  # joint key -> node (ActorFix.bind, on the first correction)
var _undo: Array = []  # ActorFix.apply: the corrected nodes' own pose, back on them before the next step
var _baked: BakedScene


func _init(baked: BakedScene, rig := 0) -> void:
	_baked = baked
	var rigs: Array = baked.manifest.get("rigs", [])
	if rig >= rigs.size():
		return
	var info: Dictionary = rigs[rig]
	var first := int(info.root)
	for n: Dictionary in baked.manifest.nodes:
		if int(n.parent) >= 0:
			if not _kids.has(int(n.parent)):
				_kids[int(n.parent)] = []
			(_kids[int(n.parent)] as Array).append(int(n.id))
	companion = str(info.name) == "지우"
	actor = "jiwoo" if companion else "mungil"
	root = baked.rig_nodes[first]
	var pv := _child(first, 0)
	var tr := _child(pv, 0)
	var hd := _child(tr, 0)
	pivot = _node(pv)
	torso = _node(tr)
	head = _node(hd)
	for id: int in _groups(hd).slice(0, 2):
		eyes.append(_node(id))
	sheath = _node(_at(tr, Vector3(-0.265, 0.085, 0)))
	hilt = _node(_at(_id(sheath), Vector3(0, 0.016, 0.14)))
	cup = _node(_at(tr, Vector3(0, 0.51, 0.25)))
	for id: int in _groups(tr):
		if _pos(id).is_equal_approx(Vector3(0, 0.047, 0)):
			skirts.append(_node(id))
	for s: float in [-1.0, 1.0]:
		var arm := _at(tr, Vector3(0.218 * s, 0.406, 0))
		var leg := _at(pv, Vector3(0.099 * s, 0, 0))
		limbs.append({"s": s, "arm": _node(arm), "leg": _node(leg), "knee": _node(_child(leg, 0)),
			"pleats": _node(_child(leg, 1)), "sleeve": _node(_child(arm, 0))})
	sword = _node(_at(_id(limbs[1].arm), Vector3(0, -0.47, 0.02)))
	flower = _node(_groups(first)[1])
	var pin := _at(hd, Vector3(0, 0.217, -0.208))
	if pin >= 0:
		pendant = _node(_groups(pin)[0])
	# The wardrobe layers on the torso: ink, rust, river, ember (character.js order).
	var wear := _groups(tr)
	is_rust = baked.rig_nodes[wear[2]].visible or baked.rig_nodes[wear[4]].visible
	for n in _all_moving():
		n.rotation_order = EULER_ORDER_XYZ  # three's Euler order
	_bind_arc(first)
	_bind_face(hd, str(info.name))


# --- rig lookup -----------------------------------------------------------------

func _node(id: int) -> Node3D:
	return _baked.rig_nodes[id] if id >= 0 else null


func _id(n: Node3D) -> int:
	return _baked.rig_nodes.find(n)


func _child(id: int, k: int) -> int:
	return int((_kids.get(id, []) as Array)[k])


func _groups(id: int) -> Array[int]:
	var out: Array[int] = []
	for c: int in _kids.get(id, []):
		if str(_baked.manifest.nodes[c].type) == "Group":
			out.append(c)
	return out


func _pos(id: int) -> Vector3:
	var m: Array = _baked.manifest.nodes[id].matrix
	return Vector3(float(m[12]), float(m[13]), float(m[14]))


## The child group created at this position (positions of these never change).
func _at(id: int, p: Vector3) -> int:
	for c: int in _groups(id):
		if _pos(c).distance_to(p) < 1e-4:
			return c
	return -1


func _all_moving() -> Array[Node3D]:
	var out: Array[Node3D] = [pivot, torso, head, sheath, hilt, sword, cup, flower]
	out.append_array(eyes)
	out.append_array(skirts)
	for l in limbs:
		out.append_array([l.arm, l.leg, l.knee, l.pleats, l.sleeve])
	if pendant:
		out.append(pendant)
	return out


func _mesh_of(id: int) -> Dictionary:
	for d: Dictionary in _baked.manifest.meshes:
		if d.has("node") and int(d.node) == id:
			return d
	return {}


static func _ss(x: float, a: float, b: float) -> float:  # THREE.MathUtils.smoothstep(x, min, max)
	return smoothstep(a, b, x)


static func _arc_q(from: Vector3, to: Vector3) -> Quaternion:  # three setFromUnitVectors
	var r := from.dot(to) + 1.0
	var q: Quaternion
	if r < 1e-8:
		q = Quaternion(-from.y, from.x, 0, 0) if absf(from.x) > absf(from.z) else Quaternion(0, -from.z, from.y, 0)
	else:
		var c := from.cross(to)
		q = Quaternion(c.x, c.y, c.z, r)
	return q.normalized()


# --- character.js update() ---------------------------------------------------------

## main.js pose(q, body): the j that main.js passes to hero.update() for a walker.
static func body(q: Player, extra: Dictionary = {}) -> Dictionary:
	var j := extra.duplicate()
	j.swim = q.swim and q.y < -15.45
	j.climb = q.climb
	j.diveDepth = maxf(0.0, -15.9 - q.y)
	j.speed = Vector3(q.vx, q.vz, q.vy if q.climb else 0.0).length()
	var wall := NAN
	if q.wall >= 0:
		var a := Terrain.island(q.wall)
		wall = atan2(a.x - q.x, a.z - q.z)
	j.wallYaw = wall
	return j


func update(t: float, dt: float, state: String, j: Dictionary = {}) -> void:
	if root == null:
		return
	if not _undo.is_empty():
		ActorFix.restore(_undo)  # actor-studio: last frame's correction off again (the formula eases from its own pose)
	var given := state
	var climb := state == "climb" or bool(j.get("climb", false))
	var swim := not climb and (state == "swim" or bool(j.get("swim", false)))
	if swim or climb:
		state = "climb" if climb else "swim"
	var speed := maxf(0.0, float(j.get("speed", 0.0)))
	var moving := _ss(speed, 0.03, 3.2)
	var deep := _ss(float(j.get("diveDepth", 0.0)), 0.06, 1.05)
	if swim:
		_stroke = fmod(_stroke + dt * (2.15 + moving * 3.32), 2.0 * PI)
	if climb:
		_reach = fmod(_reach + dt * minf(8.5, speed * 4.55), 2.0 * PI)
	var wall_v: Variant = j.get("wallYaw")
	var wall: float = float(wall_v) if wall_v != null else NAN
	pivot.rotation.y = wall - root.rotation.y if climb and is_finite(wall) else 0.0
	var run := state == "run"
	var glide := state == "glide"
	var dive := state == "dive"
	var win := state == "win"
	var idle := state == "idle"
	var clock := t * 1.107 + 2.13 if companion else t
	var breath := sin(clock * 1.72 + 0.16 * sin(clock * 1.72))
	var shift := 0.73 * sin(clock * 0.79) + 0.27 * sin(clock * 1.21 + 0.8)
	var glance := pow(maxf(0.0, sin(clock * 0.91 - 0.65)), 3.0) * cos(clock * 0.48)
	var blink := absf(fmod(clock + 0.15 * sin(0.72 * clock), 4.7) - 3.4)
	var swing := sin(t * 12.0)
	var breeze := sin(t * 3.0)
	var strike := state == "slash"
	var drink := state == "drink"
	sword.visible = strike and not unarmed
	if _arc:
		_arc_node.visible = strike and not unarmed
	cup.visible = drink
	sheath.visible = not swim and not unarmed  # the hilt rides on the sheath
	hilt.visible = not strike
	var cut := clampf(1.0 - float(j.get("slash", 0.0)) / 0.38, 0.0, 1.0) if strike else 1.0
	if not strike or cut < _last_cut:
		_samples = 0
		var combo := int(j.get("combo", 1))
		_attack = 4 if float(j.get("counter", 0.0)) > 0.0 else (3 if combo == 3 else (2 if combo == 2 else 1))
	_last_cut = cut
	var counter := _attack == 4
	var heavy := _attack == 3
	var diagonal := _attack == 2
	var swing_time := _ss(cut, 0.0 if counter else (0.21 if heavy else 0.1), 0.73 if heavy else 0.62)
	var follow := _ss(cut, 0.69, 1.0)
	var phase := (swing_time * 2.0 - 1.0) * (1.0 - 0.26 * follow)
	var sweep := sin(cut * PI)
	var dodge_time := 1.0 - clampf(float(j.get("dodge", 0.0)) / (0.79 if float(j.get("bright", 0.0)) != 0.0 else 0.42), 0.0, 1.0)
	var evade := pow(sin(PI * dodge_time), 0.74) if state == "dodge" else 0.0
	pivot.position.x = -0.32 * evade
	pivot.position.z = -0.21 * evade + (((0.23 if heavy else 0.13) * sweep) if strike else 0.0)
	pivot.rotation.z = 0.38 * evade
	sheath.rotation.x = 0.095 * swing if run else (0.28 + 0.08 * breeze if glide else 0.025 * breeze)
	flower.visible = glide
	flower.rotation.z = 0.045 * breeze
	pivot.position.y = 0.83 + (0.0 if idle else (0.056 * absf(swing) if run else 0.004 * breeze))
	torso.position = Vector3(0.016 * shift if idle else 0.0, 0.009 * breath if idle else 0.0, 0)
	torso.rotation.x = -0.022 * breath + 0.012 * shift if idle else 0.0
	var lean := 0.0
	if swim:
		lean = 0.34 + 0.73 * moving + deep * (0.87 - 0.47 * moving)
	elif dive:
		lean = 1.28
	elif glide:
		lean = 0.145
	elif run:
		lean = 0.12
	var follow_lean := dive or glide or swim
	var blend := 1.0 - exp(-17.0 * dt) if follow_lean else 1.0
	pivot.rotation.x = lerpf(pivot.rotation.x, lean, blend)
	if glide:
		var tilt := pivot.rotation.x - lean
		var radius := 2.14 - pivot.position.y
		flower.rotation.x = tilt
		flower.position = Vector3(0, pivot.position.y + radius * cos(tilt), radius * sin(tilt))
	head.rotation.z = 0.026 * shift - 0.045 * glance if idle else 0.0
	var lift := 0.43 - 0.2 * deep if swim else 0.26
	head.rotation.x = lerpf(head.rotation.x, -lean * lift, blend) if follow_lean else -0.03 + 0.025 * breeze
	head.rotation.y = 0.0 if run or dive or glide else 0.085 * sin(t * 1.52)
	if idle:
		head.rotation.x = -0.032 + 0.027 * sin(clock * 1.19) + 0.048 * glance + 0.014 * breath
		head.rotation.y = 0.055 * sin(clock * 0.83) + 0.17 * glance
	for eye in eyes:
		eye.scale.y = 1.0 - 0.96 * maxf(0.0, 1.0 - blink * 11.0)
	torso.rotation.y = 0.12 * swing if run else 0.025 * breeze
	torso.rotation.z = 0.07 * sin(t * 2.0) if glide else (0.04 * cos(t * 12.0) if run else 0.0)
	if idle:
		torso.rotation.y = 0.038 * sin(clock * 0.81 - 0.32) + 0.026 * glance
		torso.rotation.z = -0.035 * shift
		sheath.rotation.x = 0.018 * sin(clock * 1.54 - 0.4)
	if swim:
		var roll := sin(_stroke) * (0.045 + 0.16 * moving)
		pivot.position.y = 0.57 + 0.345 * moving + 0.042 * cos(2.0 * _stroke) - 0.045 * deep
		torso.rotation.y = roll
		torso.rotation.z = 0.046 * cos(_stroke)
		head.rotation.y = -0.16 * sin(_stroke + 0.28)
		head.rotation.z = -0.095 * moving * sin(_stroke)
		sheath.rotation.x = 0.16 + 0.06 * breeze
	if climb:
		pivot.position.y = 0.70 + 0.049 * cos(2.0 * _reach)
		torso.position.x = 0.048 * sin(_reach)
		torso.rotation.x = 0.16 + 0.013 * breath
		torso.rotation.y = -0.093 * cos(_reach)
		torso.rotation.z = 0.073 * sin(_reach)
		head.rotation.x = -0.53 + 0.036 * cos(_reach)
		head.rotation.y = 0.12 * sin(_reach)
		sheath.rotation.x = -0.26
	var shoulder := Quaternion.IDENTITY
	# stage17 (8장, 칼을 녹인 뒤): "몸을 낮추고 향 나는 잎을 비벼 내민다" (06-empty-room 6-8). Down low, leaning in,
	# one hand held out long toward the animal; in quickly, held, eased off (journey soothe 1.3 s).
	var offer := 0.0
	if state == "calm":
		var u := 1.0 - clampf(float(j.get("soothe", 0.0)) / 1.3, 0.0, 1.0)
		offer = _ss(u, 0.0, 0.15) * (1.0 - _ss(u, 0.86, 1.0))
		pivot.position.y = 0.83 - 0.3 * offer
		pivot.rotation.x = 0.42 * offer
		torso.rotation.y = -0.18 * offer
		head.rotation.x = -0.5 * offer  # eyes up on the animal over the lean
		head.rotation.y = 0.12 * offer
		shoulder = pivot.quaternion * torso.quaternion
	if strike:
		var windup := sin(PI * clampf(cut / 0.3, 0.0, 1.0))
		var turn := 0.67 if counter else (0.42 if heavy else (0.92 if diagonal else -0.96))
		torso.rotation.y = turn * phase
		torso.rotation.z = -0.12 * sweep if heavy else (0.22 if diagonal else -0.1) * sweep
		pivot.rotation.x = 0.37 * sweep - 0.21 * windup if heavy else 0.15 * sweep
		pivot.position.y -= (0.13 if heavy else 0.055) * sweep
		head.rotation.y = -torso.rotation.y * 0.75
		head.rotation.x = -pivot.rotation.x * 0.65
		shoulder = pivot.quaternion * torso.quaternion
	for l in limbs:
		var s: float = l.s
		var arm: Node3D = l.arm
		var leg: Node3D = l.leg
		var knee: Node3D = l.knee
		var pleats: Node3D = l.pleats
		var sleeve: Node3D = l.sleeve
		arm.rotation.y = 0.0
		if run:
			knee.rotation.x = 0.85 * maxf(0.0, s * cos(t * 12.0))
		elif glide:
			knee.rotation.x = 0.47 + 0.19 * s + 0.1 * breeze
		else:
			knee.rotation.x = 0.14 if dive else 0.0
		arm.rotation.z = s * (2.62 if glide else (1.39 if dive else (2.37 + 0.15 * breeze if win else 0.183 + 0.028 * breeze)))
		arm.rotation.x = s * 0.68 * swing if run else (0.3 if dive else (-0.1 if glide else -0.08))
		if run:
			leg.rotation.x = -s * 0.68 * swing - 0.19
		elif glide:
			leg.rotation.x = -0.09 + s * 0.085 + 0.05 * breeze
		else:
			leg.rotation.x = s * 0.12 if dive else 0.0
		leg.rotation.z = s * (0.19 if dive else 0.045)
		if strike:
			if s == 1.0:
				var side := 0.81 * phase if counter else (0.14 if heavy else (0.65 * phase if diagonal else -0.78 * phase))
				var up := 0.62 * phase if counter else (0.28 - 0.85 * phase if heavy else (-0.62 * phase if diagonal else -0.16))
				var aim := Vector3(side - 0.29, up - 0.17, 0.78 - 0.25 * absf(phase)).normalized()
				aim = shoulder.inverse() * aim
				arm.quaternion = _arc_q(DOWN, aim)
				var grip := (shoulder * arm.quaternion).inverse()
				var yaw := 0.84 * phase if counter else (0.16 if heavy else (1.07 * phase if diagonal else -1.42 * phase))
				var pitch := 0.79 * phase + 0.025 if counter else (0.42 - 0.91 * phase if heavy else (-0.68 * phase if diagonal else 0.045 - 0.1 * phase))
				aim = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
				sword.quaternion = grip * _arc_q(FORWARD, aim)
			else:
				arm.rotation.x = -1.06 - 0.63 * (1.0 - swing_time) if heavy else -0.25 + 0.62 * sweep
				arm.rotation.z = 0.53 if heavy else -0.32 - 0.68 * sweep
			leg.rotation.x = (-0.23 + s * 0.31) * sweep
			leg.rotation.z += s * 0.18 * sweep
			knee.rotation.x = (0.73 if heavy else 0.36) * sweep
		if drink:
			arm.rotation.x = -1.72
			arm.rotation.z = -s * 0.46
			head.rotation.x = 0.18
		if state == "dodge":
			pivot.rotation.x = (0.61 + 0.27 * sin(PI * dodge_time)) * evade
			torso.rotation.y = 0.75 * evade * cos(PI * dodge_time)
			head.rotation.y = -0.68 * torso.rotation.y
			pivot.position.y = 0.83 - 0.23 * evade
			leg.rotation.x = -0.91 * evade
			leg.rotation.z += s * 0.39 * evade
			knee.rotation.x = 1.42 * evade
			arm.rotation.z = s * (0.18 + 0.94 * evade)
			arm.rotation.x = -0.24 * evade + s * 0.76 * evade * cos(PI * dodge_time)
			head.rotation.x = -0.55 * evade
		if state == "hurt":
			pivot.rotation.x = -0.38
		if offer > 0.0:
			if s == 1.0:
				arm.quaternion = arm.quaternion.slerp(_arc_q(DOWN, shoulder.inverse() * Vector3(-0.1, -0.2, 1.0).normalized()), offer)
			else:
				arm.rotation.x = 0.32 * offer
				arm.rotation.z = s * (0.18 + 0.2 * offer)
			leg.rotation.x = (-0.95 if s == 1.0 else -0.35) * offer
			knee.rotation.x = (1.45 if s == 1.0 else 1.0) * offer
		if state == "pick":
			pivot.rotation.x = 0.79
			arm.rotation.x = -0.5
		if idle:
			arm.rotation.x = -0.084 + 0.049 * sin(clock * 1.38 + s * 0.9) + 0.034 * s * shift
			arm.rotation.z = s * (0.19 + 0.022 * breath) + 0.028 * shift
		if swim:
			var cycle := _stroke + (PI if s < 0.0 else 0.0)
			var kick := sin(3.0 * _stroke + s * PI * 0.5)
			var scull := 0.62 + 0.12 * sin(cycle * 2.0)
			var aim := Vector3(s * (scull * (1.0 - moving) + (0.23 + 0.32 * maxf(0.0, -sin(cycle))) * moving),
				-0.38 * (1.0 - moving) + 0.92 * moving * cos(cycle),
				0.34 * (1.0 - moving) + sin(cycle) * (0.36 + 0.48 * moving)).normalized()
			arm.quaternion = _arc_q(DOWN, aim)
			leg.rotation.x = -0.21 + kick * (0.26 + 0.12 * moving)
			knee.rotation.x = 0.21 + 0.42 * maxf(0.0, -kick)
			leg.rotation.z = s * (0.13 - 0.075 * moving)
		elif climb:
			var hand := s * sin(_reach)
			var pull := maxf(0.0, s * cos(_reach))
			var aim := Vector3(s * (0.16 + 0.075 * pull), 0.44 + 0.43 * hand, 0.61 - 0.21 * pull).normalized()
			arm.quaternion = _arc_q(DOWN, aim)
			leg.rotation.x = -0.82 + 0.38 * hand
			leg.rotation.z = s * (0.21 + 0.085 * pull)
			knee.rotation.x = 0.97 - 0.58 * hand
		var flutter := 0.56 * sin(clock * 2.22 + s * 0.85) + 0.34 * sin(clock * 3.76 + s * 0.42) if idle else sin(t * 3.6 + s * 0.8)
		pleats.rotation.x = (0.08 if is_rust else 0.27) * knee.rotation.x + 0.023 * flutter
		pleats.rotation.z = s * (0.018 * flutter + (0.043 * absf(swing) if run else 0.0))
		sleeve.rotation.x = (0.045 if is_rust else 0.105) * flutter + (-0.1 * s * swing if run else 0.0)
		sleeve.rotation.z = s * (0.09 if glide else 0.03) * (flutter if idle else breeze)
		var panel := skirts[1 if s > 0.0 else 0]
		var swing_lift := 0.22 + 0.2 * s * swing if run else (0.36 if glide else (0.52 if dive else 0.02))
		panel.rotation.x = 0.05 + 0.045 * flutter + swing_lift + (0.1 if is_rust else 0.0)
		if swim:
			panel.rotation.x = 0.18 + 0.09 * sin(_stroke * 2.0 + s)
			sleeve.rotation.x = 0.14 * cos(_stroke + s)
		panel.rotation.z = s * (0.04 + 0.08 * evade + 0.045 * sweep * (1.0 if strike else 0.0))
	_fix(["slash", "slash2", "slash3", "counter"][_attack - 1] if strike else state)  # actor-studio: the owner's correction over the formula
	if strike:
		_trace_blade(t, cut, heavy, counter)
	if companion and pendant:  # companion.js update(): the jade drop on the pin
		pendant.rotation.z = -0.23 + sin(t * 4.1) * 0.07
		pendant.rotation.x = 0.35 + sin(t * 12.0) * 0.22 if given == "run" else (0.55 if given == "glide" else 0.06)


## actor-studio: the owner's corrections for this state (data/actors, ActorFix) on the formula's pose.
## Nothing saved: nothing touched. The 인물관's stage poses this same rig through update().
func _fix(key: String) -> void:
	if ActorFix.pose(actor, key).is_empty():
		return
	if _joints.is_empty():
		_joints = ActorFix.bind(actor, joint)
	_undo = ActorFix.apply(actor, key, _joints)


## A definition's node path: "pivot", "head", "limbs.1.arm", "skirts.0" (the fields above).
func joint(path: String) -> Node3D:
	var p := path.split(".")
	var v: Variant = get(p[0])
	for i in range(1, p.size()):
		if v is Array and int(p[i]) < (v as Array).size():
			v = (v as Array)[int(p[i])]
		elif v is Dictionary:
			v = (v as Dictionary).get(p[i])
		else:
			return null
	return v as Node3D if v is Node3D else null


# --- traceBlade(): the blade wake in root space --------------------------------------

func _bind_arc(first: int) -> void:
	for c: int in _kids.get(first, []):
		if str(_baked.manifest.nodes[c].type) != "Mesh":
			continue
		var d := _mesh_of(c)
		if d.is_empty() or not bool(_baked.manifest.materials[int(d.materials[0])].transparent):
			continue
		for k in _node(c).get_children():
			if k is MeshInstance3D:
				_arc = k as MeshInstance3D
				_arc_node = _node(c)
	if _arc == null:
		return
	var mesh := _arc.mesh as ArrayMesh
	_arc_mat = mesh.surface_get_material(0) as ShaderMaterial
	_arc_arrays = mesh.surface_get_arrays(0)
	_arc_pos.resize(CAPACITY * 2)
	_arc_col.resize(CAPACITY * 2)
	for i in CAPACITY - 1:
		var k := 2 * i
		_strip.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
		_godot_strip.append_array([k, k + 2, k + 1, k + 1, k + 2, k + 3])
	_tips.resize(CAPACITY)
	_inners.resize(CAPACITY)
	_times.resize(CAPACITY)


func _trace_blade(time: float, cut: float, heavy: bool, counter: bool) -> void:
	if _arc == null:
		return
	var blade := Transform3D.IDENTITY  # root.matrixWorld⁻¹ · sword.matrixWorld
	var n3: Node3D = sword
	while n3 != root:
		blade = n3.transform * blade
		n3 = n3.get_parent() as Node3D
	# history.pop() + unshift(): the newest sample goes to the front.
	for i in range(CAPACITY - 1, 0, -1):
		_tips[i] = _tips[i - 1]
		_inners[i] = _inners[i - 1]
		_times[i] = _times[i - 1]
	_tips[0] = blade * Vector3(0, 0.1, 1.4)
	_inners[0] = blade * Vector3(0, 0.02, 0.65 if heavy else 0.87)
	_times[0] = time
	_samples = mini(CAPACITY, _samples + 1)
	var duration := 0.166 if heavy else 0.118
	var n := 0
	while n < _samples:
		var age := (time - _times[n]) / duration
		if age > 1.0:
			break
		var k := 2 * n
		var fade := pow(1.0 - age, 1.4)
		_arc_pos[k] = _tips[n]
		_arc_pos[k + 1] = _tips[n].lerp(_inners[n], fade)
		_arc_col[k] = Color(1, 1, 1, fade)
		_arc_col[k + 1] = Color(0.32, 0.57, 0.61, 0.018 * fade)
		n += 1
	_arc_node.visible = n >= 2 and cut < 0.98
	var hex := 0xffac31 if counter else (0x92c7df if heavy else 0x82aebb)
	var glow := Color.hex((hex << 8) | 0xff).srgb_to_linear()
	_arc_mat.set_shader_parameter(&"emissive", Vector3(glow.r, glow.g, glow.b))
	_arc_mat.set_shader_parameter(&"opacity", _ss(cut, 0.04, 0.2) * (1.0 - _ss(cut, 0.67, 0.98)))
	# three computeVertexNormals() runs over the whole strip, drawn or not.
	var nor := PackedVector3Array()
	nor.resize(_arc_pos.size())
	for f in range(0, _strip.size(), 3):
		var va := _arc_pos[_strip[f]]
		var vb := _arc_pos[_strip[f + 1]]
		var vc := _arc_pos[_strip[f + 2]]
		var fn := (vc - vb).cross(va - vb)
		for q in 3:
			nor[_strip[f + q]] += fn
	for i in nor.size():
		nor[i] = nor[i].normalized()
	var mesh := _arc.mesh as ArrayMesh
	mesh.clear_surfaces()
	var count := maxi(0, n - 1) * 6
	if count == 0:
		return
	var arrays := _arc_arrays.duplicate()
	arrays[Mesh.ARRAY_VERTEX] = _arc_pos
	arrays[Mesh.ARRAY_NORMAL] = nor
	arrays[Mesh.ARRAY_COLOR] = _arc_col
	arrays[Mesh.ARRAY_INDEX] = _godot_strip.slice(0, count)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _arc_mat)


## Blade wake vertices as three holds them (for the golden check).
func arc_points() -> PackedVector3Array:
	return _arc_pos


# --- expression.js bindFace() --------------------------------------------------------

static func _falloff(x: float) -> float:
	return pow(maxf(0.0, 1.0 - x * x), 2.0)


## features = [skin, brow, brow, lips]: the head's own surfaces bindFace() gets.
func _bind_face(hd: int, who: String) -> void:
	_profile = PROFILES.get(who, PROFILES["문길"])
	var eye: float = _profile[0]
	var lip: float = _profile[1]
	var width: float = _profile[2]
	for c: int in _kids.get(hd, []):
		var d := _mesh_of(c)
		if d.is_empty():
			continue
		var count := 0
		for a: Dictionary in _baked.manifest.geometries[int(d.geometry)].attributes:
			if a.name == "position":
				count = int(a.count)
		if count != 101 * 89 and count != 41 * 4 and count != 67 * 21:
			continue
		var mi: MeshInstance3D = null
		for k in _node(c).get_children():
			if k is MeshInstance3D:
				mi = k as MeshInstance3D
		var mesh := mi.mesh as ArrayMesh
		var arrays := mesh.surface_get_arrays(0)
		var rest: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var rows := PackedFloat32Array()
		for i in rest.size():
			var p := rest[i]
			var a := absf(p.x)
			var dy := p.y - eye
			if p.z < 0.055 or p.z > 0.245 or a > 0.15 or dy > 0.102 or p.y < lip - 0.091:
				continue
			var mask := minf(minf((p.z - 0.055) * 26.0, (0.15 - a) * 30.0), minf((0.245 - p.z) * 35.0, 1.0))
			var brow := mask * _falloff((dy - 0.043) / 0.046) * minf(1.0, a * 80.0)
			var lid := mask * _falloff(dy / 0.034) * minf(1.0, a * 53.0)
			var u := a / width
			var v := p.y - lip
			var corner := mask * _falloff(v / 0.045) * (u * u * (3.0 - 2.0 * u) if u < 1.0 else _falloff((u - 1.0) / 1.1))
			var jaw := mask * _falloff(u / 1.85) * _falloff((v + 0.024) / 0.066)
			var seam := mask * _falloff(u / 1.1) * _falloff(v / 0.03) * tanh(v / 0.004)
			if brow == 0.0 and lid == 0.0 and corner == 0.0 and jaw == 0.0 and seam == 0.0:
				continue
			rows.append_array([i, brow, brow * (1.6 - 26.0 * a), lid * dy, corner, lid, jaw, seam])
		var fmt := mesh.surface_get_format(0)
		var custom := (((1 << (Mesh.ARRAY_FORMAT_CUSTOM_BITS * 4)) - 1) << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		_faces.append({"mesh": mesh, "arrays": arrays, "flags": fmt & custom, "rest": rest, "rows": rows,
			"material": mesh.surface_get_material(0), "node": c})


## express(mood, mouth, dt): mood null/"" relaxes to rest and stops.
func express(mood: String, mouth: float, dt: float) -> void:
	if root == null:
		return
	var on := mood != "" and root.visible
	if not root.visible:
		mouth = 0.0
	if not on and not _active:
		return
	_active = on
	var target: Array = ActorFix.mood(actor if not ActorFix.def(actor).is_empty() else "mungil", mood if on else "rest", REST)  # actor-studio: data/actors moods (지우 shares expression.js's table)
	var strength: float = _profile[3]
	var blend := 1.0 - exp(-dt * 13.0) if on else 1.0
	for i in _pose.size():
		_pose[i] += (float(target[i]) * strength - _pose[i]) * blend
	var lift := _pose[0]
	var slope := _pose[1]
	var aperture := _pose[2]
	var smile := _pose[3]
	var gaze := _pose[4]
	var drop := _pose[5]
	for e in eyes:
		e.scale.y *= 1.0 + aperture
		e.position.y = gaze
	# ponytail: rebuilds the face surfaces (~10.5k vertices) every frame while a
	# mood is active; switch to RenderingServer.mesh_surface_update_vertex_region if talks get slow.
	for f in _faces:
		var pos: PackedVector3Array = (f.rest as PackedVector3Array).duplicate()
		var rows: PackedFloat32Array = f.rows
		for r in range(0, rows.size(), 8):
			var i := int(rows[r])
			var shift := rows[r + 1] * lift + rows[r + 2] * slope + rows[r + 3] * aperture + rows[r + 4] * smile \
				+ rows[r + 5] * gaze - rows[r + 6] * (drop + 0.009 * mouth) + rows[r + 7] * 0.006 * mouth
			pos[i].y += shift  # frame = identity, so up = +Y
		var arrays: Array = f.arrays
		arrays[Mesh.ARRAY_VERTEX] = pos
		var mesh: ArrayMesh = f.mesh
		mesh.clear_surfaces()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, int(f.flags))
		mesh.surface_set_material(0, f.material as Material)


## Face vertices by rig node id (for the golden check).
func face_points() -> Dictionary:
	var out := {}
	for f in _faces:
		out[int(f.node)] = (f.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	return out
