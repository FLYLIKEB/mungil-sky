# New (hero-outfit, owner 2027-01-01 "연이 정도 외적 느낌까지"): 문길's eyes, crown hair and skin colour
class_name HeroLook
extends RefCounted
## On the original character.js 문길 (face shape, front locks, rig and expressions stay):
## - eyes: each rig eye group's meshes -> eye_N / eye_P (blender/hero_look.py): clearer white,
##   amber iris with a dark rim, two glints, the lid let down a little, a lash line with a small
##   wing and short outer lashes. They sit in the eye groups, so blink and gaze still move them.
## - crown: hair_crown, broad bundles from the part over the top (blender/hero_look.py).
## - colour: the face skin's blush lies lower and pinker, the muddy tint round the eyes is mostly
##   gone; the lips keep their shape in a softer rose (yeoni.js' tones).
## set_on(k): k >= 0.5 = the new look, else today's 문길 (tune.gd hero.look).

const GLB := "res://systems/hero_parts/blender/hero_look.glb"
const SKIN_N := 101 * 89  # character.js face grid
const LIPS_N := 67 * 21   # character.js mouth grid
const HAIR_LIFT := Vector3(1.9, 1.85, 2.15)  # hair diffuse x (linear): 1d1a24 -> about 29263a
const CLOTH_LIFT := 1.55  # ink-cut coat and hakama diffuse x (linear): 172839 -> about 1f3448, so folds and edges read

var rig: HeroRig
var on := false
var _new_eyes: Array[MeshInstance3D] = []
var _old_eyes: Array[MeshInstance3D] = []
var _crown: MeshInstance3D
var _cloth: Array[MeshInstance3D] = []  # collar and cuff parts (ink cut only)
var dressed := false    # hero_outfit's Tripo clothes are on: the crown and cloth parts hide
var _skin: Dictionary   # rig._faces entry
var _lips: Dictionary
var _colors: Array = []  # [face entry, today's colours, new colours]
var _hair: Array = []   # [MeshInstance3D, today's override, lifted material]
var _parts: RefCounted  # hero_parts.gd (rebuilds the skin with its cheeks)
var _linear := false    # the baked vertex colours are linear
var level := 0          # 0 today, 1 = 1차, 2 = 2차 (hero_look2.gd)
var look2: RefCounted   # hero_look2.gd
var _lifts: Array = []  # [1차 tint material, its baked source]: the tint follows the source program


func _init(hero_rig: HeroRig, parts: RefCounted, mat: Material, load_glb: Callable) -> void:
	rig = hero_rig
	_parts = parts
	var got: Dictionary = load_glb.call(GLB)
	for key: String in got:
		var mi := got[key] as MeshInstance3D
		mi.material_override = mat
		mi.layers = 1 | BakedScene.SHADOW_LAYER
		mi.set_instance_shader_parameter(&"receiveShadow", true)
	for e: Node3D in rig.eyes:
		var x := 0.0
		for mi in e.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.name != &"toon hull":
				_old_eyes.append(m)
				x += m.get_aabb().get_center().x
		var mine := got.get("eye_P" if x > 0.0 else "eye_N") as MeshInstance3D
		if mine:
			got.erase("eye_P" if x > 0.0 else "eye_N")
			mine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mine.visible = false
			e.add_child(mine)
			_new_eyes.append(mine)
	_crown = got.get("hair_crown") as MeshInstance3D
	if _crown:
		_crown.visible = false
		rig.head.add_child(_crown)
	_dress(got, mat)
	_find_hair(mat)
	for f: Dictionary in rig._faces:
		var n := (f.rest as PackedVector3Array).size()
		if n == SKIN_N:
			_skin = f
		elif n == LIPS_N:
			_lips = f
	look2 = load("res://systems/hero_parts/hero_look2.gd").new(self, got, mat)
	for h: Array in _hair:
		look2.call(&"add_lift", h[2], h[3], h[4])
	for key: String in got:  # glb nodes only lent their mesh (hands, spare eyes): free them
		var n := got[key] as Node
		if n and n.get_parent() == null:
			n.free()
	if not _skin.is_empty():
		_linear = _is_linear((_skin.arrays as Array)[Mesh.ARRAY_COLOR])
		_colors.append([_skin, (_skin.arrays as Array)[Mesh.ARRAY_COLOR], _skin_colors(_rest(_skin))])
	if not _lips.is_empty():
		_colors.append([_lips, (_lips.arrays as Array)[Mesh.ARRAY_COLOR], _lip_colors()])


