# issue 2 (물 긷기): water from a source changes the tea. No original.
class_name WaterDraw
extends Node3D
## Three sources besides the ordinary spring water every gather gives: the 돌샘 spring (island 5, across
## the sea), the 안개산 creek below the 다원 and the snowmelt at the summit (a climb). At a source 문길
## holds his bucket under the bamboo spout (one hand in the stream), carries it to the hall and pours it
## into the jar by the hearth: three cups of that water. The next cup brews with the best water in the jar.
##
## journey keys: bucket ("" or a kind, carried), jar {kind: cups} (a part of `water`, the same cups),
## cupWater (the kind the last cup was made with). `water` stays the total, so every old rule still holds.

const KINDS: Array[String] = ["spring", "stone", "creek", "snow"]
## [heat window ℃, steep window s, effect length ×, extra hp, liquor tint, tint amount, water colour]
## spring = journey.js serve() as it was (6 ℃, 1.5 s).
const TASTE := {
	"spring": [6.0, 1.5, 1.0, 0.0, Color.WHITE, 0.0, Color(0.72, 0.86, 0.93)],
	"stone": [9.0, 1.5, 1.0, 0.0, Color(1.0, 0.95, 0.78), 0.22, Color(0.78, 0.9, 0.96)],  # 돌샘물: hard, forgiving of heat, a bright clear cup
	"creek": [6.0, 2.5, 1.15, 0.0, Color(0.78, 0.92, 0.6), 0.2, Color(0.62, 0.84, 0.82)],  # 계곡물: soft, forgiving of the steep, fresh green
	"snow": [6.0, 1.5, 1.35, 1.0, Color(0.93, 0.97, 1.0), 0.3, Color(0.9, 0.96, 1.0)],  # 눈 녹은 물: cold and sweet, lasts longer, restores
}
const BEST: Array[String] = ["snow", "creek", "stone"]  # the jar's order for the next cup
const POUR := 3  # cups a full bucket makes
const REACH := 2.3  # m from the spout's basin (the tour presses within 1.2 m of its stand, 0.75 m out)
const JAR_REACH := 2.0  # m from the hall's jar: he pours as he comes in
const DRAW_S := 2.8
const POUR_S := 2.2

var stage := ""  # "" | draw | pour
var kind := ""
var fire := Vector3.ZERO  # the hall's hearth (island 3)
var _age := 0.0
var _at := Transform3D()  # the spout (draw) or the jar (pour), +Z towards where he stands
var _carry := Node3D.new()
var _bucket := Node3D.new()
var _bucket_water := MeshInstance3D.new()
var _carry_water := MeshInstance3D.new()
var _stream := MeshInstance3D.new()
var _splash := CPUParticles3D.new()
var _jar := Node3D.new()
var _mats := {}


## Where each source stands (world), its basin centre at ground level, facing the way up to it.
static func source(k: String) -> Transform3D:
	var p := Vector3.ZERO
	var face := 0.0
	match k:
		"stone":  # beside 돌샘's own spring, towards the island's centre
			var s: Dictionary = Tour.world.places[5].spring
			var a := Terrain.island(5)
			p = Vector3(float(s.x) + 2.8, 0, float(s.z) + 1.4)  # clear of the spring's own pool
			face = atan2(a.x - p.x, a.z - p.z)
		"creek":  # the 다원's creek (LAYOUT z 13.5..16.5), west of the bridge, facing the terraces
			var c := Anhaesan.site() * Vector3(-7.0, 0.0, 15.0)
			p = Vector3(c.x, 0, c.z)
			face = Anhaesan.site().basis.get_euler().y
		"snow":  # just under the summit, off 센리큐's mat and the cloud gate
			var w := Anhaesan.world(Anhaesan.PEAK_U - 4.0, 3.0)
			var d := Anhaesan.world(Anhaesan.PEAK_U - 12.0, 0.0)
			p = Vector3(w.x, 0, w.y)
			face = atan2(d.x - p.x, d.y - p.z)
		_:
			return Transform3D()
	var island := 5 if k == "stone" else 0
	p.y = Terrain.height(island, p.x, p.z)
	return Transform3D(Basis(Vector3.UP, face), p)


static func island_of(k: String) -> int:
	return 5 if k == "stone" else 0 if k in ["creek", "snow"] else -1


## The source 문길 stands at ("" if none).
static func near_source(p: Object, j: Dictionary) -> String:
	if j.is_empty():
		return ""
	for k: String in BEST:
		if int(p.get("ground")) != island_of(k):
			continue
		var at := source(k).origin
		if Vector2(float(p.get("x")) - at.x, float(p.get("z")) - at.z).length() < REACH and absf(float(p.get("y")) - at.y) < 2.5:
			return k
	return ""


