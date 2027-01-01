# camp.js encounter() update(t, p, j, f, y): the tells and impacts drawn around a camp's predator.
class_name CombatFx
extends Node3D
## One per camp. Red tells while the animal winds up (sweep: a front wedge,
## slam: a full ring, rush: a lane), gold when the parry window is open; the
## swing's edge, the slam/rush shock ring, the guard ward, sparks and dust.
## The colours are camp.js's own hex values (three output space).

const RED := 0xfa5734
const GOLD := 0xffe076
const SPARK := 0xffce70
const SPARK_WARD := 0xc3f8ff
const SPARK_HIT := 0xffc66b
const SHADER := preload("res://systems/combat_fx.gdshader")

var _wedge: MeshInstance3D
var _ring: MeshInstance3D
var _lane: MeshInstance3D
var _edge: MeshInstance3D
var _shock: MeshInstance3D
var _ward: MeshInstance3D
var _sparks: MultiMeshInstance3D
var _dust: MultiMeshInstance3D
var _prev_x := 0.0
var _prev_z := 0.0
var _last_t := -1.0
var _was_block := false
var _was_broken := false
var _flash_at := -1.0


func _init() -> void:
	_wedge = _glow(_ring_mesh(0.966, 1.0, 54, 0.29, PI - 0.58), 0xff6735, 0.92)
	_ring = _glow(_ring_mesh(0.97, 1.0, 64), 0xff6735, 0.92)
	_lane = _glow(_plane_mesh(1.35, 1.0), 0xff6735, 0.24)
	_edge = _glow(_ring_mesh(0.914, 1.0, 36, 0.14, 2.51), 0xffe7ab, 0.85)
	_shock = _glow(_ring_mesh(0.941, 1.0, 45), 0xf7d290, 0.65)
	_ward = _glow(_ring_mesh(0.28, 0.346, 8), 0x99ecff, 0.83)
	for m: MeshInstance3D in [_wedge, _ring, _lane, _shock]:
		m.rotation.x = PI / 2.0
		m.position.y = 0.115
	_edge.rotation_order = EULER_ORDER_XYZ
	_sparks = _instanced(_surface(_octahedron()), SPARK, 1.0, 15)
	_dust = _instanced(_surface(_icosahedron()), 0xc9b892, 0.54, 10)
	visible = false


## f: the island's foe, y: the turf height under it (camp.js height(islands[i], f.x, f.z)).
func update(t: float, p: Object, j: Dictionary, f: Dictionary, y: float) -> void:
	visible = Journey._n(f.get("hp")) > 0.0 or Journey._n(f.get("hit")) > 0.0
	if not visible:
		return
	var style: Variant = f.get("style")
	var slam: bool = style == "slam"
	var rush: bool = style == "rush"
	var winding := Journey._n(f.get("wind")) > 0.0
	var ready := Journey.can_parry(p, j, f)
	var block := Journey._n(f.get("block")) > 0.0
	var broken := Journey._n(f.get("broken")) > 0.0
	var swing_left := Journey._n(f.get("swing"))
	var strike := swing_left > 0.0
	var progress := clampf(1.0 - swing_left / 0.35, 0.0, 1.0)
	var swing := sin(PI * progress) if strike else 0.0
	var recoil := minf(1.0, Journey._n(f.get("hit")) / 0.24)
	var reach := Journey._n(f.get("reach"))
	if reach == 0.0:
		reach = 3.9 if rush else (2.4 if slam else 2.6)
	var facing := atan2(p.x - float(f.x), p.z - float(f.z))
	if (winding or strike) and CombatSpace._finite(f.get("angle")):
		facing = f.angle
	var dx: float = float(f.x) - _prev_x
	var dz: float = float(f.z) - _prev_z
	var dt := t - _last_t
	var speed := minf(1.0, sqrt(dx * dx + dz * dz) / dt * 0.44) if dt > 0.0 and dt < 0.2 else 0.0
	_prev_x = f.x
	_prev_z = f.z
	_last_t = t
	position = Vector3(f.x, y, f.z)
	rotation = Vector3(0.0, facing, 0.0)
	var color := GOLD if ready else RED
	_wedge.visible = winding and not rush and not slam
	_ring.visible = winding and slam
	_lane.visible = winding and rush
	_lane.position.z = reach * 0.5
	_lane.scale = Vector3(1.0, reach, 1.0)
	for m: MeshInstance3D in [_ring, _wedge, _lane]:
		_tint(m, color)
		if m != _lane:
			m.scale = Vector3.ONE * reach
	_edge.visible = strike and not rush
	var soft := 0.35 if Journey.calm(j) else 1.0  # stage17: after the sword is melted the animal's swipe is small and faint
	_opacity(_edge, 0.83 * swing * soft)
	_edge.position = Vector3(-0.22 if slam else 0.0, 1.01 if slam else 0.88, 0.42 if slam else 0.14)
	_edge.rotation = Vector3(0.0 if slam else PI / 2.0, -PI / 2.0 if slam else 0.0, -1.55 * progress if slam else 0.54 - 1.2 * progress)
	_edge.scale = Vector3.ONE * (1.36 + 0.61 * swing) * (0.6 if soft < 1.0 else 1.0)
	_shock.visible = strike and (slam or rush)
	_shock.position.z = 0.71 if rush else 0.0
	_shock.scale = Vector3.ONE * (0.42 + progress * (reach if slam else 1.22))
	_opacity(_shock, 0.76 * (1.0 - progress))
	_ward.visible = block and not broken
	_ward.position = Vector3(0.08, 1.01, 0.79)
	_ward.scale = Vector3.ONE * (1.1 + 0.07 * sin(t * 13.0))
	if (block and not _was_block) or (broken and not _was_broken):
		_flash_at = t
	_was_block = block
	_was_broken = broken
	var contact := Journey._n(f.get("contact"))
	var clash: bool = rush and contact > 0.0
	var pulse := ((0.0 if contact > 0.155 else contact / 0.155) if clash else maxf(recoil, 1.0 - (t - _flash_at) / 0.31))
	_sparks.visible = pulse > 0.0
	if _sparks.visible:
		_tint(_sparks, SPARK_WARD if block and not broken else SPARK_HIT)
		var mm := _sparks.multimesh
		for n in mm.instance_count:
			var a := n * 2.4
			var r := (1.0 - pulse) * (0.65 + (n % 4) * 0.22)
			var at := Vector3(cos(a) * r, 1.01 + sin(a) * r - 0.22 * r * r, (1.07 if clash else 0.69) + 0.13 * sin(n * 7.0) * r)
			mm.set_instance_transform(n, _matrix(at, Vector3(0.0, 0.0, a), Vector3(0.162, 0.027, 0.024) * pulse))
	_dust.visible = strike or speed > 0.28 or broken
	if _dust.visible:
		var mm := _dust.multimesh
		for n in mm.instance_count:
			var u := progress if strike else fmod(t * 2.3 + n * 0.237, 1.0)
			var a := n * 2.4
			var r := 0.28 + u * (1.86 if strike and slam else 0.52)
			var at := Vector3(cos(a) * r, 0.065 + u * 0.29, sin(a) * r - (0.71 if rush else 0.0) * u)
			mm.set_instance_transform(n, _matrix(at, Vector3(a, 0.0, u), Vector3.ONE * (1.0 - u) * (0.14 + 0.045 * (n % 3))))


