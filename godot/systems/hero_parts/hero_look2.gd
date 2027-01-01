# New (hero-outfit 2차, coordinator 2027-01-01): 문길 closer to 연이 — hands, cloth, face, hair, folds
extends RefCounted
## hero.look = 2 (HeroLook keeps 1 = 1차). On top of 1차:
## - hands: hero_parts' bony fingers -> plump, touching fingers (blender/hero_look.py look_hand_*),
##   the same poses (relax, cup, grip, open), so tea cups, the sword and buckets are held as before.
## - cloth and hair: matte. The toon rim (the bright line inside the silhouette) is weak on them
##   and the light falls in two soft shade steps instead of one hard cut (a shader copy of the
##   baked program; it follows Toon.install, so it works whenever the studio changes the toon).
## - face: the jaw narrows a little below the cheeks to a smaller chin (the hero.cheek / cheekbone
##   keys still work on top); the flat features (lips, nostrils, brows) lose their ink hull, the
##   nostrils are smaller and softer: no hard ring round the mouth, no dark dots under the nose.
## - hair: one broad sheen band round the head on every lock instead of a thin bright line on
##   each; the whisper-thin strands behind the fringe go; the fringe keeps its shape.
## - folds: the ink sleeves hang in deeper, uneven folds (character.js sleeve with a larger fold
##   term) with the 1차 lining and hem remade on them; the obi has a soft rolled edge top and
##   bottom; a cord is wound round the scabbard where it passes the obi.

const RIM_CLOTH := 0.22  # toon rim share on cloth (1 = the people default)
const RIM_HAIR := 0.35
const CHIN := 0.13       # how much the jaw narrows at the chin (share of the width)
const SHEEN := Color("56526a")

var _look_ref: WeakRef   # hero_look.gd owns this object: a weak link so the pair is freed
var look: RefCounted:
	get: return _look_ref.get_ref() as RefCounted
var rig: HeroRig
var level2 := false
var _swaps: Array = []   # [MeshInstance3D, today's mesh, 2차 mesh]
var _hulls: Array[MeshInstance3D] = []  # flat features whose ink hull goes
var _nostrils: Array = []  # [Node3D, scale]
var _extra: Array[MeshInstance3D] = []  # obi edge, cord
var _mats: Array = []    # [variant, source ShaderMaterial, rim, source shader seen]
var _variants := {}      # lift material -> 2차 material
var _back: Array = []    # [surface arrays, today's colours, 2차 colours] of hero_parts' back hair
var _empty := ArrayMesh.new()
var _hull_of := {}       # mesh -> hull mesh


func _init(hero_look: RefCounted, got: Dictionary, mat: Material) -> void:
	_look_ref = weakref(hero_look)
	rig = look.get("rig")
	var parts: RefCounted = look.get("_parts")
	_hands(parts, got)
	_cloth(got, mat)
	_face()
	_hair(parts)


## Called by HeroLook.set_on.
func set_level(on2: bool) -> void:
	level2 = on2
	for s: Array in _swaps:
		_put(s[0] as MeshInstance3D, (s[2] if on2 else s[1]) as Mesh)
	for n: Array in _nostrils:
		(n[0] as Node3D).scale = (n[1] as Vector3) * (Vector3(0.72, 0.8, 0.8) if on2 else Vector3.ONE)
	for m in _extra:
		m.visible = on2 and not bool(look.get("dressed"))
	var parts: RefCounted = look.get("_parts")
	for b: Array in _back:
		(b[0] as Array)[Mesh.ARRAY_COLOR] = b[2] if on2 else b[1]
	if parts and not _back.is_empty():
		parts.call(&"set_backhair", float(parts.get("backhair")))
	if parts:
		parts.call(&"_apply_cheeks")
	update()


## The material a HeroLook lift (1차 tint) becomes at level 2.
func material(lift: Material) -> Material:
	return _variants.get(lift, lift) if level2 else lift


## Every frame (HeroParts.update): follow Toon.install / studio changes of the baked programs,
## keep the flat features without an ink hull.
func update() -> void:
	for e: Array in _mats:
		var src := e[1] as ShaderMaterial
		if src.shader != e[3]:
			e[3] = src.shader
			(e[0] as ShaderMaterial).shader = _soft(src.shader, float(e[2]))
	for f: Array in look.get("_lifts"):  # 1차 tints follow their source program too
		var lift := f[0] as ShaderMaterial
		var s := f[1] as ShaderMaterial
		if lift.shader != s.shader:
			lift.shader = s.shader
	for m in _hulls:
		var h := m.get_node_or_null("toon hull") as MeshInstance3D
		if h:
			if level2 and h.mesh != _empty:
				h.set_meta("look_mesh", h.mesh)
				h.mesh = _empty
			elif not level2 and h.mesh == _empty and h.has_meta("look_mesh"):
				h.mesh = h.get_meta("look_mesh")


