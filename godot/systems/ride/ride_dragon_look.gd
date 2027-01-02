# New (ride-giant), no original: 운룡, the Blender dragon (systems/ride/blender/ryu.py) on RideGiant's spine.
class_name RideDragonLook
extends Node3D
## The body is skinned to 41 flat bones along it; every frame each bone takes the spine's frame at
## its place, so the whole 120 m body bends where the head has been. The head rides the spine's first
## point; the mane is separate tufts of locks along the back that sway in the wind; four small legs
## paddle under the chest and hips. All on the game's own lit material (vertex colours), with the
## common ink line (render/toon: Toon hulls, outline.* keys).

const SCENE := "res://systems/ride/blender/ryu.glb"
const SQUASH := 0.92  # ryu.py SQUASH
const MANE_FROM := 0.012
const MANE_TO := 0.56
const GRIP := 0.006  # before his hands are known: the grip tuft this far ahead of back_at (× length)
const WHISKER_N := 16
var wave := 5.0        # m: the back rising and sinking behind him (visual only, not the path)
var wave_len := 40.0   # m between crests
var mane_sway := 1.0   # tune ride.mane
var dip := 0.0         # 0..1: the head lowered to drink (RidePlay)

var back_at := 0.2
var back_lift := 0.0  # set in _init: the top of the back at back_at (his knees)
var length := 120.0
var _skel: Skeleton3D
var _bone_z: PackedFloat32Array = []
var _rest: Array[Transform3D] = []
var _head: Node3D
var _legs: Array[Node3D] = []
var _tufts: Array[Dictionary] = []  # {node, f, x, yaw, s}
var _frames: Array[Transform3D] = []
var _grip: MeshInstance3D
var _grip_at := Vector3.INF  # world: between his fists (RideGiant.pose)
var _whiskers: Array[Dictionary] = []  # {mesh, rest (head-local), pts (world), s}
var _last_t := -1.0
var _wave_spine := PackedVector3Array()  # the body as drawn (path + wave), head first
var _hull_mat := ShaderMaterial.new()


static func radius(f: float) -> float:  # ryu.py RADIUS
	if f < 0.04:
		return 2.2 + (2.5 - 2.2) * f / 0.04
	if f < 0.2:
		return 2.5 + (3.4 - 2.5) * (f - 0.04) / 0.16
	if f < 0.62:
		return 3.4 + (2.9 - 3.4) * (f - 0.2) / 0.42
	return 2.9 + (0.35 - 2.9) * pow((f - 0.62) / 0.38, 1.2)


func _init(mat: Material) -> void:
	back_lift = radius(back_at) * SQUASH * 1.01 + 0.1  # + the scales' rise: his knees on them, not in them
	_hull_mat.shader = preload("res://systems/ride/ride_hull.gdshader")
	var src := (load(SCENE) as PackedScene).instantiate()
	var parts := {}
	for n in src.find_children("*", "", true, false):
		parts[str(n.name)] = n
	_skel = src.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_skel.get_parent().remove_child(_skel)
	_skel.transform = Transform3D.IDENTITY
	add_child(_skel)
	for i in _skel.get_bone_count():
		_rest.append(_skel.get_bone_global_rest(i))
		_bone_z.append(_rest[i].origin.z)
	var body := _skel.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_dress(body, mat)
	body.extra_cull_margin = 200.0
	_head = _take(parts, "head", mat)
	for k in 4:
		_legs.append(_take(parts, "leg", mat))
	# mane tufts: alternating a little left and right, the three kinds mixed; room kept for him
	var kinds := ["tuft_a", "tuft_b", "tuft_c"]
	var i := 0
	var f := MANE_FROM
	while f < MANE_TO:
		if f < back_at - 0.05 or f > back_at + 0.02:  # his room
			var side := -1.0 if i % 2 == 0 else 1.0
			var full := lerpf(1.45, 0.55, smoothstep(MANE_FROM, MANE_TO, f))  # full behind the head, short down the back
			full *= lerpf(0.4, 1.0, smoothstep(0.05, 0.14, absf(f - back_at)))  # short round his place: nothing streams into him or fills the ride camera
			_tuft(parts, kinds[i % 3], mat, f, side * (0.3 + 0.25 * sin(i * 1.7)), side * 0.1, full * (0.9 + 0.2 * absf(sin(i * 2.3))))
			i += 1
		f += 0.009
	_grip = _take(parts, "tuft_grip", mat)  # the lock in his fists
	_grip.extra_cull_margin = 4.0
	for s: float in [-1.0, 1.0]:
		_whisker(mat, s)
	for k in 3:
		_tuft(parts, "tuft_tail", mat, 0.965 + k * 0.012, (k - 1) * 0.15, (k - 1) * 0.4, 0.9 - k * 0.15)
	src.free()


func _dress(mi: MeshInstance3D, mat: Material) -> void:
	mi.material_override = mat
	mi.layers = 1 | BakedScene.SHADOW_LAYER
	mi.set_instance_shader_parameter(&"receiveShadow", false)  # his own shadow smears along the curved back
	mi.ready.connect(func() -> void: _ink(mi), CONNECT_ONE_SHOT)


