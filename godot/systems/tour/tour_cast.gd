# autoplay-story (2): the 안개산 people and the 다원's rooms for the tour. No original function.
class_name TourCast
extends RefCounted
## The walk is tools/cast_walk.gd's legs, one chain from the spur root up to the lookout (that
## tool walks it with the touch stick and checks each room's talk reach). The tour walks along
## the chain from the nearest stop to the person's, then presses E; the talk's first choice is
## nextLine (bundles/cast REPORT 00-2). Order and meetings: REPORT 00-2 (대본 장 순서).
## ponytail: the chain is a copy of cast_walk's legs (tools/ is not exported); keep the two together.

# [name, where(, who)]: where = Vector2(u, v) on the spur (Anhaesan.world) or Vector3 in the 다원 frame
const CHAIN := [
	["spur root", Vector2(32.0, 0.0)],
	["spur", Vector2(50.0, 0.0)],
	["below the 다원", Vector3(0.0, NAN, 30.0)],
	["gate", Vector3(0.0, 0.0, 19.5)],
	["bridge", Vector3(0.0, 0.9, 15.0)],
	["yard", Vector3(0.0, 0.0, 10.0)],
	["front steps", Vector3(0.0, 0.6, 6.5)],
	["1F gallery", Vector3(0.0, 0.6, 5.0)],
	["maru east", Vector3(3.8, 0.6, 2.0)],
	["yeoni's table", Vector3(3.6, 0.6, -0.6), "yeoni"],
	["maru front", Vector3(4.5, 0.6, 4.0)],
	["east porch", Vector3(7.5, 0.6, 5.5)],
	["porch east end", Vector3(11.1, 0.6, 5.5)],
	["tower 1F landing", Vector3(11.15, 0.6, 3.0)],
	["stair 1 foot", Vector3(11.15, 0.6, 1.3)],
	["landing 1", Vector3(11.15, 2.3, -2.3)],
	["landing 1 west", Vector3(9.25, 2.3, -2.3)],
	["stair 2 top", Vector3(9.25, 4.0, 1.5)],
	["landing 2", Vector3(9.25, 4.0, 4.0)],
	["gallery bridge", Vector3(7.6, 4.0, 4.0)],
	["2F gallery", Vector3(4.0, 4.0, 3.8)],
	["mujin's door", Vector3(0.8, 4.0, 3.0)],
	["mujin's room", Vector3(0.6, 4.0, -0.7), "mujin"],
	["mujin's door out", Vector3(0.8, 4.0, 3.2)],
	["2F gallery west", Vector3(-2.0, 4.0, 3.5)],
	["sanha's room", Vector3(-3.6, 4.0, -2.0), "sanha"],
	["sanha's door out", Vector3(-3.2, 4.0, 3.2)],
	["2F gallery east", Vector3(5.5, 4.0, 4.1)],
	["daon's room", Vector3(3.6, 4.0, -2.0), "daon"],
	["daon's door out", Vector3(4.2, 4.0, 3.2)],
	["2F bridge back", Vector3(7.6, 4.0, 4.0)],
	["landing 2 east", Vector3(10.0, 4.0, 3.0)],
	["stair 3 foot", Vector3(11.15, 4.0, 1.3)],
	["stair 3 middle", Vector3(11.15, 4.74, 0.0)],
	["landing 2 north", Vector3(11.15, 5.7, -2.3)],
	["landing 2 north west", Vector3(9.25, 5.7, -2.3)],
	["stair 4 middle", Vector3(9.25, 6.66, 0.0)],
	["landing 3", Vector3(9.25, 7.4, 3.0)],
	["3F bridge", Vector3(7.1, 7.4, 2.8)],
	["mungil's door", Vector3(4.2, 7.4, 2.6)],  # autoplay-story (8장): the sixth room, 문길's own
	["mungil's room", Vector3(4.0, 7.4, -0.6), "sixth"],
	["mungil's door out", Vector3(4.2, 7.4, 2.6)],
	["3F gallery", Vector3(3.0, 7.4, 2.8)],
	["sowol's door", Vector3(0.6, 7.4, 2.4)],
	["sowol's room", Vector3(0.2, 7.4, -0.8), "sowol"],
	["sowol's door out", Vector3(0.6, 7.4, 2.4)],
	["mukyeon's door", Vector3(-3.2, 7.4, 2.6)],
	["mukyeon's room", Vector3(-3.2, 7.4, -1.2), "mukyeon"],
	["mukyeon's door out", Vector3(-3.2, 7.4, 2.6)],
	["3F gallery back", Vector3(3.0, 7.4, 2.8)],
	["3F bridge back", Vector3(7.1, 7.4, 2.8)],
	["landing 3 east", Vector3(10.0, 7.4, 3.0)],
	["stair 5 foot", Vector3(11.15, 7.4, 1.3)],
	["stair 5 middle", Vector3(11.15, 8.14, 0.0)],
	["landing 3 north", Vector3(11.15, 9.1, -2.3)],
	["landing 3 north west", Vector3(9.25, 9.1, -2.3)],
	["stair 6 middle", Vector3(9.25, 10.06, 0.0)],
	["landing 4", Vector3(9.25, 10.8, 2.0)],
	["lookout bridge", Vector3(5.5, 10.8, 2.0)],
	["lookout", Vector3(0.6, 10.8, -1.6)],
]
## Script order (REPORT 00-2). The rower (돌샘) is met on that island between 소월's first and second talk.
## stage18: 00-spine 9장's order among those due at once (acts.json meet gates who is due).
const ORDER := ["elder", "host", "sign", "yeoni", "mujin", "shrine", "sanha", "mukyeon", "daon", "sowol", "rikyu"]
## People off the chain: [the chain stop to leave from, the extra points (Vector2 u, v on the spur)].
## ponytail: host and elder only; shrine and rikyu (spur u 118.5 and the cloud gate u 138) have no
## checked path yet, so they are left for later (skipped with a record).
const OFF := {"host": [1, [Vector2(52.0, -4.6)]], "sign": [3, []], "elder": [-1, []], "duel.mujin": [5, PASS], "rikyu": [5, PASS + SUMMIT],
	"shrine": [5, PASS + SHRINE]}