## k: 0 = today, 1 = 1차, 2 = 2차 (tune.gd hero.look; 0.5 and 1.5 are the steps).
func set_on(k: float) -> void:
	var lv := 2 if k >= 1.5 else (1 if k >= 0.5 else 0)
	if lv == level:
		return
	level = lv
	on = lv >= 1
	if look2:
		look2.set("level2", lv >= 2)
	_apply()
	if look2:
		look2.call(&"set_level", lv >= 2)


## Every frame (HeroParts.update).
func update() -> void:
	if look2 and on:
		look2.call(&"update")


## hero_outfit's Tripo clothes on or off (HeroParts.set_outfit).
func set_dressed(d: bool) -> void:
	dressed = d
	_show()


func _show() -> void:
	if _crown:
		_crown.visible = on and not dressed
	for m in _cloth:
		m.visible = on and not dressed
	if look2:
		for m: MeshInstance3D in look2.get("_extra"):
			m.visible = level >= 2 and not dressed


func _apply() -> void:
	for m in _old_eyes:
		m.visible = not on
	for m in _new_eyes:
		m.visible = on
	_show()
	for h: Array in _hair:
		(h[0] as MeshInstance3D).material_override = (look2.call(&"material", h[2]) if look2 else h[2]) if on else h[1]
	for e: Array in _colors:
		var f: Dictionary = e[0]
		var arrays: Array = f.arrays
		arrays[Mesh.ARRAY_COLOR] = e[2 if on else 1]
		if f.node == _skin.node and _parts:
			_parts.call(&"_apply_cheeks")
		else:
			var mesh: ArrayMesh = f.mesh
			mesh.clear_surfaces()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, int(f.flags))
			mesh.surface_set_material(0, f.material as Material)