## The common ink line (outline.* globals): a second copy of the mesh, drawn with ride_hull.gdshader
## (toon_hull with faded vertices kept in place), the skinned body with the same skin.
func _ink(mi: MeshInstance3D) -> void:
	var h := MeshInstance3D.new()
	h.name = "toon hull"
	h.mesh = mi.mesh
	h.skin = mi.skin
	h.material_override = _hull_mat
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.extra_cull_margin = mi.extra_cull_margin
	mi.add_child(h)
	if mi.skin:
		h.skeleton = h.get_path_to(_skel)


func _take(parts: Dictionary, key: String, mat: Material) -> MeshInstance3D:
	var src := parts[key] as MeshInstance3D
	var mi := MeshInstance3D.new()
	mi.mesh = src.mesh
	_dress(mi, mat)
	add_child(mi)
	return mi


func _tuft(parts: Dictionary, key: String, mat: Material, f: float, x: float, yaw: float, s: float) -> void:
	var mi := _take(parts, key, mat)
	mi.extra_cull_margin = 4.0
	_tufts.append({"node": mi, "f": f, "x": x, "yaw": yaw, "s": s})


## Between his fists (world), from RideGiant.pose each frame he rides; INF when nobody rides.
func grip(at: Vector3) -> void:
	_grip_at = at


## A long thin whisker from the upper lip: a chain of points that trails the head, the tip slowest.
func _whisker(mat: Material, s: float) -> void:
	var ctrl: Array[Vector3] = [Vector3(s * 0.95, 0.15, 8.5), Vector3(s * 2.2, -0.2, 8.0), Vector3(s * 3.6, -0.9, 5.8),
		Vector3(s * 4.6, -1.3, 2.2), Vector3(s * 5.2, -1.1, -2.0), Vector3(s * 5.6, -1.8, -6.5)]
	var rest := PackedVector3Array()
	for i in WHISKER_N + 1:
		rest.append(_catmull(ctrl, float(i) / WHISKER_N))
	var mi := MeshInstance3D.new()
	mi.mesh = ArrayMesh.new()
	mi.top_level = true
	mi.extra_cull_margin = 20.0
	_dress(mi, mat)
	add_child(mi)
	_whiskers.append({"mesh": mi.mesh, "rest": rest, "pts": PackedVector3Array(), "s": s})


static func _catmull(p: Array[Vector3], t: float) -> Vector3:
	var n := p.size() - 1
	var f := minf(t * n, n - 1e-4)
	var i := int(f)
	var u := f - i
	var p0 := p[maxi(i - 1, 0)]
	var p1 := p[i]
	var p2 := p[i + 1]
	var p3 := p[mini(i + 2, n)]
	return 0.5 * ((2.0 * p1) + (p2 - p0) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u + (3.0 * p1 - p0 - 3.0 * p2 + p3) * u * u * u)


func _whiskers_step(h: Transform3D, t: float) -> void:
	var dt := clampf(t - _last_t, 0.0, 0.1) if _last_t >= 0.0 else 0.0
	var root := Color("b9c2b2").srgb_to_linear()
	var mid := Color("f2efe4").srgb_to_linear()
	var tip := Color("a9d6c2").srgb_to_linear()
	for w: Dictionary in _whiskers:
		var rest := w.rest as PackedVector3Array
		var pts := w.pts as PackedVector3Array
		var fresh := pts.size() != rest.size() or pts[0].distance_to(h * rest[0]) > 8.0
		if fresh:
			pts.resize(rest.size())
		for i in rest.size():
			var u := float(i) / WHISKER_N
			var want := h * rest[i] + h.basis.y * 0.5 * u * sin(t * 1.7 - i * 0.45) + h.basis.x * float(w.s) * 0.3 * u * sin(t * 1.1 - i * 0.3)
			if fresh or i == 0:
				pts[i] = want
				continue
			pts[i] = pts[i].lerp(want, 1.0 - exp(-lerpf(12.0, 1.8, u) * dt))  # the tip follows last
			var seg := rest[i].distance_to(rest[i - 1])
			pts[i] = pts[i - 1] + (pts[i] - pts[i - 1]).normalized() * seg
		w.pts = pts
		_tube(w.mesh as ArrayMesh, pts, 0.11, 0.025, root, mid, tip)


## A round tube along pts (world), radius r0 → r1, coloured root → mid → tip, into mesh.
static func _tube(mesh: ArrayMesh, pts: PackedVector3Array, r0: float, r1: float, c0: Color, c1: Color, c2: Color) -> void:
	const SIDES := 6
	var n := pts.size()
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var up := Vector3.UP
	for i in n:
		var tan := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var a := tan.cross(up)
		a = a.normalized() if a.length() > 1e-3 else tan.cross(Vector3.RIGHT).normalized()
		var b := a.cross(tan).normalized()
		var u := float(i) / (n - 1)
		var r := lerpf(r0, r1, u)
		var c := c0.lerp(c1, smoothstep(0.0, 0.3, u)).lerp(c2, smoothstep(0.55, 1.0, u))
		for k in SIDES:
			var ang := TAU * k / SIDES
			var d := a * cos(ang) + b * sin(ang)
			v.append(pts[i] + d * r)
			nr.append(d)
			col.append(c)
	for i in n - 1:
		for k in SIDES:
			var p := i * SIDES + k
			var q := i * SIDES + (k + 1) % SIDES
			idx.append_array([p, q, p + SIDES, q, q + SIDES, p + SIDES])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


