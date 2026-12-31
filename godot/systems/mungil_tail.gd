class_name MungilTail
extends RefCounted
## mungil-tail.js: the brush tail as a tube rebuilt every frame, line for line.

const RINGS := 18
const SIDES := 10

var _mesh_instance: MeshInstance3D
var _material: Material
var _root: Node3D
var _pivot: Node3D
var _torso: Node3D
var _radii := PackedFloat32Array()
var _colors := PackedColorArray()
var _index := PackedInt32Array()      # three's winding (for the normals)
var _godot_index := PackedInt32Array()
var _yaw := 0.0
var _turn := 0.0
var _lift := 0.0
var _rest := 0.0
var _bounce := 0.0
var _airborne := false


func _init(baked: BakedScene) -> void:
	for n in baked.rig_nodes:
		if n.name == "문길 꼬리":
			_mesh_instance = n.get_child(0) as MeshInstance3D
			_torso = n.get_parent() as Node3D
			_pivot = _torso.get_parent() as Node3D
			_root = _pivot.get_parent() as Node3D
	if _mesh_instance == null:
		return
	_material = _mesh_instance.mesh.surface_get_material(0)
	_yaw = _root.rotation.y
	var ash := Color8(0x59, 0x40, 0x38).srgb_to_linear()
	var russet := Color8(0x9e, 0x62, 0x44).srgb_to_linear()
	var cream := Color8(0xe4, 0xc8, 0xa1).srgb_to_linear()
	for i in RINGS + 1:
		var u := float(i) / RINGS
		_radii.append((0.043 + 0.082 * pow(sin(u * 2.45), 2.0)) * (1.0 - pow(u, 6.0)))
		for k in SIDES:
			var c := ash.lerp(russet, smoothstep(0.0, 0.55, u)).lerp(cream, smoothstep(0.71, 0.84, u + 0.022 * (k % 2)))
			var f := 0.86 + 0.14 * sin(k * 2.0 * PI / SIDES)
			_colors.append(Color(c.r * f, c.g * f, c.b * f))
			if i == RINGS:
				continue
			var a := i * SIDES + k
			var b := i * SIDES + (k + 1) % SIDES
			_index.append_array([a, a + SIDES, b, b, a + SIDES, b + SIDES])
			_godot_index.append_array([a, b, a + SIDES, b, b + SIDES, a + SIDES])


func update(t: float, dt: float, p: Player, ritual := false, pet := false) -> void:
	if _mesh_instance == null:
		return
	var step := maxf(0.001, dt)
	var angle := _root.rotation.y - _yaw
	_yaw = _root.rotation.y
	var rate := atan2(sin(angle), cos(angle)) / step
	var moving := smoothstep(0.2, 6.0, p.speed())
	var air := p.ground < 0
	if _airborne and not air:
		_bounce = -0.082
	_airborne = air
	var ease := 1.0 - exp(-9.0 * step)
	_turn += (clampf(rate * 0.031, -0.16, 0.16) - _turn) * ease
	_rest += (float(ritual or pet) - _rest) * ease
	var target := (0.34 if p.glide else 0.13) if air else 0.26 * moving
	_lift += (target - _lift) * ease
	_bounce += ((target - _lift) * 0.38 - _bounce) * ease
	var sway := 0.047 * sin(t * 1.93) + moving * 0.06 * sin(t * 12.0 - 1.4)
	var vertical := ((_pivot.quaternion * _torso.quaternion).inverse()) * Vector3.UP
	var height := _pivot.position.y + _torso.position.y - (0.55 if ritual else 0.0)
	var centers: Array[Vector3] = []
	for i in RINGS + 1:
		var u := float(i) / RINGS
		var bend := u * u
		var point := Vector3(
			0.055 * u + (0.25 + _turn + sway + 0.36 * _rest) * bend,
			0.036 - (0.51 - _lift - _bounce) * bend - 0.138 * sin(PI * u) + (0.108 + 0.024 * sin(t * 2.4)) * bend * bend,
			-0.17 - 0.716 * u + (0.13 + 0.26 * _rest) * bend)
		point += vertical * maxf(0.0, _radii[i] + 0.032 - height - point.dot(vertical))
		centers.append(point)
	var pos := PackedVector3Array()
	pos.resize((RINGS + 1) * SIDES)
	for i in RINGS + 1:
		var tangent := (centers[mini(i + 1, RINGS)] - centers[maxi(0, i - 1)]).normalized()
		var across := Vector3(-tangent.z, 0.0, tangent.x).normalized()
		var up := across.cross(tangent)
		var c := centers[i]
		for k in SIDES:
			var a := k * 2.0 * PI / SIDES
			var px := _radii[i] * cos(a)
			var py := _radii[i] * sin(a)
			pos[i * SIDES + k] = Vector3(c.x + across.x * px + up.x * py, c.y + up.y * py, c.z + across.z * px + up.z * py)
	# three computeVertexNormals: area-weighted face normals, three's winding.
	var nor := PackedVector3Array()
	nor.resize(pos.size())
	for f in range(0, _index.size(), 3):
		var va := pos[_index[f]]
		var vb := pos[_index[f + 1]]
		var vc := pos[_index[f + 2]]
		var fn := (vc - vb).cross(va - vb)
		for q in 3:
			nor[_index[f + q]] += fn
	for i in nor.size():
		nor[i] = nor[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nor
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _godot_index
	var mesh := _mesh_instance.mesh as ArrayMesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _material)
