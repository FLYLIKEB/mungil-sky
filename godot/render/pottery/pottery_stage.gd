# New props for tea-garden.md §6 (no original): the 솔바람뜰 pottery corner and the pieces themselves.
class_name PotteryStage
extends Node3D
## Draws one PotteryMaking piece at the 솔바람뜰 camp (island 2, fire at journey.js places[2].fire = (9, y, -87.4)):
## clay bank, wedging stand, wheel (head spins), drying shelf, glaze tubs, climbing kiln and a stand for the opened bowl.
## The bowl is a lathe from PotteryWheel.profile (same [r, y] format as teaware.js), rebuilt while the thumb shapes it.
## Models: assets/garden/pottery_*.glb (Blender script assets/garden/blender/make_props.py). Colours: Look.POT_*.

const ISLAND := 2
const FIRE := Vector3(9, 0, -87.4)  # y from Terrain
# Station ground points, south of the fire; cameras look north-west toward the kiln on the slope.
const AT := {
	"bank": Vector2(6.9, -84.6), "board": Vector2(7.75, -85.35), "wheel": Vector2(8.7, -85.2),
	"shelf": Vector2(6.0, -85.6), "tub": Vector2(9.55, -85.9), "kiln": Vector2(6.3, -87.2), "out": Vector2(8.2, -86.5),
}
const STATION := {"dig": "bank", "wedge": "board", "throw": "wheel", "trim": "wheel", "dry": "shelf", "glaze": "tub",
	"kiln": "kiln", "open": "out"}
const SURFACE := {"bank": 0.25, "board": 0.475, "wheel": 0.47, "shelf": 0.84, "tub": 0.3, "kiln": 0.3, "out": 0.475}
const PIECE_SCALE := 0.45  # PotteryWheel sizes are teaware.js units (a 다완 ~ r 0.29); on the wheel a bowl is ~13 cm across
const WHITE_ISLAND := 5  # tea_data clays.white.where
const CHAMBERS := ["front", "middle", "back"]
const SEG := 32

var props := {}
var head: Node3D  # wheel head (spins)
var pot := MeshInstance3D.new()
var lid := MeshInstance3D.new()
var saucer := MeshInstance3D.new()
var lump := MeshInstance3D.new()
var smoke := CPUParticles3D.new()
var _coal: Node3D  # issue 4: charcoal in the fire mouth
var hand_r: Node3D
var hand_l: Node3D
var tubs: Array[Node3D] = []  # one per glaze (not 'none'), in j.ware.glazes order
var tub_glaze: Array[String] = []
var _hr := Transform3D()
var _hl := Transform3D()
var _mouth: Array[ShaderMaterial] = []
var _pot_mat := ShaderMaterial.new()
var _t := 0.0
var _spin := 0.0
var _key := ""  # last built shape (skip rebuilding an unchanged bowl)
var _flash := 0.0
var _body_h := 0.3
var _saucer_flat := false


func _ready() -> void:
	for n: String in ["bank", "board", "wheel", "shelf", "kiln", "out"]:
		var file: String = {"bank": "pottery_bank", "board": "tea_stand", "wheel": "pottery_wheel", "shelf": "pottery_shelf",
			"kiln": "pottery_kiln", "out": "tea_stand"}[n]
		var p: Node3D = (load("res://assets/garden/%s.glb" % file) as PackedScene).instantiate()
		add_child(p)
		p.position = ground(n)
		props[n] = p
	(props.kiln as Node3D).rotation.y = 0.9  # fire mouth toward the yard, chambers climbing the slope
	(props.shelf as Node3D).rotation.y = 0.42  # long side square to the camera
	(props.board as Node3D).rotation.y = -0.15
	(props.out as Node3D).rotation.y = 0.5
	head = (props.wheel as Node3D).find_child("head", true, false)
	for m: MeshInstance3D in [pot, lid, saucer, lump]:
		add_child(m)
		m.material_override = _pot_mat
		m.layers = 1 | BakedScene.SHADOW_LAYER
	_pot_mat.shader = MakingStage.PROP_SHADER
	lump.mesh = SphereMesh.new()
	(lump.mesh as SphereMesh).radius = 0.075
	(lump.mesh as SphereMesh).height = 0.12
	_setup_smoke()
	_white_clay()
	var hand: PackedScene = load("res://assets/garden/hand.glb")
	hand_r = hand.instantiate()
	hand_l = hand.instantiate()
	add_child(hand_r)
	add_child(hand_l)
	MakingStage.relight(self, _mouth)
	for h: Node3D in [hand_r, hand_l]:
		h.visible = false
		MakingStage.no_shadow(h)


