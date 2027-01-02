# props-tripo (bundles/props-tripo): still things the original built from boxes and cylinders, remade as
# concept picture (GPT Image) → Tripo → Blender (assets/props_tripo/blender/*.py, the .blend files).
class_name CampProps
extends Node3D
## The hall garden's 석등 (camp.js teaHouse garden, island 3): the bake's five stone parts (plinth, pillar,
## capital, roof, finial) are hidden and the Tripo lantern stands in their place. The bake's paper light
## (the box the sky warms at dusk, NightPlay puts out and Emitters haloes, data/emitters.json) is kept,
## made smaller and set inside the new lantern's fire chamber, so dusk and 등롱 work as before.
## Every camp's hearth: camp.js's big smooth iron vessel (lid, knob, half-ring handle) becomes a Tripo 차솥
## (hagama: a brim round its middle, lid and knob, two lugs). The baked vessel node is kept and given the
## new mesh, so BrewStage still hides it while the guests' kettle is out and the steam keeps its place;
## the lid, knob and handle are hidden (the kama has its own). Its brim rests on an iron trivet (gotoku) in the fire.
## Every camp's paper-lantern post (camp.js: a pole and a flat cap round the paper shade at 1.18 m): the pole
## and cap are hidden and a Blender post stands there (footing stone, cedar post, a frame round the shade and
## a small hipped cap; thin wood, made directly, assets/props_tripo/blender/lantern_post.py). The round shade is
## hidden too; its material (Sky warms it at dusk, NightPlay's 등롱) goes on the post's four flat paper panels.
## The 화로 · 무쇠 주전자 · 물통 are the same tool_*.glb names in assets/tea_tools (TeaTools), remade the same way;
## their colours are vertex colours painted from the Tripo texture (MakingStage.relight → use_color).
## Tune (building.*): 석등 크기, 새 사물 밝기.

const LANTERN := "res://assets/props_tripo/prop_stone_lantern.glb"
const ISLAND := 3
const AT := Vector3(-3.3, 0.0, -0.3)  # from the hall's fire (camp.js garden)
const STONE := [0.12, 0.49, 0.78, 1.16, 1.27]  # centre heights of the baked stone parts hidden (camp.js)
const WINDOW := 0.95  # the baked paper light's centre
const CHAMBER := 0.755  # the fire chamber's middle in prop_stone_lantern.glb (windows 0.68-0.83 m)
const LIGHT_SCALE := Vector3(0.3, 0.42, 0.3)  # a candle-sized light in the chamber: by day a small pale thing, not a sky-blue box
const KAMA := "res://assets/props_tripo/prop_hearth_kama.glb"
const HEARTH := Vector3(-0.41, 0.0, 0.0)  # the iron vessel's axis from each camp's fire (camp.js)
const KAMA_Y := 0.45  # its base over the ground: the brim rests on the trivet, the flames stay under the bowl
const GOTOKU := "res://assets/props_tripo/prop_gotoku.glb"  # the iron trivet the kama's brim rests on (blender/gotoku.py)
const POST := "res://assets/props_tripo/prop_lantern_post.glb"
const POST_AT := Vector3(1.25, 0.0, 1.25)  # from each camp's fire (camp.js, NightPlay.POST)
const POST_PARTS := [0.55, 1.34]  # centre heights of the baked pole and cap hidden (the shade at 1.18 stays)
const KEYS := {
	"building.lantern_size": ["석등 크기 (다실 정원 석등, 배수)", 0.6, 1.6, 1.0],
	"building.prop_bright": ["새 사물 밝기 (Tripo로 다시 만든 석등·차솥·화로·주전자·물통 색, 배수)", 0.5, 1.8, 1.0],
}

static var bright := 1.0
static var _painted: Array[ShaderMaterial] = []
static var _self: CampProps

var lantern: Node3D
var light: MeshInstance3D
var hidden: Array[MeshInstance3D] = []
var kamas: Array[MeshInstance3D] = []  # the baked vessels now drawing the 차솥
var posts: Array[Node3D] = []
var _layers := {}  # MeshInstance3D -> its render layers before
var _base := Vector3.ZERO
var _light_scale := Vector3.ONE
var _size := 1.0


## Once, after the bake is in the tree (soljae). Returns null when the bake has no hall garden.
static func attach(baked: Node) -> CampProps:
	var f: Dictionary = Tour.world.places[ISLAND].fire
	var fire := Vector3(float(f.x), float(f.y), float(f.z))
	var c := CampProps.new()
	c.name = "props_tripo"
	for n: Node in baked.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var ab := mi.global_transform * mi.get_aabb()
		var d := ab.get_center() - fire
		if Vector2(d.x - AT.x, d.z - AT.z).length() > 0.08 or ab.size.length() > 1.2:
			continue
		if absf(d.y - WINDOW) < 0.03:
			c.light = mi
			continue
		for h: float in STONE:
			if absf(d.y - h) < 0.03:
				c._drop(mi)
	if c.light == null or c.hidden.size() != STONE.size():
		push_warning("props-tripo: the hall garden lantern is not in this bake (%d parts)" % c.hidden.size())
		for mi: MeshInstance3D in c.hidden:
			mi.layers = c._layers[mi]
		c.free()
		return null
	c._base = fire + AT
	c._light_scale = c.light.global_transform.basis.get_scale()
	baked.get_parent().add_child(c)
	c._hearths(baked)
	c._posts(baked)
	c.lantern = (load(LANTERN) as PackedScene).instantiate() as Node3D
	c.lantern.name = "stone_lantern"
	c.add_child(c.lantern)
	MakingStage.relight(c.lantern, [])
	TeaTools.ink(c.lantern)
	_self = c
	c._fit()
	return c


