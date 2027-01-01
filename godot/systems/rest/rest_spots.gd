# New (issue 11: 쉬는 자리, no original function). A 평상 under a thatched 처마 on 솔재's north rim, where 문길 sits
# cross-legged and looks out over the cliff, the waterfall and the village (owner-target-1: the seated cup under the eave).
# #use beside it sits him down (no words: a picture of the shelter); any press, the stick or #use again stands him up at
# once. While he sits he breathes, looks about, lifts his face to the sky now and then; the fox sits at his feet.
# Under the roof the day's rain does not fall on him: it falls all round the shelter and drips off the eaves.
# The tour sits here once a lap ("쉼 · 솔재 평상"), a few breaths, then goes on.
# Already in the game and not made again: the 다원's 툇마루 (railed, the inn's floor) and the hall's deck on the tearoom island.
# The body: his point (player x, z) stays on the grass in front of the platform, outside its box (so the walls never push
# him); the pose lifts and draws the rig back onto the cushion.
class_name RestSpots
extends Node3D

const GLB := "res://assets/rest/rest_shelter.glb"
const ISLAND := 0
const AT := Vector3(0.6, PI, -6.7)  # x, turn, z on 솔재: the shelter's +Z (where he looks) faces north, over the rim (2.5 m of grass in front)
const SEAT := Vector3(-0.25, 0.0, 0.82)  # his point in the shelter's frame: on the grass, 0.27 m in front of the platform
const HIPS := Vector3(0.0, 0.54, -0.66)  # the rig's pivot (hip joint) from his point, in his frame: on the cushion (its top 0.48), back over it
const REACH := 1.6  # m from his point
const SIT_IN := 0.7  # s to sit down (a hop up and back)
const STAND := 0.25  # s to stand
const TOUR_REST := 7.0  # s the tour sits
const EAVE := Vector2(1.9, 1.55)  # the roof's half size (RestSpots.under_roof, rain)
const EAVE_Y := 2.3
const BOXES := [[0.0, -0.1, 0.95, 0.65, 0.42], [-1.35, -1.0, 0.1, 0.1, 2.5], [1.35, -1.0, 0.1, 0.1, 2.5], [-1.35, 1.0, 0.1, 0.1, 2.5], [1.35, 1.0, 0.1, 0.1, 2.5]]  # x, z, half w, half d, top: the platform and the four posts

var auto := false  # the tour sat him down: it waits (soljae _held) until he stands
var _on := false
var _b := 0.0  # 0 standing .. 1 seated
var _age := 0.0
var _t := 0.0
var _shelter: Node3D
var _rain: Array[CPUParticles3D] = []
var _raining := false


static func frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, AT.y), Vector3(AT.x, Terrain.height(ISLAND, AT.x, AT.z), AT.z))


static func seat() -> Vector3:
	return frame() * SEAT


static func attach(parent: Node, baked: Node = null) -> RestSpots:
	var r := RestSpots.new()
	r.name = "쉬는 자리 (issue 11)"
	parent.add_child(r)
	r._build()
	GrassField.bare(baked, "rest", bare_box())
	return r


## The meadow (GrassField) leaves the 평상 and the grass before him bare: no blade through the planks, his lap or the
## seated view. ponytail: the shader box is axis-aligned, right for AT.y = PI (or 0, +-PI/2); a slanted shelter wants a turned box.
const BARE := Rect2(-1.5, -1.1, 3.0, 3.3)  # x, z in the shelter's frame: the roof's width, from behind the platform to past the front eave
static func bare_box() -> Rect2:
	var f := frame()
	var out := Rect2()
	for i: int in 4:
		var c := f * Vector3(BARE.position.x + BARE.size.x * float(i & 1), 0.0, BARE.position.y + BARE.size.y * float(i >> 1))
		out = Rect2(c.x, c.z, 0.0, 0.0) if i == 0 else out.expand(Vector2(c.x, c.z))
	return out


