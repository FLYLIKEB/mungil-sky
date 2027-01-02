# New (hero-template, 2027-01-02): 문길 made with the character template (bundles/hero-template)
class_name HeroTpl
extends RefCounted
## tune.gd hero.look = 3. The template's parts hang on today's joints, so every motion stays as it is:
##   head, hair, eye_left, eye_right -> rig.head   body -> rig.torso   arm_left / arm_right -> the arm groups
##   lower (hakama) -> skinned on rig.pivot and both legs' pleats (walks, sits and kneels like today's hakama)
## Each part is placed so that it sits where the template put it while the rig is in its baked rest pose.
## Today's tail (MungilTail), swords, lower legs (shin, sandal), cup, glide flower and hero_parts' posed hands stay;
## every other rig mesh is switched off by render layers (not `visible`: the rig, petting and hero_look own that).
## Follows today's hooks: blink and gaze (rig.eyes), expressions (rig._pose -> head blend shapes, the same vertex
## field as HeroRig._bind_face), back-hair sway (hero_parts' hair swing), dyes (the rig's coat / pants / inner
## colours, as gallery_shots' wardrobe sets them), hero.outfit (the Tripo clothes over the template's head),
## hero.cheek (head's cheek_up / cheek_down keys).
## Not carried over: the talking mouth (HeroRig keeps no mouth value), hero.backhair length.

const GLB := "res://systems/hero_parts/blender/hero_tpl.glb"
const REST_CHEEK := 1.0  # tune.gd hero.cheek value the template face was made at
const CUFF := 0.8        # the cuff ends this far along shoulder -> hand ball
const HIP_BLEND := Vector2(0.02, -0.16)  # pivot-space y: above the first the hakama is on the hips, below the second on a leg
const FOLLOW := 0.8      # standing, the hakama turns this much of the thigh's swing: at full turn the flared front lay flat and caught the sun
const SIT_FLAT := 0.4    # seated (thighs level) the hakama's depth round each thigh: it lies on the lap and stays above the planks
const MID_BLEND := 0.12  # |x| under this: the hakama's middle is shared by both legs
const HEM := 0.84        # below the hips the hakama keeps this much of its length: the sandals show under the hem, as today
const INSIDE := 0.4      # the hakama's inside (seen when a leg swings up): this much of its colour, lit as its own side
const PLEAT_FLAT := 0.7  # the hakama's outside normals this far toward a round skirt's: each narrow pleat ridge caught the sun as a bright streak
const HAKAMA_RIM := 0.15  # the hakama's share of the people rim light: a panel swung forward is one broad grazing surface and went silver
const HEAD_K := 1.08     # the template head (with its hair and eyes) grows this much about the chin: today's short, baby head-to-body ratio
const FACE_TOON := 0.5   # how much of the toon step the face skin takes (toon.face gives 0.15 to everyone else)
const LIP := -0.119      # template lip line below the eye line (m), and the mouth's half width: HeroRig PROFILES for this face
const LIP_W := 0.03
const SHUT := 0.09        # a shut eye keeps this much of its height: a line in ink you can see, not a hair
const SMILE_ARC := 0.35   # joy's shut eye: an arc bowed up this much of the eye's height (^ ^)
const FRONT := 0.2       # head-space z of the face front in HeroRig._bind_face's mask
# Expression channels: rig._pose index -> blend shape unit (shape = field x unit, weight = pose / unit).
const MOOD_UNITS := [0.02, 0.02, 1.0, 0.02, 0.01, 0.01]
# Template cloth palette (linear, tpl/mungil.json clothes) -> dye slot: 0 coat, 1 pants, 2 inner. Base colour of each slot first.
const CLOTH := [[Color(0.025, 0.037, 0.068), 0], [Color(0.016, 0.023, 0.042), 0], [Color(0.042, 0.058, 0.093), 2],
	[Color(0.013, 0.019, 0.037), 1], [Color(0.010, 0.014, 0.030), 1]]
# character.js dyes (tools/gallery_shots.gd DYES): coat, pants, inner (sRGB). "ink" keeps the template's own navy.
const DYES := {
	"ink": [0x172839, 0x101d30, 0x263749], "rust": [0xb4452c, 0x333037, 0xe4d7bd], "moss": [0x516438, 0x2b342a, 0xe1d6b6],
	"snow": [0xe7e4d6, 0xbabdb8, 0xd5d6cb], "plum": [0x78364f, 0x342735, 0xe4d2c7], "ash": [0x37383a, 0x202124, 0x494948],
	"river": [0x203752, 0x162537, 0xe0ddcc], "ember": [0x9d3b29, 0x211f21, 0xdcd3b9],
}

