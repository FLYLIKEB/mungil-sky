# New props for tea-garden.md §4–5 (no original): the 약초섬 bush, tray, pan, mat and can, leaves, steam, two hands.
class_name MakingStage
extends Node3D
## Draws one TeaMaking batch at the 약초섬 camp (journey.js places[4]: fire (35, 29, 1.6), spring (35, 29, -2.6)).
## Models: assets/garden/*.glb (Blender script assets/garden/blender/make_props.py). Colours: Look.TEA_*.

const ISLAND := 4
const FIRE := Vector3(35, 29, 1.6)
# Station centres on the ground (y from Terrain). The bush stands behind the spring, the stove left of the fire.
const AT := {
	"bush": Vector2(33.0, -3.4), "tray": Vector2(31.82, 2.2), "pan": Vector2(32.8, 1.9),
	"mat": Vector2(33.78, 2.2), "can": Vector2(34.35, 2.6),  # tray, pan, mat side by side: the camera only slides
}
const STATION := {"pick": "bush", "spread": "tray", "fix": "pan", "roll": "mat", "dry": "pan", "store": "can"}
const STAND := 0.445  # the tray and the mat sit on low wooden stands (tea_stand.glb), above the grass
const SURFACE := {"bush": 0.82, "tray": 0.03 + STAND, "pan": 0.6, "mat": 0.03 + STAND, "can": 0.2 + STAND}  # leaf height above the ground
const LEAVES := 64
const TOOLS := [["basket", Vector2(33.8, -2.8), 0.4], ["seedling", Vector2(32.4, -2.3), 0.0], ["seedling", Vector2(31.9, -2.55), 1.9], ["seedling", Vector2(31.4, -2.8), 4.1]]  # issue 9
const PROP_SHADER := preload("res://render/garden/prop.gdshader")

var props := {}  # name -> Node3D
var flush: Node3D
var leaves := MultiMeshInstance3D.new()
var steam := CPUParticles3D.new()
var hand_r: Node3D
var hand_l: Node3D
var _hr := Transform3D()
var _hl := Transform3D()
var _t := 0.0
var _swirl := 0.0
var _seeds: Array[Vector3] = []  # per leaf: angle, radius 0..1, spin
var _shown := 0  # leaves visible (pick fills them)
var _where := "bush"
var _from := "bush"
var _move := 1.0  # 0..1 travel of the pile between stations
var _mouth: Array[ShaderMaterial] = []  # the stove's fire mouth (glows)


func _ready() -> void:
	for n: String in ["bush", "tray", "pan", "mat", "can"]:
		var file: String = {"bush": "tea_bush", "tray": "tea_tray", "pan": "tea_pan", "mat": "tea_mat", "can": "tea_can"}[n]
		var p: Node3D = (load("res://assets/garden/%s.glb" % file) as PackedScene).instantiate()
		add_child(p)
		p.position = ground(n)
		props[n] = p
		if n != "bush" and n != "pan":
			var st: Node3D = (load("res://assets/garden/tea_stand.glb") as PackedScene).instantiate()
			add_child(st)
			st.position = ground(n)
			st.rotation.y = {"tray": 0.3, "mat": -0.25, "can": 0.6}[n]
			p.position.y += STAND
	(props.pan as Node3D).rotation.y = 0.5
	(props.tray as Node3D).rotation.y = 0.3
	(props.mat as Node3D).rotation.y = -0.25
	flush = (props.bush as Node3D).find_child("flush", true, false)
	for t: Array in TOOLS:  # issue 9: the picking basket by the bush and a row of young plants (TeaTools, Blender)
		var at: Vector2 = t[1]
		TeaTools.make(str(t[0]), self, Vector3(at.x, Terrain.height(ISLAND, at.x, at.y), at.y), Vector3(0, float(t[2]), 0))
	_setup_leaves()
	_setup_steam()
	var hand: PackedScene = load("res://assets/garden/hand.glb")
	hand_r = hand.instantiate()
	hand_l = hand.instantiate()
	add_child(hand_r)
	add_child(hand_l)
	relight(self, _mouth)
	for h: Node3D in [hand_r, hand_l]:
		h.visible = false
		no_shadow(h)  # a hovering hand threw a hard black disc into the pan (the "black dot" in the first recording)