## The spine's frame at f (0 = head end), carried down the body so it never flips.
func _frame_at(f: float) -> Transform3D:
	var n := _frames.size()
	var k := clampf(f, 0.0, 1.0) * (n - 1)
	var i := mini(int(k), n - 2)
	var a := _frames[i]
	var b := _frames[i + 1]
	return Transform3D(a.basis.slerp(b.basis, k - i).orthonormalized(), a.origin.lerp(b.origin, k - i))


func pose(path: PackedVector3Array, t: float) -> void:
	var n := path.size()
	if n < 3:
		return
	# the back rises and sinks in a slow wave running down the body; the head and his place stay on the path
	var spine := _wave_spine
	spine.resize(n)
	for i in n:
		var f := float(i) / (n - 1)
		var w := smoothstep(back_at + 0.1, back_at + 0.3, f) * (1.0 - 0.6 * smoothstep(0.8, 1.0, f))  # flat under him and behind him in the ride camera
		w += 0.45 * smoothstep(0.0, 0.05, f) * (1.0 - smoothstep(back_at - 0.1, back_at - 0.04, f))
		spine[i] = path[i] + Vector3(0, wave * w * sin(TAU * (f * length - back_at * length) / wave_len - t * 1.3), 0)
	_wave_spine = spine  # (a packed array: the local above is a copy) the posed body, for RidePlay's camera
	_frames.resize(n)
	var up := Vector3.UP
	for i in n:
		var tan := (spine[maxi(i - 1, 0)] - spine[mini(i + 1, n - 1)]).normalized()
		up = (up - tan * up.dot(tan)).normalized()  # parallel transport from the head
		if up.length() < 0.5:
			up = Vector3.UP
		var x := up.cross(tan).normalized()
		_frames[i] = Transform3D(Basis(x, tan.cross(x).normalized(), tan), spine[i])
	# body bones: the rest bone at z (≤ 0) goes to the frame at f = -z / length
	for i in _skel.get_bone_count():
		var fr := _frame_at(-_bone_z[i] / length)
		var g := fr * Transform3D(Basis(), Vector3(0, 0, -_bone_z[i])) * _rest[i]
		_skel.set_bone_pose_position(i, g.origin)
		_skel.set_bone_pose_rotation(i, g.basis.get_rotation_quaternion())
	var h := _frames[0]
	_head.global_transform = Transform3D(h.basis.rotated(h.basis.x, 0.04 * sin(t * 0.5) + dip * (0.28 + 0.1 * sin(t * 1.3))), h.origin)
	for k in 4:
		var ff := 0.16 if k < 2 else 0.56
		var side := -1.0 if k % 2 == 0 else 1.0
		var fr := _frame_at(ff)
		var r := radius(ff)
		var b := fr.basis.rotated(fr.basis.z, side * 0.35).rotated(fr.basis.x, 0.3 * sin(t * 1.1 + k))
		_legs[k].global_transform = Transform3D(b, fr.origin + fr.basis.x * side * r * 0.72 - fr.basis.y * r * SQUASH * 0.55)
	_whiskers_step(_head.global_transform, t)
	_last_t = t
	_place_grip()
	for e: Dictionary in _tufts:
		var f := float(e.f)
		var fr := _frame_at(f)
		var r := radius(f)
		var x := float(e.x)
		var sway := sin(t * 1.6 - f * 60.0) * 0.06 * mane_sway  # a wave running back along the mane
		var b := fr.basis.rotated(fr.basis.y, float(e.yaw)).rotated(fr.basis.x, sway).rotated(fr.basis.z, 0.08 * sin(t * 1.1 + f * 37.0))
		var on := fr.origin + fr.basis.x * x + fr.basis.y * (sqrt(maxf(r * r - x * x, 0.0)) * SQUASH - 0.05)
		(e.node as Node3D).global_transform = Transform3D(b.scaled(Vector3.ONE * float(e.s)), on)


## The grip lock rises from the back straight up through his fists (its local y 0.7), then streams back.
func _place_grip() -> void:
	var fr := _frame_at(back_at - GRIP)
	var up := fr.basis.y
	var top := fr.origin + up * radius(back_at - GRIP) * SQUASH
	var hands := _grip_at if _grip_at != Vector3.INF else top + up * 0.6
	var root := hands - up * ((hands - top).dot(up) + 0.05)
	var y := (hands - root) / 0.7
	var x := fr.basis.x
	var z := x.cross(y.normalized()).normalized()
	_grip.global_transform = Transform3D(Basis(x, y, z), root)