func _build() -> void:
	_shelter = (load(GLB) as PackedScene).instantiate() as Node3D
	_shelter.name = "rest_shelter"
	_shelter.transform = frame()
	add_child(_shelter)
	MakingStage.relight(_shelter, [])
	if _shelter.is_inside_tree():  # the common outline (Toon._add_hull), as PathProps.make
		TeaTools.ink(_shelter)
	else:
		_shelter.ready.connect(TeaTools.ink.bind(_shelter), CONNECT_ONE_SHOT)
	# the rain round the roof (four sheets outside the eaves) and the drips off its edges
	for s: Array in [[Vector3(0, 0, EAVE.y + 2.6), Vector3(EAVE.x + 4.5, 0.3, 2.5)], [Vector3(0, 0, -EAVE.y - 2.6), Vector3(EAVE.x + 4.5, 0.3, 2.5)],
			[Vector3(EAVE.x + 2.6, 0, 0), Vector3(2.5, 0.3, EAVE.y)], [Vector3(-EAVE.x - 2.6, 0, 0), Vector3(2.5, 0.3, EAVE.y)]]:
		var c := _fall(500, 0.6, Vector2(0.025, 0.7), Color(0.8, 0.86, 0.96, 0.6), 15.0)
		c.position = (s[0] as Vector3) + Vector3(0, 8.0, 0)
		c.emission_box_extents = s[1]
		_rain.append(c)
	for s: Array in [[Vector3(0, 0, EAVE.y), Vector3(EAVE.x, 0.02, 0.03)], [Vector3(0, 0, -EAVE.y), Vector3(EAVE.x, 0.02, 0.03)],
			[Vector3(EAVE.x, 0, 0), Vector3(0.03, 0.02, EAVE.y)], [Vector3(-EAVE.x, 0, 0), Vector3(0.03, 0.02, EAVE.y)]]:
		var d := _fall(60, 0.7, Vector2(0.015, 0.22), Color(0.85, 0.9, 0.98, 0.5), 1.5)
		d.position = (s[0] as Vector3) + Vector3(0, EAVE_Y - 0.05, 0)
		d.emission_box_extents = s[1]
		_rain.append(d)


func _fall(amount: int, life: float, size: Vector2, col: Color, speed: float) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = amount
	c.lifetime = life
	c.preprocess = life  # every drop emitted once (a never-emitted one draws black, as WeatherView)
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	c.direction = Vector3(0, -1, 0)
	c.spread = 2.0
	c.initial_velocity_min = speed
	c.initial_velocity_max = speed * 1.15
	c.gravity = Vector3(0, -9.8, 0)
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	m.albedo_color = col
	q.material = m
	c.mesh = q
	c.visible = false
	c.emitting = false
	_shelter.add_child(c)
	return c


## Walls: the platform and the posts for him (Obstacles boxes), the same as circles for the animals (FoxSpace).
static func solids() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f := frame()
	var c := cos(AT.y)
	var s := sin(AT.y)
	for b: Array in BOXES:
		var p := f * Vector3(b[0], 0.0, b[1])
		out.append({"x": p.x, "z": p.z, "c": c, "s": s, "w": b[2], "d": b[3], "bottom": f.origin.y - 0.2, "top": f.origin.y + float(b[4])})
	return out


static func circles() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for b: Dictionary in solids():
		out.append(Vector4(b.x, b.z, maxf(b.w, b.d) + 0.1, b.top - b.bottom))
	return out


static func near(p: Object) -> bool:
	var at := seat()
	return int(p.get("ground")) == ISLAND and Vector2(float(p.get("x")) - at.x, float(p.get("z")) - at.z).length() < REACH


## Under the thatch (the eaves' footprint, inset a little).
static func under_roof(p: Object) -> bool:
	if int(p.get("ground")) != ISLAND:
		return false
	var l := frame().affine_inverse() * Vector3(float(p.get("x")), 0.0, float(p.get("z")))
	return absf(l.x) < EAVE.x - 0.1 and absf(l.z) < EAVE.y - 0.1 and float(p.get("y")) < frame().origin.y + 1.0


func sitting() -> bool:
	return _on


