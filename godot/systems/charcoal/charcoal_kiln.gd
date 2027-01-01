# issue 4: 숯 굽기 (no original: new feature). An earthen charcoal kiln (숯가마) on 솔재 by the pines: a felled
# pine's timber goes in, the fire burns with thick white smoke that thins to blue, the mouth is sealed, and
# 문길 takes out a basket of charcoal. The hall's hearth and the pottery kiln burn one piece each when they have
# it (the hearth heats faster, the kiln's fire holds its colour longer); without charcoal nothing changes.
class_name CharcoalKiln
extends Node3D
## attach(parent) once. Per frame: update(dt, player, journey, hearth, brewing), pose(rig) after the rig,
## camera(cam, aspect) while busy(). use(player, journey) on E / #use / the tour's "use".
## Rules are static (no nodes): frame, near, spare, can_burn, record, spend, spot, pine_spot.

const ISLAND := 0
const AT := Vector2(-5.4, 4.5)  # 솔재's south-west yard: flat, clear of the camp, spring, den, pines and the 찻자리 (charcoal_check)
const STAND := Vector3(-0.6, 0, 1.4)  # where he stands: in front and to the left of the mouth (the camera sees both), facing it
const MOUTH := Vector3(0, 0, 1.0)
const HEARTH_AT := Vector3(0.35, 0.0, 0.62)  # the glowing pieces at the hearth's front edge, by the kettle: in the tea camera's frame (Tea.camera)
const REACH := 1.9
const YIELD := 3  # pieces of charcoal from one timber
const HALL_TIMBER := 3  # the hall's rebuild needs three (soljae _repair): those are never burnt
## the scene's beats (s): logs in, lit, burning (smoke white → blue), sealed, opened, charcoal out, done
const LOAD := 2.6
const LIGHT := 3.6
const SEAL := 9.4
const OPEN := 11.4
const TAKE := 12.4
const DONE := 14.6

var stage := ""  # "" | burn
var _age := 0.0
var _at := Transform3D()
var _logs: Node3D  # the bundle in his arms, then in the mouth
var _door: Node3D
var _mouth_glow: MeshInstance3D
var _flames: CPUParticles3D
var _smoke: CPUParticles3D
var _smoke_mat: StandardMaterial3D
var _basket: Node3D
var _lumps: Array[MeshInstance3D] = []  # the basket's charcoal (the count, drawn)
var _hearth: Node3D  # glowing pieces in the hall's hearth while a cup is heated on charcoal
var _mats := {}


static func frame() -> Transform3D:
	var p := Vector3(AT.x, Terrain.height(ISLAND, AT.x, AT.y), AT.y)
	var a := Terrain.island(ISLAND)
	return Transform3D(Basis(Vector3.UP, atan2(a.x - p.x, a.z - p.z)), p)  # +Z (the mouth) towards the island's middle


## The dome as a scenery box (Player.solids): he walks round it.
static func solid() -> Dictionary:
	var f := frame()
	return {"x": f.origin.x, "z": f.origin.z, "c": 1.0, "s": 0.0, "w": 0.95, "d": 0.95, "bottom": f.origin.y - 0.5, "top": f.origin.y + 1.35}


static func near(p: Object) -> bool:
	if int(p.get("ground")) != ISLAND:
		return false
	var at := frame() * STAND
	return Vector2(float(p.get("x")) - at.x, float(p.get("z")) - at.z).length() < REACH and absf(float(p.get("y")) - at.y) < 2.0


## Timber beyond what the hall still needs.
static func spare(j: Dictionary) -> int:
	return int(j.get("timber", 0)) - maxi(0, HALL_TIMBER - int(j.get("build", 0)))


static func can_burn(j: Dictionary) -> bool:
	return not j.is_empty() and str(j.get("phase", "")) == "" and spare(j) >= 1


static func record(j: Dictionary) -> void:
	j.timber = int(j.get("timber", 0)) - 1
	j.charcoal = int(j.get("charcoal", 0)) + YIELD


## The hearth or the pottery kiln takes one piece: true when there was one.
static func spend(j: Dictionary) -> bool:
	if int(j.get("charcoal", 0)) <= 0:
		return false
	j.charcoal = int(j.charcoal) - 1
	return true


## The tour's "숯 · 굽기": the kiln, when there is timber to spare.
static func spot(j: Dictionary, home: int) -> Variant:
	if home != ISLAND or not can_burn(j):
		return null
	var at := frame() * STAND
	return {"x": at.x, "z": at.z, "act": "use"}


