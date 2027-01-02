# issue 3: 야외 찻자리 (no original: new feature). A fixed spot at the rim of three islands where 문길 rolls
# out a mat, kneels, brews over a small brazier, pours, drinks and looks out; the companion fox comes to sit
# beside him. A visited spot keeps its rolled mat and three stones (the record, no words), and the lotus
# menu's root shows one stamp per spot.
class_name VistaTea
extends Node3D
## attach(parent) once. Per frame: update(dt, player, journey), pose(rig) after the rig, camera(cam, aspect)
## while busy(). use(player, journey) on E / #use / the tour's "use": true when it took the press.
## Rules are static (no nodes): spots, near, spot (the tour's stop), can_sit, record, stamps.

const SPOTS := [  # [id, island, facing (rad, +Z = (sin, cos)), metres in from the rim]: the flat core's cliff, open sky ahead (tools/vista_check.gd: clear and flat)
	["soljae", 0, 0.79, 2.0],  # south-east: clear of the creek and the tallest grass
	["herb", 4, 0.0, 2.0],
	["stone", 5, 6.11, 2.0],
]
const LABELS := {"soljae": "찻자리 · 솔재 벼랑", "herb": "찻자리 · 약초섬 끝", "stone": "찻자리 · 돌샘 벼랑", "dawon": "찻자리 · 안개산 다원"}
## systems/taste: the 찻자리 before the 안개산 다원, on the spur below its shelf, looking down the spur (the 다원's
## frame: x, z, facing). Not a rim spot: no stamp; the tour sits there only for 맑음's cup (Taste.ready).
const DAWON := Vector3(4.5, 27.0, 0.0)
const VIEW_EYES := {"dawon": Vector3(1.6, 2.4, -3.6)}  # the view shot's lens, nearer: the shelf's face stands behind him
## issue 8: after dark the same mat is 달맞이 차: it turns on its spot to face the moon (the night sky's moon
## stands to the north, behind all three rims) and the last shot looks over his shoulder at it. j.moons keeps
## the spots seen so.
const MOON_LABELS := {"soljae": "달맞이 · 솔재 벼랑", "herb": "달맞이 · 약초섬 끝", "stone": "달맞이 · 돌샘 벼랑"}
const MOON_BACK := 4.0  # m behind him, straight away from the moon (the portrait frame is only ~23 deg wide)
const MOON_UP := 0.6
const MOON_SIDE := 1.2  # m to his right: past the 솔재 pine's crown (three rims seen clear at night, 390x844)
const MOON_SIDES := {"stone": -0.95}  # 돌샘: a crown stands at his left, the lens goes over his left shoulder
const MOON_LIFT := {"herb": 0.7}  # m up: 약초섬 끝 has a rock right behind him, the lens looks over it
const REACH := 1.6  # m from the mat's centre
const SIT := Vector3(0, 0, -0.15)  # where he kneels, in the spot's frame (+Z looks out)
const FOX := Vector3(-0.85, 0, -0.05)  # the fox's place, at his left
## the scene's beats (s): lay the mat, kneel, brew (steam), pour, drink, look out, done
const LAY := 1.2
const KNEEL := 2.2
const POUR := 4.6
const DRINK := 6.6
const VIEW := 9.6
const DONE := 13.5
const SEAT_H := 0.3  # hip height in seiza (pivot)
const LEG_FOLD := 3.0  # knee: the shin back under the thigh
const PLEAT_X := 1.1  # the hakama falls from the thighs to the mat
const PLEAT_S := 0.55
const SKIRT_X := 1.2
const VIEW_EYE := Vector3(2.0, 3.3, -7.2)
const VIEW_LOOK := Vector3(-2.6, 0.2, 16.0)

var stage := ""  # "" | sit
var moon := false  # issue 8: this cup is 달맞이 차 (night when he sat)
var id := ""
var _age := 0.0
var _at := Transform3D()
var _scene: Node3D  # the mat and the teaware, moved to the spot being used
var _mat: Node3D
var _kettle: Node3D
var _cup: Node3D
var _stream: MeshInstance3D
var _hands: Node3D  # systems/taste: his two hands round the bowl and the sleeve ends, for the look as he sees it
var _hidden := {}  # GeometryInstance3D -> its layers, while the look hides his body (pov)
var _tray: Array[MeshInstance3D] = []  # the low tray and its legs: out of the look, so the bowl stands on the soft mat and grass
var _steam: CPUParticles3D
var _sword: Node3D  # his sheathed sword, laid on the mat at his right while he sits
var _marks := {}  # id -> the rolled mat left at a visited spot
var taste: Taste  # systems/taste: the first cup tastes of nothing, the next brings back 맑음
var end := DONE  # DONE, or later while he looks into a tasted cup (Taste.begin)
var _mats := {}


