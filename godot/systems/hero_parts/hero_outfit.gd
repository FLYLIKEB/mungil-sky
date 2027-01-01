# 문길's new outfit and hair (tune.gd hero.outfit): the Tripo model's clothes, hair and tail
extends RefCounted
## blender/hero_tripo.glb comes from the Tripo GLB (reference/concept/hero/tripo-out) through
## blender/tripo/ (run.sh): cut into parts, reduced, fitted slice by slice onto today's 문길 and
## given plain palette colours. Face, hands, body, rig and motions stay 문길's own.
## Each part is stored in the space of the rig node it rides on (torso, arm, leg, knee,
## sheath, hilt, head) and hung under the layer it replaces, so the rig moves it and the
## wardrobe switching still hides it with that layer. The tail follows MungilTail: each
## Tripo tail vertex keeps (u along the tail, across, up, along) and is rebuilt on the
## tail's current centre line just before drawing. Made by HeroParts; set_on(k >= 0.5).

const GLB := "res://systems/hero_parts/blender/hero_tripo.glb"
const FRONT_Z := 0.1  # head space: locks whose middle is in front of this are today's fringe

var on := false
var _new: Array[MeshInstance3D] = []
var _old: Array[MeshInstance3D] = []
var missing: Array[String] = []  # parts whose target node was not found (printed by the shots)
var _rig: HeroRig
var tripo_hakama := false  # true: the Tripo hakama too (splits per leg when running); false: today's hakama
var _hak_old: Array[MeshInstance3D] = []
var _hak_new: Array[MeshInstance3D] = []
var _tucked: Array[Node3D] = []  # today's ink skirts, kept narrower under the hakama
var _tucked_scale: Array[Vector3] = []
var _liner: Node3D              # today's robe oval, kept under the top
var _liner_scale := Vector3.ONE
var _tail: MeshInstance3D      # MungilTail's tube (hidden while on)
var _fur: MeshInstance3D       # the Tripo tail
var _fur_arrays: Array = []
var _fur_key := PackedFloat32Array()  # per vertex: u, across, up, along (x tail length)


func _init(rig: HeroRig, mat: Material, parts_loader: Callable) -> void:
	_rig = rig
	var parts: Dictionary = parts_loader.call(GLB)
	if parts.is_empty():
		return
	# The parts carry their own darker inner shell, so they cull back faces (the tail keeps mat).
	var solid := mat
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		solid = mat.duplicate()
		var sh := Shader.new()
		sh.code = (mat as ShaderMaterial).shader.code.replace("cull_disabled", "cull_back")
		(solid as ShaderMaterial).shader = sh
	for key: String in parts:
		var mi: MeshInstance3D = parts[key]
		mi.material_override = mat if key == "tail" else solid
		mi.layers = 1 | BakedScene.SHADOW_LAYER
		mi.set_instance_shader_parameter(&"receiveShadow", true)
	var torso := rig.torso
	# Torso: the ink coat layer (holds the oval at (0, 0.27, -0.015)) and the obi.
	for c in torso.get_children():
		var layer := c as Node3D
		if layer == null or layer == rig.head:
			continue
		if _holds(layer, Vector3(0, 0.27, -0.015)):  # ink is made before rust (same oval)
			# Today's robe body (the oval) and obi stay on underneath as a lining, a little
			# smaller: the scan-made shells have small openings (cut seams, the neck under the
			# collar) that would show skin. The lapels and wraps of the robe go.
			if parts.has("top") and (parts.top as Node).get_parent() == null:
				for k in layer.get_children():
					var piece := k as Node3D
					if piece and piece.position.distance_to(Vector3(0, 0.27, -0.015)) < 1e-3:
						_liner = piece
						_liner_scale = piece.scale
					else:
						_hide(k)
				_add(layer, parts.get("top"), "top", torso)
		elif _is_obi(layer):
			_add(layer, parts.get("obi"), "obi", torso)
	for panel: Node3D in rig.skirts:  # [ember, ink, rust]: the ink skirts stay, narrower, between the legs
		if panel.get_child_count() > 1:
			var skirt := panel.get_child(1) as Node3D
			_tucked.append(skirt)
			_tucked_scale.append(skirt.scale)
	for l: Dictionary in rig.limbs:
		var k := "N" if float(l.s) < 0.0 else "P"
		var sleeve: Node3D = l.sleeve
		var pleats: Node3D = l.pleats
		var knee: Node3D = l.knee
		if sleeve.get_child_count() > 0:  # [ink, rust, river, ember]
			_replace(sleeve.get_child(0), parts.get("sleeve_" + k), "sleeve_" + k, l.arm)
		if pleats.get_child_count() > 0:
			var n_old := _old.size()
			var n_new := _new.size()
			_replace(pleats.get_child(0), parts.get("hakama_" + k), "hakama_" + k, l.leg)
			_hak_old.append_array(_old.slice(n_old))  # switched by tripo_hakama instead
			_hak_new.append_array(_new.slice(n_new))
			_old.resize(n_old)
			_new.resize(n_new)
			if k == "N":
				_add(pleats.get_child(0), parts.get("obi_ends"), "obi_ends", l.leg)
		for c in knee.get_children():  # waraji, socks and laces (the shin wrap stays)
			var n := c as Node3D
			var mi := _mesh(n)
			if mi and (n.transform * mi.get_aabb().get_center()).y < -0.25:
				_old.append(mi)
		_add(knee, parts.get("zori_" + k), "zori_" + k, knee)
	# Sword: the scabbard (and the short sword) under sheath, the grip under hilt.
	for mi in rig.sheath.find_children("*", "MeshInstance3D", true, false):
		if not rig.hilt.is_ancestor_of(mi):
			_old.append(mi as MeshInstance3D)
	_add(rig.sheath, parts.get("sheath"), "sheath", rig.sheath)
	_replace(rig.hilt, parts.get("hilt"), "hilt", rig.hilt)
	_hide_hair()
	_add(rig.head, parts.get("hair"), "hair", rig.head)
	var tail_node := rig.root.find_child("문길 꼬리", true, false)
	if tail_node and tail_node.get_child(0) is MeshInstance3D and parts.has("tail"):
		_tail = tail_node.get_child(0) as MeshInstance3D
		_setup_tail(parts.get("tail") as MeshInstance3D, tail_node as Node3D)
	else:
		missing.append("tail")
	set_on(0.0)