var rig: HeroRig
var on := false
var dressed := false             # hero.outfit on: the Tripo clothes instead of the template's
var dye := "ink"
var _owner: RefCounted           # hero_parts.gd (its back-hair swing, its outfit)
var _parts: Dictionary = {}      # name -> MeshInstance3D
var _eyes: Array = []            # [MeshInstance3D, rest Transform3D, centre (part space)]
var _hidden: Dictionary = {}     # GeometryInstance3D -> its layers before
var _keep: Array[Node] = []      # subtrees that stay
var _dress_keep: Array[Node] = []  # what stays while dressed (the outfit's clothes, today's hakama)
var _tick := 0
var _cheek := REST_CHEEK
var _skels: Array = []           # [Skeleton3D, Callable giving bone poses]
var _hulls: Array[MeshInstance3D] = []  # skinned outline shells (material set once Toon has made it)
var _colours: Dictionary = {}    # MeshInstance3D -> its template vertex colours (per surface)
var _shut: StandardMaterial3D  # a folded-shut eye: a line in the face's ink (the flattened white read as a white line)
var _grow := Transform3D.IDENTITY  # HEAD_K about the chin (root space), on head, hair and eyes
var _moods: PackedInt32Array     # head blend shape per rig._pose channel


func _init(hero_rig: HeroRig, parts: RefCounted, mat: Material, load_glb: Callable) -> void:
	rig = hero_rig
	_owner = parts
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
	if got.has("head"):
		var box := (got.head as MeshInstance3D).get_aabb()
		var chin := Vector3(0.0, box.position.y, box.get_center().z)
		_grow = Transform3D(Basis.from_scale(Vector3.ONE * HEAD_K), chin - chin * HEAD_K)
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
			mi.transform = mi.transform * _grow
		if key.begins_with("arm_") and axes.has(key):
			mi.transform = rest.affine_inverse() * _on_arm(rest, axes[key])
		_parts[key] = mi
		if key.begins_with("eye_"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_eyes.append([mi, mi.transform, mi.get_aabb().get_center()])
	for key: String in ["body", "arm_left", "arm_right", "lower"]:
		var mi := _parts.get(key) as MeshInstance3D
		if mi:
			var cols: Array = []
			for si in mi.mesh.get_surface_count():
				cols.append(mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_COLOR])
			_colours[mi] = cols
	if _parts.has("lower"):
		_skin_lower(_parts.lower as MeshInstance3D, own)
	if _parts.has("hair"):
		_skin_hair(_parts.hair as MeshInstance3D)
	if _parts.has("head"):
		_add_moods(_parts.head as MeshInstance3D)
	# What stays: tail, swords, cup, flower, the blade arc, hero_parts' hands, and the lower legs.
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
	for l: Dictionary in rig.limbs:  # the whole lower leg (shin and sandal show under the hem, as today)
		for c: Node in (l.knee as Node3D).get_children():
			if c is Node3D:
				_keep.append(c)
	for p: MeshInstance3D in _parts.values():
		_keep.append(p)
	var outfit: RefCounted = parts.get("outfit")
	if outfit:  # hero.outfit: its new pieces (not its hair: the template's head stays whole), today's robe lining, hakama and tucked skirts
		for m: MeshInstance3D in outfit.get("_new"):
			if m.get_parent() != rig.head:
				_dress_keep.append(m)
		for n: Variant in [outfit.get("_liner"), outfit.get("_fur")]:
			if n is Node:
				_dress_keep.append(n as Node)
		for l: Dictionary in rig.limbs:
			_dress_keep.append(l.pleats as Node)
		for panel: Node3D in rig.skirts:
			_dress_keep.append(panel)


# --- skinning --------------------------------------------------------------------