# ---- rules (no nodes) ------------------------------------------------------

static func jar(j: Dictionary) -> Dictionary:
	if not j.get("jar") is Dictionary:
		j.jar = {}
	var t: Dictionary = j.jar
	var left := maxi(0, int(j.get("water", 0)))
	for k: String in BEST:  # other uses (a fire put out) spend water too: the jar is never more than the water
		var n := mini(int(t.get(k, 0)), left)
		left -= n
		if n > 0:
			t[k] = n
		else:
			t.erase(k)
	return t


static func draw(j: Dictionary, k: String) -> void:
	j.bucket = k


static func pour(j: Dictionary) -> String:
	var k := str(j.get("bucket", ""))
	if k == "":
		return ""
	j.water = int(j.get("water", 0)) + POUR
	var t := jar(j)
	t[k] = int(t.get(k, 0)) + POUR
	j.bucket = ""
	return k


## The water the next cup brews with.
static func next(j: Dictionary) -> String:
	var t := jar(j)
	for k: String in BEST:
		if int(t.get(k, 0)) > 0:
			return k
	return "spring"


## Tea.serve: the cup spends one water; which one.
static func take(j: Dictionary) -> String:
	var k := next(j)
	if k != "spring":
		var t: Dictionary = j.jar
		t[k] = int(t[k]) - 1
		if int(t[k]) <= 0:
			t.erase(k)
	j.cupWater = k
	return k


static func taste(k: String) -> Array:
	return TASTE.get(k, TASTE.spring)


static func tint(j: Dictionary, c: Color) -> Color:
	var w := taste(next(j))
	return c.lerp(w[4], float(w[5]))


## TourAnimals.craft for the tour's "물 긷기 · 돌샘" / "물 긷기 · 안개산": the spout, or null when the bucket is full.
static func spot(j: Dictionary, home: int, label: String) -> Variant:
	if str(j.get("bucket", "")) != "":
		return null
	var k := ""
	if label == "물 긷기 · 돌샘" and home == 5:
		k = "stone"
	elif label == "물 긷기 · 안개산" and home == 0:
		var t := jar(j)
		k = "snow" if int(t.get("creek", 0)) > int(t.get("snow", 0)) else "creek"  # the one the jar has less of
	if k == "":
		return null
	var at := source(k) * Vector3(0, 0, 0.75)  # where he stands, in front of the basin
	return {"x": at.x, "z": at.z, "act": "use", "kind": k}


# ---- nodes -----------------------------------------------------------------

static func attach(parent: Node, hall: Vector3) -> WaterDraw:
	var w := WaterDraw.new()
	w.name = "물 긷기 (issue 2)"
	w.fire = hall
	parent.add_child(w)
	return w


func _mat(c: Color) -> ShaderMaterial:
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
	mi.material_override = _mat(c)
	mi.position = at
	mi.rotation = rot
	parent.add_child(mi)
	return mi


static func _cyl(top: float, bottom: float, h: float, seg := 12) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


