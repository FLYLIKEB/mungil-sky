# New (issue 6, 눈에 보이는 재건 단계): no original function. The 빈 다실 on island 3 comes back in five
# stages that read without words: 불탄 기둥 → 뼈대 → 지붕 → 등불 → 사람.
class_name RebuildView
extends Node3D
## The stage is read from the save only (j.build 0..3 and j.finished), so a reload shows the same stage.
##   0 불탄 기둥: the charred posts (baked "hall broken/frame") smoulder: thin smoke and a few embers.
##   1 뼈대: fresh pale timber stands where the pillars will be, tied by beams and a ridge (the deck is baked).
##   2 지붕: the baked roof, walls and rail (soljae _show_hall). A second resident has come back.
##   3 등불: the lamps glow (warm lights and halos). A third resident.
##   4 사람: the first tea is drunk; 센리큐 and the visiting guests sit inside (soljae, TearoomGuests).
## From stage 1 residents stand in front of the hall, one more each stage. When a stage rises in play
## the camera steps back to the hall for RISE s: a dust burst, the new resident walks in, the lamps fade up.
## soljae keeps the baked meshes' visibility (_show_hall); this only adds to it.

const HELPERS: Array[String] = ["rower", "sanha", "daon"]  # 노 젓던 아이, 산하, 다온: not guests on the bench
## Where each helper stands (from the hall's fire, m) and where they walk in from.
const SPOTS := [Vector3(-2.3, 0, 1.5), Vector3(2.4, 0, 1.3), Vector3(-3.5, 0, 0.3)]
const FROM := Vector3(0.8, 0, 7.0)
const RISE := 3.0  # s the camera holds the hall after a stage rises
const WALK := 2.6  # s for a helper to walk in
const WOOD := Color(0.86, 0.71, 0.5)
const RISE_EYE := Vector3(0.6, 3.2, 13.5)  # from the fire: the whole hall and the people in front, on a phone

var fire := Vector3.ZERO
var living: ShaderMaterial
var stage := -1
var rise := 0.0  # counts down after a stage rose in play
var _built := false
var _smoke: Array[CPUParticles3D] = []
var _embers: CPUParticles3D
var _frame: Node3D
var _lamps: Array[OmniLight3D] = []
var _halos: Array[MeshInstance3D] = []
var _glow := 0.0
var _helpers: Array[Node3D] = []
var _walk: Array[float] = []  # per helper: 0 = at the door of the path, 1 = at the spot
var _t := 0.0


## Save → stage (0..4).
static func stage_of(j: Dictionary) -> int:
	var b := clampi(int(j.get("build", 0)), 0, 3)
	return 4 if b == 3 and Tour._t(j.get("finished")) else b


static func attach(b: BakedScene, at_fire: Vector3) -> RebuildView:
	var r := RebuildView.new()
	r.name = "재건 (rebuild)"
	r.fire = at_fire
	r.living = Cast._living_material(b)
	b.get_parent().add_child(r)
	return r


## hall = soljae._hall: role → the baked meshes ("broken", "frame", "pillar", "roof", "lamps" ...).
## cast: a resident stands here only once all their meetings are heard, and is then hidden at their own place
## (Cast.set_away); with meetings left they stay where they are and their spot here stays empty.
func update(dt: float, j: Dictionary, hall: Dictionary, cast: Cast = null) -> void:
	_t += dt
	if not _built:
		if hall.is_empty():
			return
		_build(hall)
	_panel = str(j.get("phase", "")) == "build"
	var s := stage_of(j)
	if s != stage:
		if stage >= 0 and s > stage:
			_rise()
		stage = s
		for i: int in _helpers.size():
			if i >= s:
				_walk[i] = 0.0
			elif rise <= 0.0:
				_walk[i] = 1.0  # loaded at this stage: already standing there
	rise = maxf(0.0, rise - dt)
	var on_ruin := stage == 0
	for p: CPUParticles3D in _smoke:
		p.emitting = on_ruin and is_inside_tree()
		p.visible = on_ruin
	_embers.emitting = on_ruin and is_inside_tree()
	_embers.visible = on_ruin
	_frame.visible = stage == 1
	_glow = move_toward(_glow, 1.0 if stage >= 3 else 0.0, dt / 1.5)
	for l: OmniLight3D in _lamps:
		l.visible = _glow > 0.0
		l.light_energy = 1.6 * _glow
	for h: MeshInstance3D in _halos:
		h.visible = _glow > 0.0
		h.transparency = 1.0 - _glow * (0.85 + 0.15 * sin(_t * 2.3 + h.position.x))
	for i: int in _helpers.size():
		var n := _helpers[i]
		n.visible = i < stage and (cast == null or cast.finished(HELPERS[i]))
		if cast:
			cast.set_away(HELPERS[i], n.visible)
		if not n.visible:
			continue
		_walk[i] = minf(1.0, _walk[i] + dt / WALK)
		var spot: Vector3 = fire + SPOTS[i]
		var start: Vector3 = spot + FROM * Vector3(-1.0 if SPOTS[i].x < 0.0 else 1.0, 1, 1)
		var at := start.lerp(spot, smoothstep(0.0, 1.0, _walk[i]))
		at.y = Terrain.height(3, at.x, at.z)
		var walking := _walk[i] < 1.0
		n.position = at + Vector3(0, absf(sin(_t * 9.0)) * 0.05 if walking else 0.0, 0)
		var face := (spot - start) if walking else (Vector3(0, 0, 1) + (fire - spot) * 0.15)  # walk in, then look out to the path
		n.rotation.y = lerp_angle(n.rotation.y, atan2(face.x, face.z), minf(1.0, dt * 6.0))
		n.scale = Vector3.ONE * (1.0 + (0.0 if walking else sin(_t * 1.7 + i) * 0.008))  # breath