## A part skinned on a small skeleton under `at`: bone 0 is `at` itself, the others start at `rests` (at space) and
## are posed every frame by `poses` (-> Array of Transform3D, one per extra bone). `weigh(p)` gives
## [[bone, bone, bone, bone], [w, w, w, w]] for an at-space point; `shape(p)` may move it first.
## Its outline shell is skinned the same way (Toon's copy would stand still).
func _skin(mi: MeshInstance3D, at: Node3D, rests: Array, poses: Callable, weigh: Callable, shape: Callable) -> void:
	var to_at := mi.transform
	var nb := to_at.basis.inverse().transposed()
	var skel := Skeleton3D.new()
	skel.name = "%s bones" % mi.name
	at.add_child(skel)
	var skin := Skin.new()
	skel.add_bone("root")
	skin.add_bind(0, Transform3D.IDENTITY)
	for i in rests.size():
		skel.add_bone("b%d" % (i + 1))
		skel.set_bone_rest(i + 1, rests[i])
		skel.set_bone_pose(i + 1, rests[i])
		skin.add_bind(i + 1, (rests[i] as Transform3D).affine_inverse())
	var out := ArrayMesh.new()
	for si in mi.mesh.get_surface_count():
		var a := mi.mesh.surface_get_arrays(si)
		var pos := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
		var nrm := (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for j in pos.size():
			pos[j] = shape.call(to_at * pos[j])
			if j < nrm.size():
				nrm[j] = (nb * nrm[j]).normalized()
			var bw: Array = weigh.call(pos[j])
			bones.append_array(bw[0])
			weights.append_array(bw[1])
		a[Mesh.ARRAY_VERTEX] = pos
		a[Mesh.ARRAY_NORMAL] = nrm
		a[Mesh.ARRAY_TANGENT] = null
		a[Mesh.ARRAY_BONES] = bones
		a[Mesh.ARRAY_WEIGHTS] = weights
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mi.get_parent().remove_child(mi)
	mi.mesh = out
	mi.transform = Transform3D.IDENTITY
	mi.skin = skin
	mi.extra_cull_margin = 0.6
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	_skels.append([skel, poses])
	var hull_mesh := Toon._hull_mesh(out)  # same vertex order: give it the same bones
	if hull_mesh == null:
		return
	var hm := ArrayMesh.new()
	for si in hull_mesh.get_surface_count():
		var h := hull_mesh.surface_get_arrays(si)
		var src := out.surface_get_arrays(si)
		h[Mesh.ARRAY_BONES] = src[Mesh.ARRAY_BONES]
		h[Mesh.ARRAY_WEIGHTS] = src[Mesh.ARRAY_WEIGHTS]
		hm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, h)
	var hull := MeshInstance3D.new()
	hull.name = "toon hull"  # Toon._add_hull skips a mesh that has one
	hull.mesh = hm
	hull.skin = skin
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hull.layers = 1
	hull.extra_cull_margin = 0.6
	mi.add_child(hull)
	hull.skeleton = NodePath("../..")
	var mark := Node3D.new()  # Toon._add_hull skips a mesh with a "toon hull" child: else it shells our shell in the rest pose (black strips, a block under the planks)
	mark.name = "toon hull"
	hull.add_child(mark)
	_hulls.append(hull)
	Toon._hulls.append(hull)  # the common line width switches it with the others