static func _box(s: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = s
	return m


## Spout and stand, in the source's frame (+Z towards where he stands): the bucket sits on a stone at his
## hands' height, so 문길's own arms reach it (shoulders 1.235 m, arms 0.47 m: HeroRig).
const STONE_H := 0.55
const MOUTH := Vector3(0, 1.25, 0.16)
const BUCKET := Vector3(0, STONE_H, 0.16)
const STAND := 0.43  # his shoulders, this far out along +Z
const JAR_STAND := 0.42
const SHOULDER := Vector2(0.22, 1.235)  # half-width, height (HeroRig, measured in game)
const ARM := 0.47

var _stand_d := 0.0
var left_tip := Vector3.ZERO  # world: where the hands go this frame (pose() aims his arms there)
var right_tip := Vector3.ZERO
var _stream_mat := ShaderMaterial.new()
var _surface_mat := ShaderMaterial.new()
var _land := CPUParticles3D.new()  # where the stream lands: a little spray


static func water_mat(c: Color, surface: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://systems/water/water_stream.gdshader")
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("surface", 1 if surface else 0)
	return m


func _spray(p: CPUParticles3D, amount: int) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = MakingStage._puff()
	q.material = m
	p.mesh = q
	p.amount = amount
	p.lifetime = 0.5
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0, -5.0, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(0.9, 0.97, 1.0, 0.9))
	fade.set_color(1, Color(0.9, 0.97, 1.0, 0.0))
	p.color_ramp = fade


## A bamboo spout over a stone stand and basin; the stream runs all the time (a landmark worth the climb).
func _spout(k: String) -> void:
	var n := Node3D.new()
	n.name = "샘 " + k
	n.transform = source(k)
	add_child(n)
	var bamboo := Color(0.55, 0.62, 0.3)
	var stone := Color(0.52, 0.52, 0.48)
	_part(n, _box(Vector3(0.09, 1.4, 0.09)), Color(0.36, 0.27, 0.18), Vector3(0, 0.7, -0.42))
	_part(n, _cyl(0.042, 0.048, 0.66, 8), bamboo, Vector3(0, 1.3, -0.15), Vector3(PI / 2 - 0.15, 0, 0))
	_part(n, _cyl(0.2, 0.26, STONE_H, 10), stone, Vector3(0, STONE_H * 0.5, 0.16))  # the stand the bucket sits on
	_part(n, _cyl(0.42, 0.36, 0.22, 14), stone, Vector3(0, 0.11, 0.16))  # the basin round its foot
	var pool := MeshInstance3D.new()
	pool.mesh = _cyl(0.37, 0.37, 0.004, 18)
	pool.material_override = water_mat(taste(k)[6], true)
	pool.position = Vector3(0, 0.222, 0.16)
	n.add_child(pool)
	var fall := MeshInstance3D.new()  # when no bucket stands there, the stream runs past the stand's top into the basin
	fall.mesh = _cyl(0.024, 0.017, 1.0, 10)
	fall.material_override = water_mat(taste(k)[6], false)
	fall.transform = Transform3D(Basis.IDENTITY.scaled(Vector3(1, MOUTH.y - STONE_H, 1)), Vector3(0, (MOUTH.y + STONE_H) * 0.5, MOUTH.z))
	fall.name = "fall"
	n.add_child(fall)
	var spray := CPUParticles3D.new()
	_spray(spray, 6)
	spray.position = Vector3(0, STONE_H + 0.01, MOUTH.z)
	n.add_child(spray)
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		MakingStage.no_shadow(mi)


func _make_bucket(n: Node3D, water: MeshInstance3D) -> void:
	var wood := Color(0.55, 0.38, 0.22)
	_part(n, _cyl(0.15, 0.125, 0.24, 14), wood, Vector3(0, 0.12, 0))
	for y: float in [0.05, 0.19]:
		_part(n, _cyl(0.153 - y * 0.1, 0.15 - y * 0.1, 0.018, 14), Color(0.3, 0.3, 0.3), Vector3(0, y, 0))  # hoops
	_part(n, _box(Vector3(0.32, 0.03, 0.03)), Color(0.32, 0.22, 0.14), Vector3(0, 0.34, 0))  # the handle bar
	for x: float in [-0.145, 0.145]:
		_part(n, _box(Vector3(0.02, 0.12, 0.02)), Color(0.32, 0.22, 0.14), Vector3(x, 0.28, 0))
	water.mesh = _cyl(0.138, 0.138, 0.006, 18)
	n.add_child(water)
	MakingStage.no_shadow(water)


func _ready() -> void:
	for k: String in BEST:
		_spout(k)
	_make_bucket(_carry, _carry_water)
	_carry.scale = Vector3.ONE * 0.85
	add_child(_carry)
	_make_bucket(_bucket, _bucket_water)
	add_child(_bucket)
	_stream.mesh = _cyl(0.024, 0.017, 1.0, 10)
	_stream.material_override = _stream_mat
	add_child(_stream)
	MakingStage.no_shadow(_stream)
	_stream_mat.shader = load("res://systems/water/water_stream.gdshader")
	_surface_mat.shader = _stream_mat.shader
	_surface_mat.set_shader_parameter("surface", 1)
	_bucket_water.material_override = _surface_mat
	# the hall's water jar (옹기), by the hearth on the way in; he pours facing north
	_jar.transform = Transform3D(Basis.IDENTITY, fire + Vector3(-0.95, 0.0, 0.85))
	var clay := Color(0.33, 0.2, 0.12)
	_part(_jar, _cyl(0.2, 0.17, 0.42, 14), clay, Vector3(0, 0.21, 0))
	_part(_jar, _cyl(0.13, 0.2, 0.1, 14), clay, Vector3(0, 0.47, 0))
	var jw := MeshInstance3D.new()
	jw.mesh = _cyl(0.12, 0.12, 0.004, 14)
	jw.material_override = _surface_mat
	jw.position = Vector3(0, 0.5, 0)
	_jar.add_child(jw)
	add_child(_jar)
	_spray(_splash, 14)
	_splash.emitting = false
	add_child(_splash)
	_spray(_land, 10)
	_land.emitting = false
	add_child(_land)
	_rest()


func _rest() -> void:
	_bucket.visible = false
	_stream.visible = false
	_splash.emitting = false
	_land.emitting = false


func busy() -> bool:
	return stage != ""


## 문길 himself stays in the picture: his arms are aimed at the bucket (pose()).
func hides_hero() -> bool:
	return false


## E / #use / the tour's "use" at a source with an empty bucket: draw. True when it took the press.
## He steps to the stand and faces the spout (at most a step: the tour stops within 1.2 m of it).
func use(p: Object, j: Dictionary) -> bool:
	if stage != "" or str(j.get("bucket", "")) != "" or str(j.get("phase", "")) != "":
		return false
	var k := near_source(p, j)
	if k == "":
		return false
	_start("draw", k, source(k))
	_stand(p, STAND)
	return true


func _stand(p: Object, d: float) -> void:
	_stand_d = d
	var at := _at * Vector3(0, 0, d)
	p.set("x", at.x)
	p.set("z", at.z)
	p.set("vx", 0.0)  # no slide left over from the walk in (Flight.step would carry him through the spout)
	p.set("vz", 0.0)
	p.set("heading", _at.basis.get_euler().y + PI)  # facing the spout (-Z of its frame)


func _start(s: String, k: String, at: Transform3D) -> void:
	stage = s
	kind = k
	_age = 0.0
	_at = at
	var c: Color = taste(k)[6]
	_stream_mat.set_shader_parameter("tint", c)
	_surface_mat.set_shader_parameter("tint", c)
	var fall: Node3D = _spout_fall(k)
	if fall:
		fall.visible = s != "draw"  # the bucket takes the stream now


func _spout_fall(k: String) -> Node3D:
	var n := get_node_or_null("샘 " + k)
	return n.get_node_or_null("fall") if n else null


## Per frame. `hero_shown`: the hero is drawn (the carried bucket goes with him). `free`: nothing else
## holds the camera (a guest being served): only then does he stop to pour.
func update(dt: float, p: Object, j: Dictionary, hero_shown: bool, free := true) -> void:
	var carrying := str(j.get("bucket", "")) if not j.is_empty() else ""
	var at := Vector2(float(p.get("x")), float(p.get("z")))
	if stage == "" and free and carrying != "" and int(p.get("ground")) == 3 and str(j.get("phase", "")) == "" \
			and (at.distance_to(Vector2(_jar.position.x, _jar.position.z)) < JAR_REACH or at.distance_to(Vector2(fire.x, fire.z)) < 2.6):  # by the jar, or at the hearth (the tour's way in)
		_start("pour", carrying, _jar.transform)
		_stand(p, JAR_STAND)
	_carry.visible = carrying != "" and stage == "" and hero_shown
	if _carry.visible:
		var yaw := float(p.get("heading"))
		var b := Basis(Vector3.UP, yaw)
		# the handle in his right hand, hanging (HeroRig: the right hand rests at about -0.29, 0.78, -0.1)
		_carry.transform = Transform3D(b.scaled(Vector3.ONE * 0.85), Vector3(float(p.get("x")), float(p.get("y")), float(p.get("z"))) + b * Vector3(-0.29, 0.49, -0.06))
		_carry_water.material_override = _surface_mat
		_surface_mat.set_shader_parameter("tint", taste(carrying)[6])
		_carry_water.position = Vector3(0, 0.2, 0)
	if stage == "":
		return
	_stand(p, _stand_d)  # held at the stand for the whole scene
	_age += dt
	if stage == "draw":
		_draw_step()
		if _age >= DRAW_S:
			draw(j, kind)
			_cue("pick")
			var fall: Node3D = _spout_fall(kind)
			if fall:
				fall.visible = true
			_end()
	else:
		_pour_step()
		if _age >= POUR_S:
			pour(j)
			_cue("pour")
			_end()


static func _cue(id: String) -> void:  # the Audio autoload by path (a --script check has no autoload names)
	var a: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Audio")
	if a:
		a.call("cue", id)


func _end() -> void:
	stage = ""
	kind = ""
	_rest()


## The bucket on the stand under the spout, his right hand on the handle bar; the left hand goes into the
## stream first (the spray breaks off it), then takes the bar too and both lift.
func _draw_step() -> void:
	var fill := clampf((_age - 0.3) / (DRAW_S - 0.6), 0.0, 1.0)
	var lift := clampf((_age - (DRAW_S - 0.5)) / 0.5, 0.0, 1.0)
	var base := _at * (BUCKET + Vector3(0, 0.1 * lift, 0))
	_bucket.visible = true
	_bucket.transform = Transform3D(_at.basis, base)
	_bucket_water.position = Vector3(0, 0.03 + 0.19 * fill, 0)
	var mouth := _at * MOUTH
	var surface := base + _at.basis * Vector3(0, 0.03 + 0.19 * fill, 0)
	_beam(mouth, surface)
	_land.emitting = true
	_land.position = surface
	var in_stream := _age < 1.5
	right_tip = base + _at.basis * Vector3(0.06, 0.34, 0)
	left_tip = mouth.lerp(surface, 0.35) if in_stream else base + _at.basis * Vector3(-0.06, 0.34, 0)
	_splash.emitting = in_stream
	_splash.position = left_tip


## Both hands on the bar tip the bucket over the jar's mouth; the stream runs from the lip into the jar.
func _pour_step() -> void:
	var tip := clampf(_age / 0.7, 0.0, 1.0) * (1.0 - clampf((_age - (POUR_S - 0.4)) / 0.4, 0.0, 1.0))
	var base := _at * Vector3(0, 0.62, 0.16)
	var b := _at.basis * Basis(Vector3.RIGHT, -1.15 * tip)
	_bucket.visible = true
	_bucket.transform = Transform3D(b, base)
	_bucket_water.position = Vector3(0, 0.2 - 0.15 * clampf((_age - 0.5) / 1.3, 0.0, 1.0), 0)
	var lip := base + b * Vector3(0, 0.24, -0.15)
	var mouth := _at * Vector3(0, 0.5, 0)
	_stream.visible = tip > 0.6
	if _stream.visible:
		_beam(lip, mouth)
	_land.emitting = _stream.visible
	_land.position = mouth
	right_tip = base + b * Vector3(0.07, 0.34, 0)
	left_tip = base + b * Vector3(-0.07, 0.34, 0)


func _beam(from: Vector3, to: Vector3) -> void:
	_stream.visible = true
	var d := to - from
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var wob := 1.0 + 0.12 * sin(_age * 30.0)
	_stream.transform = Transform3D(Basis(x * wob, y * d.length(), x.cross(y) * wob), from + d * 0.5)


## After HeroRig.update: his arms reach for left_tip / right_tip (HeroRig's own climb and swim aims do the same).
func pose(rig: HeroRig) -> void:
	if stage == "" or rig == null or rig.limbs.size() < 2:
		return
	var inv := _at.affine_inverse()
	var x0 := (inv * (rig.limbs[0].arm as Node3D).global_position).x
	var x1 := (inv * (rig.limbs[1].arm as Node3D).global_position).x
	for i in 2:
		var arm: Node3D = rig.limbs[i].arm
		var par := arm.get_parent() as Node3D
		var left := (x0 < x1) == (i == 0)  # facing the spout (-Z of its frame), his left is -X
		var local := (par.global_transform.affine_inverse() * (left_tip if left else right_tip) - arm.position).normalized()
		arm.quaternion = HeroRig._arc_q(HeroRig.DOWN, local)


## What the camera looks at (soljae _clear_crowns keeps tree crowns off this line).
func focus() -> Vector3:
	return _at * Vector3(0, 0.9, 0.3) - Vector3(0, 1.05, 0)


## From his front-left and a step back: his shoulder, sleeve and hands, the bucket on its stand and the stream
## (draw); him and the jar side by side (pour).
func camera(cam: Camera3D, aspect: float) -> void:
	var portrait := aspect < 1.0
	var eye := _at * (Vector3(-2.1, 1.6, -0.95) if portrait else Vector3(-2.4, 1.5, -0.95))  # front-left of him, a step back: face, shoulder, sleeve, the hand on the handle and the stream
	var look := _at * Vector3(0, 0.9, 0.2)
	if stage == "pour":
		eye = _at * (Vector3(-2.7, 1.75, -1.1) if portrait else Vector3(-3.0, 1.6, -1.1))  # him and the jar together
		look = _at * Vector3(0, 0.75, 0.3)
	cam.global_position = eye
	cam.look_at(look, Vector3.UP)


func state() -> Dictionary:
	return {"stage": stage, "kind": kind, "age": snappedf(_age, 0.01)}
