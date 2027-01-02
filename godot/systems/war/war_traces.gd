# New (issue 12: 전쟁의 흔적, no original function). What the day 백합교 was cut left on 솔재, seven years on, on the
# way from the old bridgehead (솔재's north-west tip, where the lily now flies over the strait to 이슬터) into the village:
#   부러진 창: one spear broken in two on the grass by the bridgehead, a faded red tassel (홍국) on the head half, a torn
#     white cloth (백국) tied to the stuck half and moving in the wind, round stones someone laid about it, wildflowers.
#   버려진 갑옷: a lamellar coat left on a mossy boulder, the helmet upturned on the grass with a bird's nest in it.
#   불탄 집터: the ferry-keeper's house inside the path's loop. It follows the hall's rebuild stages (RebuildView.stage_of):
#     0 charred stumps, a fallen beam, broken tiles and grass grown through them; 1 the charred wood stacked aside, fresh
#     timber on the old stones, the grass cleared; 2 a thatched roof; 3 a lantern lit under the eave.
# Quiet, not grim: no bodies, no blood, nobody's side made the better one. No words: #use by the spears shows a
# chrysanthemum; 문길 stands facing the strait with his head bowed (묵념) for a few breaths; any press or the stick ends it.
# The tour does it once a lap ("묵념 · 솔재 나루터").
# The broken bridge itself is systems/bridge/broken_bridge.gd. The spears stand away from it, along the rim: at the
# bridge 문길 neither speaks nor bows (the bridge is shown, he does not look at it).
class_name WarTraces
extends Node3D

const ISLAND := 0
const SPEARS := Vector3(-12.5, PI, -13.8)  # x, turn, z: on the north rim thirteen metres east of the broken 백합교's bridgehead, +Z out over the water (by the bridge itself 문길 says nothing: 00-spine)
const ARMOUR := Vector3(-22.9, PI / 2.0, -12.5)  # beside the path's west loop, facing it
const HOUSE := Vector3(-20.0, 0.0, -9.6)  # inside the loop, the front (+Z) to the path
const STAND := Vector3(0.0, 0.0, -0.95)  # his point in the spears' frame: behind them, facing +Z
const REACH := 1.6
const MOURN := 4.5  # s of silence, then he lifts his head by himself
const IN := 0.6
const OUT := 0.4
const SPEARS_BARE := Rect2(-0.6, -1.4, 1.2, 1.9)  # the stones and where he stands: the spears read above the meadow
const HOUSE_BARE := Rect2(-2.0, -1.5, 4.0, 3.5)  # x, z in the house's frame: the floor under the roof (from stage 1)
const HOUSE_BOXES := [[-0.95, -0.75, 0.42, 0.3, 0.7], [-1.5, -1.1, 0.12, 0.12, 2.0], [0.0, -1.1, 0.12, 0.12, 2.0], [1.5, -1.1, 0.12, 0.12, 2.0],
	[-1.5, 1.1, 0.12, 0.12, 2.0], [0.0, 1.1, 0.12, 0.12, 2.0], [1.5, 1.1, 0.12, 0.12, 2.0]]  # x, z, half w, half d, top: the hearth and the posts (or stumps)
const STAGE_PARTS := {"burnt": [0, 0], "house_flowers": [0, 0], "pile": [1, 4], "frame": [1, 4], "roof": [2, 4], "lamp": [3, 4]}  # part: [first, last] stage

var auto := false
var _on := false
var _b := 0.0
var _age := 0.0
var _t := 0.0
var _spears: Node3D
var _armour: Node3D
var _house: Node3D
var _cloth: Node3D
var _light: OmniLight3D
var _baked: Node
var stage := -1


static func frame(at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, at.y), Vector3(at.x, Terrain.height(ISLAND, at.x, at.z), at.z))


static func stand_point() -> Vector3:
	return frame(SPEARS) * STAND