## One tub per glaze the player has (not 'none'), side by side at the tub station.
func set_glazes(glazes: Array) -> void:
	for t: Node3D in tubs:
		t.queue_free()
	tubs.clear()
	tub_glaze.clear()
	var scene: PackedScene = load("res://assets/garden/pottery_tub.glb")
	var i := 0
	for g: Variant in glazes:
		if str(g) == "none":
			continue
		var t: Node3D = scene.instantiate()
		add_child(t)
		var at: Vector2 = AT.tub + Vector2(0.0, 0.5 * i)
		t.position = Vector3(at.x, Terrain.height(ISLAND, at.x, at.y), at.y)
		var soot: Array[ShaderMaterial] = []
		MakingStage.relight(t, soot)
		var fill := t.find_child("fill", true, false) as MeshInstance3D
		if fill:
			var m := ShaderMaterial.new()
			m.shader = MakingStage.PROP_SHADER
			m.set_shader_parameter("albedo", Look.POT_GLAZE.get(str(g), Color.WHITE))
			fill.material_override = m
		tubs.append(t)
		tub_glaze.append(str(g))
		i += 1


## 돌샘 (island 5) white clay: a pale patch on the brook bank below the spring (tea_data clays.white.spot).
static func white_clay_spot() -> Vector3:
	var s := Fish.stream(WHITE_ISLAND)
	var sp: Vector3 = s.spring
	var u := float(s.length) * 0.45
	var x := sp.x + float(s.dx) * u + 0.9 * float(s.dz)  # a step beside the water, not in it
	var z := sp.z + float(s.dz) * u - 0.9 * float(s.dx)
	return Vector3(x, Terrain.height(WHITE_ISLAND, x, z), z)


static func ground(n: String) -> Vector3:
	var a: Vector2 = AT[n]
	return Vector3(a.x, Terrain.height(ISLAND, a.x, a.y), a.y)


static func surface(n: String) -> Vector3:
	return ground(n) + Vector3(0, SURFACE[n], 0)


## The kiln's chamber door (side, world) for tapping a chamber: front is lowest, nearest the fire mouth.
func chamber_point(id: String) -> Vector3:
	var k := props.kiln as Node3D
	var i := CHAMBERS.find(id)
	return k.global_transform * Vector3(0.55, 0.3 + 0.2 * i, 0.78 * i)


func mouth_point() -> Vector3:
	return (props.kiln as Node3D).global_transform * Vector3(0, 0.2, -0.45)


## [eye, target] for a step (portrait phone: aspect < 0.85).
static func view(step: String, aspect: float) -> Array[Vector3]:
	var n: String = STATION.get(step, "wheel")
	var c := surface(n)
	var phone := aspect < 0.85
	var back := Vector3(0.45, 0.0, 1.0).normalized()  # from the south-east, looking at the slope
	var dist: float = {"bank": 1.5, "board": 1.0, "wheel": 1.35, "shelf": 1.3, "tub": 1.1, "kiln": 2.7, "out": 0.95}[n]
	var up: float = {"bank": 0.9, "board": 0.85, "wheel": 0.85, "shelf": 0.35, "tub": 0.9, "kiln": 1.25, "out": 0.6}[n]
	if n == "kiln":
		c = ground("kiln") + Vector3(0.3, 0.45, 0.6)
	var eye := c + back * dist * (1.25 if phone else 1.0) + Vector3(0, up * (1.15 if phone else 1.0), 0)
	return [eye, c + Vector3(0, -0.16 if phone else -0.04, 0)]