## three Object3D.updateMatrix(): position · rotation (Euler XYZ) · scale.
static func _matrix(at: Vector3, euler: Vector3, s: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(euler, EULER_ORDER_XYZ) * Basis.from_scale(s), at)


func _glow(mesh: Mesh, hex: int, opacity: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _material(hex, opacity)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


func _instanced(mesh: Mesh, hex: int, opacity: float, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _material(hex, opacity)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 4.0  # camp.js: frustumCulled = false
	add_child(node)
	return node


static func _material(hex: int, opacity: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("color", _rgb(hex))
	mat.set_shader_parameter("opacity", opacity)
	return mat


static func _rgb(hex: int) -> Vector3:
	return Vector3((hex >> 16) & 255, (hex >> 8) & 255, hex & 255) / 255.0


static func _tint(node: GeometryInstance3D, hex: int) -> void:
	(node.material_override as ShaderMaterial).set_shader_parameter("color", _rgb(hex))


static func _opacity(node: GeometryInstance3D, value: float) -> void:
	(node.material_override as ShaderMaterial).set_shader_parameter("opacity", value)


## three RingGeometry(inner, outer, segments, 1, start, length) in the XY plane.
static func _ring_mesh(inner: float, outer: float, segments: int, start := 0.0, length := TAU) -> ArrayMesh:
	var v := PackedVector3Array()
	for k in segments:
		var a0 := start + length * k / segments
		var a1 := start + length * (k + 1) / segments
		var i0 := Vector3(cos(a0), sin(a0), 0.0) * inner
		var o0 := Vector3(cos(a0), sin(a0), 0.0) * outer
		var i1 := Vector3(cos(a1), sin(a1), 0.0) * inner
		var o1 := Vector3(cos(a1), sin(a1), 0.0) * outer
		v.append_array([i0, o0, o1, i0, o1, i1])
	return _surface(v)


## three PlaneGeometry(w, h) in the XY plane.
static func _plane_mesh(w: float, h: float) -> ArrayMesh:
	var a := Vector3(-w / 2.0, -h / 2.0, 0.0)
	var b := Vector3(w / 2.0, -h / 2.0, 0.0)
	var c := Vector3(w / 2.0, h / 2.0, 0.0)
	var d := Vector3(-w / 2.0, h / 2.0, 0.0)
	return _surface(PackedVector3Array([a, b, c, a, c, d]))


## Triangles of a unit OctahedronGeometry(1).
static func _octahedron() -> PackedVector3Array:
	var out := PackedVector3Array()
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				out.append_array([Vector3(sx, 0, 0), Vector3(0, sy, 0), Vector3(0, 0, sz)])
	return out


## Triangles of a unit IcosahedronGeometry(1, 0).
static func _icosahedron() -> PackedVector3Array:
	var g := (1.0 + sqrt(5.0)) / 2.0
	var p: Array[Vector3] = [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0),
		Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g),
		Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]
	var faces := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
		3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	var out := PackedVector3Array()
	for k: int in faces:
		out.append(p[k].normalized())
	return out


static func _surface(v: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