## glTF StandardMaterial3D → the baked world's Lambert (prop.gdshader), cast shadows like baked meshes.
## `soot` collects the fire-mouth surfaces (material "soot") so the caller can make them glow.
static func relight(n: Node, soot: Array[ShaderMaterial]) -> void:
	for c: Node in n.get_children():
		relight(c, soot)
	if not n is MeshInstance3D:
		return
	var mi := n as MeshInstance3D
	if mi.mesh == null or mi.material_override != null:
		return  # generated meshes (the pots) bring their own material
	mi.layers = 1 | BakedScene.SHADOW_LAYER
	for i: int in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
		var m := ShaderMaterial.new()
		m.shader = PROP_SHADER
		m.set_shader_parameter("albedo", src.albedo_color if src else Color.WHITE)
		if (mi.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR) != 0 and src and src.vertex_color_use_as_albedo:
			CampProps.paint(m)  # props-tripo: painted from the Tripo texture (vertex colours), tinted by building.prop_bright
		if src and src.resource_name == "soot":
			soot.append(m)
		mi.set_surface_override_material(i, m)


## Drawn, but not into the shadow map.
static func no_shadow(n: Node) -> void:
	for mi: Node in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 1


## Ground point of a station (Terrain height of 약초섬).
static func ground(n: String) -> Vector3:
	var a: Vector2 = AT[n]
	return Vector3(a.x, Terrain.height(ISLAND, a.x, a.y), a.y)


## Where the leaf pile sits for a step.
static func surface(n: String) -> Vector3:
	return ground(n) + Vector3(0, SURFACE[n], 0)


## [eye, target] close-up for a step, framed for a portrait phone (aspect < 0.85) or a wide screen.
static func view(step: String, aspect: float) -> Array[Vector3]:
	var n: String = STATION.get(step, "pan")
	var c := surface(n)
	var phone := aspect < 0.85
	var back := Vector3(0.25, 0.0, 1.0).normalized()  # cameras look roughly north (toward the spring)
	var dist: float = {"bush": 1.7, "tray": 1.15, "pan": 1.35, "mat": 1.1, "can": 0.9}[n] * (1.25 if phone else 1.0)
	var up: float = {"bush": 0.6, "tray": 1.05, "pan": 1.0, "mat": 1.0, "can": 0.55}[n] * (1.2 if phone else 1.0)
	var eye: Vector3 = c + back * dist + Vector3(0, up, 0)
	var target := c + Vector3(0, -0.05 if not phone else -0.18, 0)  # phone: the station sits a little above centre, thumbs below
	return [eye, target]


func _setup_leaves() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var leaf_scene: Node = (load("res://assets/garden/tea_leaf.glb") as PackedScene).instantiate()
	var mi := leaf_scene.find_child("*", true, false) as MeshInstance3D
	mm.mesh = mi.mesh
	leaf_scene.free()
	mm.instance_count = LEAVES
	leaves.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = PROP_SHADER
	m.set_shader_parameter("use_color", true)
	leaves.material_override = m
	leaves.layers = 1 | BakedScene.SHADOW_LAYER
	leaves.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # moved in _process
	add_child(leaves)
	for i: int in LEAVES:
		_seeds.append(Vector3(i * 2.39996, sqrt((i + 0.5) / LEAVES), fmod(i * 0.618, 1.0)))


func _setup_steam() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.18)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _puff()
	q.material = m
	steam.mesh = q
	steam.amount = 28
	steam.lifetime = 1.6
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	steam.emission_sphere_radius = 0.22
	steam.direction = Vector3.UP
	steam.spread = 12.0
	steam.gravity = Vector3(0, 0.25, 0)
	steam.initial_velocity_min = 0.25
	steam.initial_velocity_max = 0.45
	steam.scale_amount_min = 0.8
	steam.scale_amount_max = 1.6
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.0))
	fade.add_point(0.25, Color(1, 1, 1, 1.0))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0.0))
	steam.color_ramp = fade
	steam.position = surface("pan") + Vector3(0, 0.08, 0)
	steam.emitting = false
	add_child(steam)


## A soft round puff (no texture file).
static func _puff() -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y: int in 32:
		for x: int in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 1.6))
	return ImageTexture.create_from_image(img)


## Per frame: `look` from TeaMaking.look() (or {"where": "store"} at the end), pick progress for the bush.
func update(dt: float, look: Dictionary, picked: int, pickable: bool) -> void:
	_t += dt
	var where: String = STATION.get(look.where, "can")
	if where != _where:
		_from = _where
		_where = where
		_move = 0.0
	_move = minf(1.0, _move + dt / 0.7)
	if flush:
		flush.visible = pickable and picked < 6
		var s := 1.0 - picked / 6.0
		flush.scale = Vector3.ONE * maxf(s, 0.05)
	_shown = LEAVES if look.where != "pick" else int(LEAVES * picked / 6.0)
	# steam and fire
	var st: float = look.get("steam", 0.0)
	steam.emitting = st > 0.02
	var sc := Look.TEA_STEAM.lerp(Look.TEA_STEAM_SWEET, float(look.get("sweet", 0.0)))
	sc.a *= clampf(st, 0.0, 1.0)  # more steam = denser puffs (CPUParticles has no amount ratio)
	steam.color = sc
	var at_pan: bool = where == "pan"
	var flicker := 0.8 + 0.12 * sin(_t * 9.0) + 0.08 * sin(_t * 23.0)
	for m: ShaderMaterial in _mouth:
		m.set_shader_parameter("emissive", Look.TEA_PAN_FIRE * flicker * (1.0 if at_pan else 0.6))
	_place_leaves(look)