static func attach(parent: Node, baked: Node = null) -> WarTraces:
	var w := WarTraces.new()
	w.name = "전쟁의 흔적 (issue 12)"
	w._baked = baked
	parent.add_child(w)
	w._spears = w._make("res://assets/war/war_spears.glb", SPEARS)
	w._armour = w._make("res://assets/war/war_armour.glb", ARMOUR)
	w._house = w._make("res://assets/war/war_house.glb", HOUSE)
	w._cloth = w._spears.find_child("cloth", true, false) as Node3D
	var lamp := w._house.find_child("lamp", true, false) as MeshInstance3D
	w._light = OmniLight3D.new()
	w._light.light_color = Color(1.0, 0.78, 0.5)
	w._light.light_energy = 1.2
	w._light.omni_range = 4.0
	w._light.visible = false
	if lamp:
		w._light.position = Vector3(0.75, 1.4, 1.12)
		w._house.add_child(w._light)
		var paper := lamp.get_surface_override_material(0) as ShaderMaterial  # MakingStage.relight's prop material: the paper glows
		if paper:
			paper = paper.duplicate() as ShaderMaterial
			paper.set_shader_parameter(&"emissive", Vector3(1.0, 0.72, 0.38))
			lamp.set_surface_override_material(0, paper)
	GrassField.bare(baked, "war_spears", world_box(SPEARS, SPEARS_BARE))
	return w


func _make(glb: String, at: Vector3) -> Node3D:
	var n := (load(glb) as PackedScene).instantiate() as Node3D
	n.transform = frame(at)
	add_child(n)
	MakingStage.relight(n, [])
	if n.is_inside_tree():  # the common outline (Toon._add_hull), as PathProps.make
		TeaTools.ink(n)
	else:
		n.ready.connect(TeaTools.ink.bind(n), CONNECT_ONE_SHOT)
	return n


## The hearth and the house posts, the coat's boulder, the stuck spear: he goes round them, so do the animals.
static func solids() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var f := frame(HOUSE)
	for b: Array in HOUSE_BOXES:
		var p := f * Vector3(b[0], 0.0, b[1])
		out.append({"x": p.x, "z": p.z, "c": cos(HOUSE.y), "s": sin(HOUSE.y), "w": b[2], "d": b[3], "bottom": f.origin.y - 0.2, "top": f.origin.y + float(b[4])})
	var a := frame(ARMOUR)
	out.append({"x": a.origin.x, "z": a.origin.z, "c": cos(ARMOUR.y), "s": sin(ARMOUR.y), "w": 0.3, "d": 0.25, "bottom": a.origin.y - 0.2, "top": a.origin.y + 0.95})
	var s := frame(SPEARS)
	out.append({"x": s.origin.x, "z": s.origin.z, "c": 1.0, "s": 0.0, "w": 0.22, "d": 0.22, "bottom": s.origin.y - 0.2, "top": s.origin.y + 1.0})
	return out


static func circles() -> Array[Vector4]:
	var out: Array[Vector4] = []
	for b: Dictionary in solids():
		out.append(Vector4(b.x, b.z, maxf(b.w, b.d) + 0.1, b.top - b.bottom))
	return out


static func near(p: Object) -> bool:
	var s := frame(SPEARS).origin
	return int(p.get("ground")) == ISLAND and Vector2(float(p.get("x")) - s.x, float(p.get("z")) - s.z).length() < REACH


func mourning() -> bool:
	return _on


func busy() -> bool:
	return _on and auto


func can_mourn(p: Object) -> bool:
	return not _on and near(p) and not bool(p.get("swim"))


## #use / E by the spears: stand facing the strait, head bowed; again (or any press) ends it. by_tour: the tour pressed it.
func use(p: Object, by_tour := false) -> bool:
	if _on:
		stop()
		return true
	if not can_mourn(p):
		return false
	_on = true
	auto = by_tour
	_age = 0.0
	_place(p)
	return true


func stop() -> void:
	_on = false
	auto = false