## camp.js's hearth vessel at every camp → the 차솥 (same node), its lid, knob and handle hidden.
func _hearths(baked: Node) -> void:
	var src := (load(KAMA) as PackedScene).instantiate()
	var km := (src.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	src.free()
	var m := ShaderMaterial.new()
	m.shader = MakingStage.PROP_SHADER
	paint(m)
	var trivet: PackedScene = load(GOTOKU) if ResourceLoader.exists(GOTOKU) else null
	var fires: Array[Vector3] = []
	for p: Dictionary in Tour.world.places:
		fires.append(Vector3(float(p.fire.x), float(p.fire.y), float(p.fire.z)))
	var found := {}  # camp -> [MeshInstance3D]
	for n: Node in baked.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var ab := mi.global_transform * mi.get_aabb()
		for k: int in fires.size():
			var d := ab.get_center() - fires[k]
			if Vector2(d.x - HEARTH.x, d.z - HEARTH.z).length() < 0.45 and d.y > 0.55 and d.y < 1.2 and ab.size.length() < 1.6:  # BrewStage's on_hook
				(found.get_or_add(k, []) as Array).append(mi)
	for k: int in found:
		var parts: Array = found[k]
		parts.sort_custom(func(a: MeshInstance3D, b: MeshInstance3D) -> bool: return a.get_aabb().get_volume() * a.global_transform.basis.determinant() > b.get_aabb().get_volume() * b.global_transform.basis.determinant())
		var vessel: MeshInstance3D = parts[0]
		if (vessel.global_transform * vessel.get_aabb()).size.x < 0.6:
			continue  # not camp.js's vessel
		for i: int in range(1, parts.size()):
			_drop(parts[i])
		var old := vessel.get_node_or_null("toon hull")
		if old:
			old.free()
		vessel.mesh = km
		vessel.material_override = m
		vessel.global_transform = Transform3D(Basis.IDENTITY, fires[k] + HEARTH + Vector3(0, KAMA_Y, 0))
		Toon._add_hull(vessel)
		kamas.append(vessel)
		if trivet:  # not under the vessel: it stays on the fire while BrewStage hides the kama
			var g := trivet.instantiate() as Node3D
			g.name = "gotoku"
			add_child(g)
			g.global_position = fires[k] + HEARTH
			MakingStage.relight(g, [])
			TeaTools.ink(g)


## camp.js's lantern post at every camp → the Blender post round the baked shade.
func _posts(baked: Node) -> void:
	if not ResourceLoader.exists(POST):
		return
	var scene := load(POST) as PackedScene
	for p: Dictionary in Tour.world.places:
		var at := Vector3(float(p.fire.x), float(p.fire.y), float(p.fire.z)) + POST_AT
		var parts: Array[MeshInstance3D] = []
		var shade: MeshInstance3D = null
		for n: Node in baked.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var ab := mi.global_transform * mi.get_aabb()
			var d := ab.get_center() - at
			if Vector2(d.x, d.z).length() > 0.05 or ab.size.length() > 1.3:
				continue
			if absf(d.y - 1.18) < 0.03:
				shade = mi
			for h: float in POST_PARTS:
				if absf(d.y - h) < 0.03:
					parts.append(mi)
		if shade == null or parts.size() != POST_PARTS.size():
			continue  # not camp.js's post here
		var post := scene.instantiate() as Node3D
		post.name = "lantern_post"
		add_child(post)
		post.global_position = at
		var paper := post.find_child("lantern_paper", true, false) as MeshInstance3D
		MakingStage.relight(post, [])
		TeaTools.ink(post)
		if paper:
			paper.material_override = shade.material_override if shade.material_override else shade.get_active_material(0)
			paper.layers = shade.layers
			var hull := paper.get_node_or_null("toon hull")
			if hull:
				hull.free()  # the frame draws the lines; a hull round 4 mm panels fights the paper			_drop(shade)
		for mi: MeshInstance3D in parts:
			_drop(mi)
		posts.append(post)


## Out of every camera and the shadow pass, but still "visible": soljae._show_hall and BrewStage set the
## baked parts' visibility themselves, and the lights' finders (Emitters, NightPlay) still see their boxes.
func _drop(mi: MeshInstance3D) -> void:
	_layers[mi] = mi.layers
	mi.layers = 0
	for h: Node in mi.get_children():
		if h is VisualInstance3D:
			(h as VisualInstance3D).layers = 0
	hidden.append(mi)


## The light's transform in the baked tree: centred in the chamber, scaled to fit it.
func _fit() -> void:
	lantern.global_position = _base
	lantern.scale = Vector3.ONE * _size
	var want := Transform3D(Basis.from_scale(_light_scale * LIGHT_SCALE * _size), _base + Vector3(0, CHAMBER * _size, 0))
	var ab := light.get_aabb()  # the box's mesh may not be centred on its node
	want.origin -= want.basis * ab.get_center()
	light.global_transform = want


## A vertex-coloured prop material (MakingStage.relight): tinted by building.prop_bright.
static func paint(m: ShaderMaterial) -> void:
	m.set_shader_parameter("use_color", true)
	m.set_shader_parameter("albedo", Color(bright, bright, bright))
	_painted.append(m)


static func set_values(size: float, b: float) -> void:
	if b != bright:
		bright = b
		for m: ShaderMaterial in _painted:
			m.set_shader_parameter("albedo", Color(b, b, b))
	if _self and is_instance_valid(_self) and size != _self._size:
		_self._size = size
		_self._fit()
