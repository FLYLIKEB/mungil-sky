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
const NEAR_WALK := 7.5  # along: the last board that holds him on the 솔재 side
const FAR_WALK := 12.2  # along: the first on the 이슬터 side
const STAIR := 15.2  # along: the far stair starts; 0.33 down every 0.5
const STAIR_END := 22.4
const HALF := 2.3  # across: the slabs (4.8) less the kerb rubble
const PLANK_HALF := 0.95  # across: the four planks at the broken ends
const SEA := -15.0
const PIERS := [[5.8, 2.9, 1.25], [10.0, 2.8, 1.2], [17.1, 3.2, 4.1]]  # along, half across, half along (near, stump, tower)

static var on := false

var _t := 0.0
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
		if l.y < 13.2:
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


## Terrain.height on a deck strip; h is the island's own height there, inland (gap0 <= 0) or not.
static func height(i: int, x: float, z: float, h: float, inland: bool) -> float:
	var l := local(x, z)
	if not on or _strip(i, l) > 0.0:
		return h
	var v := l.y
	var d := DECK_Y
	if i == 0:
		if v < -0.5:  # the two steps up from the meadow
			d = lerpf(h, DECK_Y, smoothstep(-2.6, -0.5, v))
		elif v > 6.4:  # the planks droop
			d = DECK_Y - 0.1 - 0.12 * (v - 6.4)
	else:
		if v < 13.2:
			d = DECK_Y - 0.1 - 0.12 * (13.2 - v)
		elif v > STAIR:
			d = DECK_Y - 0.66 * (v - STAIR)
	return maxf(d, h) if inland else d


## The piers and the tower as scenery boxes for the swimmer (and, at the tower, for whoever walks on 이슬터's shore
## under the stair). Tops stay under the decks, so the walk above is never pushed.
static func solids() -> Array[Dictionary]:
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


## Where two can stand at the 솔재 end, facing the gap (2-13), and the middle of the gap (운룡's back).
static func stand_point() -> Vector3:
	return world(0.0, NEAR_WALK - 0.5, -0.24)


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


func _exit_tree() -> void:
	on = false


func _process(dt: float) -> void:
	_t += dt
	for k: int in _sway.size():  # the banners and the cut ropes in the strait's wind
		var s := _sway[k]
		var f := 0.7 + 0.13 * float(k)
		if s.name.begins_with("banner_"):
			s.rotation = Vector3(0.05 * sin(_t * 2.3 * f + k), 0.0, 0.16 * sin(_t * 1.4 * f + k) + 0.06 * sin(_t * 3.7 + k * 2.0))
		else:
			s.rotation = Vector3(0.06 * sin(_t * 0.9 * f + k), 0.0, 0.08 * sin(_t * 0.7 * f + k * 1.7))
