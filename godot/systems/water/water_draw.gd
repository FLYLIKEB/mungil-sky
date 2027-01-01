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
var hand_r: Node3D
var hand_l: Node3D
var _hr := Transform3D()
var _hl := Transform3D()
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


## A bamboo spout over a stone basin; the stream runs all the time (a landmark worth the climb).
func _spout(k: String) -> void:
	var n := Node3D.new()
	n.name = "샘 " + k
	n.transform = source(k)
	add_child(n)
	var bamboo := Color(0.55, 0.62, 0.3)
	var stone := Color(0.52, 0.52, 0.48)
	_part(n, _box(Vector3(0.09, 0.95, 0.09)), Color(0.36, 0.27, 0.18), Vector3(0, 0.47, -0.42))
	_part(n, _cyl(0.045, 0.05, 0.8, 8), bamboo, Vector3(0, 0.84, -0.22), Vector3(PI / 2 - 0.12, 0, 0))
	_part(n, _cyl(0.36, 0.3, 0.32, 14), stone, Vector3(0, 0.16, 0.12))
	var water := _part(n, _cyl(0.31, 0.31, 0.01, 14), taste(k)[6], Vector3(0, 0.31, 0.12))
	MakingStage.no_shadow(water)
	var s := _part(n, _cyl(0.014, 0.012, 0.5, 6), taste(k)[6], Vector3(0, 0.56, 0.16))
	MakingStage.no_shadow(s)


func _make_bucket(n: Node3D, water: MeshInstance3D) -> void:
	var wood := Color(0.55, 0.38, 0.22)
	_part(n, _cyl(0.15, 0.125, 0.24, 14), wood, Vector3(0, 0.12, 0))
	_part(n, _box(Vector3(0.32, 0.03, 0.03)), Color(0.32, 0.22, 0.14), Vector3(0, 0.34, 0))  # the handle bar
	for x: float in [-0.145, 0.145]:
		_part(n, _box(Vector3(0.02, 0.12, 0.02)), Color(0.32, 0.22, 0.14), Vector3(x, 0.28, 0))
	water.mesh = _cyl(0.138, 0.138, 0.008, 14)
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
	_stream.mesh = _cyl(0.012, 0.01, 1.0, 6)
	add_child(_stream)
	MakingStage.no_shadow(_stream)
	# the hall's water jar (옹기), by the hearth on the way in
	_jar.transform = Transform3D(Basis(Vector3.UP, 0.6), fire + Vector3(-0.95, 0.0, 0.85))
	var clay := Color(0.33, 0.2, 0.12)
	_part(_jar, _cyl(0.2, 0.17, 0.42, 14), clay, Vector3(0, 0.21, 0))
	_part(_jar, _cyl(0.13, 0.2, 0.1, 14), clay, Vector3(0, 0.47, 0))
	add_child(_jar)
	var m := SphereMesh.new()
	m.radius = 0.012
	m.height = 0.024
	m.radial_segments = 6
	m.rings = 3
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(0.85, 0.93, 1.0)
	m.material = sm
	_splash.mesh = m
	_splash.amount = 14
	_splash.lifetime = 0.45
	_splash.direction = Vector3.UP
	_splash.spread = 70.0
	_splash.initial_velocity_min = 0.4
	_splash.initial_velocity_max = 0.9
	_splash.gravity = Vector3(0, -6.0, 0)
	_splash.emitting = false
	add_child(_splash)
	var hand: PackedScene = load("res://assets/garden/hand.glb")
	hand_r = hand.instantiate()
	hand_l = hand.instantiate()
	add_child(hand_r)
	add_child(hand_l)
	var soot: Array[ShaderMaterial] = []
	MakingStage.relight(hand_r, soot)
	MakingStage.relight(hand_l, soot)
	for n: Node3D in [hand_r, hand_l]:
		MakingStage.no_shadow(n)
	_rest()


func _rest() -> void:
	_bucket.visible = false
	_stream.visible = false
	hand_r.visible = false
	hand_l.visible = false
	_splash.emitting = false


func busy() -> bool:
	return stage != ""


func hides_hero() -> bool:
	return stage != ""


## E / #use / the tour's "use" at a source with an empty bucket: draw. True when it took the press.
func use(p: Object, j: Dictionary) -> bool:
	if stage != "" or str(j.get("bucket", "")) != "" or str(j.get("phase", "")) != "":
		return false
	var k := near_source(p, j)
	if k == "":
		return false
	_start("draw", k, source(k))
	return true


func _start(s: String, k: String, at: Transform3D) -> void:
	stage = s
	kind = k
	_age = 0.0
	_at = at
	var c: Color = taste(k)[6]
	_bucket_water.material_override = _mat(c)
	_stream.material_override = _mat(c)
	var body := at * Vector3(0, 0.95, 0.75)
	_hr = MakingStage._hand_xf(at * Vector3(0.2, 0.4, 0.15), body)
	_hl = MakingStage._hand_xf(at * Vector3(-0.2, 0.4, 0.15), body)