## soljae _held: the tour waits while it has him sitting.
func busy() -> bool:
	return _on and auto


func can_sit(p: Object) -> bool:
	return not _on and near(p) and int(p.get("ground")) == ISLAND and not bool(p.get("swim"))


## #use / E: sit down beside the platform, or stand up if sitting. by_tour: the tour pressed it.
func use(p: Object, by_tour := false) -> bool:
	if _on:
		stand()
		return true
	if not can_sit(p):
		return false
	_on = true
	auto = by_tour
	_age = 0.0
	_place(p)
	var audio := get_tree().root.get_node_or_null("Audio") if is_inside_tree() else null
	if audio:
		audio.call("cue", "lid")  # an existing soft knock (the sound is chosen last, by a person)
	return true


func stand() -> void:
	_on = false
	auto = false


func _place(p: Object) -> void:
	var at := seat()
	p.set("x", at.x)
	p.set("z", at.z)
	p.set("vx", 0.0)
	p.set("vz", 0.0)
	p.set("heading", AT.y)  # looking out (+Z of the shelter)


## Per frame, after the player moved. stick: the player's stick (GameInput.move_vector()); tour: the tour is running.
func update(dt: float, p: Object, tour: bool, stick: Vector2, raining: bool) -> void:
	_t += dt
	if _on:
		_age += dt
		if auto and not tour:
			auto = false  # he was handed over: now his stick stands him up
		if (auto and _age > TOUR_REST) or (not auto and stick.length() > 0.3 and _age > 0.15):
			stand()
		else:
			_place(p)
	_b = move_toward(_b, 1.0 if _on else 0.0, dt / (SIT_IN if _on else STAND))
	_raining = raining
	var here := int(p.get("ground")) == ISLAND and Vector2(float(p.get("x")) - AT.x, float(p.get("z")) - AT.z).length() < 9.0
	for c in _rain:
		var show := raining and here and not (_on and (c == _rain[1] or c == _rain[5]))  # seated, the camera stands behind him in the back sheet, the back drips between: near the lens a drop draws as a bar
		c.visible = show
		c.emitting = show and c.is_inside_tree()


## The seated pose on top of HeroRig's frame: cross-legged on the cushion, hands on the knees, alive.
func pose(rig: HeroRig) -> void:
	if rig == null or rig.pivot == null or _b <= 0.0:
		return
	var b := _b * _b * (3.0 - 2.0 * _b)
	var hop := sin(PI * clampf(_age / SIT_IN, 0.0, 1.0)) * 0.12 if _on else 0.0  # a small hop up onto the platform
	rig.pivot.position = rig.pivot.position.lerp(Vector3(0.0, HIPS.y + hop, HIPS.z), b)
	rig.pivot.rotation = rig.pivot.rotation.lerp(Vector3.ZERO, b)
	var breath := sin(_t * 1.5)
	var look := 0.38 * sin(_t * 0.29) + 0.12 * sin(_t * 0.83 + 1.0)  # slow looks left and right
	var sky := maxf(0.0, sin(_t * 0.21 - 1.2)) ** 6  # now and then the face lifts to the sky
	rig.torso.rotation = rig.torso.rotation.lerp(Vector3(0.07 + 0.02 * breath, look * 0.25, 0.0), b)
	rig.head.rotation = rig.head.rotation.lerp(Vector3(0.05 - 0.35 * sky + 0.015 * breath, look, 0.03 * sin(_t * 0.5)), b)
	for l: Dictionary in rig.limbs:
		var s := float(l.s)
		(l.leg as Node3D).rotation = (l.leg as Node3D).rotation.lerp(Vector3(-PI / 2, 0.0, s * 0.95), b)  # thighs level, forward and out along the cushion
		(l.knee as Node3D).rotation = (l.knee as Node3D).rotation.lerp(Vector3(0.0, 0.0, -s * 2.72), b)  # shins swung in round the upright, crossing in front
		var pl := l.pleats as Node3D
		pl.rotation = pl.rotation.lerp(Vector3.ZERO, b)  # the hakama along the level thigh, not hanging through the planks
		pl.scale = Vector3.ONE.lerp(Vector3(1.0, 0.5, 1.0), b)  # to the knee: past it they would run down into the planks
		var arm := l.arm as Node3D
		var knee := Vector3(s * 0.38, 0.04, 0.26 + 0.01 * breath)  # the hand on the knee, in the torso's frame
		arm.quaternion = arm.quaternion.slerp(HeroRig._arc_q(HeroRig.DOWN, (knee - arm.position).normalized()), b)
	for panel in rig.skirts:
		panel.rotation.x = lerpf(panel.rotation.x, 1.5, b)  # the coat's front laid over his lap (level, above the planks)


