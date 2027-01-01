# New (issue 8, 밤의 놀이): no original function. After dark (the hour button's 저녁) fireflies drift and blink
# round 문길, each camp's lanterns can be put out and lit again at the camp's lantern post, and the 찻자리
# becomes 달맞이 차 (systems/vista: the same mat, the view shot turned to the moon).
class_name NightPlay
extends Node3D
## attach(baked) once. Per frame: update(dt, player, journey, tour label, held). use(p, j, by_tour) on E /
## #use / the tour's "use" at the post: true when it took the press.
## The lanterns of a camp are the ones data/emitters.json finds from its fire (the post's paper lantern,
## the stone lantern, the hall's two lamps once built); off, their glow fades (emissive and Emitters.dim).
## The tour's 밤 · 등롱 turns the hour to 저녁 (as the hour button does), puts the camp's lanterns out and
## lights them again; once its night errands are done it turns the hour back to where it was.
## Save: j.lanterns = {island id: false} for a camp whose lanterns are out (missing = lit).

const POST := Vector3(1.25, 0.0, 1.25)  # the lantern post, from a camp's fire (camp.js)
const STAND := Vector3(0.55, 0.0, 0.75)  # where the tour stops: in front of the post, on the fire's side
const REACH := 1.5
const DARK := 0.5  # Daylight.night from which it is night here
const FADE := 1.6  # lantern on/off per second
const OFF_FOR := 2.4  # the tour: dark this long, then lit again
const AUTO := 3.6
const SHOT := 2.6  # s the press holds the side shot (him and the lantern, not his back over it)
const LAMP_Y := 1.3  # the post's lantern above the ground, when its mesh is not found
const MOTES := 34
const NEAR := Vector2(1.0, 4.5)  # m round him where a firefly appears
const FAR := 6.5  # further than this and it comes back near him
const MOTE := Color(0.85, 1.0, 0.55)

var hour_to: Callable  # soljae: set the hour through the hour button (label, save)
var _baked: Node
var _hosts := {}  # island -> [[GeometryInstance3D, surface, ShaderMaterial base, ShaderMaterial copy]]
var _level := {}  # island -> 0..1 lit
var _auto := 0.0
var _shot := 0.0  # s left of the side shot that shows the post's lantern going out / coming on
var _shot_at := Vector3.ZERO  # the post's lantern
var _shot_island := -1
var _auto_island := -1
var _back := -1.0  # the hour to return to after the tour's night
var _motes: MultiMeshInstance3D
var _pos: Array[Vector3] = []
var _phase: Array[float] = []
var _t := 0.0


static func attach(baked: Node) -> NightPlay:
	var n := NightPlay.new()
	n.name = "밤의 놀이 (issue 8)"
	n._baked = baked
	baked.get_parent().add_child(n)
	return n


static func box(j: Dictionary) -> Dictionary:
	if not j.get("lanterns") is Dictionary:
		j.lanterns = {}
	return j.lanterns


static func lit(j: Dictionary, island: int) -> bool:
	return bool(box(j).get(str(island), true))


## The "Daylight" autoload (SkyState), also from the tools' SceneTree scripts.
static func day() -> SkyState:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Daylight") as SkyState if tree else null


static func is_night() -> bool:
	return day() != null and day().night >= DARK


static func fire(island: int) -> Vector3:
	if Tour.world.is_empty() or island < 0 or island >= (Tour.world.places as Array).size():
		return Vector3.INF
	var f: Dictionary = Tour.world.places[island].fire
	return Vector3(float(f.x), float(f.y), float(f.z))


## At a camp's post (any hour; the HUD shows it only at night).
func near(p: Object) -> int:
	var i := int(p.get("ground"))
	var c := fire(i)
	if c == Vector3.INF or hosts(i).is_empty():
		return -1
	var at := c + POST
	return i if Vector2(float(p.get("x")) - at.x, float(p.get("z")) - at.z).length() < REACH else -1


func can_use(p: Object, j: Dictionary) -> bool:
	return is_night() and not j.is_empty() and str(j.get("phase", "")) == "" and near(p) >= 0 and _auto <= 0.0