## The tour's "숯 · 나무": when there is no timber to spare and the hall is built, a standing pine on this island
## (one heavy stroke fells it: soljae _chop). `pines`: Obstacles.pines.
static func pine_spot(j: Dictionary, home: int, pines: Array) -> Variant:
	if home != ISLAND or spare(j) >= 1 or int(j.get("build", 0)) < HALL_TIMBER:
		return null
	var a := Terrain.island(home)
	for t: Dictionary in pines:
		if not bool(t.felled) and int(t.id) / 2 == home:
			var to := Vector2(a.x - float(t.x), a.z - float(t.z)).normalized()
			return {"x": float(t.x) + to.x * 0.6, "z": float(t.z) + to.y * 0.6, "act": "heavy"}  # at the trunk: the tour stops within 1.2 m, the chop reaches 2.1
	return null


# ---- nodes -----------------------------------------------------------------

static func attach(parent: Node) -> CharcoalKiln:
	var k := CharcoalKiln.new()
	k.name = "숯가마 (issue 4)"
	parent.add_child(k)
	return k


func _m(c: Color, glow := 0.0) -> ShaderMaterial:
	var key := c.to_html() + str(glow)
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = MakingStage.PROP_SHADER
		m.set_shader_parameter("albedo", c)
		if glow > 0.0:
			m.set_shader_parameter("emissive", Color(1.0, 0.42, 0.12) * glow)
		_mats[key] = m
	return _mats[key]


