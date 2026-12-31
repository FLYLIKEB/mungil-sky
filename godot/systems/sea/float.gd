# new (design/sea.md §1·§2·§4): the gourd float and net (테왁·망사리); no original function
class_name SeaFloat
extends Node3D
## A float resting on the sea surface (effects.js sea = -15). Items brought
## within RANGE of it while surfaced go into its net; one knot per item, no
## numbers. When the net holds what the errand needs, it bobs once.
## ponytail: placeholder shapes (gourd sphere, knot beads) until the new prop is modelled.

const SEA := -15.0       # effects.js const sea
const RANGE := 3.0       # design §2: stowed within 3 m
const SURFACED := -16.6  # fish.js / underwater.js: below this is underwater

var knots := 0
var _shake := 0.0
var _t := 0.0
var _gourd := MeshInstance3D.new()


func _init(at: Vector2 = Vector2.ZERO) -> void:
	position = Vector3(at.x, SEA, at.y)
	var s := SphereMesh.new()
	s.radius = 0.32
	s.height = 0.5
	_gourd.mesh = s
	_gourd.material_override = _flat(Color(0.78, 0.64, 0.38))
	_gourd.position.y = 0.12
	add_child(_gourd)


static func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	return m


## Horizontal reach and surfaced: the swimmer is beside the float.
func near(p: Player) -> bool:
	return p.swim and p.y >= SURFACED and Vector2(p.x - position.x, p.z - position.z).length() < RANGE


func tie() -> void:
	knots += 1
	var b := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.06
	s.height = 0.12
	b.mesh = s
	b.material_override = _flat(Color(0.32, 0.22, 0.14))
	var a := knots * 0.9
	b.position = Vector3(cos(a) * 0.3, 0.05, sin(a) * 0.3)
	_gourd.add_child(b)


## design §4: one sway when it is time to climb.
func shake() -> void:
	_shake = 1.2


func _process(dt: float) -> void:
	_t += dt
	_shake = maxf(0.0, _shake - dt)
	_gourd.position.y = 0.12 + 0.05 * sin(_t * 1.7)
	_gourd.rotation.z = 0.35 * sin(_shake * 12.0) * _shake
