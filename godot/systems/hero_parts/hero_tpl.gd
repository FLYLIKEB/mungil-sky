# New (hero-template, 2027-01-02): 문길 made with the character template (bundles/hero-template), for comparison
class_name HeroTpl
extends RefCounted
## tune.gd hero.look = 3. The template's parts hang on today's joints, so every motion stays as it is:
##   head, hair, eye_left, eye_right -> rig.head   body -> rig.torso   arm_left / arm_right -> the arm groups
##   lower (hakama) -> rig.pivot
## Each part is placed so that it sits where the template put it while the rig is in its baked rest pose.
## Today's tail (MungilTail), swords, sandals, cup, glide flower and hero_parts' posed hands stay; every other
## rig mesh is switched off by render layers (not `visible`: the rig, petting and hero_look own that).
## Blink: the eye parts fold to their centre line with rig.eyes' scale. Cheeks: head's cheek_up / cheek_down keys.
## Not carried over: expressions and the talking mouth (the rig's face grid), back-hair sway and length, hero.outfit.

const GLB := "res://systems/hero_parts/blender/hero_tpl.glb"
const REST_CHEEK := 1.0  # tune.gd hero.cheek value the template face was made at
const CUFF := 0.8        # the cuff ends this far along shoulder -> hand ball
const FOOT_UP := 0.24     # m above the ground (root space): a sandal higher than this would show outside the hakama
const SIT_FOLD := 0.55   # how far the hakama shortens when both thighs are level
const HEAD_K := 1.08     # the template head (with its hair and eyes) grows this much about the chin: today's short, baby head-to-body ratio
const FACE_TOON := 0.5   # how much of the toon step the face skin takes (toon.face gives 0.15 to everyone else)

var rig: HeroRig
var on := false
var _parts: Dictionary = {}      # name -> MeshInstance3D
var _eyes: Array = []            # [MeshInstance3D, rest Transform3D, centre (part space)]
var _hidden: Dictionary = {}     # GeometryInstance3D -> its layers before
var _keep: Array[Node] = []      # subtrees that stay
var _tick := 0
var _cheek := REST_CHEEK
var _lower_rest := Transform3D.IDENTITY
var _feet: Array[Node3D] = []  # the rig's sandals (kept): hidden while a foot kicks up out of the one-piece hakama