## The spot's frame: on the island's flat core, `inset` m in from the cliff, +Z out over the edge.
static var _frames := {}
static func frame(k: String) -> Transform3D:
	if _frames.has(k):
		return _frames[k]
	if k == "dawon":
		var w := Anhaesan.site() * Vector3(DAWON.x, 0.0, DAWON.y)
		_frames[k] = Transform3D(Anhaesan.site().basis * Basis(Vector3.UP, DAWON.z), Vector3(w.x, Terrain.height(0, w.x, w.z), w.z))
		return _frames[k]
	for s: Array in SPOTS:
		if s[0] == k:
			var i := int(s[1])
			var a := Terrain.island(i)
			var yaw := float(s[2])
			var dir := Vector2(sin(yaw), cos(yaw))
			var r := 0.0
			while Terrain.gap(i, a.x + dir.x * r, a.z + dir.y * r) < 0.0 and r < 80.0:
				r += 0.25  # out to the rim (Terrain.gap's own angle convention)
			var x := a.x + dir.x * (r - float(s[3]))
			var z := a.z + dir.y * (r - float(s[3]))
			_frames[k] = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, Terrain.height(i, x, z), z))
			return _frames[k]
	return Transform3D()


static func island_of(k: String) -> int:
	if k == "dawon":
		return 0
	for s: Array in SPOTS:
		if s[0] == k:
			return int(s[1])
	return -1


## The spot he stands at, or "".
static func near(p: Object) -> String:
	for s: Array in SPOTS + [["dawon", 0]]:
		if int(p.get("ground")) != int(s[1]):
			continue
		var at := frame(str(s[0])).origin
		if Vector2(float(p.get("x")) - at.x, float(p.get("z")) - at.z).length() < REACH and absf(float(p.get("y")) - at.y) < 2.0:
			return str(s[0])
	return ""


## A cup needs a leaf and water (the guests' rule).
static func can_sit(j: Dictionary) -> bool:
	return not j.is_empty() and str(j.get("phase", "")) == "" and TearoomGuests.can_brew(j)


static func visited(j: Dictionary) -> Dictionary:
	if not j.get("vistas") is Dictionary:
		j.vistas = {}
	return j.vistas


## The cup itself: a leaf and the jar's best water, and the spot is kept.
static func record(j: Dictionary, k: String) -> void:
	j.leaves = int(j.get("leaves", 0)) - 1
	WaterDraw.take(j)
	j.water = int(j.get("water", 0)) - 1
	visited(j)[k] = true
	if NightPlay.is_night():
		moons(j)[k] = true  # issue 8


static func moons(j: Dictionary) -> Dictionary:
	if not j.get("moons") is Dictionary:
		j.moons = {}
	return j.moons


## issue 8: at night the mat turns on its spot to face the moon (he looks at it, the last shot over his shoulder).
static func moon_frame(k: String) -> Transform3D:
	var sky: Vector3 = NightPlay.day().moon_dir if NightPlay.day() else Vector3.FORWARD  # the night sky's crescent stands where the sun's direction points
	return Transform3D(Basis(Vector3.UP, atan2(sky.x, sky.z)), frame(k).origin)


## issue 8, the tour's stop for "달맞이 · …": at night, a spot on this island not yet seen under the moon.
static func moon_spot(j: Dictionary, home: int, label: String) -> Variant:
	for k: String in MOON_LABELS:
		if MOON_LABELS[k] == label and island_of(k) == home and NightPlay.is_night() and not moons(j).has(k) and can_sit(j):
			var at := moon_frame(k) * SIT
			return {"x": at.x, "z": at.z, "act": "use", "kind": k}
	return null


## The tour's stop for "찻자리 · …": an unvisited spot on this island, if a cup can be made.
static func spot(j: Dictionary, home: int, label: String) -> Variant:
	for k: String in LABELS:
		var open := Taste.ready(j) if k == "dawon" else not visited(j).has(k)  # systems/taste: the 다원's only for 맑음's cup
		if LABELS[k] == label and island_of(k) == home and open and can_sit(j):
			var at := frame(k) * SIT
			return {"x": at.x, "z": at.z, "act": "use", "kind": k}
	return null