## A lift (1차) gets its 2차 twin: same colour, matte program.
func add_lift(lift: ShaderMaterial, src: ShaderMaterial, hair: bool) -> void:
	if _variants.has(lift):
		return
	var v := lift.duplicate() as ShaderMaterial
	_variants[lift] = v
	_mats.append([v, src, RIM_HAIR if hair else RIM_CLOTH, null])


## The baked toon program with a weak rim and two soft shade steps (Toon.patch_code output only).
static func _soft(sh: Shader, rim: float) -> Shader:
	if sh == null or not sh.code.contains("#define TOON_RIM_K (1.0)"):
		return sh
	var code := sh.code.replace("#define TOON_RIM_K (1.0)", "#define TOON_RIM_K (%.3f)" % rim)
	code = code.replace(Toon.INCLUDE, Toon.INCLUDE + """
float hero_soft_nl(float nl, float k) {
	float x = clamp(nl, 0.0, 1.0);
	float s = x * 2.0;
	float band = min(floor(s), 1.0);
	float cel = (band + smoothstep(0.3, 0.7, s - band)) / 2.0;
	return mix(x, cel, clamp(k, 0.0, 1.0));
}""")
	code = code.replace("= toon_nl(", "= hero_soft_nl(")
	var out := Shader.new()
	out.code = code
	return out


func _put(mi: MeshInstance3D, mesh: Mesh) -> void:
	mi.mesh = mesh
	var h := mi.get_node_or_null("toon hull") as MeshInstance3D
	if h:
		if not _hull_of.has(mesh):
			_hull_of[mesh] = Toon._hull_mesh(mesh) if mesh.get_surface_count() > 0 else _empty
		h.mesh = _hull_of[mesh]


# --- hands -----------------------------------------------------------------------

func _hands(parts: RefCounted, got: Dictionary) -> void:
	if parts == null:
		return
	var hands: Array = parts.get("_hands")
	for i in hands.size():
		var side := "N" if float(rig.limbs[i].s) < 0.0 else "P"
		var poses: Dictionary = hands[i]
		for pose: String in poses:
			var src := got.get("look_hand_%s_%s" % [pose, side]) as MeshInstance3D
			if src:
				var mi := poses[pose] as MeshInstance3D
				_swaps.append([mi, mi.mesh, src.mesh])
	var open := parts.get("open_hand") as MeshInstance3D
	var po := got.get("look_hand_open") as MeshInstance3D
	if open and po:
		_swaps.append([open, open.mesh, po.mesh])


# --- cloth -----------------------------------------------------------------------

func _cloth(got: Dictionary, mat: Material) -> void:
	# The ink sleeves: character.js' surface (45 x 25) rebuilt with deeper folds.
	for l: Dictionary in rig.limbs:
		var sleeve: Node3D = l.sleeve
		if sleeve.get_child_count() == 0:
			continue
		var ink := sleeve.get_child(0) as Node3D
		for n in ink.find_children("*", "MeshInstance3D", true, false):
			var m := n as MeshInstance3D
			if m.name == &"toon hull" or m.mesh == null or m.mesh.surface_get_array_len(0) != 45 * 25:
				continue
			var v0: Vector3 = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0]
			if v0.distance_to(_sleeve(0.0, 0.0, 0.0)) > 2e-3:
				push_warning("HeroLook2: the ink sleeve is not the character.js grid, folds off")
				continue
			_swaps.append([m, m.mesh, _sleeve_mesh(m.mesh)])
		for c in ink.get_children():  # 1차 lining and hem (HeroLook._dress): remade on the new folds
			var cm := c as MeshInstance3D
			if cm and cm.mesh and cm.mesh.get_surface_count() > 0 and cm.mesh.surface_get_array_len(0) == 48 * 7:
				var lining := (cm.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)[0].y > -0.405  # lining starts at t 0.9, the hem at 0.955
				_swaps.append([cm, cm.mesh, _cuff_mesh(cm.mesh, lining)])
	# The obi's rolled edges (under the obi node, so the wardrobe hides them with it) and the cord.
	var obi := _obi()
	var e := got.get("obi_edge") as MeshInstance3D
	if obi and e:
		e.material_override = HeroLook._tinted(mat, _shade(HeroLook._diffuse(obi, Color(0.05, 0.04, 0.03)), 0.82))
		obi.add_child(e)
		_extra.append(e)
	var cord := got.get("sageo") as MeshInstance3D
	if cord and rig.sheath:
		cord.material_override = HeroLook._tinted(mat, Color(0.018, 0.022, 0.036))
		rig.sheath.add_child(cord)
		_extra.append(cord)
	for m in _extra:
		m.visible = false


