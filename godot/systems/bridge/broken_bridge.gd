# New (끊긴 백합교 자리). The broken 백합교 on the world map, from 솔재's north-west corner towards 이슬터's south-west
# shore across the mouth of the strait: the same bridge the prologue walks (assets/bridge/blender/bridge.py re-makes
# prologue.js ruins() whole). It is never rebuilt (00-spine 3장 4): not in RebuildView, no stages.
#   솔재 side: the bridgehead (two steps up), the slab deck on its near pier, four drooping planks over the gap.
#   The gap (NEAR_WALK .. FAR_WALK): open; he walks off the end, falls to the sea and swims. 운룡 lies across it (2-13).
#   The middle pier: a stump six metres out of the water, a sunken deck section beside it (swim over, dive to see it).
#   이슬터 side: planks, the slab deck on the far tower, a stair down onto the island.
# Walking: Terrain.gap / Terrain.height see the two deck strips (deck_gap, height) while `on` (attach turns it on: the
# headless goldens keep the original coasts). Swimming: the piers and the tower are scenery boxes (Flight.swim_step).
class_name BrokenBridge
extends Node3D

const O := Vector2(-26.37, -15.30)  # world x, z of the frame's origin: the 솔재 bridgehead
const DECK_Y := 29.25  # the slab tops
const TURN := -2.443461  # Basis(UP, TURN): +Z along the bridge, heading 230° (x = cos, z = sin): towards 이슬터
const NEAR_WALK := 7.1  # along: the last board that holds him on the 솔재 side (the planks bend down past it)
const FAR_WALK := 12.3  # along: the first slab that holds him on the 이슬터 side (its planks hang down into the gap)
const FAR_SLAB := 12.3  # along: the far slabs break off here (the planks reach on towards 솔재)
const STAIR := 15.2  # along: the far stair starts; 0.33 down every 0.5
const STAIR_END := 22.4
const HALF := 2.3  # across: the slabs (4.8) less the kerb rubble
const PLANK_HALF := 0.95  # across: the four planks at the broken ends
const SEA := -15.0
const PIERS := [[5.8, 3.45, 1.1], [10.0, 3.35, 1.1], [17.1, 3.2, 4.1]]  # along, half across (with the cutwaters), half along (near, stump, tower)
const EDGES := [[-2.05, 0.45, -0.4, 6.2, 1.2], [2.0, 0.3, -0.2, 6.0, 0.3], [-2.05, 0.45, 12.7, 15.0, 1.2], [2.0, 0.3, 12.8, 15.0, 0.3]]  # across, half width, along from, to, top: the parapet's rubble heap and the charred logs (bridge.py HEAP_X, LOG_X)

const VIEW_FROM := -9.0  # along: where the bridgehead's view starts to take the camera (the meadow behind the steps)
const VIEW_YAW := 0.32  # the camera a little to the sea side of straight behind him: he does not hide the far end
const VIEW_PITCH := 0.24  # low enough for the far tower, high enough to see down into the gap

static var on := false

var _t := 0.0
var _cam_w := 0.0
var _set_yaw := NAN  # the yaw left here last frame: if it moved in between, the player turned the camera
var _hands := 0.0
var _demo := {}  # --bridge=walk: the web run (tools/bridge_web.cjs)
var _sway: Array[Node3D] = []


static func frame() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, TURN), Vector3(O.x, DECK_Y, O.y))


## World x, z → (across, along) in the bridge's frame.
static func local(x: float, z: float) -> Vector2:
	var dx := x - O.x
	var dz := z - O.y
	return Vector2(dx * cos(TURN) - dz * sin(TURN), dx * sin(TURN) + dz * cos(TURN))


## (across, along, up from the deck) → world.
static func world(across: float, along: float, up := 0.0) -> Vector3:
	return frame() * Vector3(across, up, along)


static func _strip(i: int, l: Vector2) -> float:
	var half := HALF
	if i == 0:
		if l.y > 6.4:
			half = PLANK_HALF
		return maxf(absf(l.x) - half, maxf(-2.6 - l.y, l.y - NEAR_WALK))
	if i == 1:
		if l.y < FAR_SLAB:
			half = PLANK_HALF
		elif l.y > STAIR:
			half = 1.95  # between the stair's kerbs
		return maxf(absf(l.x) - half, maxf(FAR_WALK - l.y, l.y - STAIR_END))
	return INF


## Terrain.gap's other half: the signed distance to island i's deck strip (inf when there is none).
static func deck_gap(i: int, x: float, z: float) -> float:
	if not on or i > 1:
		return INF
	return _strip(i, local(x, z))