func _part(parent: Node3D, mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
	mi.scale = sc
	parent.add_child(mi)
	return mi


func _sphere(r: float, h: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h
	return s


func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


func _puffs(amount: int, life: float, size: float, ramp: Gradient) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = amount
	c.lifetime = life
	c.preprocess = life  # every particle has been emitted once: a never-emitted one draws as a black square at the emitter
	c.emitting = true  # update() turns it off on the first frame
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = MakingStage._puff()  # a soft round puff, not the quad's square
	q.material = sm
	c.mesh = q
	c.direction = Vector3.UP
	c.color_ramp = ramp
	return c


func _ready() -> void:
	_at = frame()
	var kiln := Node3D.new()
	kiln.transform = _at
	add_child(kiln)
	var earth := Color(0.52, 0.38, 0.27)
	var dark := Color(0.08, 0.07, 0.07)
	_part(kiln, _sphere(1.05, 1.5), _m(earth), Vector3(0, 0.15, 0), Vector3.ZERO, Vector3(1, 0.85, 1))  # the earthen dome
	_part(kiln, WaterDraw._cyl(1.12, 1.18, 0.22, 16), _m(Color(0.45, 0.42, 0.38)), Vector3(0, 0.11, 0))  # its stone footing
	_part(kiln, WaterDraw._cyl(0.13, 0.16, 0.55, 8), _m(earth), Vector3(0, 0.0, -0.75) + Vector3(0, 0.95, 0))  # the chimney at the back
	_part(kiln, _box(0.62, 0.52, 0.3), _m(Color(0.42, 0.3, 0.22)), Vector3(0, 0.3, 0.88))  # the mouth's frame
	_part(kiln, _box(0.44, 0.38, 0.05), _m(dark), Vector3(0, 0.3, 1.02))  # the mouth (dark inside)
	_mouth_glow = _part(kiln, _box(0.4, 0.34, 0.04), _m(Color(0.2, 0.05, 0.02), 2.2), Vector3(0, 0.29, 1.03))
	_mouth_glow.visible = false
	_door = Node3D.new()
	kiln.add_child(_door)
	_part(_door, _box(0.56, 0.46, 0.07), _m(Color(0.5, 0.48, 0.45)), Vector3.ZERO)  # a flat stone that seals the mouth
	_door.position = Vector3(0.62, 0.25, 1.12)
	_door.rotation.y = 0.5
	var woodpile := Color(0.45, 0.3, 0.18)
	for i in 5:  # a stack of split pine by the kiln (the wood that comes in), ends to the front
		_part(kiln, WaterDraw._cyl(0.07, 0.07, 0.7, 7), _m(woodpile), Vector3(-1.5 + (i % 3) * 0.15 + (i / 3) * 0.07, 0.08 + (i / 3) * 0.13, 0.1), Vector3(PI / 2, 0, 0))
	_logs = Node3D.new()
	_logs.visible = false
	add_child(_logs)
	for i in 3:
		_part(_logs, WaterDraw._cyl(0.065, 0.065, 0.62, 7), _m(woodpile), Vector3((i - 1) * 0.13, (i % 2) * 0.08, 0), Vector3(PI / 2, 0, 0))
	var fire := Gradient.new()
	fire.set_color(0, Color(1.0, 0.85, 0.35, 0.95))
	fire.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	_flames = _puffs(28, 0.7, 0.14, fire)
	_flames.position = Vector3(0, 0.3, 1.05)
	_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_flames.emission_box_extents = Vector3(0.18, 0.06, 0.02)
	_flames.spread = 10.0
	_flames.gravity = Vector3(0, 1.2, 0)
	_flames.initial_velocity_min = 0.3
	_flames.initial_velocity_max = 0.6
	_flames.scale_amount_min = 0.6
	_flames.scale_amount_max = 1.6
	kiln.add_child(_flames)
	var smoke := Gradient.new()
	smoke.set_color(0, Color(0.92, 0.92, 0.9, 0.7))
	smoke.set_color(1, Color(0.85, 0.87, 0.9, 0.0))
	_smoke = _puffs(48, 4.5, 0.7, smoke)
	_smoke_mat = (_smoke.mesh as QuadMesh).material as StandardMaterial3D
	_smoke.position = Vector3(0, 1.3, -0.75)
	_smoke.spread = 14.0
	_smoke.gravity = Vector3(0.15, 0.35, 0)
	_smoke.initial_velocity_min = 0.6
	_smoke.initial_velocity_max = 0.9
	_smoke.scale_amount_min = 0.7
	_smoke.scale_amount_max = 2.4
	kiln.add_child(_smoke)
	_basket = Node3D.new()
	_basket.position = Vector3(1.0, 0.42, 1.3)
	kiln.add_child(_basket)
	_part(kiln, WaterDraw._cyl(0.2, 0.23, 0.42, 9), _m(Color(0.4, 0.29, 0.19)), Vector3(1.0, 0.21, 1.3))  # a stump, the basket on it above the grass
	_part(_basket, WaterDraw._cyl(0.2, 0.15, 0.18, 12), _m(Color(0.66, 0.55, 0.33)), Vector3(0, 0.09, 0))  # the basket (대바구니)
	for i in 9:
		var l := _part(_basket, _box(0.09, 0.06, 0.07), _m(Color(0.05, 0.05, 0.06)), Vector3(((i % 3) - 1) * 0.09, 0.19 + (i / 3) * 0.045, ((i / 3) % 2) * 0.05 - 0.03), Vector3(0, i * 0.7, 0.2))
		_lumps.append(l)
	_hearth = Node3D.new()
	_hearth.visible = false
	add_child(_hearth)
	for i in 8:
		_part(_hearth, _box(0.1, 0.06, 0.08), _m(Color(0.1, 0.04, 0.03), 1.6 + 0.3 * (i % 2)), Vector3(cos(i * 0.8) * 0.13, 0.02 + (i % 2) * 0.035, sin(i * 0.8) * 0.1), Vector3(0, i, 0.3))


func busy() -> bool:
	return stage != ""


func use(p: Object, j: Dictionary) -> bool:
	if stage != "":
		return true
	if not can_burn(j) or not near(p):
		return false
	stage = "burn"
	_age = 0.0
	_door.position = Vector3(0.62, 0.25, 1.12)
	_door.rotation.y = 0.5
	_stand(p)
	_cue("chop")
	return true


func _stand(p: Object) -> void:
	var at := _at * STAND
	var m := _at * MOUTH
	p.set("x", at.x)
	p.set("z", at.z)
	p.set("vx", 0.0)
	p.set("vz", 0.0)
	p.set("heading", atan2(m.x - at.x, m.z - at.z))  # facing the mouth


## For the sound state: how far the player is from a fire that burns here (INF when cold).
func fire_dist(p: Object) -> float:
	if stage == "" or _age < LIGHT - 0.6 or _age > SEAL:
		return INF
	return Vector3(float(p.get("x")), float(p.get("y")), float(p.get("z"))).distance_to(_at * Vector3(0, 0.3, 1.0))


## `hearth`: the hall's hearth (world); `coal`: a cup there heats on charcoal now.
func update(dt: float, p: Object, j: Dictionary, hearth: Vector3, coal: bool) -> void:
	var n := int(j.get("charcoal", 0)) if not j.is_empty() else 0
	for i in _lumps.size():
		_lumps[i].visible = i < n
	_basket.visible = n > 0 or (stage != "" and _age > OPEN)
	_hearth.visible = coal
	_hearth.position = hearth + HEARTH_AT
	_flames.visible = stage != "" and _age > LIGHT - 0.7  # from its own start: the preprocessed puffs (see _puffs) never show
	_smoke.visible = stage != "" and _age > LIGHT - 0.1
	if stage == "":
		_flames.emitting = false
		_smoke.emitting = false
		_mouth_glow.visible = false
		return
	_stand(p)
	var was := _age
	_age += dt
	# logs: from his arms (in front of his chest) into the mouth
	var arms := _at * (STAND + (MOUTH - STAND).normalized() * 0.35 + Vector3(0, 0.95, 0))
	var mouth := _at * Vector3(0, 0.32, 0.95)
	var k := clampf((_age - 0.9) / (LOAD - 0.9), 0.0, 1.0)
	_logs.visible = _age < LOAD
	_logs.global_transform = Transform3D(_at.basis, arms.lerp(mouth, k * k * (3.0 - 2.0 * k)))
	var burning := _age > LIGHT - 0.6 and _age < SEAL
	_flames.emitting = burning
	_flames.amount = 28
	_mouth_glow.visible = _age > LIGHT - 0.6 and _age < OPEN + 0.6
	_smoke.emitting = _age > LIGHT and _age < OPEN
	var thin := clampf((_age - LIGHT) / (SEAL - LIGHT), 0.0, 1.0)  # white, thick smoke → thin blue (the wood has turned)
	var ramp := _smoke.color_ramp
	ramp.set_color(0, Color(0.93, 0.93, 0.9, 0.75).lerp(Color(0.62, 0.7, 0.86, 0.35), thin) if _age < SEAL else Color(0.62, 0.7, 0.86, 0.15))
	_smoke.scale_amount_max = lerpf(2.6, 1.3, thin)
	# the stone door: slid over the mouth to seal it, then off again
	var shut := clampf((_age - SEAL) / 0.8, 0.0, 1.0) * clampf((OPEN + 0.6 - _age) / 0.6, 0.0, 1.0)
	_door.position = Vector3(0.62, 0.25, 1.12).lerp(Vector3(0, 0.3, 1.08), shut)
	_door.rotation.y = lerpf(0.5, 0.0, shut)
	if was < LIGHT - 0.6 and _age >= LIGHT - 0.6:
		_cue("build")  # the fire catches
	if was < SEAL and _age >= SEAL:
		_cue("seal")
	if was < TAKE and _age >= TAKE:
		record(j)
		_cue("pick")
	if _age >= DONE:
		stage = ""


func _cue(name: String) -> void:
	var audio := get_tree().root.get_node_or_null("Audio") if is_inside_tree() else null
	if audio:
		audio.call("cue", name)


## Both arms hold the bundle out in front while loading; a reach into the mouth when the charcoal comes out.
func pose(rig: HeroRig) -> void:
	if stage == "" or rig == null or rig.pivot == null:
		return
	var hold := clampf(minf(_age / 0.4, (LOAD - _age) / 0.3), 0.0, 1.0)
	var reach := clampf(minf((_age - OPEN) / 0.5, (TAKE + 0.4 - _age) / 0.4), 0.0, 1.0)
	var bend := reach * 0.55
	rig.pivot.rotation.x = lerpf(rig.pivot.rotation.x, bend, maxf(hold, reach))
	for l: Dictionary in rig.limbs:
		var s := float(l.s)
		var arm := l.arm as Node3D
		var aim := Vector3(s * 0.12, -0.1, 0.99).normalized() if hold > 0.0 else Vector3(s * 0.08, -0.55, 0.83).normalized()
		arm.quaternion = arm.quaternion.slerp(HeroRig._arc_q(HeroRig.DOWN, aim), maxf(hold, reach))


func focus() -> Vector3:
	return _at * Vector3(0, 0.0, 0.8)


## From the side and a little back: the kiln, its mouth and fire, 문길, and the smoke climbing the narrow frame.
func camera(cam: Camera3D, aspect: float) -> void:
	var portrait := aspect < 1.0
	var eye := _at * (Vector3(1.9, 2.5, 6.9) if portrait else Vector3(3.0, 1.8, 4.8))  # front-right: the mouth, him at its left, the basket at its right
	var look := _at * Vector3(-0.25, 1.15 if portrait else 0.8, 0.6)
	cam.global_position = eye
	cam.look_at(look, Vector3.UP)


func state() -> Dictionary:
	return {"stage": stage, "age": snappedf(_age, 0.01)}
