# New (G2): a brewing set moved by Munggil's two hands, for camps whose bake has no teaware rig (b10 Tea.Ware
# poses the baked set only after patches/bake-teaware.patch; this one needs no re-bake). Follows b10's j.phase/j.clock.
class_name BrewStage
extends Node3D
## heat: the kettle warms on the fire (steam grows with j.heat) · steep: the kettle is lifted and hot water runs
## into the 개완, the lid goes on · pour: the 개완 tips over the cup (tea-coloured stream) · sip: the cup rises to the lips.
## Uses my fired 개완 (PotteryStage meshes) when j.brewWith.ware names one, otherwise a plain white one.
## setup() hides the baked kettle and the baked teaware on that camp's table so nothing is doubled.

const SCALE := 0.3  # PotteryWheel units → metres (same as PotteryStage.PIECE_SCALE)
const POUR_S := 1.5  # seconds of running water at the start of steep / pour

var fire := Vector3.ZERO
var kettle: Node3D
var gaiwan := Node3D.new()
var bowl := MeshInstance3D.new()
var lid := MeshInstance3D.new()
var saucer := MeshInstance3D.new()
var cup := MeshInstance3D.new()
var water_g := MeshInstance3D.new()  # liquid in the 개완
var water_c := MeshInstance3D.new()  # liquid in the cup
var stream := MeshInstance3D.new()
var steam := CPUParticles3D.new()
var hand_r: Node3D
var whisk: Node3D  # issue 9: the bamboo 차솔 (TeaTools), in his right hand while he whisks matcha
var hand_l: Node3D
var hidden: Array[Node3D] = []
var _ware_mat := ShaderMaterial.new()
var _liquid := ShaderMaterial.new()
var _stream_mat := ShaderMaterial.new()
var _hr := Transform3D()
var _hl := Transform3D()
var _t := 0.0
var _rim := 0.07  # 개완 rim radius (m)
var _h := 0.08  # 개완 body height (m)
var _cup_h := 0.045


func _ready() -> void:
	kettle = Node3D.new()  # props-tripo: the 찻자리's Tripo iron kettle (tool_kettle.glb) in the old kettle's frame:
	var iron := (load("res://assets/tea_tools/tool_kettle.glb") as PackedScene).instantiate() as Node3D
	iron.rotation.y = -PI / 2  # its spout (-X) to -Z, where the pour stream starts (0, 0.15, -0.22); the old kettle's spout was at +Z
	iron.position.y = 0.117  # its origin is the body's middle; the old kettle's was under the body
	kettle.add_child(iron)
	kettle.scale = Vector3.ONE * 1.5
	add_child(kettle)
	add_child(gaiwan)
	for m: MeshInstance3D in [bowl, lid, saucer]:
		gaiwan.add_child(m)
		m.material_override = _ware_mat
	for m: MeshInstance3D in [cup, water_g, water_c, stream]:
		add_child(m)
	gaiwan.remove_child(saucer)
	add_child(saucer)
	for m: ShaderMaterial in [_ware_mat, _liquid, _stream_mat]:
		m.shader = MakingStage.PROP_SHADER
	cup.material_override = _ware_mat
	var disc := CylinderMesh.new()
	disc.height = 0.003
	disc.radial_segments = 20
	water_g.mesh = disc
	water_c.mesh = disc
	water_g.material_override = _liquid
	water_c.material_override = _liquid
	var tube := CylinderMesh.new()
	tube.top_radius = 0.005
	tube.bottom_radius = 0.004
	tube.height = 1.0
	tube.radial_segments = 6
	stream.mesh = tube
	stream.material_override = _stream_mat
	_stream_mat.set_shader_parameter("albedo", Look.BREW_WATER)
	_setup_steam()
	var hand: PackedScene = load("res://assets/garden/hand.glb")
	hand_r = hand.instantiate()
	hand_l = hand.instantiate()
	add_child(hand_r)
	add_child(hand_l)
	var soot: Array[ShaderMaterial] = []
	MakingStage.relight(self, soot)
	TeaTools.ink(kettle)  # props-tripo: the common ink line on the kettle too
	whisk = TeaTools.make("whisk", self)
	whisk.visible = false
	for n: Node3D in [hand_r, hand_l, stream, water_g, water_c]:
		MakingStage.no_shadow(n)
	set_ware({})
	visible = false