## Terrain.height along the deck's line; h is the island's own height there. The line goes on through the open gap
## at the planks' level: Flight lands a faller only if he was above the ground a step before, so one who runs off the
## end is already below it there and falls past the far planks into the strait (without it he would be lifted onto them).
static func height(i: int, x: float, z: float, h: float) -> float:
	var l := local(x, z)
	if not on or absf(l.x) > HALF or l.y < -2.6 or l.y > STAIR_END:
		return h
	var v := l.y
	var d := DECK_Y
	if v < -0.5:  # the two steps up from the meadow
		d = lerpf(h, DECK_Y, smoothstep(-2.6, -0.5, v))
	elif v > 6.4 and v < 9.7:  # the planks droop (and the line runs on over the gap)
		d = DECK_Y - 0.1 - 0.2 * (v - 6.4)
	elif v >= 9.7 and v < FAR_SLAB:
		d = DECK_Y - 0.1 - 0.2 * (FAR_SLAB - v)
	elif v > STAIR:
		d = DECK_Y - 0.66 * (v - STAIR)
	var a := Terrain.island(i)
	var inland := Vector2(x - a.x, z - a.z).length() <= Terrain.radius(i, atan2(z - a.z, x - a.x))
	return maxf(d, h) if inland else d


## The piers and the tower as scenery boxes for the swimmer (and, at the tower, for whoever walks on 이슬터's shore
## under the stair; their tops stay under the decks), and the deck's rubble edges for the walker.
static func stone() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Array in PIERS:
		var along: float = p[0]
		var c := world(0.0, along)
		if along > 15.0:  # the tower: two boxes under the stair, each topped below the steps over it
			for seg: Array in [[13.0, 17.5, 26.5], [17.5, 21.2, 24.8]]:
				var m := world(0.0, (float(seg[0]) + float(seg[1])) * 0.5)
				out.append({"x": m.x, "z": m.z, "c": cos(TURN), "s": sin(TURN), "w": float(p[1]), "d": (float(seg[1]) - float(seg[0])) * 0.5, "bottom": SEA - 6.0, "top": float(seg[2])})
		else:
			out.append({"x": c.x, "z": c.z, "c": cos(TURN), "s": sin(TURN), "w": float(p[1]), "d": float(p[2]), "bottom": SEA - 6.0, "top": SEA + (6.0 if along == 10.0 else 8.0)})
	return out


## The rubble edges too (for the walker), as Player.solids takes them.
static func solids() -> Array[Dictionary]:
	var out := stone()
	for e: Array in EDGES:  # he walks between them, not through them (and not off the deck's sides)
		var m := world(float(e[0]), (float(e[2]) + float(e[3])) * 0.5)
		out.append({"x": m.x, "z": m.z, "c": cos(TURN), "s": sin(TURN), "w": float(e[1]), "d": (float(e[3]) - float(e[2])) * 0.5, "bottom": DECK_Y - 1.5, "top": DECK_Y + float(e[4])})
	return out


## Where two can stand at the 솔재 end, facing the gap (2-13), and the middle of the gap (운룡's back).
static func stand_point() -> Vector3:
	return world(0.0, NEAR_WALK - 0.4, -0.16)


static func gap_middle() -> Vector3:
	return world(0.0, (NEAR_WALK + FAR_WALK) * 0.5)


static func attach(parent: Node, baked: Node = null) -> BrokenBridge:
	var b := BrokenBridge.new()
	b.name = "끊긴 백합교"
	parent.add_child(b)
	var n := (load("res://assets/bridge/broken_bridge.glb") as PackedScene).instantiate() as Node3D
	n.transform = frame()
	b.add_child(n)
	MakingStage.relight(n, [])
	if n.is_inside_tree():  # the common outline (Toon._add_hull), as PathProps.make
		TeaTools.ink(n)
	else:
		n.ready.connect(TeaTools.ink.bind(n), CONNECT_ONE_SHOT)
	for k: Node in n.find_children("*", "Node3D", true, false):
		if k.name.begins_with("banner_") or k.name.begins_with("rope_"):
			b._sway.append(k as Node3D)
	on = true
	var r := Rect2()
	for i: int in 4:  # the bridgehead's slabs on the meadow: no grass through them
		var w := world(-2.8 + 5.6 * float(i & 1), -2.8 + 7.0 * float(i >> 1))
		r = Rect2(w.x, w.z, 0.0, 0.0) if i == 0 else r.expand(Vector2(w.x, w.z))
	GrassField.bare(baked, "bridge_head", r)
	return b


## Near the bridgehead the camera swings slowly round behind him to look along the bridge (the tour too): the broken end,
## the gap and the far tower together, not the ground. A drag hands it back to the player for a few seconds.
func frame_camera(p: Player, dt: float) -> void:
	var l := local(p.x, p.z)
	var near := p.ground == 0 and not p.swim and not p.climb and absf(l.x) < 6.0 and l.y > VIEW_FROM and l.y < NEAR_WALK + 1.0
	if not is_nan(_set_yaw) and absf(angle_difference(_set_yaw, p.yaw)) > 0.0005:
		_hands = 3.0
	_hands = maxf(0.0, _hands - dt)
	_cam_w = move_toward(_cam_w, smoothstep(VIEW_FROM, VIEW_FROM + 4.0, l.y) if near and _hands == 0.0 else 0.0, dt * 0.8)
	if _cam_w <= 0.0 or _hands > 0.0:  # a drag is his: no pull while he holds it
		_set_yaw = NAN
		return
	var k := 1.0 - exp(-1.3 * dt * _cam_w)
	p.yaw = lerp_angle(p.yaw, TURN + PI + VIEW_YAW, k)
	p.pitch = lerpf(p.pitch, VIEW_PITCH, k)
	_set_yaw = p.yaw