func _rise() -> void:
	rise = RISE
	var dust := CPUParticles3D.new()
	_puff(dust, Color(0.8, 0.72, 0.6, 0.45), 0.6, 2.2, 1.6)
	dust.one_shot = true
	dust.explosiveness = 0.9
	dust.amount = 48
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(3.0, 0.3, 1.6)
	dust.position = fire + Vector3(0, 0.4, -1.6)
	add_child(dust)
	dust.emitting = true
	get_tree().create_timer(3.0).timeout.connect(dust.queue_free)


## The rise shot: the hall from the path, the helpers in front (soljae's ending view, a little closer).
func framing() -> bool:
	return rise > 0.0 or _panel


var _panel := false  # the repair panel is open (phase build): the hall stays in view, so a press changes it in place


func camera(cam: Camera3D, aspect: float) -> void:
	cam.global_position = fire + RISE_EYE * (Vector3.ONE if aspect < 0.8 else Vector3(1, 0.8, 0.6))
	cam.look_at(fire + Vector3(0, 1.3 if rise > 0.0 or aspect >= 0.8 else -0.6, -1.8), Vector3.UP)  # panel open on a phone: aim low, the hall sits above the panel


func state() -> Dictionary:
	var shown := 0
	for n: Node3D in _helpers:
		shown += 1 if n.visible else 0
	return {"stage": stage, "smoke": not _smoke.is_empty() and _smoke[0].visible, "frame": _frame != null and _frame.visible,
		"glow": snappedf(_glow, 0.01), "lamps": _lamps.size(), "helpers": shown, "rise": rise > 0.0,
		"walking": range(_helpers.size()).any(func(i: int) -> bool: return _helpers[i].visible and _walk[i] < 1.0)}


# ---- building ----------------------------------------------------------------