func set_on(k: float) -> void:
	on = k >= 0.5
	for mi in _old:
		if is_instance_valid(mi):
			mi.visible = not on
	for mi in _new:
		mi.visible = on
	var hak := on and tripo_hakama
	for mi in _hak_old:
		if is_instance_valid(mi):
			mi.visible = not hak
	for mi in _hak_new:
		mi.visible = hak
	for i in _tucked.size():
		_tucked[i].scale = _tucked_scale[i] * (Vector3(0.8, 0.97, 0.78) if hak else Vector3.ONE)
	if _liner:
		_liner.scale = _liner_scale * (Vector3(0.93, 1.0, 0.9) if on else Vector3.ONE)
	if _fur:
		_tail.visible = not on
		_fur.visible = on
		var hooked := RenderingServer.frame_pre_draw.is_connected(_grow_tail)
		if on and not hooked:
			RenderingServer.frame_pre_draw.connect(_grow_tail)
		elif not on and hooked:
			RenderingServer.frame_pre_draw.disconnect(_grow_tail)
		if on:
			_grow_tail()


## Today's hair behind the fringe: the vertex-coloured head meshes that are not the face, the
## mouth, the eyes or the fringe (side locks, HeroParts' hair_back and hair_base), and the crown cap.
func _hide_hair() -> void:
	for n in _rig.head.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or _under_eye(m):
			continue
		var box := m.get_aabb()
		var c := _to(m, _rig.head) * box.get_center()
		var coloured := bool(m.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR)
		var face := c.length() < 0.03 and box.size.x > 0.3
		var cap := c.distance_to(Vector3(0, 0.179, -0.014)) < 0.02 and box.size.x > 0.3
		var fringe := c.z > FRONT_Z  # today's fringe and parting stay (owner: 앞머리는 이전거 그대로)
		if cap or (coloured and not face and not fringe and c.y > -0.05):
			_old.append(m)


func _under_eye(n: Node) -> bool:
	for e in _rig.eyes:
		if e.is_ancestor_of(n):
			return true
	return false


# --- tail ----------------------------------------------------------------------