## The lotus menu's root line: one stamp per spot, filled once he has sat there (no words).
static func stamps(j: Dictionary) -> String:
	var v := visited(j)
	var out := '<span class="vistaStamps" aria-label="찻자리 %d / %d">' % [v.size(), SPOTS.size()]
	for s: Array in SPOTS:
		var on := v.has(str(s[0]))
		var lit := moons(j).has(str(s[0]))  # issue 8: a crescent over the cup, seen under the moon
		out += '<svg aria-hidden="true" width="22" height="22" viewBox="0 0 24 24" fill="%s" stroke="currentColor" stroke-width="1.4"><circle cx="12" cy="12" r="9" fill="none"/>%s</svg>' % [
			"currentColor" if on else "none", ('<path d="M6 15h12l-1.5-3h-9ZM9.5 11q2.5-4 5 0' + ('M13 4a2.6 2.6 0 1 0 3 3.4A2.1 2.1 0 0 1 13 4Z' if lit else 'M12 5v3') + '" fill="none"/>') if on else ""]
	return out + "</span>"


# ---- nodes -----------------------------------------------------------------

static func attach(parent: Node) -> VistaTea:
	var v := VistaTea.new()
	v.name = "야외 찻자리 (issue 3)"
	parent.add_child(v)
	return v


func _m(c: Color) -> ShaderMaterial:
	var key := c.to_html()
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = MakingStage.PROP_SHADER
		m.set_shader_parameter("albedo", c)
		_mats[key] = m
	return _mats[key]


func _part(parent: Node3D, mesh: Mesh, c: Color, at: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _m(c)
	mi.position = at
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


func _ready() -> void:
	var reed := Color(0.78, 0.68, 0.45)
	_scene = Node3D.new()
	_scene.visible = false
	add_child(_scene)
	_mat = Node3D.new()
	_mat.position = Vector3(0, 0.012, 0.02)
	_scene.add_child(_mat)
	_part(_mat, _box(1.3, 0.02, 0.95), reed, Vector3.ZERO)
	for x: float in [-0.6, 0.6]:
		_part(_mat, _box(0.05, 0.024, 0.95), Color(0.36, 0.42, 0.3), Vector3(x, 0, 0))  # the mat's cloth edges
	TeaTools.make("brazier", _scene, Vector3(0.48, 0.0, 0.55), Vector3(0, PI, 0))  # issue 9: the clay 풍로 (Blender), its fire window towards the mat
	_part(_scene, WaterDraw._cyl(0.07, 0.07, 0.01, 10), Color(0.95, 0.45, 0.2), Vector3(0.48, 0.265, 0.55))  # its embers, inside the top
	_tray.append(_part(_scene, _box(0.44, 0.03, 0.3), Color(0.42, 0.27, 0.16), Vector3(0.02, 0.2, 0.55)))  # the low tray (소반)
	for c: Vector2 in [Vector2(-0.16, 0.43), Vector2(0.2, 0.43), Vector2(-0.16, 0.67), Vector2(0.2, 0.67)]:
		_tray.append(_part(_scene, _box(0.03, 0.19, 0.03), Color(0.36, 0.23, 0.14), Vector3(c.x, 0.095, c.y)))
	_kettle = Node3D.new()
	_kettle.position = Vector3(0.48, 0.39, 0.55)
	_scene.add_child(_kettle)
	TeaTools.make("kettle", _kettle)  # issue 9: the iron kettle (Blender): body, spout to the cup (-X), bail handle
	_cup = Node3D.new()
	_cup.position = CUP_AT  # on the tray, in line with the kettle's spout
	_scene.add_child(_cup)
	TeaTools.make("crack_bowl", _cup)  # systems/taste: 문길's cracked bowl (Blender, assets/tea_tools/blender/crack_bowl.py): no handle, held in both hands, foot at 0
	_hands = TeaTools.make("bowl_hands", _cup)  # the template's hands cradling it (assets/tea_tools/blender/bowl_hands.py), shown only in the look
	_hands.visible = false
	var tea := MeshInstance3D.new()
	tea.mesh = WaterDraw._cyl(BOWL_FILL_R, BOWL_FILL_R, 0.003, 48)
	tea.material_override = WaterDraw.water_mat(Color(0.62, 0.7, 0.3), true)
	tea.position = Vector3(0, BOWL_FILL_Y, 0)
	tea.name = "tea"
	_cup.add_child(tea)
	_stream = MeshInstance3D.new()
	_stream.mesh = WaterDraw._cyl(0.008, 0.006, 1.0, 8)
	_stream.material_override = WaterDraw.water_mat(Color(0.7, 0.72, 0.4), false)
	_stream.visible = false
	_scene.add_child(_stream)
	_steam = make_steam()  # actor-studio: the 인물관's kettle has the same steam
	_kettle.add_child(_steam)
	_sword = Node3D.new()
	_sword.position = Vector3(0.36, 0.045, -0.35)
	_sword.visible = false
	_scene.add_child(_sword)
	_part(_sword, _box(0.05, 0.045, 0.82), Color(0.12, 0.11, 0.12), Vector3(0, 0, 0))  # the scabbard, along the mat's right edge
	_part(_sword, _box(0.09, 0.02, 0.03), Color(0.55, 0.45, 0.2), Vector3(0, 0.005, 0.43))  # the guard
	_part(_sword, _box(0.04, 0.04, 0.2), Color(0.2, 0.16, 0.14), Vector3(0, 0, 0.55))  # the grip
	taste = Taste.new()
	add_child(taste)
	taste.build(tea)


## The kettle's steam: soft round puffs rising from the lid.
static func make_steam() -> CPUParticles3D:
	var steam := CPUParticles3D.new()
	steam.amount = 14
	steam.lifetime = 1.6
	steam.emitting = false
	var q := QuadMesh.new()
	q.size = Vector2(0.1, 0.1)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = MakingStage._puff()  # a soft round puff, not a square
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.vertex_color_use_as_albedo = true
	q.material = sm
	steam.mesh = q
	steam.direction = Vector3.UP
	steam.spread = 12.0
	steam.gravity = Vector3(0, 0.25, 0)
	steam.initial_velocity_min = 0.12
	steam.initial_velocity_max = 0.22
	steam.scale_amount_min = 0.8
	steam.scale_amount_max = 2.2
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.55))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	steam.color_ramp = ramp
	steam.position = Vector3(0, 0.1, 0)
	return steam