func _place(p: Object) -> void:
	var at := stand_point()
	p.set("x", at.x)
	p.set("z", at.z)
	p.set("vx", 0.0)
	p.set("vz", 0.0)
	p.set("heading", SPEARS.y)


## Per frame. j: the save (the rebuild stage); stick: GameInput.move_vector(); tour: the tour is running.
func update(dt: float, p: Object, j: Dictionary, tour: bool, stick: Vector2) -> void:
	_t += dt
	if _on:
		_age += dt
		if auto and not tour:
			auto = false
		if _age > MOURN or (not auto and stick.length() > 0.3 and _age > 0.3):
			stop()
		else:
			_place(p)
	_b = move_toward(_b, 1.0 if _on else 0.0, dt / (IN if _on else OUT))
	if _cloth:  # the torn cloth in the wind: a slow swing and a quicker flutter
		_cloth.rotation = Vector3(0.08 * sin(_t * 1.9), 0.3 * sin(_t * 1.1) + 0.12 * sin(_t * 2.7), 0.14 * sin(_t * 3.3 + 0.5))
	_set_stage(RebuildView.stage_of(j))


func _set_stage(s: int) -> void:
	if s == stage:
		return
	stage = s
	for part: String in STAGE_PARTS:
		var n := _house.find_child(part, true, false) as Node3D
		if n:
			n.visible = s >= int(STAGE_PARTS[part][0]) and s <= int(STAGE_PARTS[part][1])
	_light.visible = s >= 3
	var r := Rect2()
	if s >= 1:  # cleared for the new timber: no grass on the floor
		r = world_box(HOUSE, HOUSE_BARE)
	GrassField.bare(_baked, "war_house", r)


## A box in a trace's frame → the world x/z box around it (the meadow's bare boxes are world-aligned).
static func world_box(at: Vector3, box: Rect2) -> Rect2:
	var f := frame(at)
	var r := Rect2()
	for i: int in 4:
		var w := f * Vector3(box.position.x + box.size.x * float(i & 1), 0.0, box.position.y + box.size.y * float(i >> 1))
		r = Rect2(w.x, w.z, 0.0, 0.0) if i == 0 else r.expand(Vector2(w.x, w.z))
	return r


## Bowed: the head down, the back a little forward, the hands together in front; slow breaths.
func pose(rig: HeroRig) -> void:
	if rig == null or rig.pivot == null or _b <= 0.0:
		return
	var b := _b * _b * (3.0 - 2.0 * _b)
	var breath := sin(_t * 1.3)
	rig.torso.rotation = rig.torso.rotation.lerp(Vector3(0.14 + 0.015 * breath, 0.0, 0.0), b)
	rig.head.rotation = rig.head.rotation.lerp(Vector3(0.5 + 0.02 * breath, 0.0, 0.0), b)
	for l: Dictionary in rig.limbs:
		var s := float(l.s)
		var arm := l.arm as Node3D
		var hands := Vector3(s * 0.03, -0.32, 0.2)  # in the torso's frame: in front of the belly, one over the other
		arm.quaternion = arm.quaternion.slerp(HeroRig._arc_q(HeroRig.DOWN, (hands - arm.position).normalized()), b)


## From his side, a little above: his bowed head, the spears and the cloth before him.
func camera(cam: Camera3D) -> void:
	var f := frame(SPEARS)
	cam.global_position = cam.global_position.lerp(f * Vector3(-4.3, 2.4, -1.7), clampf(_b * 1.5, 0.0, 1.0))  # from his side: the bow, the spears, the strait beyond
	cam.look_at(f * Vector3(0.0, 0.55, -0.45), Vector3.UP)


## The tour's errand: his point behind the spears (reached from inland).
static func spot(home: int) -> Variant:
	if home != ISLAND:
		return null
	var at := stand_point()
	return {"x": at.x, "z": at.z, "act": "use"}


func state() -> Dictionary:
	return {"mourning": _on, "auto": auto, "blend": snappedf(_b, 0.01), "age": snappedf(_age, 0.01), "stage": stage}