func _init(hero_rig: HeroRig, parts: RefCounted, mat: Material, load_glb: Callable) -> void:
	rig = hero_rig
	var got: Dictionary = load_glb.call(GLB)
	if got.is_empty():
		return
	var axes: Dictionary = {}  # export_game's <glb>.arms.json: each sleeve's shoulder joint and wrist (root space)
	var fa := FileAccess.open(GLB.get_basename() + ".arms.json", FileAccess.READ)
	if fa:
		var js: Variant = JSON.parse_string(fa.get_as_text())
		if js is Dictionary:
			axes = js
	var own := _material(mat)
	var hang := {"head": rig.head, "hair": rig.head, "eye_left": rig.head, "eye_right": rig.head, "body": rig.torso, "lower": rig.pivot}
	for l: Dictionary in rig.limbs:
		hang["arm_left" if float(l.s) > 0.0 else "arm_right"] = l.arm
	var root_inv := rig.root.global_transform.affine_inverse()
	var grow := Transform3D.IDENTITY  # HEAD_K about the chin (root space), on head, hair and eyes
	if got.has("head"):
		var box := (got.head as MeshInstance3D).get_aabb()
		var chin := Vector3(0.0, box.position.y, box.get_center().z)
		grow = Transform3D(Basis.from_scale(Vector3.ONE * HEAD_K), chin - chin * HEAD_K)
	for key: String in got:
		var mi := got[key] as MeshInstance3D
		var at: Node3D = hang.get(key)
		if at == null:
			mi.free()
			continue
		mi.material_override = own
		mi.layers = 1 | BakedScene.SHADOW_LAYER
		mi.set_instance_shader_parameter(&"receiveShadow", not (key == "head" or key.begins_with("eye_")))  # no hair shadow over the face and whites
		mi.visible = false
		at.add_child(mi)
		var rest := root_inv * at.global_transform
		mi.transform = rest.affine_inverse()  # rest pose: the part lands at its root-space place
		if at == rig.head:
			mi.transform = mi.transform * grow
		if key.begins_with("arm_") and axes.has(key):
			mi.transform = rest.affine_inverse() * _on_arm(rest, axes[key])
		_parts[key] = mi
		if key == "lower":
			_lower_rest = mi.transform
		if key.begins_with("eye_"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_eyes.append([mi, mi.transform, mi.get_aabb().get_center()])
	# What stays: tail, swords, cup, flower, the blade arc, hero_parts' hands, and the sandals under each knee.
	for n: Node in [rig.sword, rig.sheath, rig.hilt, rig.cup, rig.flower, rig.get("_arc_node"), rig.pendant]:
		if n:
			_keep.append(n)
	var tail := rig.root.find_child("문길 꼬리", true, false)
	if tail:
		_keep.append(tail)
	for h: Dictionary in parts.get("_hands"):
		for k: String in h:
			_keep.append(h[k] as Node)
	if parts.get("open_hand"):
		_keep.append(parts.get("open_hand") as Node)
	for l: Dictionary in rig.limbs:
		for c: Node in (l.knee as Node3D).get_children():
			var n3 := c as Node3D
			if n3 == null:
				continue
			var low := true
			for mi: Node in n3.find_children("*", "MeshInstance3D", true, false) + ([n3] if n3 is MeshInstance3D else []):
				var g := root_inv * (mi as MeshInstance3D).global_transform
				if (g * (mi as MeshInstance3D).get_aabb().get_center()).y > 0.15:
					low = false  # the shin under the hakama
			if low:
				_keep.append(n3)
				_feet.append(n3)
	for p: MeshInstance3D in _parts.values():
		_keep.append(p)


## The sleeve's shoulder-to-wrist line laid on the rig arm's axis (hand ball at (0, -0.476, 0) in arm space), stretched
## along that line so the cuff ends at CUFF of the way to the ball: hero_parts' hands then show below it.
func _on_arm(rest: Transform3D, ax: Dictionary) -> Transform3D:
	var st := Vector3(ax.S[0], ax.S[1], ax.S[2])
	var wt := Vector3(ax.W[0], ax.W[1], ax.W[2])
	var o := rest.origin
	var hand := rest * Vector3(0.0, -0.476, 0.0)
	var dr := (hand - o).normalized()
	var dt := (wt - st).normalized()
	var f := CUFF * (hand - o).length() / (wt - st).length()
	var stretch := Basis(Vector3.RIGHT + dt * dt.x * (f - 1.0), Vector3.UP + dt * dt.y * (f - 1.0), Vector3.BACK + dt * dt.z * (f - 1.0))
	var b := Basis(Quaternion(dt, dr)) * stretch
	return Transform3D(b, o - b * st)


## The HeroParts material through Toon's living patch (it is made before Toon.install, so it misses it), and the
## face skin taking half the toon step: two clean tones (the face normals are rounded in the glb, see mungil_parts.py).
static func _material(mat: Material) -> Material:
	var sm := mat as ShaderMaterial
	if sm == null or sm.shader == null:
		return mat
	var code := Toon.patch_code(sm.shader.code, true)
	code = code.replace("toon_k( TOON_K, material.diffuseColor )", "(TOON_K * mix(1.0, %.3f, toon_skin(material.diffuseColor)))" % FACE_TOON)
	code = code.replace("toon_k( TOON_K, diffuseColor.rgb )", "(TOON_K * mix(1.0, %.3f, toon_skin(diffuseColor.rgb)))" % FACE_TOON)
	var out := sm.duplicate() as ShaderMaterial
	var sh := Shader.new()
	sh.code = code
	out.shader = sh
	return out


## k >= 0.5: the template 문길 (HeroParts.set_look passes hero.look >= 2.5).
func set_on(k: float) -> void:
	var want := k >= 0.5 and not _parts.is_empty()
	if want == on:
		return
	on = want
	for p: MeshInstance3D in _parts.values():
		p.visible = on
	if on:
		_hide()
	else:
		for f: Node3D in _feet:
			for g: Node in [f as Node] + f.find_children("*", "GeometryInstance3D", true, false):
				if g is GeometryInstance3D:
					(g as GeometryInstance3D).transparency = 0.0
					if g.name == &"toon hull":
						(g as GeometryInstance3D).visible = true
		for g: GeometryInstance3D in _hidden:
			if is_instance_valid(g):
				g.layers = _hidden[g]
		_hidden.clear()


## tune.gd hero.cheek (아래 볼살): 1 = the template face as made.
func set_cheek(k: float) -> void:
	_cheek = k
	var head := _parts.get("head") as MeshInstance3D
	if head == null or head.mesh == null:
		return
	var up := head.find_blend_shape_by_name(&"cheek_up")
	var dn := head.find_blend_shape_by_name(&"cheek_down")
	if up >= 0:
		head.set_blend_shape_value(up, clampf(k - REST_CHEEK, 0.0, 1.0))
	if dn >= 0:
		head.set_blend_shape_value(dn, clampf(REST_CHEEK - k, 0.0, 1.0))


## Every frame (HeroParts.update).
func update() -> void:
	if not on:
		return
	var k := (rig.eyes[0] as Node3D).scale.y if not rig.eyes.is_empty() else 1.0
	for e: Array in _eyes:
		var c: Vector3 = e[2]
		var sy := maxf(k, 0.04)
		var fold := Transform3D(Basis.from_scale(Vector3(1.0, sy, 1.0)), Vector3(0.0, c.y * (1.0 - sy), 0.0))  # scale y about the eye's centre line
		(e[0] as MeshInstance3D).transform = (e[1] as Transform3D) * fold
	var lower := _parts.get("lower") as MeshInstance3D
	if lower:  # seated (thighs level: the 평상, kneeling): the one-piece hakama folds up over the lap, not down through the floor
		var lift := 0.0
		for l: Dictionary in rig.limbs:
			lift += clampf(-(l.leg as Node3D).rotation.x / 1.45, 0.0, 1.0) * 0.5
		var fold := lift * lift * (3.0 - 2.0 * lift)
		lower.transform = Transform3D(Basis.from_scale(Vector3(1.0 + 0.12 * fold, 1.0 - SIT_FOLD * fold, 1.0 + 0.5 * fold)), Vector3(0.0, 0.0, 0.12 * fold)) * _lower_rest
	var inv := rig.root.global_transform.affine_inverse()
	for f: Node3D in _feet:
		var up := (inv * f.global_position).y > FOOT_UP
		for g: Node in [f as Node] + f.find_children("*", "GeometryInstance3D", true, false):
			var gi := g as GeometryInstance3D
			if gi and gi.name == &"toon hull":
				gi.visible = not up  # the outline shell ignores transparency
			elif gi:
				gi.transparency = 1.0 if up else 0.0  # transparency, not layers/visible: the rig and _hide own those
	_tick -= 1
	if _tick <= 0:  # hulls and Tripo parts can appear after the switch (Toon.install, hero.outfit)
		_tick = 30
		_hide()


func _hide() -> void:
	for n: Node in rig.root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if _hidden.has(g) or _kept(g):
			continue
		_hidden[g] = g.layers
		g.layers = 0


func _kept(n: Node) -> bool:
	for k: Node in _keep:
		if k == n or k.is_ancestor_of(n):
			return true
	return false