func _setup_tail(part: MeshInstance3D, tail_node: Node3D) -> void:
	var src := part.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = src[Mesh.ARRAY_TEX_UV2]
	for i in uv.size():  # glTF stores v flipped (1 - v)
		_fur_key.append_array([uv[i].x, 1.0 - uv[i].y, uv2[i].x, 1.0 - uv2[i].y])
	_fur_arrays.resize(Mesh.ARRAY_MAX)
	_fur_arrays[Mesh.ARRAY_COLOR] = src[Mesh.ARRAY_COLOR]
	_fur_arrays[Mesh.ARRAY_INDEX] = src[Mesh.ARRAY_INDEX]
	_fur = MeshInstance3D.new()
	_fur.name = "tripo tail"
	_fur.mesh = ArrayMesh.new()
	_fur.material_override = part.material_override
	_fur.layers = part.layers
	_fur.transform = _tail.transform
	_fur.visible = false
	tail_node.add_child(_fur)
	part.free()


## The Tripo tail on the tail's current centre line (MungilTail: RINGS + 1 rings of SIDES
## vertices; its frame: across = (-tangent.z, 0, tangent.x), up = across x tangent).
func _grow_tail() -> void:
	if not is_instance_valid(_tail) or _tail.mesh.get_surface_count() == 0:
		return
	var src: PackedVector3Array = _tail.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var sides := MungilTail.SIDES
	var rings := src.size() / sides
	if rings < 3:
		return
	var cen := PackedVector3Array()
	var length := 0.0
	for i in rings:
		var c := Vector3.ZERO
		for k in sides:
			c += src[i * sides + k]
		cen.append(c / sides)
		if i > 0:
			length += cen[i].distance_to(cen[i - 1])
	var tan := PackedVector3Array()
	for i in rings:
		tan.append((cen[mini(i + 1, rings - 1)] - cen[maxi(i - 1, 0)]).normalized())
	var n := _fur_key.size() / 4
	var pos := PackedVector3Array()
	pos.resize(n)
	for v in n:
		var f := clampf(_fur_key[v * 4], 0.0, 1.0) * (rings - 1)
		var j := mini(int(f), rings - 2)
		var c := cen[j].lerp(cen[j + 1], f - j)
		var tangent := tan[j].lerp(tan[j + 1], f - j).normalized()
		var across := Vector3(-tangent.z, 0.0, tangent.x).normalized()
		var up := across.cross(tangent)
		pos[v] = c + (across * _fur_key[v * 4 + 1] + up * _fur_key[v * 4 + 2] + tangent * _fur_key[v * 4 + 3]) * length
	_fur_arrays[Mesh.ARRAY_VERTEX] = pos
	_fur_arrays[Mesh.ARRAY_NORMAL] = null
	var mesh := _fur.mesh as ArrayMesh
	mesh.clear_surfaces()
	var st := SurfaceTool.new()
	st.create_from_arrays(_fur_arrays)
	st.generate_normals()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())


# --- helpers -------------------------------------------------------------------

## Hide the layer and hang the part under it; the part is authored in `space`'s frame.
func _replace(layer: Node, part: Variant, key: String, space: Node3D) -> void:
	_hide(layer)
	_add(layer, part, key, space)


func _hide(layer: Node) -> void:
	for mi in layer.find_children("*", "MeshInstance3D", true, false):
		_old.append(mi as MeshInstance3D)


func _add(parent: Node, part: Variant, key: String, space: Node3D) -> void:
	var mi := part as MeshInstance3D
	if mi == null or parent == null:
		missing.append(key)
		return
	parent.add_child(mi)
	mi.transform = _to(parent as Node3D, _rig.root).affine_inverse() * _to(space, _rig.root)
	_new.append(mi)


## n's transform in `up`'s space, from the local transforms (no scene tree needed).
func _to(n: Node3D, up: Node3D) -> Transform3D:
	var x := Transform3D()
	while n != null and n != up:
		x = n.transform * x
		n = n.get_parent() as Node3D
	return x


func _mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n as MeshInstance3D
	for k in n.get_children():
		if k is MeshInstance3D:
			return k as MeshInstance3D
	return null


func _holds(layer: Node3D, at: Vector3) -> bool:
	for c in layer.get_children():
		if c is Node3D and (c as Node3D).position.distance_to(at) < 1e-3:
			return true
	return false


func _is_obi(n: Node3D) -> bool:
	var mi := _mesh(n)
	if mi == null or n.get_child_count() != 1:
		return false
	var box := mi.get_aabb()
	return absf(box.size.x - 0.534) < 0.03 and absf(box.get_center().y - 0.086) < 0.03
