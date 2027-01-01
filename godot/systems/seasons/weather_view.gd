# New (issue 5). Rain, mist and snow round the player, and the 약초섬 tea bush in its season. No words.
class_name WeatherView
extends Node3D
## The day's weather (TeaSeason.weather) falls round the point between the camera and 문길 wherever he is, and stops
## under a roof (Flight.inside). The wild bush (MakingStage props.bush) shows its season: pale new shoots in spring
## (a bright tuft while the first flush waits), a dense dark crown in summer, white tea flowers in autumn, snow on it in
## winter; beads of dew after rain or in mist.

const VEIL := {"rain": Color(0.3, 0.35, 0.44, 0.24), "snow": Color(0.9, 0.93, 1.0, 0.14), "mist": Color(0.92, 0.94, 0.96, 0.1)}  # overcast, over the 3D view only
const HAZE := {"mist": Color(0.93, 0.95, 0.97, 0.3), "rain": Color(0.55, 0.6, 0.68, 0.2), "snow": Color(0.96, 0.97, 1.0, 0.16)}

var weather := ""
var season := ""
var _rain: CPUParticles3D
var _snow: CPUParticles3D
var _mist: CPUParticles3D
var _bush: Node3D
var _looks := {}  # season → Node3D on the bush
var _dew: Node3D
var _first: Node3D  # the first flush tuft
var _veil: MeshInstance3D  # a thin overcast in front of the camera on rain, snow and mist days


static func attach(parent: Node) -> WeatherView:
	var w := WeatherView.new()
	w.name = "WeatherView"
	parent.add_child(w)
	return w


static func _soft() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _fall(amount: int, life: float, size: Vector2, col: Color, soft: bool, billboard: BaseMaterial3D.BillboardMode) -> CPUParticles3D:
	var c := CPUParticles3D.new()
	c.amount = amount
	c.lifetime = life
	c.preprocess = life  # every particle emitted once: a never-emitted one draws as a black square (issue 4)
	c.local_coords = false  # the drops stay where they fell while he walks
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = billboard
	m.billboard_keep_scale = true
	m.albedo_color = col
	m.vertex_color_use_as_albedo = false
	m.no_depth_test = false
	if soft:
		m.albedo_texture = _soft()
	q.material = m
	c.mesh = q
	c.visible = false
	add_child(c)
	return c