static func _shade(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k)


## The obi: character.js surface(torso, 0x403830, 48, 12) — a torso child holding one mesh
## about 0.534 wide centred at y 0.086 (hero_outfit.gd _is_obi).
func _obi() -> Node3D:
	for c in rig.torso.get_children():
		var n := c as Node3D
		if n == null or n == rig.head:
			continue
		for k in ([n] as Array[Node]) + n.get_children():
			var mi := k as MeshInstance3D
			if mi and mi.mesh and absf(mi.get_aabb().size.x - 0.534) < 0.03 and absf(mi.get_aabb().get_center().y - 0.086) < 0.03:
				return mi
	return null


## character.js ink sleeve with a deeper, uneven fold and a slightly uneven hem (arm space).
static func _sleeve(u: float, t: float, fold: float, grow := 1.0) -> Vector3:
	var a := TAU * u
	var f := 0.01 * cos(a * 5.0 + t) * t
	if fold > 0.0:
		f = fold * (0.02 * cos(a * 5.0 + 1.4 * t) + 0.008 * cos(a * 9.0 + 0.7 + 2.0 * t)) * pow(t, 0.85) \
			+ (1.0 - fold) * f
	var w := (0.079 + 0.051 * sin(PI * t * 0.8) + 0.037 * t + f) * grow
	var y := 0.023 - 0.417 * t - 0.046 * t * cos(a * 2.0) + 0.024 * (1.0 - t) * cos(a)
	y -= fold * 0.014 * pow(t, 3.0) * (0.5 + 0.5 * cos(a * 3.0 + 0.4))
	return Vector3(w * sin(a), y, (w + 0.074 * t * grow) * cos(a))


func _sleeve_mesh(old: Mesh) -> ArrayMesh:
	var pos := PackedVector3Array()
	for j in 25:
		for i in 45:
			pos.append(_sleeve(i / 44.0, j / 24.0, 1.0))
	return _regrid(old, pos, 45, 25)


func _cuff_mesh(old: Mesh, lining: bool) -> ArrayMesh:
	var pos := PackedVector3Array()
	for j in 7:
		var f := j / 6.0
		for i in 48:
			var u := i / 48.0
			if lining:
				pos.append(_sleeve(u, 0.9 + 0.1 * f, 1.0, 0.975))
			else:
				pos.append(_sleeve(u, 0.955 + 0.045 * minf(1.0, f * 1.25), 1.0, 1.0 + 0.018 * sin(PI * f)))
	return _regrid(old, pos, 48, 7)


## Same surface (indices, colours, material) with new points; normals from the grid, turned the
## way the old ones faced.
static func _regrid(old: Mesh, pos: PackedVector3Array, n: int, k: int) -> ArrayMesh:
	var arrays := old.surface_get_arrays(0)
	var before: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var nrm_old: Variant = arrays[Mesh.ARRAY_NORMAL]
	var nrm := PackedVector3Array()
	nrm.resize(pos.size())
	for j in k:
		for i in n:
			var du := pos[j * n + mini(i + 1, n - 1)] - pos[j * n + maxi(i - 1, 0)]
			var dt := pos[mini(j + 1, k - 1) * n + i] - pos[maxi(j - 1, 0) * n + i]
			var c := du.cross(dt)
			if c.length() < 1e-9:
				c = Vector3.UP
			c = c.normalized()
			if nrm_old is PackedVector3Array and (nrm_old as PackedVector3Array).size() == pos.size() \
					and c.dot((nrm_old as PackedVector3Array)[j * n + i]) < 0.0:
				c = -c
			nrm[j * n + i] = c
	if before.size() != pos.size():
		return old as ArrayMesh
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_TANGENT] = null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(0, old.surface_get_material(0))
	return out


# --- face ------------------------------------------------------------------------

func _face() -> void:
	for f: Dictionary in rig._faces:
		if (f.rest as PackedVector3Array).size() == HeroLook.SKIN_N:
			continue
		for k in rig._node(int(f.node)).get_children():  # lips and brows: flat on the face
			if k is MeshInstance3D and (k as MeshInstance3D).mesh == f.mesh:
				_hulls.append(k as MeshInstance3D)
	for c in rig.head.get_children():  # the nostrils: small ovals at (±0.0135, -0.082)
		var n := c as Node3D
		if n and absf(absf(n.position.x) - 0.0135) < 1e-3 and absf(n.position.y + 0.082) < 1e-3:
			_nostrils.append([n, n.scale])
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				if mi.name != &"toon hull":
					_hulls.append(mi as MeshInstance3D)