## actor-studio: the kettle's states (data/actors/kettle.json): rest, boil (the steam), pour (tipped to the cup).
## The formula's pose first, then the owner's correction (ActorFix; none saved = as before). The 인물관's
## stage poses its kettle with this same function.
static func kettle_pose(kettle: Node3D, steam: CPUParticles3D, state: String, dt: float) -> void:
	steam.emitting = state == "boil" or state == "pour"
	var tilt := lerpf(float(kettle.get_meta(&"tilt", 0.0)), 0.75 if state == "pour" else 0.0, minf(1.0, dt * 5.0))
	kettle.set_meta(&"tilt", tilt)
	if not kettle.has_meta(&"rest"):
		kettle.set_meta(&"rest", kettle.position)
	kettle.transform = Transform3D(Basis(Vector3(0, 0, 1), tilt), kettle.get_meta(&"rest") as Vector3)
	if not kettle.has_meta(&"bail"):
		kettle.set_meta(&"bail", kettle.find_child("kettle_bail", true, false))  # the Blender bail, under the imported glb's own root
	var bail := kettle.get_meta(&"bail") as Node3D
	if bail:
		bail.transform = Transform3D.IDENTITY  # the Blender bail stands at its rest; a correction turns it on its lugs
	if not ActorFix.pose("kettle", state).is_empty():
		ActorFix.apply("kettle", state, {"body": kettle, "bail": bail})


## The kettle's spout, where the stream leaves it (the kettle's own frame).
const SPOUT := Vector3(-0.2, 0.06, 0)


## The stream from the spout `lip` down into `into` (world points).
static func pour_stream(stream: MeshInstance3D, lip: Vector3, into: Vector3) -> void:
	var d := into - lip
	stream.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d.normalized())).scaled(Vector3(1, d.length(), 1)), lip + d * 0.5)


