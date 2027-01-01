# design/autoplay.md §2 (A2): the tour's animal questions, answered by B5 (bond.js / wildlife.js ports).
class_name TourAnimals
extends RefCounted
## `systems` for TourExt (animal, farewell) and `wildlife` for the original
## fox errands of Tour (spot, hint, space). Reads B5's live animals only;
## the presses go through main.js's own buttons (soljae.gd _press):
## bond → petting.act, bondPlay → petting.act(play), bondExit → petting.stop_bond(true),
## pet / belly / playFox → petting.pet(.., tour = true).

var wild: Wildlife
var petting: Petting
var space := Space.new()
var player: Object  # the walker the tour drives


## fox-space.js calls with the tour's {x, z} points (Tour passes bodies and dictionaries).
class Space:
	extends RefCounted
	var fox: FoxSpace

	static func v(a: Variant) -> Vector3:
		return a if a is Vector3 else Vector3(float(a.x), float(a.get("y") if a is Object else a.get("y", 0.0)), float(a.z))

	func safe(i: int, p: Variant) -> bool:
		return fox.safe(i, v(p))

	func clear(i: int, a: Variant, b: Variant) -> bool:
		return fox.clear(i, v(a), v(b))

	func clearing(i: int, p: Variant) -> Variant:
		return fox.clearing(i, v(p))

	func waypoint(i: int, a: Variant, b: Variant) -> Variant:
		return fox.waypoint(i, v(a), v(b))


func _init(w: Wildlife, pt: Petting) -> void:
	wild = w
	petting = pt
	space.fox = w.space


# ---- Tour.wildlife (autoplay.js wildlife.spot/hint/space) ----
func spot(j: Dictionary) -> Dictionary:
	return wild.spot(j)


func hint(p: Object, j: Dictionary) -> String:
	return wild.hint(p, j)


# ---- TourExt.systems ----
## The animal of that species on that island: where it is, whether it is
## startled, its trust (j.animalTrust) and whether bond.js has picked it.
func animal(j: Dictionary, home: int, sp: String) -> Variant:
	var name := "물고기" if sp == "물고기(개울)" else sp
	var at: Variant = j.get("animalTrust")
	var trust := int((at as Dictionary).get(name, 0)) if at is Dictionary else 0
	var ready := petting.target_name() == name
	if sp == "물고기(개울)":
		var s := Fish.stream(home)
		var spring: Vector3 = s.spring
		var me := Wildlife.at(player) if player else spring
		# A bank spot 1 m off the water, away from the other animals (bond.js takes the fish only when nobody else is near).
		var best: Variant = null
		var cost := INF
		var u := 0.4
		while u <= float(s.length) - 0.4:
			var c := Vector3(spring.x + s.dx * u, spring.y, spring.z + s.dz * u)
			for side: float in [1.0, -1.0]:
				var st := Vector3(c.x - s.dz * side, c.y, c.z + s.dx * side)
				var gap := FoxSpace.distance(me, st)
				if gap < cost and _alone(home, st, null) and space.fox.safe(home, st) and not space.fox.pose(home, st, c, "back").is_empty():
					best = {"x": c.x, "z": c.z, "stand": {"x": st.x, "z": st.z}}
					cost = gap
			u += 0.5
		if best == null:
			return null
		best.merge({"alarm": 0, "trust": trust, "ready": ready})
		return best
	if TourTable.RESIDENTS.has(sp):
		if Petting.peaceful_species(home, Wildlife.foe(j, home)) != sp:
			return null  # the waves are not cleared: no resident yet
		var here: bool = petting.resident.island == home
		var pos := petting.resident.root.position if here else FoxSpace.place(home, "den")
		return {"x": pos.x, "z": pos.z, "alarm": 0, "trust": trust, "ready": ready, "absent": not here}
	var list: Array[Wildlife.Animal] = []
	list.append_array(petting.pets)
	list.append_array(petting.small)
	for a: Wildlife.Animal in list:
		if a.name == name and a.island == home:
			var pos := a.root.position
			var out := {"x": pos.x, "z": pos.z, "alarm": a.alarm, "trust": trust, "ready": ready}
			var st: Variant = _stand(home, a, TourTable.SPECIES[sp][0] - 0.1)
			if st != null:
				out.stand = st
			return out
	return null


## Where to stand so bond.js can reach this animal: on a ring around it, a
## safe point with a hand pose, nearer to it than to any other animal; the
## one closest to the walker. null = walk straight at it (the original way).
func _stand(home: int, a: Wildlife.Animal, r: float) -> Variant:
	var pos := a.root.position
	var me := Wildlife.at(player)
	var best: Variant = null
	var cost := INF
	for k in 16:
		var ang := k * TAU / 16.0
		var st := Vector3(pos.x + r * sin(ang), pos.y, pos.z + r * cos(ang))
		var gap := FoxSpace.distance(me, st)
		if gap < cost and _alone(home, st, a) and space.fox.safe(home, st) and not space.fox.pose(home, st, pos, "back").is_empty():
			best = {"x": st.x, "z": st.z}
			cost = gap
	if best == null and not a.bird:
		# It rests where no hand can reach (a rock, the rim). wildlife.js: a shy
		# animal walks up to a calm walker within 5 m, so wait on open ground 3 m off.
		for k in 16:
			var ang := k * TAU / 16.0
			var st := Vector3(pos.x + 3.0 * sin(ang), pos.y, pos.z + 3.0 * cos(ang))
			var gap := FoxSpace.distance(me, st)
			if gap < cost and _alone(home, st, a) and space.fox.safe(home, st):
				best = {"x": st.x, "z": st.z}
				cost = gap
	return best


## No other animal bond.js would pick from `st` (bond.js _bond_update: within
## 4.1 m, knee'd animals within 2.6, not startled, with a hand pose) is nearer
## than `self_a`. For the brook fish (self_a null) nobody may be pickable at all.
func _alone(home: int, st: Vector3, self_a: Variant) -> bool:
	var mine := FoxSpace.distance(st, (self_a as Wildlife.Animal).root.position) if self_a != null else INF
	var list: Array[Wildlife.Animal] = []
	list.append_array(petting.pets)
	list.append_array(petting.small)
	for o: Wildlife.Animal in list:
		if o == self_a or o.island != home or o.alarm > 0.0:
			continue
		var gap := FoxSpace.distance(st, o.root.position)
		if gap < minf(4.1, mine + 0.3) and not (o.knees.size() > 0 and gap > 2.6) and not space.fox.pose(home, st, o.root.position, "back").is_empty():
			return false
	return true


## autoplay-story (TourExt.systems.cliff_edge): the n-th nearest rim spot the
## walker can reach in a straight line, with the outward direction to step off.
## high (빈 다실): only spots near the summit lobe. null = no reachable rim.
func cliff_edge(home: int, n: int, high: bool) -> Variant:
	if player == null:
		return null
	var c := Terrain.island(home)
	var me := Wildlife.at(player)
	var spots: Array = []
	for k in 24:
		var ang := k * TAU / 24.0
		if high and absf(wrapf(ang - float(Terrain.PLANS[home][2]) * Terrain.RAD, -PI, PI)) > PI / 3.0:
			continue
		var r := Terrain.radius(home, ang) - 1.0
		var st := Vector3(c.x + r * cos(ang), me.y, c.z + r * sin(ang))
		if space.fox.safe(home, st) and space.fox.clear(home, me, st):
			spots.append({"x": st.x, "z": st.z, "ox": cos(ang), "oz": sin(ang), "d": FoxSpace.distance(me, st)})
	if spots.is_empty():
		return null
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d < b.d)
	return spots[n % spots.size()]