func _place_leaves(look: Dictionary) -> void:
	var tone: float = look.get("tone", 0.0)
	var i0 := clampi(int(floorf(tone)), 0, 3)
	var col := Look.TEA_LEAF_TONES[i0].lerp(Look.TEA_LEAF_TONES[i0 + 1], clampf(tone - i0, 0.0, 1.0))
	col = col.lerp(Look.TEA_STEAM_SWEET, 0.18 * float(look.get("sweet", 0.0)))
	var kind := str(look.get("season", "plain"))
	if kind != "plain":
		col = col.lerp(TeaSeason.tint(kind), lerpf(0.65, 0.2, clampf(tone / 4.0, 0.0, 1.0)))  # issue 5: the season's leaf shows through the making
	var curl: float = look.get("curl", 0.0)
	var a := surface(_from)
	var b := surface(_where)
	var e := _move * _move * (3.0 - 2.0 * _move)
	var mm := leaves.multimesh
	var radius: float = {"bush": 0.12, "tray": 0.32, "pan": 0.3, "mat": 0.3, "can": 0.05}[_where]
	var tossing: bool = look.where == "fix"
	for i: int in LEAVES:
		var sd: Vector3 = _seeds[i]
		var ang := sd.x + (_swirl if _where == "pan" else 0.0)
		var r := sd.y * radius * (1.0 - 0.35 * curl)
		var p := a.lerp(b, e) + Vector3(cos(ang) * r, 0.004 * (i % 5), sin(ang) * r)
		p.y += sin(e * PI) * 0.35  # the pile hops between stations
		if _where == "pan":
			p.y -= 0.06 * (1.0 - sd.y * sd.y)  # the pan is a bowl
			if tossing:
				p.y += maxf(0.0, sin(_t * 6.0 + sd.z * 6.283)) * 0.05
		if _where == "bush" and look.where == "pick":
			p = surface("bush") + Vector3(cos(ang) * 0.25, 0.1 + 0.02 * (i % 4), sin(ang) * 0.25)  # shoots on the bush top
		var basis := Basis(Vector3.UP, ang * 1.7 + sd.z * 5.0) * Basis(Vector3.RIGHT, 0.4 * sin(sd.z * 9.0) + curl * 1.2)
		basis = basis.scaled(Vector3(1.0 - 0.55 * curl, 1.0, 1.0 + 0.1 * curl) * (1.4 if i < _shown else 0.0))
		mm.set_instance_transform(i, Transform3D(basis, p))
		mm.set_instance_color(i, col.darkened(0.08 * fmod(sd.z * 7.0, 1.0)))


## Turns the pile in the pan (the hand's circling, radians).
func swirl(d_angle: float) -> void:
	_swirl += d_angle


## Both hands: fingertips at `right` / `left` (world), coming from `from` (the camera side). Hidden when not `on`.
## from_r/from_l: the shoulders (GardenMaking puts them below and in front of the camera, so the arms come up from the screen's bottom edge).
func hands(right: Vector3, left: Vector3, from_r: Vector3, from_l: Vector3, on: bool, dt: float) -> void:
	for h: Node3D in [hand_r, hand_l]:
		h.visible = on
	if not on:
		return
	var k := 1.0 - exp(-dt / 0.08)
	_hr = _hr.interpolate_with(_hand_xf(right, from_r), k)
	_hl = _hl.interpolate_with(_hand_xf(left, from_l), k)
	hand_r.transform = _hr
	hand_l.transform = Transform3D(_hl.basis * Basis.from_scale(Vector3(-1, 1, 1)), _hl.origin)  # mirrored right hand


## Model: fingers along +Z, palm down, wrist at the origin, fingertips ~0.14 m out.
static func _hand_xf(tip: Vector3, from: Vector3) -> Transform3D:
	var d := (tip - from).normalized()
	return Transform3D(Basis.looking_at(-d, Vector3.UP), tip - d * 0.14)