## A rolled mat and three stones where he has sat (the record, drawn).
func _mark(k: String) -> void:
	if _marks.has(k):
		return
	var n := Node3D.new()
	n.transform = frame(k)
	add_child(n)
	_part(n, WaterDraw._cyl(0.07, 0.07, 0.9, 10), Color(0.78, 0.68, 0.45), Vector3(0.0, 0.07, -0.55), Vector3(0, 0, PI / 2))
	var cairn := Node3D.new()  # issue 10: a small cairn of the Blender stones (PathProps), taller than the grass
	cairn.position = Vector3(0.75, 0.0, -0.35)
	cairn.scale = Vector3.ONE * 0.8
	n.add_child(cairn)
	PathProps.make("cairn_base", cairn)
	for i in 3:
		PathProps.make("cairn_stone" if i % 2 == 0 else "cairn_stone_b", cairn, Vector3(0.02 * sin(i * 2.3), PathProps.stone_y(i), 0.0), Vector3(0, i * 1.9, 0)).scale = Vector3.ONE * PathProps.stone_scale(i)
	_marks[k] = n


func busy() -> bool:
	return stage != ""


func use(p: Object, j: Dictionary) -> bool:
	if stage != "" or not can_sit(j):
		return stage != ""
	var k := near(p)
	if k == "":
		return false
	id = k
	stage = "sit"
	moon = NightPlay.is_night()
	if _marks.has(k):
		(_marks[k] as Node3D).visible = false  # issue 8: the day's rolled mat and cairn would stand in the turned mat's way
	_age = 0.0
	_at = moon_frame(k) if moon else frame(k)
	_scene.transform = _at
	_scene.visible = true
	_cup.get_node("tea").visible = false
	_cup.visible = true
	_mat.scale = Vector3(1, 1, 0.02)
	_kettle.rotation = Vector3.ZERO
	_kettle.set_meta(&"tilt", 0.0)  # kettle_pose's own tilt starts upright too
	_sword.visible = str(j.get("sword", "")) != "melted"  # the sword he takes off (pose() hides the one on his belt); none once melted (8장)
	end = DONE + taste.begin(j, "" if moon else k)  # 달맞이 차 stays as it was
	_stand(p)
	return true


func _stand(p: Object) -> void:
	var at := _at * SIT
	p.set("x", at.x)
	p.set("z", at.z)
	p.set("vx", 0.0)
	p.set("vz", 0.0)
	p.set("heading", _at.basis.get_euler().y)  # looking out (+Z)


func update(dt: float, p: Object, j: Dictionary) -> void:
	taste.step(self, dt, p, j)
	for k: String in visited(j) if not j.is_empty() else {}:
		if k != id or stage == "":
			_mark(k)
	if stage == "":
		return
	_stand(p)
	_age += dt
	_mat.scale = Vector3(1, 1, clampf(_age / LAY, 0.02, 1.0))  # the mat rolls out towards the edge
	var pour := _age > POUR and _age < DRINK - 0.4
	kettle_pose(_kettle, _steam, "pour" if pour else ("boil" if _age > KNEEL and _age < DRINK else "rest"), dt)  # actor-studio: data/actors/kettle.json
	var lip := _at * (_kettle.transform * SPOUT)
	var into := _at * (_cup.position + Vector3(0, BOWL_FILL_Y, 0))
	_stream.visible = pour and _kettle.rotation.z > 0.5
	if _stream.visible:
		pour_stream(_stream, lip, into)
	if _age > POUR + 0.5:
		_cup.get_node("tea").visible = true
	_cup.visible = true  # systems/taste: the same bowl from the tray to his mouth and back (the rig's own cup stays hidden)
	if _age >= DRINK and _age - dt < DRINK:
		record(j, id)
		j.drink = 1.6
		_cue(p, "drink")
	if _age >= end:
		stage = ""
		_scene.visible = false
		_steam.emitting = false
		_mark(id)
		(_marks[id] as Node3D).visible = true
		id = ""


func _cue(_p: Object, name: String) -> void:
	var audio := get_tree().root.get_node_or_null("Audio") if is_inside_tree() else null
	if audio:
		audio.call("cue", name)


