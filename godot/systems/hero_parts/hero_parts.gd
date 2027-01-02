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
const Cheek := preload("res://systems/hero_parts/hero_cheek_data.gd")  # blender/hero_cheek.py
const CHEEK := 1.0  # tune.gd hero.cheek default (아래 볼살): 0 = the character.js face, 1 = full low side cheeks (2 = double)
const CHEEKBONE := 0.0  # tune.gd hero.cheekbone default (광대 폭): 0 = as before the cheeks, 1 = the apple pad under the eyes
const NAPE_Y := -0.07  # head space: below it the back hair hangs (blender/hero_parts.py NAPE_Y)
const SWAY_PIVOT := Vector3(0, 0.15, -0.08)
const Outfit := preload("res://systems/hero_parts/hero_outfit.gd")  # blender/hero_tripo.glb (blender/tripo/)
const LOOK := 0.0  # tune.gd hero.look default (연이 수준 마감, the owner picks before it is 1): 0 = today's eyes, crown and skin colour, 1 = hero_look.gd (1차), 2 = + hero_look2.gd (2차)
const Tpl := preload("res://systems/hero_parts/hero_tpl.gd")  # hero.look 3: the template 문길 (bundles/hero-template)
const OUTFIT := 0.0  # tune.gd hero.outfit default: 0 = today's clothes and hair, 1 = the Tripo clothes, hair and tail

var rig: HeroRig
var hair: MeshInstance3D
var open_hand: MeshInstance3D
var _hands: Array[Dictionary] = []   # per rig.limbs entry: pose name -> MeshInstance3D
var _pose: Array[String] = []
var _skin: Dictionary  # rig._faces entry of the face skin (101 x 89 grid)
var _skin_rest: PackedVector3Array
var _skin_normal: PackedVector3Array
var cheek := 0.0
var cheekbone := 0.0
var backhair := 1.0   # tune.gd hero.backhair: hanging length x (1 = covers the neck)
var _hair_rest := {}  # MeshInstance3D -> [surface arrays]
var _sway := 0.0
var outfit: RefCounted  # hero_outfit.gd
var look: HeroLook
var tpl: RefCounted  # hero_tpl.gd
var dye: HeroDye  # night-ui: character.js setOutfit (the title's robe swatches)


func _init(hero_rig: HeroRig, baked: BakedScene) -> void:
	rig = hero_rig
	dye = HeroDye.new(rig)  # before any parts: it sorts the baked cloth layers as the bake made them
	cheekbone = CHEEKBONE
	set_cheek(CHEEK)
	var parts := _load(GLB)
	if parts.is_empty():
		return
	var mat := _material()
	outfit = Outfit.new(rig, mat, _load)
	set_outfit(OUTFIT)
	for mi: MeshInstance3D in parts.values():
		mi.material_override = mat
		mi.layers = 1 | BakedScene.SHADOW_LAYER
		mi.set_instance_shader_parameter(&"receiveShadow", true)
	_swap_hair(parts.get("hair_back") as MeshInstance3D, parts.get("hair_base") as MeshInstance3D)
	for key: String in ["hair_back", "hair_base"]:
		var mi := parts.get(key) as MeshInstance3D
		if mi:
			var surfs: Array = []
			for i in mi.mesh.get_surface_count():
				surfs.append(mi.mesh.surface_get_arrays(i))
			_hair_rest[mi] = surfs
	for l in rig.limbs:
		_swap_hand(l, parts)
	for r: Dictionary in baked.manifest.get("rigs", []):
		if str(r.name) == "palm":
			_swap_palm(baked.rig_nodes[int(r.root)], parts.get("hand_open") as MeshInstance3D)
	look = HeroLook.new(rig, self, mat, _load)  # last: it lifts the colour of the back hair added above
	look.set_dressed(OUTFIT >= 0.5)
	look.set_on(LOOK)
	tpl = Tpl.new(rig, self, mat, _load)
	tpl.call(&"set_cheek", cheek)
	tpl.call(&"set_dressed", 1.0 if outfit and outfit.get("on") else 0.0)
	set_look(LOOK)


## Pick each hand's pose from what HeroRig is doing (call after rig.update()).
func update(state: String) -> void:
	if look:
		look.update()
	if tpl:
		tpl.call(&"update")
	if hair:  # the back hair breathes a little and trails when running; it only ever swings back, off the neck
		var clock := Time.get_ticks_msec() / 1000.0
		var want := 0.012 + 0.012 * sin(clock * 1.3) + (0.07 if state == "run" or state == "glide" else 0.0)
		_sway = lerpf(_sway, want, 0.08)
		hair.transform = Transform3D(Basis(Vector3.RIGHT, _sway), SWAY_PIVOT - Basis(Vector3.RIGHT, _sway) * SWAY_PIVOT)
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


## Low side cheeks (tune.gd hero.cheek, 아래 볼살) and the apple pad under the eyes
## (hero.cheekbone, 광대 폭): the face skin's rest shape and normals move by k x each
## Blender key. Expressions keep working (they start from rig._faces rest).
func set_cheek(k: float) -> void:
	if tpl:
		tpl.call(&"set_cheek", k)
	if k != cheek:
		cheek = k
		_apply_cheeks()


func set_cheekbone(k: float) -> void:
	if k != cheekbone:
		cheekbone = k
		_apply_cheeks()