## The one-piece hakama: hips above HIP_BLEND, each side on its leg's pleats below (pleats carry today's sit and
## kneel folds: level along the thigh, shortened to the knee), the middle shared; a little shorter (HEM).
func _skin_lower(mi: MeshInstance3D, own: Material) -> void:
	mi.material_override = _inside(own)
	var src := mi.mesh as ArrayMesh
	var zc := src.get_aabb().get_center().z
	var flat := ArrayMesh.new()
	for si in src.get_surface_count():
		var a := src.surface_get_arrays(si)
		var ps: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for j in ns.size():
			var r := Vector3(ps[j].x, 0.0, ps[j].z - zc)
			if r.length() > 1e-4 and ns[j].dot(r) > 0.0:
				ns[j] = ns[j].lerp(r.normalized(), PLEAT_FLAT).normalized()
		a[Mesh.ARRAY_NORMAL] = ns
		a[Mesh.ARRAY_TANGENT] = null
		flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		flat.surface_set_material(si, src.surface_get_material(si))
	mi.mesh = flat
	var inv := rig.pivot.global_transform.affine_inverse()
	var rests: Array = []
	for l: Dictionary in rig.limbs:
		rests.append(inv * (l.pleats as Node3D).global_transform)
	rests.append((rests[0] as Transform3D).interpolate_with(rests[1], 0.5))
	var plus := 2 if float(rig.limbs[1].s) > 0.0 else 1  # bone of the +x leg
	var poses := func() -> Array:
		var now := rig.pivot.global_transform.affine_inverse()
		var out: Array = []
		var seated := true
		for l: Dictionary in rig.limbs:
			out.append(now * (l.pleats as Node3D).global_transform)
			seated = seated and (l.leg as Node3D).rotation.x < -1.0
		for i in out.size():
			if seated:
				out[i] = (out[i] as Transform3D) * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, SIT_FLAT)), Vector3.ZERO)
			else:
				out[i] = (rests[i] as Transform3D).interpolate_with(out[i], FOLLOW)
		out.append((out[0] as Transform3D).interpolate_with(out[1], 0.5))  # blended as one turn: no twisted strip when the knees spread (the 평상)
		return out
	var weigh := func(p: Vector3) -> Array:
		var leg := clampf((p.y - HIP_BLEND.x) / (HIP_BLEND.y - HIP_BLEND.x), 0.0, 1.0)
		leg = leg * leg * (3.0 - 2.0 * leg)
		var r := clampf((p.x + MID_BLEND) / (2.0 * MID_BLEND), 0.0, 1.0)  # 0 on the -x side, 1 on the +x side
		var mid := 1.0 - absf(2.0 * r - 1.0)
		mid = mid * mid * (3.0 - 2.0 * mid)
		var side := leg * (1.0 - mid)
		return [[0, plus, 3 - plus, 3], [1.0 - leg, side * (1.0 if r > 0.5 else 0.0), side * (0.0 if r > 0.5 else 1.0), leg * mid]]
	var shape := func(p: Vector3) -> Vector3:
		return Vector3(p.x, p.y * HEM, p.z) if p.y < 0.0 else p
	_skin(mi, rig.pivot, rests, poses, weigh, shape)


## The back locks swing with hero_parts' back hair (its transform in head space: a small turn about SWAY_PIVOT).
func _skin_hair(mi: MeshInstance3D) -> void:
	var poses := func() -> Array:
		var h: MeshInstance3D = _owner.get("hair")
		return [h.transform if h else Transform3D.IDENTITY]
	var weigh := func(p: Vector3) -> Array:
		var back := clampf((-p.z - 0.02) / 0.08, 0.0, 1.0)   # behind the ears
		var low := clampf((0.06 - p.y) / 0.12, 0.0, 1.0)     # from the crown's back down to the nape
		var w := back * low
		w = w * w * (3.0 - 2.0 * w)
		return [[0, 1, 0, 0], [1.0 - w, w, 0.0, 0.0]]
	_skin(mi, rig.head, [Transform3D.IDENTITY], poses, weigh, func(p: Vector3) -> Vector3: return p)


# --- expressions -----------------------------------------------------------------