## The collar and cuffs on today's ink cut (the layer holding the robe oval at (0, 0.27, -0.015)
## that is drawn first, and each sleeve's first layer). Tints come from the coat and the inner robe,
## so any dye keeps its own colour; the under-collar is white.
func _dress(got: Dictionary, mat: Material) -> void:
	var ink: Node3D
	var coat := Color(0.009, 0.021, 0.04)
	var inner := Color(0.019, 0.038, 0.066)
	for c in rig.torso.get_children():
		var layer := c as Node3D
		if layer == null or layer == rig.head:
			continue
		for k in layer.get_children():
			var n := k as Node3D
			if n and n.position.distance_to(Vector3(0, 0.27, -0.015)) < 1e-3:
				ink = layer
				coat = _diffuse(n, coat)
			elif n and n.position.distance_to(Vector3(0, 0.297, 0.052)) < 1e-3:
				inner = _diffuse(n, inner)
		if ink:
			break
	if ink == null:
		return
	var band := _tinted(mat, Color(minf(coat.r * 1.7, 1.0), minf(coat.g * 1.7, 1.0), minf(coat.b * 1.7, 1.0)))
	var lining := _tinted(mat, inner)
	for key: String in ["collar_juban_N", "collar_juban_P", "collar_eri_N", "collar_eri_P"]:
		var mi := got.get(key) as MeshInstance3D
		if mi:
			if key.begins_with("collar_eri"):
				mi.material_override = band
			ink.add_child(mi)
			_cloth.append(mi)
	for l: Dictionary in rig.limbs:
		var sleeve: Node3D = l.sleeve
		if sleeve.get_child_count() == 0:
			continue
		for key: String in ["cuff_lining", "cuff_hem"]:
			var src := got.get(key) as MeshInstance3D
			if src == null:
				continue
			var mi := src.duplicate() as MeshInstance3D
			mi.material_override = lining if key == "cuff_lining" else band
			(sleeve.get_child(0) as Node3D).add_child(mi)
			_cloth.append(mi)
	for m in _cloth:
		m.visible = false
	# A lighter dye of the same colour on every coat and hakama piece of the ink cut.
	var dyes := {}
	var layers: Array[Node3D] = [ink]
	for l: Dictionary in rig.limbs:
		for g: Node3D in [l.sleeve, l.pleats]:
			if g.get_child_count() > 0:
				layers.append(g.get_child(0) as Node3D)
	for panel: Node3D in rig.skirts:
		if panel.get_child_count() > 1:
			layers.append(panel.get_child(1) as Node3D)
	for layer in layers:
		for n in layer.find_children("*", "MeshInstance3D", true, false):
			var m := n as MeshInstance3D
			if m.name == &"toon hull" or _cloth.has(m) or m.material_override or m.mesh == null:
				continue
			var sm := m.mesh.surface_get_material(0) as ShaderMaterial
			if sm == null or bool(m.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR):
				continue
			var c := _diffuse(m, Color.WHITE)
			if c.r + c.g + c.b > 0.5:  # light dyes (inner robe of other dyes, socks): leave
				continue
			if not dyes.has(sm):
				dyes[sm] = _tinted(sm, Color(c.r * CLOTH_LIFT, c.g * CLOTH_LIFT, c.b * CLOTH_LIFT))
				_lifts.append([dyes[sm], sm])
			_hair.append([m, null, dyes[sm], sm, false])