## hero_parts._apply_cheeks: the skin after its cheeks -> a jaw that narrows a little more towards
## the chin (below the cheeks; the cheek pad itself stays).
func shape_face(pos: PackedVector3Array, nrm: PackedVector3Array) -> Array:
	if not level2:
		return [pos, nrm]
	for i in pos.size():
		var p := pos[i]
		var k := smoothstep(-0.07, -0.228, p.y)
		if k <= 0.0:
			continue
		var s := 1.0 - CHIN * pow(k, 1.3)
		pos[i] = Vector3(p.x * s, p.y, p.z)
		var q := nrm[i]
		nrm[i] = Vector3(q.x / s, q.y, q.z).normalized()
	return [pos, nrm]


# --- hair ------------------------------------------------------------------------

func _hair(parts: RefCounted) -> void:
	var c0 := Vector3(0, 0.07, -0.03)
	var lin := true  # the baked hair colours are linear (1d1a24 -> 0.012) whatever the skin flag says
	var fringe_z := 0.1  # hero_outfit FRONT_Z: locks whose middle is in front of it are the fringe
	for h: Array in look.get("_hair"):
		var m := h[0] as MeshInstance3D
		if not rig.head.is_ancestor_of(m) or m.mesh == null:
			continue
		if not bool(m.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR):
			continue
		if parts and (parts.get("_hair_rest") as Dictionary).has(m):
			continue  # hero_parts' back hair: recoloured in its rest arrays below
		var arrays := m.mesh.surface_get_arrays(0)
		var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var x := _to_head(m)
		var mid := x * m.get_aabb().get_center()
		if pos.size() == 425 and _width(pos) < 0.0055:
			if mid.z < fringe_z:
				_swaps.append([m, m.mesh, _empty])  # a whisper strand behind the fringe
				continue
		var cols := _sheen(pos, x, c0, HeroLook._mean(m), lin)
		var a2 := arrays.duplicate()
		a2[Mesh.ARRAY_COLOR] = cols
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
		out.surface_set_material(0, m.mesh.surface_get_material(0))
		_swaps.append([m, m.mesh, out])
	if parts:
		var rest: Dictionary = parts.get("_hair_rest")
		for mi: MeshInstance3D in rest:
			var x := _to_head(mi)
			for surf: Array in rest[mi]:
				var p: PackedVector3Array = surf[Mesh.ARRAY_VERTEX]
				var old: Variant = surf[Mesh.ARRAY_COLOR]
				if not old is PackedColorArray:
					continue
				var mean := Color(0, 0, 0)
				var cs := old as PackedColorArray
				for q in range(0, cs.size(), maxi(1, cs.size() / 64)):
					mean += cs[q]
				var cnt := float(cs.size()) / maxf(1.0, float(maxi(1, cs.size() / 64)))
				mean = Color(mean.r / cnt, mean.g / cnt, mean.b / cnt)
				_back.append([surf, old, _sheen(p, x, c0, mean, true)])


## A lock's width: half the distance across its middle ring (character.js lock(): 17 x 25 grid).
static func _width(pos: PackedVector3Array) -> float:
	var j := 12 * 17
	return maxf(pos[j].distance_to(pos[j + 8]), pos[j + 4].distance_to(pos[j + 12])) * 0.5


## One broad sheen band round the upper head (yeoni.js' wide hair light), on the lock's own dark.
static func _sheen(pos: PackedVector3Array, x: Transform3D, c0: Vector3, mean: Color, lin: bool) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(pos.size())
	var base := mean.linear_to_srgb() if lin else mean
	base = base.lerp(Color("15131c"), 0.4)
	for i in pos.size():
		var d := (x * pos[i] - c0).normalized()
		var e := asin(clampf(d.y, -1.0, 1.0))
		var band := exp(-pow((e - 0.78) / 0.2, 2.0)) * (0.55 + 0.45 * maxf(0.0, d.z))
		var c := base.lerp(SHEEN, 0.42 * band)
		out[i] = c.srgb_to_linear() if lin else c
	return out


func _to_head(n: Node3D) -> Transform3D:
	var x := Transform3D()
	while n != rig.head and n != null:
		x = n.transform * x
		n = n.get_parent() as Node3D
	return x