## HeroRig._bind_face's vertex field on the template face (its eye line, LIP, LIP_W), one blend shape per rig._pose
## channel: HeroRig.express blends _pose, update() copies it into the weights (GPU, no mesh rebuild).
func _add_moods(head: MeshInstance3D) -> void:
	var src := head.mesh as ArrayMesh
	if src == null or src.get_surface_count() != 1:
		return
	var to_head := head.transform * _grow.affine_inverse()  # the face as made (LIP, FRONT are its sizes)
	var from_head := to_head.basis.inverse()
	var eye := 0.0
	for e: Array in _eyes:
		eye += ((e[1] as Transform3D) * _grow.affine_inverse() * (e[2] as Vector3)).y / float(_eyes.size())
	var base := src.surface_get_arrays(0)
	var pos: PackedVector3Array = base[Mesh.ARRAY_VERTEX]
	var front := -1.0
	for v in pos:
		var p := to_head * v
		if absf(p.x) < 0.02 and absf(p.y - eye) < 0.02:
			front = maxf(front, p.z)
	var dz := front - FRONT if front > 0.0 else 0.0
	var lip := LIP  # the lips from their own vertex colours (red, little green), else PROFILES' values
	var lip_w := LIP_W
	var lip_x := 0.0
	var cols: Variant = base[Mesh.ARRAY_COLOR]
	if cols is PackedColorArray and (cols as PackedColorArray).size() == pos.size():
		var red: Array[Vector3] = []
		for i in pos.size():
			var c: Color = cols[i]
			if c.r > 0.15 and c.g < 0.16 and c.b < 0.16 and (to_head * pos[i]).z - dz > 0.1:
				red.append(to_head * pos[i])
		if red.size() > 20:
			var mid := Vector3.ZERO
			for q in red:
				mid += q
			mid /= red.size()
			var near: Array[Vector3] = []  # only what sits on the mouth (not a red spot elsewhere on the face)
			for q in red:
				if absf(q.y - mid.y) < 0.02 and absf(q.x - mid.x) < 0.05:
					near.append(q)
			if near.size() > 20:
				var lo := 1.0
				var hi := -1.0
				var sy := 0.0
				for q in near:
					lo = minf(lo, q.x)
					hi = maxf(hi, q.x)
					sy += q.y
				lip = sy / near.size() - eye
				lip_x = (lo + hi) * 0.5
				lip_w = (hi - lo) * 0.5
	var fields: Array = []  # per channel: mesh-space offsets (plain Arrays: a PackedVector3Array taken out of an Array is a copy)
	for c in MOOD_UNITS.size():
		var d: Array = []
		d.resize(pos.size())
		d.fill(Vector3.ZERO)
		fields.append(d)
	for i in pos.size():
		var p := to_head * pos[i]
		var a := absf(p.x - lip_x)
		var dy := p.y - eye
		var z := p.z - dz
		if z < 0.055 or z > 0.245 or a > 0.15 or dy > 0.102 or dy < lip - 0.091:
			continue
		var mask := minf(minf((z - 0.055) * 26.0, (0.15 - a) * 30.0), minf((0.245 - z) * 35.0, 1.0))
		var brow := mask * _falloff((dy - 0.043) / 0.046) * minf(1.0, a * 80.0)
		var lid := mask * _falloff(dy / 0.034) * minf(1.0, a * 53.0)
		var u := a / lip_w
		var v := dy - lip
		var corner := mask * _falloff(v / 0.045) * (u * u * (3.0 - 2.0 * u) if u < 1.0 else _falloff((u - 1.0) / 1.1))
		var jaw := mask * _falloff(u / 1.85) * _falloff((v + 0.024) / 0.066)
		var rows := [brow, brow * (1.6 - 26.0 * a), lid * dy, corner, lid, -jaw]
		for c in rows.size():
			(fields[c] as Array)[i] = from_head * Vector3(0.0, float(rows[c]) * float(MOOD_UNITS[c]), 0.0)
	var old: Array = src.surface_get_blend_shape_arrays(0)
	var names: Array[StringName] = []
	for k in src.get_blend_shape_count():
		names.append(src.get_blend_shape_name(k))
	var shapes: Array = old.duplicate()
	for c in fields.size():
		var sh: Array = []
		sh.resize(Mesh.ARRAY_MAX)
		var moved := pos.duplicate()
		for i in moved.size():
			moved[i] += (fields[c] as Array)[i]
		sh[Mesh.ARRAY_VERTEX] = moved
		sh[Mesh.ARRAY_NORMAL] = base[Mesh.ARRAY_NORMAL]
		if not old.is_empty() and (old[0] as Array)[Mesh.ARRAY_TANGENT] != null:
			sh[Mesh.ARRAY_TANGENT] = base[Mesh.ARRAY_TANGENT]
		shapes.append(sh)
		names.append(StringName("mood%d" % c))
	var out := ArrayMesh.new()
	out.blend_shape_mode = src.blend_shape_mode
	for n: StringName in names:
		out.add_blend_shape(n)
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base, shapes)
	head.mesh = out
	_moods.clear()
	for c in fields.size():
		_moods.append(head.find_blend_shape_by_name(StringName("mood%d" % c)))


static func _falloff(x: float) -> float:
	return pow(maxf(0.0, 1.0 - x * x), 2.0)


# --- placement and materials -------------------------------------------------------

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
	return _with_code(sm, code)


## The hakama's material: its inside faces turn their normal in and take INSIDE of the colour (the living shader
## lights both sides with the outside normal), and it takes HAKAMA_RIM of the rim light.
static func _inside(mat: Material) -> Material:
	var sm := mat as ShaderMaterial
	if sm == null or sm.shader == null:
		return mat
	var code := sm.shader.code.replace(" vec3 normal = normalize( vNormal );",
		" vec3 normal = normalize( vNormal ) * (t3_front ? 1.0 : -1.0);\n diffuseColor.rgb *= t3_front ? 1.0 : %.3f;" % INSIDE)
	code = code.replace("#define TOON_RIM_K (1.0)", "#define TOON_RIM_K (%.3f)" % HAKAMA_RIM)
	return mat if code == sm.shader.code else _with_code(sm, code)


