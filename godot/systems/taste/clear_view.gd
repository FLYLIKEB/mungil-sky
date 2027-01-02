# systems/taste (no original): is the follow camera's view of 문길 clear? The same crown test soljae's
# _clear_crowns uses (a tree crown near the line from the lens to him), and the bake's solids (walls,
# houses) crossing that line. 회감 only starts while this holds. And PathProps' bamboo rule (CLUMP_CLEAR) for
# the small things the follow camera would pass through: while the lens is inside or at one, it steps aside.
class_name ClearView
extends RefCounted

static var _crowns: Array = []  # [x, crown y, z, r, h]
static var _solids: Array = []


static func install(baked: BakedScene) -> void:
	_crowns.clear()
	for g: Dictionary in (baked.manifest.get("obstacles", {}) as Dictionary).get("groves", []):
		for tr: Dictionary in g.trees:
			_crowns.append([float(tr.x), float(tr.y) + 0.68 * float(tr.h), float(tr.z), float(tr.r), float(tr.h)])
	_solids = baked.manifest.get("solids", [])


static func open(eye: Vector3, him: Vector3) -> bool:
	var d := eye - him
	for c: Array in _crowns:
		var v := Vector3(c[0], c[1], c[2]) - him
		var u := clampf(v.dot(d) / maxf(d.length_squared(), 1e-4), 0.0, 1.0)
		var off := v - d * u
		if Vector2(off.x, off.z).length() < float(c[3]) + 0.4 and absf(off.y) < 0.39 * float(c[4]) + 0.6:
			return false
	for b: Dictionary in _solids:
		if _crosses(b, him, eye):
			return false
	return true


## A solid (scenery.js oriented box: x, z, half w, d, c = cos, s = sin, top, bottom) the line from him to the lens goes through.
static func _crosses(b: Dictionary, a: Vector3, e: Vector3) -> bool:
	for i in range(1, 9):
		var p := a.lerp(e, i / 8.0)
		if p.y > float(b.top) or p.y < float(b.bottom):
			continue
		var dx := p.x - float(b.x)
		var dz := p.z - float(b.z)
		var u := dx * float(b.c) - dz * float(b.s)
		var w := dx * float(b.s) + dz * float(b.c)
		if absf(u) < float(b.w) and absf(w) < float(b.d):
			return true
	return false


const PROP_CLEAR := 0.5  # m round a small thing's box: closer than this the follow camera would be in it
const PROP_MAX := 8.0  # m across: larger meshes are the ground and merged scenery (walls are in the solids)
static var _props: Array[MeshInstance3D] = []
static var _hidden: Array[MeshInstance3D] = []


## Every frame from soljae: eye = the follow camera (Vector3.INF when another camera frames the scene: all back).
## Skips him, and anything he is in (a house he walks into stays).
static func props(root: Node, eye: Vector3, him: Node3D) -> void:
	if _props.is_empty() and eye != Vector3.INF:
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh and not (him and him.is_ancestor_of(mi)) and mi.get_aabb().size.length() < PROP_MAX:
				_props.append(mi)
	var keep: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in _hidden:
		if is_instance_valid(mi):
			if eye != Vector3.INF and _inside(mi, eye, PROP_CLEAR + 0.2):  # a little more to come back: no flicker at the edge
				keep.append(mi)
			else:
				mi.visible = true
	_hidden = keep
	if eye == Vector3.INF:
		return
	var at := him.global_position + Vector3(0, 1.0, 0) if him else Vector3.INF
	for mi: MeshInstance3D in _props:
		if is_instance_valid(mi) and mi.visible and _inside(mi, eye, PROP_CLEAR) and not _inside(mi, at, 0.0):
			mi.visible = false
			_hidden.append(mi)


static func _inside(mi: MeshInstance3D, p: Vector3, grow: float) -> bool:
	return (mi.global_transform * mi.get_aabb()).grow(grow).has_point(p)