static func _box_of(nodes: Array) -> AABB:
	var box := AABB()
	var first := true
	for n: Variant in nodes:
		var g := n as VisualInstance3D
		if g == null:
			continue
		var b := g.global_transform * g.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _build(hall: Dictionary) -> void:
	_built = true
	# 0: smoke from the charred posts, embers at their feet
	var ruin := _box_of((hall.get("frame", []) as Array) + (hall.get("broken", []) as Array))
	for k: int in 3:
		var p := CPUParticles3D.new()
		_puff(p, Color(0.36, 0.36, 0.38, 0.6), 0.5, 0.6, 5.0)
		p.amount = 14
		p.gravity = Vector3(0.25, 0.12, 0)
		p.position = Vector3(lerpf(ruin.position.x + 0.5, ruin.end.x - 0.5, k / 2.0), ruin.end.y - 0.3, ruin.get_center().z + (k - 1) * 0.6)
		p.preprocess = p.lifetime  # never an un-emitted (black) puff on the first frame
		add_child(p)
		_smoke.append(p)
	_embers = CPUParticles3D.new()
	_puff(_embers, Color(1.0, 0.5, 0.15, 1.0), 0.06, 0.5, 1.6)
	_embers.amount = 18
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_embers.emission_box_extents = Vector3(ruin.size.x * 0.45, 0.1, ruin.size.z * 0.45)
	_embers.position = Vector3(ruin.get_center().x, ruin.position.y + 0.15, ruin.get_center().z)
	_embers.preprocess = _embers.lifetime
	add_child(_embers)
	# 1: fresh timber where the pillars go, beams round the top and a ridge
	_frame = Node3D.new()
	add_child(_frame)
	var wood := ShaderMaterial.new()
	wood.shader = MakingStage.PROP_SHADER  # the props' light and Toon bands (charcoal kiln, making stage)
	wood.set_shader_parameter("albedo", WOOD)
	var tops: Array[Vector3] = []
	var foot := 0.0
	var roof := _box_of(hall.get("roof", []))
	for n: Variant in hall.get("pillar", []):
		var b := _box_of([n])
		var at := Vector3(b.get_center().x, b.position.y, b.get_center().z)
		foot = at.y
		_beam(wood, at, at + Vector3(0, b.size.y, 0), 0.16)
		tops.append(at + Vector3(0, b.size.y, 0))
	tops.sort_custom(func(a: Vector3, c: Vector3) -> bool: return a.x < c.x)
	for i: int in tops.size() - 1:
		_beam(wood, tops[i], tops[i + 1], 0.13)
	if tops.size() >= 2:
		var back := roof.position.z + 0.4
		for e: Vector3 in [tops[0], tops[-1]]:
			_beam(wood, e, Vector3(e.x, e.y, back), 0.12)  # side beams back to the rear wall line
			_beam(wood, Vector3(e.x, foot, back), Vector3(e.x, e.y, back), 0.16)  # rear posts
		var ridge_y := roof.end.y - 0.15
		var mid_z := roof.get_center().z
		_beam(wood, Vector3(tops[0].x, ridge_y, mid_z), Vector3(tops[-1].x, ridge_y, mid_z), 0.14)
		for e: Vector3 in [tops[0], tops[-1]]:
			_beam(wood, e, Vector3(e.x, ridge_y, mid_z), 0.1)  # rafters up to the ridge
			_beam(wood, Vector3(e.x, e.y, back), Vector3(e.x, ridge_y, mid_z), 0.1)
	# 3: a warm light and a halo at each lamp cluster
	var spots: Array[Vector3] = []
	for n: Variant in hall.get("lamps", []):
		var c := _box_of([n]).get_center()
		if spots.all(func(s: Vector3) -> bool: return s.distance_to(c) > 1.2):
			spots.append(c)
	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo_mat.albedo_texture = MakingStage._puff()
	halo_mat.albedo_color = Color(1.0, 0.72, 0.36)
	for c: Vector3 in spots.slice(0, 6):
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.74, 0.42)
		l.omni_range = 3.2
		l.shadow_enabled = false
		l.position = c
		add_child(l)
		_lamps.append(l)
		var h := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.9, 0.9)
		q.material = halo_mat
		h.mesh = q
		h.position = c
		h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(h)
		_halos.append(h)
	# the residents who come back
	for id: String in HELPERS:
		var body := Node3D.new()
		body.name = id
		var scene := load("res://assets/cast/%s.glb" % id) as PackedScene
		body.visible = false
		add_child(body)  # in the tree first: Cast._dress adds the toon hull, which reads the global transform
		if scene:
			body.add_child(scene.instantiate())
			if living:
				Cast._dress(body, living)
		_helpers.append(body)
		_walk.append(0.0)


func _beam(mat: Material, a: Vector3, b: Vector3, w: float) -> void:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(w, w, maxf(0.01, a.distance_to(b)))
	box.material = mat
	m.mesh = box
	_frame.add_child(m)
	m.position = a.lerp(b, 0.5)
	if a.distance_to(b) > 0.001:
		m.look_at_from_position(m.position, b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.FORWARD)


static func _puff(p: CPUParticles3D, c: Color, size: float, rise_v: float, life: float) -> void:
	var m := QuadMesh.new()
	m.size = Vector2(size, size) * 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = MakingStage._puff()
	mat.albedo_color = c
	mat.vertex_color_use_as_albedo = true
	m.material = mat
	p.mesh = m
	p.local_coords = false
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = rise_v * 0.6
	p.initial_velocity_max = rise_v
	p.gravity = Vector3.ZERO
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 2.0))
	p.scale_amount_curve = grow