static func _with_code(sm: ShaderMaterial, code: String) -> ShaderMaterial:
	var out := sm.duplicate() as ShaderMaterial
	var sh := Shader.new()
	sh.code = code
	out.shader = sh
	return out


# --- switches ----------------------------------------------------------------------

## k >= 0.5: the template 문길 (HeroParts.set_look passes hero.look >= 2.5).
func set_on(k: float) -> void:
	var want := k >= 0.5 and not _parts.is_empty()
	if want == on:
		return
	on = want
	_show()
	if on:
		_recolour()
		_hide()
	else:
		_unhide()
		for e: Array in _eyes:
			if e.size() > 4:
				(e[4] as MeshInstance3D).visible = false


## hero.outfit (>= 0.5): the Tripo clothes with today's hakama under the template's head, hands and tail.
func set_dressed(k: float) -> void:
	var want := k >= 0.5 and not _dress_keep.is_empty()
	if want == dressed:
		return
	dressed = want
	_show()
	if on:
		_unhide()
		_hide()


func _show() -> void:
	for key: String in _parts:
		var clothes := key == "body" or key == "lower" or key.begins_with("arm_")
		(_parts[key] as MeshInstance3D).visible = on and not (dressed and clothes)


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


# --- every frame ---------------------------------------------------------------------

## Every frame (HeroParts.update).
func update() -> void:
	if not on:
		return
	var k := (rig.eyes[0] as Node3D).scale.y if not rig.eyes.is_empty() else 1.0  # blink and the mood's aperture
	var gaze := float(rig._pose[4]) if rig._pose.size() > 4 else 0.0
	var happy := rig._pose.size() > 3 and float(rig._pose[3]) > 0.006  # joy's corner lift (calm is 0.004)
	var cam := rig.head.get_viewport().get_camera_3d() if happy and rig.head.is_inside_tree() else null
	if cam:  # the arc is drawn over everything: only while the face is toward the camera (else the far eye shows through the head)
		var fwd := (rig.head.global_basis * Vector3(0.0, 0.0, 1.0)).normalized()
		happy = fwd.dot((cam.global_position - rig.head.global_position).normalized()) > 0.6
	for e: Array in _eyes:
		var c: Vector3 = e[2]
		var sy := maxf(k, SHUT)
		var fold := Transform3D(Basis.from_scale(Vector3(1.0, sy, 1.0)), Vector3(0.0, c.y * (1.0 - sy), 0.0))  # scale y about the eye's centre line
		(e[0] as MeshInstance3D).transform = Transform3D.IDENTITY.translated(Vector3(0.0, gaze, 0.0)) * (e[1] as Transform3D) * fold
		if _shut == null:
			_shut = StandardMaterial3D.new()
			_shut.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_shut.albedo_color = Color("2a1c1e")
			_shut.cull_mode = BaseMaterial3D.CULL_DISABLED
		var own: Material = e[3] if e.size() > 3 else null
		if e.size() < 4:
			e.append((e[0] as MeshInstance3D).material_override)
			own = e[3]
		var smiling := happy and k < 0.75
		(e[0] as MeshInstance3D).material_override = _shut if sy < 0.15 else own
		(e[0] as MeshInstance3D).visible = not smiling
		if e.size() < 5:
			e.append(_arc(e[0] as MeshInstance3D))
		(e[4] as MeshInstance3D).visible = smiling
		(e[4] as MeshInstance3D).transform = Transform3D.IDENTITY.translated(Vector3(0.0, gaze, 0.0)) * (e[1] as Transform3D)
	var head := _parts.get("head") as MeshInstance3D
	for c in _moods.size():
		if _moods[c] >= 0 and c < rig._pose.size():
			head.set_blend_shape_value(_moods[c], float(rig._pose[c]) / float(MOOD_UNITS[c]))
	for h: MeshInstance3D in _hulls:
		if h.material_override == null and Toon._hull_mat:
			h.material_override = Toon._hull_mat  # the common outline material (Toon.install makes it after us)
	for s: Array in _skels:
		var poses: Array = (s[1] as Callable).call()
		for i in poses.size():
			(s[0] as Skeleton3D).set_bone_pose(i + 1, poses[i])
	_tick -= 1
	if _tick <= 0:  # hulls and Tripo parts can appear after the switch (Toon.install, hero.outfit)
		_tick = 30
		_hide()