## The fox at his feet, on the grass to his left, looking out with him.
func fox_seat() -> Dictionary:
	var at := frame() * Vector3(-0.85, 0.0, 1.15)  # on the grass at his left, between the post and the platform's corner
	return {"x": at.x, "z": at.z, "yaw": AT.y}


func focus() -> Vector3:
	return frame() * (SEAT + Vector3(0.0, 0.9, HIPS.z))


## Seated: first from the front at his right (him under the eave, the shelter round him), then round behind his shoulder
## to what he is looking at. Both stay under the eave or outside the roof.
func camera(cam: Camera3D, aspect: float) -> void:
	var f := frame()
	var portrait := aspect < 1.0
	var k := 1.0 if _raining or _age > 3.6 else 0.0  # a cut, not a glide (round him it would pass the posts and the bamboo); a rain day opens on the view out from under the roof
	# his face from over the rim, then from well behind him: small, low in the frame, the eave and the view above (the reference's seated shot);
	# the portrait frame is only ~23 deg wide, so both stand back, and the posts fall outside it
	var front := Vector3(1.7, 1.6, 4.8) if portrait else Vector3(1.4, 1.4, 3.6)
	var back := Vector3(-0.1, 2.25, -5.2)
	var eye := front.lerp(back, k)
	var look := Vector3(-0.25, 0.85, 0.2).lerp(Vector3(-0.35, 1.25, 4.0), k)
	cam.global_position = cam.global_position.lerp(f * eye, clampf(_b * 1.5, 0.0, 1.0))
	cam.look_at(f * look, Vector3.UP)


## Walking under the roof: keep the orbit camera's boom under the eave, so the thatch never hides him.
func clear_camera(cam: Camera3D, p: Object) -> void:
	if _on or not under_roof(p):
		return
	var top := frame().origin.y + EAVE_Y - 0.25
	if cam.global_position.y > top:
		var focus_at := Vector3(float(p.get("x")), float(p.get("y")) + 1.1, float(p.get("z")))
		var e := cam.global_position
		cam.global_position = Vector3(e.x, top, e.z)
		cam.look_at(focus_at, Vector3.UP)


## The tour's errand: one sit a lap, at his point in front of the platform. The tour walks straight at a spot, and
## it comes from inland (behind the shelter): until he is round the front it is a corner past the eaves on his side
## (asked again every frame, so it turns into the seat before he is near enough to press).
const CORNER := Vector2(2.2, 2.0)  # x (either side), z in the shelter's frame: outside the eaves, clear of the front posts
static func spot(home: int, p: Object = null) -> Variant:
	if home != ISLAND:
		return null
	var at := seat()
	if p != null:
		var f := frame()
		var l := f.affine_inverse() * Vector3(float(p.get("x")), 0.0, float(p.get("z")))
		var c := f * Vector3(CORNER.x * (1.0 if l.x >= 0.0 else -1.0), 0.0, CORNER.y)
		if l.z < 1.2 and Vector2(float(p.get("x")) - c.x, float(p.get("z")) - c.z).length() > 1.6:
			at = c
	return {"x": at.x, "z": at.z, "act": "use"}


func state() -> Dictionary:
	return {"sitting": _on, "auto": auto, "blend": snappedf(_b, 0.01), "age": snappedf(_age, 0.01)}