## Camp `fire` (journey.js places[i].fire, world) and the baked scene whose kettle and table teaware this set replaces.
func setup(fire_at: Vector3, baked: Node) -> void:
	fire = fire_at
	for n: Node in baked.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var c := (mi.global_transform * mi.get_aabb()).get_center()
		var d := c - fire
		var on_hook := Vector2(d.x + 0.41, d.z).length() < 0.45 and d.y > 0.55 and d.y < 1.2  # camp.js kettle, lid, handle
		var on_table := d.x > 0.17 and d.x < 1.21 and absf(d.z) < 0.53 and d.y > 0.26 and d.y < 0.7  # teaware on the plank table
		if on_hook or on_table:
			mi.visible = false
			hidden.append(mi)
	visible = true
	steam.emitting = false
	update({}, 0.0, body(), Vector3.RIGHT)
	rest()


## [eye, target] for watching the brew (portrait phone): from the camp's south-west corner, clear of the lantern post.
func view() -> Array[Vector3]:
	var target := table() + Vector3(-0.05, 0.06, 0.2)
	return [target + Vector3(-0.72, 0.78, 0.95), target]


## Munggil's chest, sitting at the table on the camera side.
func body() -> Vector3:
	return table() + Vector3(-0.5, 0.08, 0.55)


func table() -> Vector3:
	return fire + Vector3(0.55, 0.245, 0.02)


func cup_rest() -> Vector3:
	return fire + Vector3(0.5, 0.245, 0.4)


func kettle_rest() -> Vector3:
	return fire + Vector3(-0.41, 0.3, 0.0)


## `piece`: a j.ware.pieces 개완 (or {} for a plain white one).
func set_ware(piece: Dictionary) -> void:
	var p := piece
	_chawan = str(p.get("form", "")) == "chawan"
	if _chawan:
		p = p.duplicate()
		p.parts = {"body": p.get("shape", _auto("chawan")), "lid": _auto("lid"), "saucer": _auto("saucer")}
	elif p.is_empty() or str(p.get("form", "")) != "gaiwan":
		p = {"id": "plain", "form": "gaiwan", "clay": "white", "glaze": "clear", "dip": 1.2, "state": "on_shelf", "marks": [],
			"parts": {"body": _auto("body"), "lid": _auto("lid"), "saucer": _auto("saucer")}}
	var parts: Dictionary = p.parts
	var sid := str(p.id)
	var prof := PotteryWheel.profile(parts.body)
	_h = 0.0
	_rim = 0.0
	for q: Vector2 in prof:
		_h = maxf(_h, q.y * SCALE)
		_rim = maxf(_rim, q.x * SCALE)
	bowl.mesh = PotteryStage.lathe(prof, parts.body, sid)
	lid.mesh = PotteryStage.lid_mesh(parts.lid, sid)
	saucer.mesh = PotteryStage.lathe(PotteryWheel.profile(parts.saucer), {}, sid)
	cup.mesh = PotteryStage.lathe(PotteryWheel.profile(_auto("cup")), {}, sid + "c")
	_cup_h = 0.0
	for q: Vector2 in PotteryWheel.profile(_auto("cup")):
		_cup_h = maxf(_cup_h, q.y * SCALE * 0.7)
	_ware_mat.set_shader_parameter("albedo", PotteryStage.colour(p))
	for m: MeshInstance3D in [bowl, lid, saucer]:
		m.scale = Vector3.ONE * SCALE
	saucer.scale = Vector3(1.25, 0.5, 1.25) * SCALE
	lid.visible = not _chawan  # a 다완 is one bowl: matcha is whisked and drunk in it
	saucer.visible = not _chawan
	cup.scale = Vector3(0.7, 0.7, 0.7) * SCALE


var _chawan := false


static func _auto(part: String) -> Dictionary:
	var a: Array = PotteryMaking.AUTO_SHAPE[part]
	return {"height": a[0], "wall": a[1], "flare": a[2], "warp": a[3]}


func _setup_steam() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = MakingStage._puff()
	q.material = m
	steam.mesh = q
	steam.amount = 16
	steam.lifetime = 1.4
	steam.direction = Vector3.UP
	steam.spread = 10.0
	steam.gravity = Vector3(0, 0.2, 0)
	steam.initial_velocity_min = 0.15
	steam.initial_velocity_max = 0.3
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.25, Color(1, 1, 1, 1.0))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	steam.color_ramp = fade
	steam.emitting = false
	add_child(steam)