func _white_clay() -> void:
	var m := ShaderMaterial.new()
	m.shader = MakingStage.PROP_SHADER
	for c: Dictionary in GardenState.data().clays:
		if c.id == "white":
			m.set_shader_parameter("albedo", Color(str(c.color)))
	var at := white_clay_spot()
	for i in 3:
		var lump_i := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.32 - 0.07 * i
		sm.height = 0.16
		lump_i.mesh = sm
		lump_i.material_override = m
		lump_i.position = at + Vector3(0.28 * i - 0.2, -0.03, 0.18 * (i % 2))
		add_child(lump_i)


func _setup_smoke() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = MakingStage._puff()
	q.material = m
	smoke.mesh = q
	smoke.amount = 24
	smoke.lifetime = 3.0
	smoke.direction = Vector3.UP
	smoke.spread = 8.0
	smoke.gravity = Vector3(0.15, 0.2, 0)
	smoke.initial_velocity_min = 0.3
	smoke.initial_velocity_max = 0.5
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.8
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.2, Color(1, 1, 1, 1.0))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	smoke.color_ramp = fade
	smoke.color = Look.POT_SMOKE
	smoke.emitting = false
	add_child(smoke)


# --- the piece ------------------------------------------------------------------

## Lathe mesh from [r, y] points (PotteryWheel.profile order), the lip twisted by PotteryWheel.warp_at.
static func lathe(profile: PackedVector2Array, shape: Dictionary, seed_id: String, seg: int = SEG) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := 0.001
	for p: Vector2 in profile:
		top = maxf(top, p.y)
	var rings: Array[PackedVector3Array] = []
	for p: Vector2 in profile:
		var ring := PackedVector3Array()
		for k: int in seg + 1:
			var a := TAU * k / seg
			var r := p.x * PotteryWheel.warp_at(shape, seed_id, a, p.y / top)
			ring.append(Vector3(cos(a) * r, p.y, sin(a) * r))
		rings.append(ring)
	for i: int in rings.size() - 1:
		for k: int in seg:
			var a0 := rings[i][k]
			var a1 := rings[i][k + 1]
			var b0 := rings[i + 1][k]
			var b1 := rings[i + 1][k + 1]
			st.add_vertex(a0)
			st.add_vertex(b0)
			st.add_vertex(a1)
			st.add_vertex(a1)
			st.add_vertex(b0)
			st.add_vertex(b1)
	st.generate_normals()
	return st.commit()


## Colour of a piece now: wet clay on the wheel, pale when dry/bisqued, glaze over clay once fired.
static func colour(piece: Dictionary, state: String = "") -> Color:
	var clay := Color.from_string(_clay(str(piece.get("clay", "red"))).get("color", "#8a5a3c"), Color.SADDLE_BROWN)
	var st := state if state != "" else str(piece.get("state", "wet"))
	match st:
		"", "wet":
			return clay.darkened(0.28)
		"drying", "bisqued":
			return clay.lightened(0.18)
		"glazed":
			return clay.lightened(0.1).lerp(Look.POT_GLAZE_RAW, 0.5 if str(piece.get("glaze", "none")) != "none" else 0.0)
	var g := str(piece.get("glaze", "none"))
	var c := clay.darkened(0.08)  # fired clay
	if g != "none":
		var cover := clampf(float(piece.get("dip", 1.0)) / 1.6, 0.35, 1.0)
		c = c.lerp(Look.POT_GLAZE.get(g, c), cover * 0.85)
	if "kiln_change" in (piece.get("marks", []) as Array):
		c = c.lerp(Look.POT_KILN_CHANGE, 0.3)
	if "natural_ash" in (piece.get("marks", []) as Array):
		c = c.lerp(Look.POT_GLAZE.ash, 0.2)
	return c


static func _clay(id: String) -> Dictionary:
	for c: Dictionary in GardenState.data().clays:
		if c.id == id:
			return c
	return {}