## Per frame. `hero_shown`: the hero is drawn (the carried bucket goes with him). `free`: nothing else
## holds the camera (a guest being served): only then does he stop to pour.
func update(dt: float, p: Object, j: Dictionary, hero_shown: bool, free := true) -> void:
	var carrying := str(j.get("bucket", "")) if not j.is_empty() else ""
	var at := Vector2(float(p.get("x")), float(p.get("z")))
	if stage == "" and free and carrying != "" and int(p.get("ground")) == 3 and str(j.get("phase", "")) == "" \
			and (at.distance_to(Vector2(_jar.position.x, _jar.position.z)) < JAR_REACH or at.distance_to(Vector2(fire.x, fire.z)) < 2.6):  # by the jar, or at the hearth (the tour's way in)
		_start("pour", carrying, _jar.transform)
	_carry.visible = carrying != "" and stage == "" and hero_shown
	if _carry.visible:
		var yaw := float(p.get("heading"))
		var b := Basis(Vector3.UP, yaw)
		_carry.transform = Transform3D(b.scaled(Vector3.ONE * 0.85), Vector3(float(p.get("x")), float(p.get("y")), float(p.get("z"))) + b * Vector3(-0.3, 0.42, 0.08))
		_carry_water.material_override = _mat(taste(carrying)[6])
		_carry_water.position = Vector3(0, 0.2, 0)
	if stage == "":
		return
	_age += dt
	if stage == "draw":
		_draw_step(dt)
		if _age >= DRAW_S:
			draw(j, kind)
			_cue("pick")
			_end()
	else:
		_pour_step(dt)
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


## The bucket on the basin's rim under the spout; the left hand cups the stream first, then both hold the rim.
func _draw_step(dt: float) -> void:
	var fill := clampf((_age - 0.3) / (DRAW_S - 0.6), 0.0, 1.0)
	var lift := clampf((_age - (DRAW_S - 0.5)) / 0.5, 0.0, 1.0)
	var base := _at * Vector3(0, 0.33 + 0.12 * lift, 0.16)
	_bucket.visible = true
	_bucket.transform = Transform3D(_at.basis, base)
	_bucket_water.position = Vector3(0, 0.03 + 0.19 * fill, 0)
	var mouth := _at * Vector3(0, 0.79, 0.16)
	var surface := base + _at.basis * Vector3(0, 0.03 + 0.19 * fill, 0)
	_beam(mouth, surface)
	var body := _at * Vector3(0, 0.95, 0.8)
	var in_stream := _age < 1.5
	var left_tip := mouth.lerp(surface, 0.45) + _at.basis * Vector3(-0.015, 0, 0.03) if in_stream else base + _at.basis * Vector3(-0.15, 0.24, 0)
	var right_tip := base + _at.basis * Vector3(0.15, 0.24, 0)
	_hands(dt, right_tip, left_tip, body)
	_splash.emitting = in_stream
	_splash.position = left_tip


## Both hands tip the bucket over the jar's mouth; the stream runs from the lip into the jar.
func _pour_step(dt: float) -> void:
	var tip := clampf(_age / 0.7, 0.0, 1.0) * (1.0 - clampf((_age - (POUR_S - 0.4)) / 0.4, 0.0, 1.0))
	var base := _at * Vector3(0, 0.62, 0.3)
	var b := _at.basis * Basis(Vector3.RIGHT, -1.15 * tip)
	_bucket.visible = true
	_bucket.transform = Transform3D(b, base)
	_bucket_water.position = Vector3(0, 0.2 - 0.15 * clampf((_age - 0.5) / 1.3, 0.0, 1.0), 0)
	var lip := base + b * Vector3(0, 0.24, -0.15)
	var mouth := _at * Vector3(0, 0.52, 0)
	_stream.visible = tip > 0.6
	if _stream.visible:
		_beam(lip, mouth)
	var body := _at * Vector3(0, 1.0, 0.95)
	_hands(dt, base + b * Vector3(0.16, 0.14, 0.05), base + b * Vector3(-0.16, 0.14, 0.05), body)
	_splash.emitting = _stream.visible
	_splash.position = mouth


func _beam(from: Vector3, to: Vector3) -> void:
	_stream.visible = true
	var d := to - from
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var wob := 1.0 + 0.15 * sin(_age * 30.0)
	_stream.transform = Transform3D(Basis(x * wob, y * d.length(), x.cross(y) * wob), from + d * 0.5)


func _hands(dt: float, right: Vector3, left: Vector3, body: Vector3) -> void:
	var side := (_at.basis * Vector3.RIGHT) * 0.2
	var k := 1.0 - exp(-dt / 0.08)
	_hr = _hr.interpolate_with(MakingStage._hand_xf(right, body + side), k)
	_hl = _hl.interpolate_with(MakingStage._hand_xf(left, body - side), k)
	hand_r.visible = true
	hand_l.visible = true
	hand_r.transform = _hr
	hand_l.transform = Transform3D(_hl.basis * Basis.from_scale(Vector3(-1, 1, 1)), _hl.origin)


## What the camera looks at (soljae _clear_crowns keeps tree crowns off this line).
func focus() -> Vector3:
	return _at * Vector3(0, 0.5, 0.15) - Vector3(0, 1.05, 0)


## From his left, at bucket height: the left hand in the stream is nearest the lens and the sleeves run
## off to the right (the hand model is a whole forearm; from behind the shoulder it fills the screen).
func camera(cam: Camera3D, aspect: float) -> void:
	var portrait := aspect < 1.0
	var eye := _at * (Vector3(-1.05, 0.95, 0.45) if portrait else Vector3(-1.2, 0.9, 0.5))
	if stage == "pour":
		eye = _at * Vector3(-1.15, 1.2, 0.7)
	cam.global_position = eye
	cam.look_at(_at * Vector3(0, 0.52 if stage == "draw" else 0.6, 0.18), Vector3.UP)


func state() -> Dictionary:
	return {"stage": stage, "kind": kind, "age": snappedf(_age, 0.01)}