## Per frame while a tea is open at this camp. `tea` = j.tea key; body_from = Munggil's chest (world).
func update(j: Dictionary, dt: float, body_from: Vector3, side: Vector3) -> void:
	_t += dt
	visible = true
	var phase := str(j.get("phase", ""))
	var c := float(j.get("clock", 0.0))
	var tea := str(j.get("tea", "green"))
	var tea_col := WaterDraw.tint(j, Color.from_string(str((Tea.CUPS.get(tea, ["#879d36"]) as Array)[0]), Color.OLIVE))  # issue 2: the jar's water shows in the liquor
	var g_at := table()
	var k_xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.5), kettle_rest())
	var g_basis := Basis.IDENTITY
	var g_pos := g_at
	var cup_pos := cup_rest()
	var cup_basis := Basis.IDENTITY
	var lid_on := not _chawan and phase in ["pour", "sip"] or (phase == "steep" and c > POUR_S + 0.5)
	var fill_g := 0.0
	var fill_c := 0.0
	var pour_from := Vector3.ZERO
	var pour_to := Vector3.ZERO
	var pour_col := Look.BREW_WATER
	var right := g_at + Vector3(-0.1, 0.03, 0.12)
	var left := cup_pos + Vector3(-0.08, 0.02, 0.06)
	match phase:
		"heat":
			right = kettle_rest() + Vector3(0.0, 0.5, 0.0)  # on the kettle handle, feeling the warmth
			steam.emitting = float(j.get("heat", 0)) > 55.0
		"steep":
			var up := _ease(clampf(c / 0.5, 0.0, 1.0)) * (1.0 - _ease(clampf((c - POUR_S) / 0.5, 0.0, 1.0)))
			var over := g_at + Vector3(-0.16, 0.2, 0.0)
			k_xf = Transform3D(Basis(Vector3.FORWARD, -0.8 * up).scaled(Vector3.ONE * 1.5), kettle_rest().lerp(over, up))
			right = k_xf * Vector3(0, 0.3, 0)
			if c < POUR_S and up > 0.6:
				pour_from = k_xf * Vector3(0, 0.15, -0.22)
				pour_to = g_at + Vector3(0, _h * 0.6, 0)
			fill_g = clampf(c / POUR_S, 0.0, 1.0) * 0.8
			pour_col = Look.BREW_WATER
			var steeped := clampf((c - POUR_S) / maxf(0.5, Tea.steep_target(j)), 0.0, 1.0)
			_liquid.set_shader_parameter("albedo", Look.BREW_WATER.lerp(tea_col, steeped))
			left = g_at + Vector3(-0.05, _h + 0.03, 0.08) if lid_on else lid_rest() + Vector3(0, 0.03, 0)
			steam.emitting = true
		"pour":
			var tip := _ease(clampf(c / 0.5, 0.0, 1.0)) * (1.0 - _ease(clampf((c - 1.9) / 0.4, 0.0, 1.0)))
			g_pos = g_at.lerp(cup_pos + Vector3(-0.04, 0.16, -0.08), tip)
			g_basis = Basis(Vector3.RIGHT, 1.2 * tip)  # tips toward the cup (+z)
			right = g_pos + Vector3(-0.02, _h * 0.9, 0)
			left = g_pos + Vector3(0.02, _h + 0.02, -0.03)
			fill_g = 0.8 * (1.0 - clampf(c / 1.85, 0.0, 1.0))
			fill_c = 0.85 * clampf(c / 1.85, 0.0, 1.0)
			if tip > 0.7 and c < 1.85:
				pour_from = g_pos + g_basis * Vector3(0, _h, _rim)
				pour_to = cup_pos + Vector3(0, _cup_h * 0.5, 0)
			pour_col = tea_col
			_liquid.set_shader_parameter("albedo", tea_col)
		"sip" when _chawan:
			var lift := _ease(clampf(c / 0.7, 0.0, 1.0)) * (1.0 - _ease(clampf((c - 2.2) / 0.4, 0.0, 1.0)))
			g_pos = g_at.lerp((body_from + Vector3(0, 0.38, 0)).lerp(g_at, 0.6), lift)  # both hands bring the bowl up
			g_basis = Basis(side, 0.35 * lift * clampf((c - 0.7) / 1.2, 0.0, 1.0))
			right = g_pos + side * (_rim * 0.9) + Vector3(0, _h * 0.4, 0)
			left = g_pos - side * (_rim * 0.9) + Vector3(0, _h * 0.4, 0)
			fill_g = 0.7 * (1.0 - clampf((c - 0.8) / 1.0, 0.0, 1.0))
			_liquid.set_shader_parameter("albedo", tea_col)
		"sip":
			var lift := _ease(clampf(c / 0.7, 0.0, 1.0)) * (1.0 - _ease(clampf((c - 2.2) / 0.4, 0.0, 1.0)))
			var lips := body_from + Vector3(0, 0.38, 0)
			# the cup rises to chest height in front of the lens (not into it) and tips a little, away from the camera
			cup_pos = cup_rest().lerp(lips.lerp(cup_rest(), 0.6), lift)
			cup_basis = Basis(side, 0.45 * lift * clampf((c - 0.7) / 1.2, 0.0, 1.0))
			right = cup_pos + Vector3(0.05, 0.02, 0)
			left = cup_pos + Vector3(-0.03, -0.01, 0.0)
			fill_c = 0.85 * (1.0 - clampf((c - 0.8) / 1.0, 0.0, 1.0))
			_liquid.set_shader_parameter("albedo", tea_col)
		"whisk":
			fill_g = 0.7
			_liquid.set_shader_parameter("albedo", tea_col)
			left = g_at - side * (_rim * 0.9) + Vector3(0, _h * 0.5, 0)  # one hand steadies the bowl
			right = g_at + Vector3(0.05 * cos(_t * 14.0), _h + 0.02, 0.03 * sin(_t * 14.0))
		_:
			steam.emitting = false
	kettle.transform = k_xf
	steam.position = k_xf * Vector3(0, 0.15, -0.25) if phase == "heat" else g_at + Vector3(0, _h + 0.02, 0)
	gaiwan.transform = Transform3D(g_basis, g_pos + Vector3(0, 0.015, 0))
	saucer.position = g_at
	if lid_on:
		lid.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * SCALE), Vector3(0, _h * 0.92, 0))
	else:
		lid.global_transform = Transform3D(Basis(Vector3.RIGHT, PI).scaled(Vector3.ONE * SCALE), lid_rest())  # upside down beside the 개완
	cup.transform = Transform3D(cup_basis.scaled(Vector3.ONE * 0.7 * SCALE), cup_pos)
	water_g.visible = fill_g > 0.02
	water_g.transform = gaiwan.transform * Transform3D(Basis.IDENTITY.scaled(Vector3(_rim * 1.7, 1, _rim * 1.7) * (0.6 + 0.3 * fill_g)), Vector3(0, _h * fill_g, 0))
	water_c.visible = fill_c > 0.02
	water_c.transform = Transform3D(cup_basis.scaled(Vector3(0.09, 1, 0.09) * (0.6 + 0.35 * fill_c)), cup_pos + cup_basis * Vector3(0, _cup_h * fill_c, 0))
	stream.visible = pour_to != Vector3.ZERO
	if stream.visible:
		_stream_mat.set_shader_parameter("albedo", pour_col)
		var d := pour_to - pour_from
		var wob := 1.0 + 0.15 * sin(_t * 30.0)
		var y := d.normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		stream.transform = Transform3D(Basis(x * wob, y * d.length(), x.cross(y) * wob), pour_from + d * 0.5)
	var k := 1.0 - exp(-dt / 0.1)
	_hr = _hr.interpolate_with(MakingStage._hand_xf(right, body_from + side * 0.2), k)
	_hl = _hl.interpolate_with(MakingStage._hand_xf(left, body_from - side * 0.2), k)
	hand_r.visible = true
	hand_l.visible = true
	hand_r.transform = _hr
	whisk.visible = phase == "whisk"
	if whisk.visible:
		whisk.transform = Transform3D(Basis.IDENTITY, right)  # upright on the point his hand circles over the bowl: the handle at his fingers, the tines 6 cm into the tea
	hand_l.transform = Transform3D(_hl.basis * Basis.from_scale(Vector3(-1, 1, 1)), _hl.origin)


func lid_rest() -> Vector3:
	return table() + Vector3(0.0, 0.025, -0.17)


static func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


## The tea closed: put everything back (the baked set stays hidden; this one stays on the table).
func rest() -> void:
	hand_r.visible = false
	hand_l.visible = false
	stream.visible = false
	steam.emitting = false