## The tour's stop for 밤 · 등롱: in front of this camp's post.
func spot(home: int) -> Variant:
	var c := fire(home)
	if c == Vector3.INF or hosts(home).is_empty():
		return null
	return {"x": c.x + STAND.x, "z": c.z + STAND.z, "act": "use"}


## The 등롱 press: from the side, so the lantern is not behind him.
func framing() -> bool:
	return _shot > 0.0


func camera(cam: Camera3D, aspect: float, p: Object) -> void:
	var him := Vector3(float(p.get("x")), float(p.get("y")) + 0.9, float(p.get("z")))
	var flat := Vector3(_shot_at.x - him.x, 0.0, _shot_at.z - him.z)
	var side := flat.cross(Vector3.UP).normalized() if flat.length() > 0.05 else Vector3.RIGHT
	var f := fire(_shot_island)
	if side.dot(Vector3(f.x - him.x, 0.0, f.z - him.z)) > 0.0:
		side = -side  # the side away from the fire: nothing between the lens and the two of them
	var mid := (him + _shot_at) * 0.5
	var r := 3.4 if aspect < 0.8 else 2.8
	cam.global_position = mid + side * r - flat.normalized() * 0.6 + Vector3(0.0, 0.5, 0.0)
	cam.look_at(mid, Vector3.UP)


func busy() -> bool:
	return _auto > 0.0


func use(p: Object, j: Dictionary, by_tour := false) -> bool:
	if _auto > 0.0:
		return true
	var i := near(p)
	if i < 0 or j.is_empty() or str(j.get("phase", "")) != "":
		return false
	if not is_night():
		if not by_tour or not hour_to.is_valid():
			return false
		if _back < 0.0:
			_back = day().hour
		hour_to.call(SkyState.HOURS[3])  # the tour: 저녁, as the hour button does it
	if by_tour:
		_auto = AUTO
		_auto_island = i
		if not lit(j, i):
			box(j)[str(i)] = true  # out from before: light it first, the rest of the beat puts it out and back
	_toggle(j, i)
	return true


func _toggle(j: Dictionary, i: int) -> void:
	_shot = SHOT
	_shot_island = i
	_shot_at = fire(i) + POST + Vector3(0.0, LAMP_Y, 0.0)
	var best := 9.0
	for h: Array in hosts(i):  # the paper lantern itself: the lamp mesh nearest the post
		var g: GeometryInstance3D = h[0]
		if is_instance_valid(g) and g.is_inside_tree():
			var c := g.global_transform * g.get_aabb().get_center()
			var d := Vector2(c.x - _shot_at.x, c.z - _shot_at.z).length()
			if d < best:
				best = d
				_shot_at = c
	if lit(j, i):
		box(j)[str(i)] = false
	else:
		box(j).erase(str(i))
	var audio := get_tree().root.get_node_or_null("Audio") if is_inside_tree() else null
	if audio:
		audio.call("cue", "lid")


## The lamps of a camp: data/emitters.json's camp finds for "lantern", the nearest small mesh to each.
func hosts(i: int) -> Array:
	if _hosts.has(i):
		return _hosts[i]
	var out: Array = []
	var c := fire(i)
	if c == Vector3.INF or _baked == null:
		return out
	var small: Array[GeometryInstance3D] = []
	for n: Node in _baked.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		var ab := gi.global_transform * gi.get_aabb()
		if ab.size.length() < 2.5 and ab.get_center().distance_to(c) < 8.0:
			small.append(gi)
	var kinds: Dictionary = Emitters._data().kinds
	for f: Dictionary in kinds.lantern.find:
		if not f.has("camp"):
			continue
		var gi := Emitters._nearest(small, c + Emitters._vec(f.camp), 0.6)
		if gi == null or not gi is MeshInstance3D or (gi as MeshInstance3D).mesh == null:
			continue
		for s in (gi as MeshInstance3D).mesh.get_surface_count():
			var m := (gi as MeshInstance3D).mesh.surface_get_material(s) as ShaderMaterial
			if m and m.get_shader_parameter(&"emissive") is Vector3:
				out.append([gi, s, m, m.duplicate()])
	_hosts[i] = out
	return out


