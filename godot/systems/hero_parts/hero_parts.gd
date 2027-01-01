# 문길's back hair and hands, remade in Blender, on the original character.js model
class_name HeroParts
extends RefCounted
## Swaps two parts of the baked 문길 and keeps everything else (face, front
## locks, body, rig, motion names):
## - back hair: the nine evenly grooved nape locks -> hair_back, and the back-of-head oval ->
##   hair_base, whose lower edge narrows to the middle of the nape (systems/hero_parts/blender)
## - hands: the ball + thumb ovals -> a hand with palm, thumb and four fingers in three
##   poses (relaxed, half closed for the cup, fist on the sword grip); petting.gd's
##   offered palm gets the open hand.
## Build with HeroParts.new(rig, baked); call update(state) after rig.update() each frame.
## The new meshes sit under the old part's node, so whatever hides or shows that node
## (HeroRig, petting.gd) hides or shows them too.

const GLB := "res://systems/hero_parts/blender/hero_parts.glb"

var rig: HeroRig
var hair: MeshInstance3D
var open_hand: MeshInstance3D
var _hands: Array[Dictionary] = []   # per rig.limbs entry: pose name -> MeshInstance3D
var _pose: Array[String] = []


func _init(hero_rig: HeroRig, baked: BakedScene) -> void:
	rig = hero_rig
	var parts := _load()
	if parts.is_empty():
		return
	var mat := _material()
	for mi: MeshInstance3D in parts.values():
		mi.material_override = mat
		mi.layers = 1 | BakedScene.SHADOW_LAYER
		mi.set_instance_shader_parameter(&"receiveShadow", true)
	_swap_hair(parts.get("hair_back") as MeshInstance3D, parts.get("hair_base") as MeshInstance3D)
	for l in rig.limbs:
		_swap_hand(l, parts)
	for r: Dictionary in baked.manifest.get("rigs", []):
		if str(r.name) == "palm":
			_swap_palm(baked.rig_nodes[int(r.root)], parts.get("hand_open") as MeshInstance3D)


## Pick each hand's pose from what HeroRig is doing (call after rig.update()).
func update(state: String) -> void:
	for i in _hands.size():
		var s: float = rig.limbs[i].s
		var pose := "relax"
		if state == "drink" or state == "pick":
			pose = "cup"
		elif state == "climb":
			pose = "grip"
		elif state == "slash" or rig.sword.visible:
			pose = "grip" if s > 0.0 else "cup"  # the sword is in the s = +1 hand
		if pose != _pose[i]:
			for k: String in _hands[i]:
				(_hands[i][k] as MeshInstance3D).visible = k == pose
			_pose[i] = pose


# --- parts ---------------------------------------------------------------------

func _load() -> Dictionary:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(GLB, st) != OK:
		push_error("HeroParts: cannot read " + GLB)
		return {}
	var scene := doc.generate_scene(st)
	var out := {}
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var key := str(mi.name)
		mi.get_parent().remove_child(mi)
		mi.transform = Transform3D()
		out[key] = mi
	scene.free()
	return out


## The tail's three Lambert with vertex colours, drawn from both sides.
func _material() -> ShaderMaterial:
	var tail := rig.root.find_child("문길 꼬리", true, false)
	var src: ShaderMaterial
	var cands: Array[Node] = [tail]
	cands.append_array(tail.find_children("*", "MeshInstance3D", true, false))
	for n in cands:
		if n is MeshInstance3D:
			src = (n as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
			if src:
				break
	var mat := src.duplicate() as ShaderMaterial
	var sh := Shader.new()
	sh.code = src.shader.code.replace("cull_back", "cull_disabled")
	mat.shader = sh
	return mat


## Hide the nape locks (vertex-coloured locks whose middle is behind z = -0.11 in
## head space) and add the new back hair to the head.
func _swap_hair(new_hair: MeshInstance3D, base: MeshInstance3D) -> void:
	if new_hair == null:
		return
	if base:  # the back-of-head oval (0, 0.066, -0.06) -> same shell with a pointed nape line
		for c in rig.head.get_children():
			var n := c as Node3D
			if n and n.position.distance_to(Vector3(0, 0.066, -0.06)) < 1e-3:
				for mi in n.find_children("*", "MeshInstance3D", true, false):
					(mi as MeshInstance3D).visible = false
		rig.head.add_child(base)
	for mi in rig.head.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if _under_eye(m) or not (m.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR):
			continue
		var c := _to_head(m) * m.get_aabb().get_center()
		# The nape locks, and the thin side-back lock that lay on them (it floats without them).
		if c.z < -0.11 or (c.z < -0.02 and c.y > 0.1 and absf(c.x) > 0.1):
			m.visible = false
	hair = new_hair
	rig.head.add_child(hair)


func _under_eye(n: Node) -> bool:
	for e in rig.eyes:
		if e.is_ancestor_of(n):
			return true
	return false


func _to_head(n: Node3D) -> Transform3D:
	var x := Transform3D()
	while n != rig.head:
		x = n.transform * x
		n = n.get_parent() as Node3D
	return x


## The hand ball (0, -0.476, 0) and thumb (-s 0.04, -0.472, 0.039) in the arm group:
## hide their meshes, hang the three new hands under the ball's node.
func _swap_hand(l: Dictionary, parts: Dictionary) -> void:
	var arm: Node3D = l.arm
	var s: float = l.s
	var side := "N" if s < 0.0 else "P"
	var ball: Node3D
	for c in arm.get_children():
		var n := c as Node3D
		if n == null:
			continue
		if n.position.distance_to(Vector3(0, -0.476, 0)) < 1e-3:
			ball = n
		elif n.position.distance_to(Vector3(-s * 0.04, -0.472, 0.039)) < 1e-3:
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).visible = false
	if ball == null:
		return
	for mi in ball.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visible = false
	var poses := {}
	for pose: String in ["relax", "cup", "grip"]:
		var h := parts.get("hand_%s_%s" % [pose, side]) as MeshInstance3D
		if h == null:
			continue
		h.transform = ball.transform.affine_inverse()  # authored in arm space
		h.visible = pose == "relax"
		ball.add_child(h)
		poses[pose] = h
	_hands.append(poses)
	_pose.append("relax")


## petting.gd's offered palm: hide the pads, add the open hand (pads stay for its fingers' motion).
func _swap_palm(palm: Node3D, hand: MeshInstance3D) -> void:
	if hand == null:
		return
	for mi in palm.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visible = false
	open_hand = hand
	palm.add_child(open_hand)