## Builds the meshes: while throwing, only the part on the wheel; afterwards the body with its 개완 lid and saucer.
func show_piece(piece: Dictionary, shape: Dictionary, part: String, step: String) -> void:
	var st := str(piece.get("state", "")) if step != "throw" else "wet"
	_pot_mat.set_shader_parameter("albedo", colour(piece, st))
	var key := "%s|%s|%s|%s|%s" % [piece.get("id", ""), shape, part, step, st]
	if key == _key:
		return
	_key = key
	var sid := str(piece.get("id", "new"))
	var gaiwan := str(piece.get("form", "")) == "gaiwan"
	var parts: Dictionary = piece.get("parts", {})
	if step == "throw" or step in ["dig", "wedge"]:
		pot.mesh = lid_mesh(shape, sid) if part == "lid" else lathe(PotteryWheel.profile(shape), shape, sid)
		pot.scale = Vector3.ONE
		_saucer_flat = part == "saucer"
		lid.visible = false
		saucer.visible = false
		return
	_saucer_flat = false
	var body: Dictionary = parts.get("body", piece.get("shape", shape)) if gaiwan else piece.get("shape", shape)
	var prof := PotteryWheel.profile(body)
	_body_h = 0.0
	for p: Vector2 in prof:
		_body_h = maxf(_body_h, p.y)
	pot.mesh = lathe(prof, body, sid)
	lid.visible = gaiwan and parts.has("lid") and step != "trim"
	saucer.visible = gaiwan and parts.has("saucer") and step != "trim"
	if lid.visible:
		lid.mesh = lid_mesh(parts.lid, sid)
	if saucer.visible:
		saucer.mesh = lathe(PotteryWheel.profile(parts.saucer), {}, sid)


## A 개완 lid: the wheel profile turned over and flattened, with a knob.
static func lid_mesh(shape: Dictionary, seed_id: String) -> ArrayMesh:
	var prof := PotteryWheel.profile(shape)
	var out := PackedVector2Array()
	var h := 0.0
	for p: Vector2 in prof:
		h = maxf(h, p.y)
	for i: int in range(prof.size() - 1, -1, -1):
		out.append(Vector2(prof[i].x * 1.02, (h - prof[i].y) * 0.35))
	var knob := PackedVector2Array([Vector2(0.0, h * 0.35 + 0.05), Vector2(0.035, h * 0.35 + 0.05), Vector2(0.03, h * 0.35), Vector2(0.0, h * 0.35)])
	var st := SurfaceTool.new()
	st.append_from(lathe(out, {}, seed_id), 0, Transform3D.IDENTITY)
	st.append_from(lathe(knob, {}, seed_id, 12), 0, Transform3D.IDENTITY)
	return st.commit()


## Where the piece sits for a step, and how (upside down while trimming, lowered into the tub while dipping).
func place(step: String, progress: float, pressing: bool, dt: float) -> void:
	_t += dt
	var n: String = STATION.get(step, "out")
	var at := surface(n)
	var basis := Basis.IDENTITY
	lump.visible = step in ["dig", "wedge"] or (step == "throw" and progress < 0.08)
	pot.visible = not lump.visible and step != "kiln"
	var sv := saucer.visible
	var lv := lid.visible
	match step:
		"dig":
			lump.position = surface("bank") + Vector3(0, 0.04, 0)
		"wedge":
			var push := 0.5 + 0.5 * sin(progress * 8.0 * TAU)
			lump.position = surface("board") + Vector3(0, 0.05, 0)
			lump.scale = Vector3(1.0 + 0.25 * push, 1.0 - 0.3 * push, 1.0 + 0.1 * push)
		"throw", "trim":
			_spin += dt * (9.0 if step == "throw" else 5.0)
			head.rotation.y = _spin
			lump.position = surface("wheel") + Vector3(0, 0.05, 0)
			lump.scale = Vector3.ONE
			basis = Basis(Vector3.UP, _spin)
			if step == "trim":
				basis = basis * Basis(Vector3.RIGHT, PI)
				at.y += _body_h * PIECE_SCALE
		"glaze":
			if pressing:
				at.y -= 0.16
		"open":
			_flash = maxf(0.0, _flash - dt * 0.6)
	var s := PIECE_SCALE
	var squash := 1.0
	if step == "throw":
		squash = lerpf(0.35, 1.0, clampf(progress * 3.0, 0.0, 1.0))  # the lump rises into a wall
		if _saucer_flat:
			squash *= 0.5
	var lift := 0.012 * s if sv else 0.0
	pot.transform = Transform3D(basis.scaled(Vector3(s, s * squash, s)), at + Vector3(0, lift, 0))
	lid.visible = lv and pot.visible
	saucer.visible = sv and pot.visible
	lid.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), at + Vector3(0, lift + _body_h * s * 0.92, 0))
	saucer.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(1.25, 0.5, 1.25) * s), at)
	_pot_mat.set_shader_parameter("emissive", Look.POT_FLASH * _flash)