func _apply_cheeks() -> void:
	if _skin.is_empty():
		for f: Dictionary in rig._faces:
			if (f.rest as PackedVector3Array).size() == 101 * 89:
				_skin = f
		if _skin.is_empty():
			return
		var m0: ArrayMesh = _skin.mesh  # the baked mesh is shared: a later rig (a new game) reads it back already pushed, so keep the pre-cheek face on it
		if not m0.has_meta("cheek_rest"):
			m0.set_meta("cheek_rest", (_skin.rest as PackedVector3Array).duplicate())
			m0.set_meta("cheek_normal", ((_skin.arrays as Array)[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate())
		_skin_rest = (m0.get_meta("cheek_rest") as PackedVector3Array).duplicate()
		_skin_normal = (m0.get_meta("cheek_normal") as PackedVector3Array).duplicate()
		for n in Cheek.IDX.size():  # another face (not the character.js grid): leave it alone
			var i: int = Cheek.IDX[n]
			if _skin_rest[i].distance_to(Vector3(Cheek.BASE[n * 3], Cheek.BASE[n * 3 + 1], Cheek.BASE[n * 3 + 2])) > 1e-3:
				push_warning("HeroParts: face skin differs from hero_cheek_data, cheek off")
				_skin = {}
				_skin_rest = PackedVector3Array()
				return
	if _skin_rest.is_empty():
		return
	var lo := maxf(cheek, 0.0)
	var hi := maxf(cheekbone, 0.0)
	var pos := _skin_rest.duplicate()
	var nrm := _skin_normal.duplicate()
	for n in Cheek.IDX.size():
		var i: int = Cheek.IDX[n]
		var m := n * 6
		pos[i] += lo * Vector3(Cheek.MOVE[m], Cheek.MOVE[m + 1], Cheek.MOVE[m + 2]) \
			+ hi * Vector3(Cheek.BONE[m], Cheek.BONE[m + 1], Cheek.BONE[m + 2])
		nrm[i] = (nrm[i] + lo * Vector3(Cheek.MOVE[m + 3], Cheek.MOVE[m + 4], Cheek.MOVE[m + 5])
			+ hi * Vector3(Cheek.BONE[m + 3], Cheek.BONE[m + 4], Cheek.BONE[m + 5])).normalized()
	if look:  # hero_look2.gd: the 2차 jaw (no change below level 2)
		var shaped: Array = look.look2.call(&"shape_face", pos, nrm) if look.look2 else [pos, nrm]
		pos = shaped[0]
		nrm = shaped[1]
	_skin.rest = pos
	var arrays: Array = _skin.arrays
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nrm
	var mesh: ArrayMesh = _skin.mesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, int(_skin.flags))
	mesh.surface_set_material(0, _skin.material as Material)
	_rehull(rig._node(int(_skin.node)), mesh)


## 연이-level finish on/off (tune.gd hero.look, >= 0.5 = on); 3 = the template 문길 (hero_tpl.gd, on today's base).
func set_look(k: float) -> void:
	var t := k >= 2.5
	if tpl and not t:
		tpl.call(&"set_on", 0.0)
	if look:
		look.set_on(0.0 if t else k)
	if tpl and t:
		tpl.call(&"set_on", 1.0)


## night-ui: 문길 wears dye `id` (character.js setOutfit: ink, rust, moss, snow, plum, ash, river, ember).
## The one place every outfit change goes through (title swatches, a loaded save). Today's base
## (hero.look 0) is recoloured by HeroDye; hero.look 3 by hero_tpl.gd's set_dye (both, so a look switch keeps the robe).
func dress(id: String) -> void:
	dye.apply(id)
	if tpl:
		tpl.call(&"set_dye", id)


## New outfit on/off (tune.gd hero.outfit, >= 0.5 = on).
func set_outfit(k: float) -> void:
	if outfit:
		outfit.call(&"set_on", k)
	if look:
		look.set_dressed(k >= 0.5)
	if tpl:
		tpl.call(&"set_dressed", k)


## Back hair length (tune.gd hero.backhair): the part below the nape line stretches by k
## (1 = down over the neck onto the collar, about 0.4 = the old length).
func set_backhair(k: float) -> void:
	k = maxf(k, 0.2)
	backhair = k
	for mi: MeshInstance3D in _hair_rest:
		var mesh := mi.mesh as ArrayMesh
		var mats: Array[Material] = []
		for i in mesh.get_surface_count():
			mats.append(mesh.surface_get_material(i))
		mesh.clear_surfaces()
		var surfs: Array = _hair_rest[mi]
		for i in surfs.size():
			var arrays: Array = (surfs[i] as Array).duplicate()
			var pos := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
			var nrm := (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
			for j in pos.size():
				if pos[j].y < NAPE_Y:
					pos[j].y = NAPE_Y + (pos[j].y - NAPE_Y) * k
					nrm[j] = Vector3(nrm[j].x, nrm[j].y / k, nrm[j].z).normalized()
			arrays[Mesh.ARRAY_VERTEX] = pos
			arrays[Mesh.ARRAY_NORMAL] = nrm
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(i, mats[i])
		_rehull(mi, mesh)


## render/toon's outline shell is a copy made from the old shape: remake it.
func _rehull(node: Node, mesh: ArrayMesh) -> void:
	for h in node.find_children("*", "MeshInstance3D", true, false):
		if h.name == &"toon hull":
			(h as MeshInstance3D).mesh = Toon._hull_mesh(mesh)


# --- parts ---------------------------------------------------------------------

func _load(path: String) -> Dictionary:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(path, st) != OK:
		push_error("HeroParts: cannot read " + path)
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