## --bridge=walk (tools/bridge_web.cjs): from the meadow behind the bridgehead, the camera looking at the ground, the
## stick pushed along the bridge until he has walked off the last plank and swims. "SHOT <name>" lines for the driver.
func _walk_demo() -> void:
	var g: Node = get_parent()
	while g != null and not g.get("player") is Player:
		g = g.get_parent()
	if g == null:
		return
	var p: Player = g.get("player")
	if not _demo.has("t0"):
		_demo.t0 = _t
	var t := _t - float(_demo.t0)
	if t < 2.0:
		return
	if not _demo.has("placed"):
		_demo.placed = true
		var w := world(0.0, -9.0)
		p.ground = 0
		p.x = w.x
		p.z = w.z
		p.y = Terrain.height(0, w.x, w.z)
		p.heading = TURN
		p.yaw = TURN + PI  # straight behind him, but looking down at the grass
		p.pitch = 0.85
		_shot("bridge-00-meadow")
	var l := local(p.x, p.z)
	if p.swim:
		_stick(Vector2.ZERO)
		if not _demo.has("swim"):
			_demo.swim = t
		if t > float(_demo.swim) + 1.5:
			_shot("bridge-05-swim")
			if not _demo.has("done"):
				_demo.done = true
				print("BRIDGE DONE")
		return
	var d := Vector2(sin(TURN), cos(TURN))  # world x, z along the bridge; the stick is camera-relative (Player.update)
	var c := cos(p.yaw)
	var s := sin(p.yaw)
	var ix := d.x * c - d.y * s
	var iz := d.x * s + d.y * c
	_stick(Vector2(ix, -iz) * (0.55 if l.y < -3.0 else 0.45))  # a walk, not a run: the camera has time to turn
	if l.y > -3.2:
		_shot("bridge-01-steps")
	if l.y > 2.5:
		_shot("bridge-02-deck")
	if l.y > 6.9:
		_shot("bridge-03-end")
	if p.ground < 0:
		if not _demo.has("air"):
			_demo.air = t
		if t > float(_demo.air) + 0.35:
			_shot("bridge-04-fall")


## The autoloads by path: Terrain loads this class before they exist (a headless script run).
func _stick(v: Vector2) -> void:
	var gi := get_node_or_null("/root/GameInput")
	if gi:
		gi.set("touch_move", v)


func _shot(name: String) -> void:
	if not _demo.has(name):
		_demo[name] = true
		print("SHOT ", name)


## After Player.place_camera: the boom never ends inside a pier or the tower (the swimmer under the bridge, the faller
## past the far tower). Shortened to the first stone between him and the eye; if that leaves it in his coat, it goes
## out to the open-sea side (+X) instead.
func clear_camera(cam: Camera3D, p: Player) -> void:
	var focus := Vector3(p.x, p.y + 1.15, p.z)
	var eye := cam.global_position
	var boxes := stone()
	var hit := -1.0
	for i: int in 41:
		var q := focus.lerp(eye, float(i) / 40.0)
		if _in_stone(boxes, q, 0.35):
			hit = float(i) / 40.0
			break
	if hit < 0.0:
		return
	var back := focus.lerp(eye, maxf(0.0, hit - 0.06))
	if back.distance_to(focus) < 2.2:
		var sea := (world(1.0, 0.0) - world(0.0, 0.0)).normalized()
		back = focus + sea * 4.0 + Vector3(0.0, 1.0, 0.0)
		for k: int in 8:  # out past the stone on that side too
			if not _in_stone(boxes, back, 0.35):
				break
			back += sea * 1.5
	cam.look_at_from_position(back, focus, Vector3.UP)


static func _in_stone(boxes: Array[Dictionary], q: Vector3, pad: float) -> bool:
	for b: Dictionary in boxes:
		if q.y < float(b.bottom) or q.y > float(b.top) + pad:
			continue
		var dx := q.x - float(b.x)
		var dz := q.z - float(b.z)
		var u := dx * float(b.c) - dz * float(b.s)
		var v := dx * float(b.s) + dz * float(b.c)
		if absf(u) < float(b.w) + pad and absf(v) < float(b.d) + pad:
			return true
	return false


func _exit_tree() -> void:
	on = false


func _process(dt: float) -> void:
	_t += dt
	var pr := get_node_or_null("/root/Probe")
	if pr and str(pr.call("value", "bridge")) == "walk":
		_walk_demo()
	for k: int in _sway.size():  # the banners and the cut ropes in the strait's wind
		var s := _sway[k]
		var f := 0.7 + 0.13 * float(k)
		if s.name.begins_with("banner_"):
			s.rotation = Vector3(0.05 * sin(_t * 2.3 * f + k), 0.0, 0.16 * sin(_t * 1.4 * f + k) + 0.06 * sin(_t * 3.7 + k * 2.0))
		else:
			s.rotation = Vector3(0.06 * sin(_t * 0.9 * f + k), 0.0, 0.08 * sin(_t * 0.7 * f + k * 1.7))