## Seiza on the mat: thighs forward, shins folded under, the hakama draped over the knees; hands on the
## thighs while the kettle heats, then the cup held in both hands under his chin. The sword lies on the mat.
const HOLD := Vector3(0.0, 0.55, 0.23)  # the bowl's foot in the torso's frame, its rim at his mouth (head from 0.72)
const HOLD_TILT := 0.5  # rad: the far rim lifts as he drinks
const GRIP := Vector3(0.06, 0.54, 0.2)  # each palm under the bowl (x mirrored); the arm shortens to reach it, elbows low
const BOWL_FILL_Y := 0.05  # crack_bowl.py FILL_Y: the liquid's height over the foot
const BOWL_FILL_R := 0.0564  # ... and the inner wall's radius there
const ARM := 0.47
var _cup_home := Vector3.INF
## systems/taste, the look into a tasted cup: held in both hands out over his knees (clear of the coat that falls over his lap), head bowed over it.
const LOOK_HOLD := Vector3(0.0, 0.3, 0.38)  # the bowl's foot
const LOOK_GRIP := Vector3(0.075, 0.31, 0.36)  # the wrists at the bowl's sides: both hands round its belly, seen from above
const LOOK_HEAD := 0.5
const CUP_AT := Vector3(0.12, 0.24, 0.55)  # on the tray
var _rig: HeroRig


## The look as he sees it (Taste.camera): his body off the main camera's layers (onto Taste.POV_LAYER, which
## the face's camera still sees), the bowl in the two hands of bowl_hands.glb. Shadows and the water's own
## mirror keep their layers. pov(false) puts every part back as it was.
func pov(on: bool) -> void:
	_hands.visible = on
	for t: MeshInstance3D in _tray:
		t.visible = not on
	if on and _hidden.is_empty() and _rig and _rig.root:
		for g: Node in _rig.root.find_children("*", "GeometryInstance3D", true, false):
			var gi := g as GeometryInstance3D
			if gi.layers & 3:
				_hidden[gi] = gi.layers
				gi.layers = (gi.layers & ~3) | Taste.POV_LAYER
	elif not on:
		for gi: Variant in _hidden:
			if is_instance_valid(gi):
				(gi as GeometryInstance3D).layers = _hidden[gi]
		_hidden.clear()


## Where his eyes are (the reflection aims there).
func eyes() -> Vector3:
	if _rig == null or _rig.eyes.is_empty():
		return _at * Taste.FACE_FALLBACK
	var sum := Vector3.ZERO
	for e: Node3D in _rig.eyes:
		sum += e.global_position
	return sum / _rig.eyes.size()


func pose(rig: HeroRig) -> void:
	if rig == null or rig.pivot == null:
		return
	_rig = rig
	if _cup_home == Vector3.INF:
		_cup_home = rig.cup.position
	if stage == "":
		rig.cup.position = _cup_home
		return
	var b := clampf((_age - LAY) / (KNEEL - LAY), 0.0, 1.0) * clampf((end - _age) / 0.8, 0.0, 1.0)
	b = b * b * (3.0 - 2.0 * b)
	rig.pivot.position.y = lerpf(rig.pivot.position.y, SEAT_H, b)
	rig.pivot.rotation = rig.pivot.rotation.lerp(Vector3.ZERO, b)
	rig.sheath.visible = false  # off his belt for the whole scene: laid on the mat at his right (_sword), away from the fox at his left
	var drinking := _age > DRINK and _age < VIEW - 0.4
	var sip := clampf(minf(_age - DRINK, VIEW - 0.4 - _age) / 0.6, 0.0, 1.0)
	sip = sip * sip * (3.0 - 2.0 * sip)
	var lk := clampf((_age - DONE) / 0.5, 0.0, 1.0) if end > DONE else 0.0  # systems/taste: the look
	lk = lk * lk * (3.0 - 2.0 * lk)
	for l: Dictionary in rig.limbs:
		var s := float(l.s)
		var leg := l.leg as Node3D
		leg.rotation = leg.rotation.lerp(Vector3(-PI / 2, 0, s * 0.06), b)
		(l.knee as Node3D).rotation = (l.knee as Node3D).rotation.lerp(Vector3(LEG_FOLD, 0, 0), b)
		var pl := l.pleats as Node3D
		pl.rotation = pl.rotation.lerp(Vector3(PLEAT_X, 0, 0), b)
		pl.scale = Vector3.ONE.lerp(Vector3(1.0, PLEAT_S, 1.0), b)
		var arm := l.arm as Node3D
		var knee_top := Vector3(s * 0.12, -0.02, 0.3)  # on his thigh
		var hand := knee_top.lerp(Vector3(s * GRIP.x, GRIP.y, GRIP.z), sip).lerp(Vector3(s * LOOK_GRIP.x, LOOK_GRIP.y, LOOK_GRIP.z), lk)
		var q := HeroRig._arc_q(HeroRig.DOWN, (hand - arm.position).normalized())
		arm.quaternion = arm.quaternion.slerp(q, b)
		arm.scale = Vector3.ONE.lerp(Vector3(1, (hand - arm.position).length() / ARM, 1), maxf(sip, lk) * b)  # one rigid piece: shorter reads as a bent elbow from the front
	for i in rig.skirts.size():
		var panel := rig.skirts[i]
		panel.rotation.x = lerpf(panel.rotation.x, SKIRT_X, b)  # the coat's front falls over his lap
	rig.cup.visible = false  # systems/taste: the bowl itself goes to his mouth (below), not the rig's small cup
	rig.cup.position = _cup_home
	rig.head.rotation.x = lerpf(rig.head.rotation.x, lerpf(0.12 - 0.08 * sip, LOOK_HEAD, lk), b)  # chin up to the cup: eyes and cup both seen; bowed over it in the look
	var tray := _scene.global_transform * CUP_AT
	var at := tray.lerp(rig.torso.global_transform * HOLD, sip) if drinking else tray
	_cup.global_position = at.lerp(rig.torso.global_transform * LOOK_HOLD, lk)  # in his hands to drink, then held out to look into
	_cup.global_basis = Basis(_at.basis.x, -HOLD_TILT * (sip if drinking else 0.0)) * _at.basis