## autoplay-story stage18 (2-4, 2-10): the west ledge below the peak (Anhaesan half_width's shrine bulge), off the
## summit path at u 118 straight down the slope to the keeper (u 118.5, v -19.6). Walked back the same way.
const SHRINE := [Vector2(110.0, 3.29), Vector2(114.0, -0.2), Vector2(118.0, -3.41), Vector2(118.3, -11.0), Vector2(118.5, -17.6)]
## autoplay-story: 구름문 (7장): from the top of 무진's pass up the summit path (Anhaesan._path_v, which
## winds ±3.5 m; trees stand off it) to the mat before 센리큐 (u 138). Walked back the same way.
const SUMMIT := [Vector2(110.0, 3.29), Vector2(114.0, -0.2), Vector2(118.0, -3.41), Vector2(122.0, -1.75), Vector2(126.0, 2.4),
	Vector2(130.0, 3.13), Vector2(133.0, 0.5), Vector2(136.0, -0.3)]
## 무진's pass (systems/duels.json mujin: after the 군령장 he waits up the path behind the 다원):
## from the yard west round the building (clear of 소월's stone, the well and the 갱도 rock), then
## straight up the path to him. Walked back the same way (path()). Points as in CHAIN.
const PASS := [Vector3(-6.0, 0.0, 12.0), Vector3(-12.0, 0.0, 8.0), Vector3(-12.0, 0.0, -13.0), Vector3(-3.0, 0.0, -17.0),
	Vector2(104.0, -1.0), Vector2(107.0, -0.5)]  # west of the 갱도 rock (v 1.6-8.4); from u 107 straight up, as tools/combat_turn_demo walks


## The back yard (cast.json later: 다온 by the well, 산하 at the 갱도 mouth, after their first talk):
## from the yard west round the building, then along behind it north of the well. Walked back the same way.
const BACK := [Vector3(-6.0, 0.0, 12.0), Vector3(-12.0, 0.0, 8.0), Vector3(-12.0, 0.0, -8.5)]
const BACK_EAST := Vector3(0.0, 0.0, -8.5)  # past the well (x -4.8..-3.2, z -11.3..-9.7) for the 갱도 side
const YARD := 5  # the chain stop the back and the pass routes leave from


## x/z in the 다원 frame.
static func frame(q: Vector2) -> Vector3:
	return Anhaesan.site().affine_inverse() * Vector3(q.x, Anhaesan.site().origin.y, q.y)


static func in_back(q: Vector2) -> bool:
	var f := frame(q)
	return f.z < -7.2 and f.z > -15.5 and absf(f.x) < 14.0