## The kiln fire: glow 0..1 lights the mouth, smoke from the chimney while firing.
## `coal` (issue 4): glowing charcoal in the fire mouth.
func fire(glow: float, firing: bool, coal := false) -> void:
	if coal and _coal == null:
		_coal = Node3D.new()
		add_child(_coal)
		var m := ShaderMaterial.new()
		m.shader = MakingStage.PROP_SHADER
		m.set_shader_parameter("albedo", Color(0.1, 0.04, 0.03))
		m.set_shader_parameter("emissive", Color(1.0, 0.42, 0.12) * 1.8)
		for i in 7:
			var b := BoxMesh.new()
			b.size = Vector3(0.11, 0.06, 0.08)
			var mi := MeshInstance3D.new()
			mi.mesh = b
			mi.material_override = m
			mi.position = Vector3(cos(i * 0.9) * 0.12, 0.03 + (i % 2) * 0.03, sin(i * 0.9) * 0.08)
			mi.rotation = Vector3(0, i, 0.3)
			_coal.add_child(mi)
	if _coal:
		_coal.visible = coal and firing
		var at := _soot_center()
		var cam := get_viewport().get_camera_3d()
		var out := (cam.global_position - at) * Vector3(1, 0, 1) if cam else Vector3.ZERO
		_coal.global_position = at + out.normalized() * 0.12 + Vector3(0, -0.1, 0)  # at the glowing mouth's foot, toward the eye
	var flicker := 0.85 + 0.1 * sin(_t * 8.0) + 0.05 * sin(_t * 21.0)
	for m: ShaderMaterial in _mouth:
		m.set_shader_parameter("emissive", Look.TEA_PAN_FIRE * (glow * 1.6 * flicker if firing else 0.0))
	smoke.emitting = firing
	smoke.position = (props.kiln as Node3D).global_transform * Vector3(0, 1.5, 2.0)


## The glowing fire mouth's centre (world): the centre of the kiln surface that is one of `_mouth` (material "soot").
func _soot_center() -> Vector3:
	for n: Node in (props.kiln as Node3D).find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for i: int in mi.mesh.get_surface_count():
			if mi.get_surface_override_material(i) in _mouth:
				var box := AABB()
				var vs: PackedVector3Array = mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
				for k: int in vs.size():
					box = AABB(vs[k], Vector3.ZERO) if k == 0 else box.expand(vs[k])
				return mi.global_transform * box.get_center()
	return mouth_point()


func flash() -> void:
	_flash = 1.0


func hands(right: Vector3, left: Vector3, from_r: Vector3, from_l: Vector3, on: bool, dt: float) -> void:
	for h: Node3D in [hand_r, hand_l]:
		h.visible = on
	if not on:
		return
	var k := 1.0 - exp(-dt / 0.08)
	_hr = _hr.interpolate_with(MakingStage._hand_xf(right, from_r), k)
	_hl = _hl.interpolate_with(MakingStage._hand_xf(left, from_l), k)
	hand_r.transform = _hr
	hand_l.transform = Transform3D(_hl.basis * Basis.from_scale(Vector3(-1, 1, 1)), _hl.origin)
