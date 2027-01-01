# new (design/sea.md §1·§2·§4): the gourd float and net (테왁·망사리); no original function
class_name SeaFloat
extends Node3D
## A float resting on the sea surface (effects.js sea = -15). Items brought
## within RANGE of it while surfaced go into its net; one knot per item, no
## numbers. When the net holds what the errand needs, it bobs once.
## Props: assets/sea/sea_float.glb (gourd, rope band, net) and sea_knot.glb, made by
## tools/blender/sea_props.py with their shading baked into vertex colours.

const SEA := -15.0       # effects.js const sea
const RANGE := 3.0       # design §2: stowed within 3 m
const SURFACED := -16.6  # fish.js / underwater.js: below this is underwater

var knots := 0
var _shake := 0.0
var _t := 0.0
var _gourd: Node3D
var _knots: Array[Node3D] = []
var _gilded: StandardMaterial3D  # set once gild() ran: later knots tie in gold
static var _paint: StandardMaterial3D


func _init(at: Vector2 = Vector2.ZERO) -> void:
	position = Vector3(at.x, SEA, at.y)
	_gourd = prop("sea_float")
	_gourd.position.y = -0.12  # the waterline sits on the rope band
	add_child(_gourd)


## A sea prop from assets/sea/<name>.glb, drawn unshaded from its baked vertex colours.
static func prop(name: String) -> Node3D:
	var n: Node3D = (load("res://assets/sea/%s.glb" % name) as PackedScene).instantiate()
	if not _paint:
		_paint = StandardMaterial3D.new()
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
	for m: Node in n.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = _paint
	return n


## Horizontal reach and surfaced: the swimmer is beside the float.
func near(p: Player) -> bool:
	return p.swim and p.y >= SURFACED and Vector2(p.x - position.x, p.z - position.z).length() < RANGE


func tie() -> void:
	knots += 1
	var b := prop("sea_knot")
	var a := knots * 0.9
	b.position = Vector3(cos(a) * 0.31, 0.12, sin(a) * 0.31)  # on the rope band
	b.rotation.y = -a
	_knots.append(b)
	if _gilded:
		for m: Node in b.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_override = _gilded
	_gourd.add_child(b)


## design §3.2: the knots turn gold once enough shards are in the net.
func gild() -> void:
	_gilded = StandardMaterial3D.new()
	_gilded.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gilded.albedo_color = Color(0.93, 0.74, 0.32)
	for k: Node3D in _knots:
		for m: Node in k.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_override = _gilded


## design §4: one sway when it is time to climb.
func shake() -> void:
	_shake = 1.2


func _process(dt: float) -> void:
	_t += dt
	_shake = maxf(0.0, _shake - dt)
	_gourd.position.y = -0.12 + 0.05 * sin(_t * 1.7)
	_gourd.rotation.z = 0.35 * sin(_shake * 12.0) * _shake