## From the yard to a back-yard spot.
static func back_path(spot: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for w: Variant in BACK:
		out.append(point(w))
	if frame(spot).x > -2.0:
		out.append(point(BACK_EAST))
	out.append(spot)
	return out


## World x/z of chain stop i.
static func at(i: int) -> Vector2:
	return point(CHAIN[i][1])


## World x/z of a Vector2(u, v) on the spur or a Vector3 in the 다원 frame.
static func point(where: Variant) -> Vector2:
	if where is Vector2:
		return Anhaesan.world((where as Vector2).x, (where as Vector2).y)
	var w := Anhaesan.site() * Vector3((where as Vector3).x, 0.0, (where as Vector3).z)
	return Vector2(w.x, w.z)


## The chain stop where `who` is talked to, or -1.
static func stop(who: String) -> int:
	for i in CHAIN.size():
		if CHAIN[i].size() > 2 and CHAIN[i][2] == who:
			return i
	return -1


## The nearest chain stop to p within 3 m (and 1.6 m in height of the 다원's floor there), or -1: 문길 is not on the chain.
static func on_chain(p: Object) -> int:
	var best := -1
	var bd := 3.0
	var site := Anhaesan.site()
	for i in CHAIN.size():
		var d := at(i).distance_to(Vector2(float(p.x), float(p.z)))
		var where: Variant = CHAIN[i][1]
		if where is Vector3 and not is_nan((where as Vector3).y) and absf(float(p.y) - site.origin.y - (where as Vector3).y) > 1.6:
			continue
		if d < bd:
			bd = d
			best = i
	return best


## World points from p to the stop index `to` (inclusive), along the chain.
static func path(p: Object, to: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var from := on_chain(p)
	if from < 0 and behind(p):  # on 무진's pass: back round the 다원 to the yard
		var u := Anhaesan.uv(float(p.x), float(p.z)).x
		if Anhaesan.uv(float(p.x), float(p.z)).y < -6.0:  # stage18: on the shrine ledge, back up its slope first
			out.append(point(SHRINE[3]))
			out.append(point(SHRINE[2]))
			u = 117.9
		for k in range(SUMMIT.size() - 1, -1, -1):  # autoplay-story: down from the 구름문 along the summit path first
			if (SUMMIT[k] as Vector2).x < u - 1.0:
				out.append(point(SUMMIT[k]))
		for k in range(PASS.size() - 1, -1, -1):
			out.append(point(PASS[k]))
		from = int(OFF["duel.mujin"][0])
		out.append(at(from))
	elif from < 0 and int(Tour._n(p.get("ground"))) == 0 and in_back(Vector2(float(p.x), float(p.z))):  # in the back yard: back round the west side
		if frame(Vector2(float(p.x), float(p.z))).x > -2.0:
			out.append(point(BACK_EAST))
		for k in range(BACK.size() - 1, -1, -1):
			out.append(point(BACK[k]))
		from = YARD
		out.append(at(from))
	elif from < 0:
		from = 0
		out.append_array(approach(p))
		out.append(at(0))
	var step := 1 if to >= from else -1
	var i := from
	while i != to:
		i += step
		out.append(at(i))
	if out.is_empty():
		out.append(at(to))
	return out


## Along island i's tour road from its point nearest `from` to the one nearest `spot` (the elder on 솔재:
## he sits north of the road behind his broken wall, reached from the road's side). [] off it.
static func road_to(from: Vector2, i: int, spot: Vector2) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var home: Variant = Tour.world.get("homes", {}).get(i)
	if home == null:
		return out
	var road: Array = home.road
	var a := _nearest(road, from)
	var b := _nearest(road, spot)
	var step := 1 if b >= a else -1
	var k := a
	while k != b:
		k += step
		if k == b or absi(k - a) % 3 == 0:
			out.append(Vector2(float(road[k].x), float(road[k].z)))
	return out


static func _nearest(road: Array, q: Vector2) -> int:
	var best := 0
	for k in road.size():
		if Vector2(float(road[k].x), float(road[k].z)).distance_to(q) < Vector2(float(road[best].x), float(road[best].z)).distance_to(q):
			best = k
	return best


## Past the 다원's back (the pass path), where the way down is round the building.
static func behind(p: Object) -> bool:
	return int(Tour._n(p.get("ground"))) == 0 and Anhaesan.uv(float(p.x), float(p.z)).x > 100.0


## From 솔재 to the spur root: along the tour road to the merchant's gate (tour_world homes["0"].road),
## not straight (that line runs into the elder's broken wall west of the start). [] off 솔재.
static func approach(p: Object) -> Array[Vector2]:
	if Vector2(float(p.x), float(p.z)).length() > 18.0:
		var none: Array[Vector2] = []
		return none  # already out on the spur
	return road(p, 0)


## The tour road of island `i` (tour_world homes[i].road) from its point nearest p to its end (the gate). [] off it.
static func road(p: Object, i: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var home: Variant = Tour.world.get("homes", {}).get(i)  # int keys (autoplay.gd loads them so)
	if home == null or int(Tour._n(p.get("ground"))) != i:
		return out
	var road: Array = home.road
	var who: Variant = (Tour.world.places[i] as Dictionary).get("resident")
	var here := Vector2(float(p.x), float(p.z))
	var first := 0
	for k in road.size():
		if Vector2(float(road[k].x), float(road[k].z)).distance_to(here) < Vector2(float(road[first].x), float(road[first].z)).distance_to(here):
			first = k
	for k in range(first, road.size(), 6):
		var q := Vector2(float(road[k].x), float(road[k].z))
		if q.distance_to(here) > 2.0 and (who == null or q.distance_to(Vector2(float(who.x), float(who.z))) > 1.3):  # 약초섬's road starts on its resident
			out.append(q)
	out.append(Vector2(float(road[-1].x), float(road[-1].z)))
	return out