static func _diffuse(n: Node3D, fallback: Color) -> Color:
	var found: Array[Node] = []
	if n is MeshInstance3D:
		found.append(n)
	found.append_array(n.find_children("*", "MeshInstance3D", true, false))
	for mi in found:
		var sm := (mi as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
		if sm:
			var d: Variant = sm.get_shader_parameter(&"diffuse")
			if d is Color:
				return d
			if d is Vector3:
				return Color((d as Vector3).x, (d as Vector3).y, (d as Vector3).z)
	return fallback


static func _tinted(mat: Material, c: Color) -> Material:
	var m := mat.duplicate() as ShaderMaterial
	if m == null:
		return mat
	var d: Variant = m.get_shader_parameter(&"diffuse")
	m.set_shader_parameter(&"diffuse", Vector3(c.r, c.g, c.b) if d is Vector3 else c)
	return m


## Every dark hair mesh on the head (baked locks and ovals, hero_parts' back hair, the crown):
## a lighter blue-black, so each bundle's form and sheen band shows (yeoni.js' hair is 342e38).
func _find_hair(_parts_mat: Material) -> void:
	var faces := {}
	for f: Dictionary in rig._faces:
		faces[f.mesh] = true
	var made := {}
	var tripo: Array = []
	var o: Variant = _parts.get("outfit") if _parts else null
	if o is Object:
		tripo = (o as Object).get("_new")
	for n in rig.head.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.name == &"toon hull" or m.mesh == null or faces.has(m.mesh) or _old_eyes.has(m) or _new_eyes.has(m) or tripo.has(m):
			continue
		var src := m.material_override if m.material_override else m.mesh.surface_get_material(0)
		var sm := src as ShaderMaterial
		if sm == null:
			continue
		var vc := bool(m.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR)
		var d: Variant = sm.get_shader_parameter(&"diffuse")
		var base := Color.WHITE
		if d is Color:
			base = d
		elif d is Vector3:
			base = Color((d as Vector3).x, (d as Vector3).y, (d as Vector3).z)
		var dark := _mean(m) if vc else base
		if dark.r + dark.g + dark.b > 0.12:  # skin, ears, lips: not hair
			continue
		if not made.has(sm):
			var lifted := sm.duplicate() as ShaderMaterial
			var c := Color(base.r * HAIR_LIFT.x, base.g * HAIR_LIFT.y, base.b * HAIR_LIFT.z)
			lifted.set_shader_parameter(&"diffuse", c if d is Color else Vector3(c.r, c.g, c.b))
			made[sm] = lifted
			_lifts.append([lifted, sm])
		_hair.append([m, m.material_override, made[sm], sm, true])


## The mean vertex colour (linear) of a mesh.
static func _mean(m: MeshInstance3D) -> Color:
	var cols: Variant = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	if not cols is PackedColorArray or (cols as PackedColorArray).is_empty():
		return Color.WHITE
	var c := cols as PackedColorArray
	var sum := Color(0, 0, 0)
	var step := maxi(1, c.size() / 64)
	var k := 0
	for i in range(0, c.size(), step):
		sum += c[i]
		k += 1
	return Color(sum.r / k, sum.g / k, sum.b / k)


## The face grid before the cheeks (hero_parts keeps it on the mesh as "cheek_rest").
func _rest(f: Dictionary) -> PackedVector3Array:
	var m: ArrayMesh = f.mesh
	return m.get_meta("cheek_rest") if m.has_meta("cheek_rest") else f.rest


static func _g(x: float, y: float, w: float, h: float) -> float:
	return exp(-((x * x) / (w * w) + (y * y) / (h * h)))


static func _lin(c: Color) -> Color:
	return c.srgb_to_linear()


## character.js skin tint with yeoni.js' finish: paler base, a pink blush low on the cheek
## (not an orange patch at the eye line), a touch on the nose tip, a faint warmth at the lids.
func _skin_colors(rest: PackedVector3Array) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(rest.size())
	var linear := _linear
	var skin := Color("fdd1b5")
	for i in rest.size():
		var p := rest[i]
		var a := absf(p.x)
		var blush := 0.34 * _g(a - 0.1, p.y + 0.064, 0.048, 0.03) + 0.12 * _g(p.x, p.y + 0.078, 0.02, 0.012)
		var c := skin.lerp(Color("f0857a"), blush).lerp(Color("c98070"), 0.07 * _g(a - 0.072, p.y - 0.009, 0.055, 0.023))
		out[i] = _lin(c) if linear else c
	return out


## The mouth grid (u across, f up), character.js shape and seam; softer rose.
func _lip_colors() -> PackedColorArray:
	var linear := _linear
	var out := PackedColorArray()
	out.resize(LIPS_N)
	for j in 21:
		var f := j / 20.0
		for i in 67:
			var u := i / 66.0
			var edge := pow(maxf(0.0, sin(PI * u)), 0.72)
			var c := Color("c06763") if f > 0.5 else Color("e08a80")
			c = c.lerp(Color("85444a"), 0.7 * exp(-pow((f - 0.5) / 0.07, 2.0)))
			c = c.lerp(Color("f6ac9c"), 0.34 * edge * exp(-pow((f - 0.24) / 0.12, 2.0)))
			c = c.lerp(Color("fdd1b5"), 0.3 * pow(absf(2.0 * f - 1.0), 3.0))
			out[j * 67 + i] = _lin(c) if linear else c
	return out


## Whether the baked colours are linear: the face skin's brightest colour is near ffc49c in sRGB
## (r 1, g 0.77) or in linear (g 0.55).
static func _is_linear(cols: Variant) -> bool:
	if not cols is PackedColorArray:
		return false
	var c := (cols as PackedColorArray)
	var g := 0.0
	for k in range(0, c.size(), 97):
		g = maxf(g, c[k].g)
	return g < 0.66