func _init() -> void:
	_rain = _fall(1800, 0.75, Vector2(0.025, 0.7), Color(0.8, 0.86, 0.96, 0.6), false, BaseMaterial3D.BILLBOARD_FIXED_Y)
	_rain.emission_box_extents = Vector3(7, 0.5, 7)
	_rain.direction = Vector3(0.08, -1, 0)
	_rain.spread = 2.0
	_rain.initial_velocity_min = 15.0
	_rain.initial_velocity_max = 18.0
	_rain.gravity = Vector3(0, -6, 0)
	_snow = _fall(1400, 7.0, Vector2(0.12, 0.12), Color(1, 1, 1, 0.95), true, BaseMaterial3D.BILLBOARD_ENABLED)
	_snow.emission_box_extents = Vector3(7, 0.5, 7)
	_snow.direction = Vector3(0, -1, 0)
	_snow.spread = 25.0
	_snow.initial_velocity_min = 0.6
	_snow.initial_velocity_max = 1.1
	_snow.gravity = Vector3(0.25, -0.4, 0.1)
	_snow.scale_amount_min = 0.6
	_snow.scale_amount_max = 1.5
	_mist = _fall(30, 10.0, Vector2(6, 3.2), Color(0.93, 0.95, 0.97, 0.3), true, BaseMaterial3D.BILLBOARD_ENABLED)
	_mist.emission_box_extents = Vector3(11, 0.5, 11)
	_mist.direction = Vector3(1, 0, 0.3)
	_mist.spread = 40.0
	_mist.initial_velocity_min = 0.2
	_mist.initial_velocity_max = 0.45
	_mist.gravity = Vector3.ZERO
	var fade := Gradient.new()  # each bank drifts in and out
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.3, Color(1, 1, 1, 1))
	fade.add_point(0.7, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	_mist.color_ramp = fade
	(_mist.mesh.surface_get_material(0) as StandardMaterial3D).vertex_color_use_as_albedo = true


func _m(c: Color, glow := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = MakingStage.PROP_SHADER
	m.set_shader_parameter("albedo", c)
	m.set_shader_parameter("emissive", Vector3(c.r, c.g, c.b) * glow)
	return m


func _bit(parent: Node3D, mesh: Mesh, m: Material, at: Vector3, sc := Vector3.ONE) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = at
	mi.scale = sc
	mi.layers = 1 | BakedScene.SHADOW_LAYER
	parent.add_child(mi)


## The wild bush's prop (MakingStage props.bush): builds its four looks once. `top`: its crown height (m).
func dress(bush: Node3D, top: float) -> void:
	_bush = bush
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	var petal := BoxMesh.new()
	petal.size = Vector3(1, 1, 1)
	for s: String in TeaSeason.SEASONS:
		var n := Node3D.new()
		n.visible = false
		bush.add_child(n)
		_looks[s] = n
	for i in 14:  # spring: pale new shoots all over the crown
		var a := i * 2.39
		var r := 0.16 + 0.16 * fmod(i * 0.37, 1.0)
		_bit(_looks.spring, ball, _m(Color(0.72, 0.88, 0.42)), Vector3(cos(a) * r, top - 0.04 + 0.05 * fmod(i * 0.61, 1.0), sin(a) * r), Vector3(0.07, 0.11, 0.07))
	for i in 7:  # summer: a dense dark crown
		var a := i * 0.9
		_bit(_looks.summer, ball, _m(Color(0.13, 0.32, 0.15)), Vector3(cos(a) * 0.2, top - 0.12, sin(a) * 0.2), Vector3(0.28, 0.22, 0.28))
	for i in 14:  # autumn: white tea flowers with a yellow heart (차꽃), all round the crown
		var a := i * 2.1
		var r := 0.2 + 0.18 * fmod(i * 0.53, 1.0)
		var at := Vector3(cos(a) * r, top - 0.2 + 0.24 * fmod(i * 0.43, 1.0), sin(a) * r)
		_bit(_looks.autumn, ball, _m(Color(0.98, 0.97, 0.92), 0.25), at, Vector3(0.12, 0.07, 0.12))
		_bit(_looks.autumn, ball, _m(Color(0.95, 0.78, 0.2), 0.3), at + Vector3(0, 0.035, 0), Vector3(0.05, 0.04, 0.05))
	_bit(_looks.winter, ball, _m(Color(0.96, 0.97, 1.0), 0.1), Vector3(0, top - 0.02, 0), Vector3(0.62, 0.16, 0.62))  # snow on the crown
	for i in 5:
		var a := i * 1.3
		_bit(_looks.winter, ball, _m(Color(0.96, 0.97, 1.0), 0.1), Vector3(cos(a) * 0.3, top - 0.2, sin(a) * 0.3), Vector3(0.2, 0.07, 0.2))
	_first = Node3D.new()
	bush.add_child(_first)
	for i in 7:  # the first flush: a bright gold-green tuft of buds on top
		var a := i * 0.9
		_bit(_first, ball, _m(Color(0.86, 0.95, 0.45), 0.35), Vector3(cos(a) * 0.08, top + 0.05 + 0.03 * (i % 2), sin(a) * 0.08), Vector3(0.05, 0.12, 0.05))
	_dew = Node3D.new()
	bush.add_child(_dew)
	for i in 12:  # dew after rain and in mist
		var a := i * 2.6
		_bit(_dew, ball, _m(Color(0.85, 0.93, 1.0), 0.8), Vector3(cos(a) * 0.34, top - 0.3 + 0.28 * fmod(i * 0.29, 1.0), sin(a) * 0.34), Vector3.ONE * 0.025)


## Per frame. `focus`: a point in front of the camera near him; `under_roof`: he is inside a house;
## `at_bush`: he is on 약초섬 (the bush is only read there, so no other island touches j.garden.wild);
## `cam`: the view's camera (the overcast veil rides on it), or null.
func update(j: Dictionary, focus: Vector3, under_roof: bool, at_bush: bool, cam: Camera3D = null) -> void:
	if j.is_empty():
		return
	var day := TeaSeason.day_of(j)
	weather = TeaSeason.weather(day)
	season = TeaSeason.season(day)
	if cam and _veil == null:
		_veil = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2, 2)
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.no_depth_test = true
		m.render_priority = 100
		q.material = m
		_veil.mesh = q
		_veil.position = Vector3(0, 0, -0.3)
		_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cam.add_child(_veil)
	if _veil:
		_veil.visible = VEIL.has(weather) and not under_roof
		(_veil.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = VEIL.get(weather, Color(0, 0, 0, 0))
	for c: CPUParticles3D in [_rain, _snow, _mist]:
		var on := not under_roof and ((c == _rain and weather == "rain") or (c == _snow and weather == "snow") or (c == _mist and weather != "clear"))  # the haze: white mist, a grey veil of rain, a pale one of snow
		c.visible = on
		c.emitting = on and c.is_inside_tree()  # (headless checks build it outside the tree)
		c.position = focus + Vector3(0, 0.6 if c == _mist else (6.0 if c == _snow else 9.0), 0)  # WeatherView sits at the world origin
	(_mist.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color = HAZE.get(weather, HAZE.mist)
	if _bush and at_bush:
		for s: String in _looks:
			(_looks[s] as Node3D).visible = s == season
		var b := TeaMaking.wild_bush(j)
		_first.visible = TeaSeason.leaf_kind(b, day) == "first" and GardenState.leaf_grade(b, day) != ""
		_dew.visible = weather == "mist" or weather == "rain" or TeaSeason.weather(day - 1) == "rain"


func state() -> Dictionary:
	return {"weather": weather, "season": season, "rain": _rain.visible, "snow": _snow.visible, "mist": _mist.visible and weather == "mist", "haze": _mist.visible,
		"first": _first != null and _first.visible}