## Joy's smiling eye for `eye`: an ink arc bowed upward across the eye's width, in the eye's own space, beside it.
func _arc(eye: MeshInstance3D) -> MeshInstance3D:
	var box := eye.get_aabb()
	var c := box.get_center()
	var w := box.size.x * 0.46
	var h := box.size.y * SMILE_ARC
	var th := box.size.y * 0.16
	var z := box.end.z + 0.002  # on the eye's front (+z, the face front side)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 12
	for i in n:
		var row: Array[Vector3] = []
		for u: float in [float(i) / n, float(i + 1) / n]:
			var x := lerpf(-w, w, u)
			var y := c.y - h + h * (1.0 - (x / w) * (x / w))  # the top on the shut line (the lid folds to the centre line), the corners down
			var half := th * (0.5 + 0.5 * (1.0 - absf(x / w)))  # thicker in the middle, tapering to the corners
			row.append_array([Vector3(c.x + x, y - half, z), Vector3(c.x + x, y + half, z)])
		st.add_vertex(row[0]); st.add_vertex(row[2]); st.add_vertex(row[1])
		st.add_vertex(row[1]); st.add_vertex(row[2]); st.add_vertex(row[3])
	var out := MeshInstance3D.new()
	out.mesh = st.commit()
	var ink := _shut.duplicate() as StandardMaterial3D
	ink.no_depth_test = true  # the lower lid's skin stands in front of the eye's centre line: drawn over it (update shows it face-on only)
	ink.render_priority = 2
	out.material_override = ink
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.layers = eye.layers
	out.visible = false
	eye.get_parent().add_child(out)
	_keep.append(out)
	return out


# --- dyes ----------------------------------------------------------------------------

## hero_parts.dress(id) (the title's robe swatches, a loaded save): the template's clothes to character.js dye `id`.
func set_dye(id: String) -> void:
	if not DYES.has(id) or id == dye:
		return
	dye = id
	if on:
		_recolour()


## The template's cloth vertex colours to the dye: each palette colour keeps its shade against its slot's base.
func _recolour() -> void:
	var slot_col: Array[Color] = []
	for hex: int in DYES[dye]:
		slot_col.append(Color.hex((hex << 8) | 0xff).srgb_to_linear())
	var base: Array[Color] = [CLOTH[0][0], CLOTH[3][0], CLOTH[2][0]]
	for mi: MeshInstance3D in _colours:
		var mesh := mi.mesh as ArrayMesh
		var out := ArrayMesh.new()
		for si in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(si)
			var cols := (_colours[mi][si] as PackedColorArray).duplicate()
			if dye != "ink":
				for j in cols.size():
					var c := cols[j]
					var best: Array = []
					var near := 0.02  # the nearest palette colour (imported vertex colours come back a few thousandths off)
					for e: Array in CLOTH:
						var p: Color = e[0]
						var dd := absf(c.r - p.r) + absf(c.g - p.g) + absf(c.b - p.b)
						if dd < near:
							near = dd
							best = e
					if not best.is_empty():
						var s: int = best[1]
						var t := slot_col[s] * ((best[0] as Color).get_luminance() / maxf(base[s].get_luminance(), 1e-4))
						cols[j] = Color(minf(t.r, 1.0), minf(t.g, 1.0), minf(t.b, 1.0), c.a)
			a[Mesh.ARRAY_COLOR] = cols
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mi.mesh = out


# --- hiding ----------------------------------------------------------------------------

func _hide() -> void:
	for n: Node in rig.root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if _hidden.has(g) or _kept(g):
			continue
		_hidden[g] = g.layers
		g.layers = 0


func _unhide() -> void:
	for g: GeometryInstance3D in _hidden:
		if is_instance_valid(g):
			g.layers = _hidden[g]
	_hidden.clear()


func _kept(n: Node) -> bool:
	for k: Node in _keep:
		if k == n or k.is_ancestor_of(n):
			return true
	if dressed:
		for k: Node in _dress_keep:
			if is_instance_valid(k) and (k == n or k.is_ancestor_of(n)):
				return true
	return false