## The companion's place: at his left on the mat's edge, looking out with him.
func fox_seat() -> Dictionary:
	var at := _at * FOX
	return {"x": at.x, "z": at.z, "yaw": _at.basis.get_euler().y}


func focus() -> Vector3:
	return _at * Vector3(-0.3, 0.0, 0.0)


## Brewing and drinking: him, the fox and the teaware from the front-left. Then from behind, over the
## mat, the view he came for.
func camera(cam: Camera3D, aspect: float) -> void:
	var portrait := aspect < 1.0
	var eye := _at * (Vector3(-2.3, 2.05, 3.3) if portrait else Vector3(-2.2, 1.2, 2.5))  # portrait: far enough for the fox, him and the stove across the narrow width
	var look := _at * Vector3(-0.15, 0.4, 0.25)
	var d := clampf(minf(_age - (DRINK - 0.6), VIEW - _age) / 0.8, 0.0, 1.0)
	if moon and portrait:
		d = clampf(_age / 0.8, 0.0, 1.0)  # issue 8: turned inland, the wide shot's lens meets the 솔재 pine: close in from the start
	d = d * d * (3.0 - 2.0 * d)
	if portrait:  # the sip: in closer, from his front-left, eye level with his face
		eye = eye.lerp(_at * Vector3(-1.45, 1.45, 2.45), d)
		look = look.lerp(_at * Vector3(-0.2, 0.75, -0.15), d)
	if _age > VIEW:
		var k := 1.0 if moon else clampf((_age - VIEW) / 1.6, 0.0, 1.0)  # issue 8: a cut, a glide from his face round to his back would brush his head
		k = k * k * (3.0 - 2.0 * k)
		if moon:  # issue 8: from behind him and the fox, up to the moon they face
			var sky: Vector3 = NightPlay.day().moon_dir
			var him := _at * Vector3(-0.3, MOON_UP, SIT.z)
			var away := Vector3(sky.x, 0.0, sky.z).normalized()
			var e := him - away * MOON_BACK - away.cross(Vector3.UP) * float(MOON_SIDES.get(id, MOON_SIDE)) + Vector3.UP * float(MOON_LIFT.get(id, 0.0))
			eye = eye.lerp(e, k)
			look = look.lerp(e + ((him - e).normalized() * (1.0 + 0.6 * float(MOON_LIFT.get(id, 0.0))) + sky).normalized() * 4.0, k)  # lifted: aim a little more at him, so he stays above the frame's foot
		else:
			var ve: Vector3 = VIEW_EYES.get(id, VIEW_EYE)
			eye = eye.lerp(_at * (ve if portrait else ve * Vector3(1, 0.8, 0.8)), k)  # far behind and to his right: the two of them small at the foot of the frame
			look = look.lerp(_at * VIEW_LOOK, k)  # out over the rim: the view fills the frame
	cam.global_position = eye
	cam.look_at(look, Vector3.UP)
	if _age > DONE and not moon:
		taste.camera(self, cam)  # systems/taste: down into the cup on the tray


func state() -> Dictionary:
	return {"stage": stage, "id": id, "age": snappedf(_age, 0.01), "moon": moon, "taste": taste.state()}