func update(dt: float, p: Object, j: Dictionary, label: String, held: bool) -> void:
	_t += dt
	_shot = maxf(_shot - dt, 0.0) if near(p) == _shot_island else 0.0  # walked off: the usual camera
	if _auto > 0.0:
		var was := _auto
		_auto -= dt
		if was > AUTO - OFF_FOR and _auto <= AUTO - OFF_FOR and not j.is_empty():
			_toggle(j, _auto_island)  # the tour lights it again
	if _back >= 0.0 and not held and _auto <= 0.0 and not label.begins_with("밤") and not label.begins_with("달맞이"):
		if hour_to.is_valid():
			hour_to.call(_back)  # the tour's night is over
		_back = -1.0
	for i: int in _hosts.keys() + ([int(p.get("ground"))] if int(p.get("ground")) >= 0 else []):
		var want := 1.0 if j.is_empty() or lit(j, i) else 0.0
		var now := float(_level.get(i, 1.0))
		if now == want and want == 1.0:
			continue
		now = move_toward(now, want, dt * FADE)
		_level[i] = now
		for h: Array in hosts(i):
			var gi: MeshInstance3D = h[0]
			if now >= 1.0:
				gi.set_surface_override_material(int(h[1]), null)
				Emitters.dim.erase(gi)
			else:
				var base: ShaderMaterial = h[2]
				var copy: ShaderMaterial = h[3]
				copy.set_shader_parameter(&"emissive", (base.get_shader_parameter(&"emissive") as Vector3) * now)
				gi.set_surface_override_material(int(h[1]), copy)
				Emitters.dim[gi] = now
	_fireflies(dt, p)


func _ready() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = MOTES
	var q := QuadMesh.new()
	q.size = Vector2(0.2, 0.2)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = false
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.12, Color(1, 1, 1, 1))
	g.add_point(0.3, Color(1, 1, 1, 0.35))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 32
	tex.height = 32
	m.albedo_texture = tex
	q.material = m
	mm.mesh = q
	_motes = MultiMeshInstance3D.new()
	_motes.multimesh = mm
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes.visible = false
	_motes.name = "반딧불"
	add_child(_motes)
	for k in MOTES:
		_pos.append(Vector3.INF)
		_phase.append(randf() * TAU)


## Fireflies: each drifts on its own slow curve and blinks; one that falls behind comes back near him.
func _fireflies(dt: float, p: Object) -> void:
	var dark := clampf((day().night - 0.3) / 0.5, 0.0, 1.0)
	_motes.visible = dark > 0.0 and int(p.get("ground")) >= 0
	if not _motes.visible:
		return
	var me := Vector3(float(p.get("x")), float(p.get("y")), float(p.get("z")))
	var ground := int(p.get("ground"))
	var mm := _motes.multimesh
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := cam.global_position if cam else Vector3.INF
	for k in MOTES:
		var at := _pos[k]
		if at == Vector3.INF or Vector2(at.x - me.x, at.z - me.z).length() > FAR:
			var a := randf() * TAU
			var r := randf_range(NEAR.x, NEAR.y)
			at = me + Vector3(cos(a) * r, 0.0, sin(a) * r)
			at.y = Terrain.height(ground, at.x, at.z) + randf_range(0.35, 1.7)
		var ph := _phase[k]
		at += Vector3(sin(_t * 0.7 + ph), 0.6 * sin(_t * 1.1 + ph * 2.0), cos(_t * 0.6 + ph * 1.5)) * 0.25 * dt
		_pos[k] = at
		var blink := pow(maxf(0.0, sin(_t * (0.9 + 0.5 * fmod(ph, 1.0)) + ph)), 2.0)
		mm.set_instance_transform(k, Transform3D(Basis(), at))
		var lens := clampf((at.distance_to(eye) - 1.2) / 1.5, 0.0, 1.0)  # none swells up against the lens
		mm.set_instance_color(k, Color(MOTE.r, MOTE.g, MOTE.b, dark * lens * (0.15 + 0.85 * blink)))


func state(j: Dictionary) -> Dictionary:
	var out := {"night": snappedf(day().night, 0.01), "motes": _motes.visible, "auto": snappedf(_auto, 0.01), "back": _back, "lanterns": box(j).duplicate() if not j.is_empty() else {}}
	for i: int in _level:
		out["level" + str(i)] = snappedf(float(_level[i]), 0.01)
	return out
