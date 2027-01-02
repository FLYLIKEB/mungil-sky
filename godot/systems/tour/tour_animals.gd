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


var ride: Object  # ride-giant: RidePlay (the 운룡 errand)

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
	# An errand's things lie off this island: jump where they are, not across the island from them
	# (a straight swim round the rim grips the wall and climbs out).
	var goal := _errand_spot(home)
	if goal != Vector2.INF:
		for e: Dictionary in spots:
			e.d = Vector2(e.x, e.z).distance_to(goal)
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.d < b.d)
	return spots[n % spots.size()]


## The middle of an open errand's things nearest island `home`, or INF.
func _errand_spot(home: int) -> Vector2:
	if sea == null:
		return Vector2.INF
	for id: String in sea.items:
		var s: SeaItems = sea.items[id]
		if s.full():
			continue
		var c := Vector2.ZERO
		for v: Vector3 in s.things.values():
			c += Vector2(v.x, v.z)
		c /= maxf(1.0, s.things.size())
		if int(Flight.water_target(c.x, c.y).index) == home:
			return c
	return Vector2.INF


# ---- sea errands (autoplay-story): SeaQuests (design/sea.md) answers for TourExt ----
const SEA_IDS := {"찻짐": "cargo", "오리베": "shards", "도공": "shells", "조개": "shells"}
var sea: SeaQuests  # soljae.gd's
var fish: Fish


## The errand's things are in the sea (talked, not yet hauled up).
func sea_open(_j: Dictionary, quest: String) -> bool:
	var id: String = SEA_IDS.get(quest, "")
	if sea == null or id == "" or not sea.opened(id):
		return false
	var q := sea.quest(id)
	return q.started and not q.get("pulled", false)


## What is left to fetch: the float first while a thing is in hand (stow it),
## then the things on the sand (deep: dive for it). [] once the net is full.
func sea_items(_j: Dictionary, quest: String) -> Variant:
	var id: String = SEA_IDS.get(quest, "")
	if sea == null or not sea.items.has(id):
		return [] if sea != null else null
	var s: SeaItems = sea.items[id]
	if s.full():
		return []
	var out: Array = []
	if s.carry != "":
		out.append({"x": s.buoy.position.x, "z": s.buoy.position.z, "deep": false})
	for k: String in s.left():
		var v: Vector3 = s.things[k]
		out.append({"x": v.x, "z": v.z, "deep": true})
	return out


## The sea school while it keeps company (rest = drifted off).
func school(_j: Dictionary) -> Variant:
	if fish == null or fish.school.is_empty():
		return null
	var c := Vector2.ZERO
	for f: Fish.One in fish.school:
		c += Vector2(f.x, f.z)
	c /= fish.school.size()
	return {"x": c.x, "z": c.y, "rest": float(fish.get("_company")) <= 0.0}


## The n-th other wall of the nearest island: the shore point turned n × 40°.
func wall(p: Object, n: int) -> Variant:
	var w := Tour.water_target(p)
	var i := int(w.index)
	var a := Terrain.island(i)
	var ang := atan2(p.z - a.z, p.x - a.x) + n * deg_to_rad(40.0)
	var r := Terrain.radius(i, ang)
	var d := Vector2(a.x + r * cos(ang) - p.x, a.z + r * sin(ang) - p.z)
	if d.length() < 0.01:
		return null
	d = d.normalized()
	return {"dx": d.x, "dz": d.y}


## The errand's answer is due at this island: hauled up, not yet handed over.
## {"talk": true} → the tour talks to the giver through its own 이야기 visit.
func sea_reward(_j: Dictionary, home: int) -> Variant:
	if sea == null:
		return null
	for id: String in sea.data.quests:
		if int(sea.data.quests[id].giver) == home and sea.opened(id) and sea.quest(id).get("pulled", false) and not sea.quest(id).done:
			return {"talk": true}
	return null


## An errand to ask for at this island: open (land errand done) and not started.
func sea_ask(home: int) -> bool:
	if sea == null:
		return false
	for id: String in sea.data.quests:
		if int(sea.data.quests[id].giver) == home and sea.opened(id) and not sea.quest(id).started:
			return true
	return false


## autoplay-story: 다원 · 제다 at the 약초섬 bush (GardenMaking), 흙 · 물레 · 가마 at the 솔바람뜰 wheel
## (GardenPottery: one session runs until the piece dries or cools, the next row goes on), 흙 · 흰 흙 at
## the 돌샘 clay (one press). 가꾸기 · 차광 · 큰잎 · 홍차 have no Godot making yet: null (할 일 없음).
## The game's "use" opens the making in watch (auto) mode; the stage is its kind().
var game: Node
var _making := ""  # the label whose making was seen open
var _made := {}  # label → garden day it was finished (once a garden day)
var _seen := {}  # "tea:fix" / "pot:throw" … → garden day that step ran (one session does several rows' steps)
const STEPS := {"다원 · 따기": ["tea:pick"], "다원 · 따기 · 재래종": ["tea:pick"], "제다 · 이어 하기": ["tea:fix", "tea:roll"], "제다 · 녹차": ["tea:fix", "tea:roll"],
	"흙 · 캐기": ["pot:dig"], "흙 · 반죽": ["pot:wedge"], "물레 · 빚기": ["pot:throw"], "물레 · 굽깎기": ["pot:trim"], "흙 · 말리기": ["pot:dry"],
	"가마 · 유약": ["pot:glaze"], "가마 · 넣기": ["pot:kiln"], "가마 · 불 때기": ["pot:kiln"], "가마 · 문 열기": ["pot:open"]}


## autoplay-story: the cast person on an island's talk spot whose own meetings are still unheard
## once the quest (villager) or memory (witness) there is done → the tour label that walks there
## and presses E (soljae _cast_after picks the lines), or "". Asked at most 3 landings a person.
const AFTER := {0: ["merchant", "이야기", "questDone"], 2: ["potter", "이야기", "questDone"], 5: ["monk", "찻길의 기억", "memories"]}
var _after_asked := {}


func cast_due(j: Dictionary, home: int) -> String:
	var c: Cast = game.cast if game != null else null
	if c == null or not AFTER.has(home):
		return ""
	var a: Array = AFTER[home]
	if not Tour._flag(j, a[2], home) or c.finished(a[0]) or int(_after_asked.get(a[0], 0)) >= 3:
		return ""
	if sea != null:
		for id: String in sea.data.quests:
			if int(sea.data.quests[id].giver) == home and sea.opened(id) and not sea.quest(id).done:
				return ""  # the sea errand talks there first (sea_ask / sea_reward)
	_after_asked[a[0]] = int(_after_asked.get(a[0], 0)) + 1
	return a[1]


## autoplay-story (2): the next 안개산 talk, round by round in script order (TourCast.ORDER):
## everyone's first meeting, then the second... {id, x, z} or null. On 돌샘 (home 5) the rower,
## once 소월 has had her first talk and before her second (REPORT 00-2, 7-1).
func meeting(home: int, skip: Array = []) -> Variant:
	var c: Cast = game.cast if game != null else null
	if c == null:
		return null
	var best := {}
	var j: Dictionary = game.get("journey") if game != null else {}
	if home == 5:
		if int(c.progress.get("rower", 0)) == 0 and int(c.progress.get("sowol", 0)) == 1 and Acts.meet(j, "rower", 1):
			best = c.person("rower")
	elif home == 4:
		best = _memory_duel(4)
		if not best.is_empty():
			return best
	elif home == 3:
		if int(c.progress.get("yeoni", 0)) == 3 and Acts.meet(j, "yeoni", 4) and not c.away.get("yeoni", false):  # stage18 (4-7): 연이 comes down as the hall's guest
			best = c.person("yeoni")
			var at3: Vector3 = best.at
			return {"id": best.id, "x": at3.x, "z": at3.z}
		best = _drawn_duel(3)
		if best.is_empty():
			best = _peace_talk(3)
		if not best.is_empty():
			return best
	elif home == 0:
		var duel := _duel_due()
		if not duel.is_empty():
			return duel
		if _cloud_due(c):  # autoplay-story: 구름문 right after 센리큐's peace line, both of its meetings in a row
			best = c.person("rikyu")
			var at0: Vector3 = best.at
			return {"id": best.id, "x": at0.x, "z": at0.z}
		if c.finished("rikyu") and not c.finished("sixth") and not c.person("sixth").is_empty():  # autoplay-story: 8장 right after 구름문
			best = c.person("sixth")
			var at6: Vector3 = best.at
			return {"id": best.id, "x": at6.x, "z": at6.z}
		var low := 1 << 20
		for id: String in TourCast.ORDER:
			var q := c.person(id)
			var n := int(c.progress.get(id, 0))
			if id == "rikyu":
				continue  # 구름문: _cloud_due only
			if not Acts.meet(j, id, n + 1) or (id == "yeoni" and n == 3):
				continue  # stage18: not yet in the story's order (acts.json meet); 연이's fourth is at the hall (home 3)
			if id == "sowol" and n == 1 and int(c.progress.get("rower", 0)) == 0:
				continue  # REPORT 00-2 7-1: the rower on 돌샘 comes between 소월's first and second talk
			if not q.is_empty() and not skip.has(id) and (TourCast.stop(id) >= 0 or TourCast.OFF.has(id)) and n < (q.talk as Array).size() and n < low:
				low = n
				best = q
	if best.is_empty():
		return null
	var at: Vector3 = best.at
	return {"id": best.id, "x": at.x, "z": at.z}


## A cast duel waiting at its spot (무진 on the pass after the 군령장, CombatTurn.heard):
## {id "duel.<k>", x, z at 문길's place} or {}.
func _duel_due() -> Dictionary:
	var t: CombatTurn = game.get("turn") if game != null else null
	if t == null or not CombatTurn.on:
		return {}
	for k: String in t.duels:
		var x: Dictionary = t.duels[k]
		if x.has("cast") and x.has("_home") and not t._won(k):
			var at := CombatTurn._xz(x.hero_at)
			return {"id": "duel." + k, "x": at.x, "z": at.y}
	return {}


## A duel after a memory on this island (요괴 다인: memories 4), its room's gate as the walk's end
## (the bout opens within its "near" of the room's spot). {id "duel.<k>", x, z} or {}.
func _memory_duel(home: int) -> Dictionary:
	var t: CombatTurn = game.get("turn") if game != null else null
	var site: Variant = Tour.world.get("homes", {}).get(home)
	if t == null or not CombatTurn.on or site == null or site.get("gate") == null:
		return {}
	for k: String in t.duels:
		var x: Dictionary = t.duels[k]
		if x.has("after_memory") and int(x.island) == home and Tour._flag(t.j, "memories", int(x.after_memory)) and Acts.open(t.j, "duel", k) and not t._won(k):
			return {"id": "duel." + k, "x": float(site.gate.x), "z": float(site.gate.z)}
	return {}


## 센리큐 (duels.json "drawn"): his name told, the open 다실, no truce yet, not won: one sword press
## at the guest spot opens the spar (combat.gd press → CombatTurn.drawn). {id "duel.<k>", x, z} or {}.
func _drawn_duel(home: int) -> Dictionary:
	var t: CombatTurn = game.get("turn") if game != null else null
	if t == null or not CombatTurn.on or t.j.get("style") != "open" or not Tour._t(t.j.get("finished")) or str(t.j.get("truce", "")) != "":
		return {}
	for k: String in t.duels:
		var x: Dictionary = t.duels[k]
		if x.has("drawn") and int(x.island) == home and Tour._t(t.j.get(x.drawn)) and not t._won(k):
			var g := Tour.guest_spot(t.j)
			return {"id": "duel." + k, "x": float(g.x), "z": float(g.z)}
	return {}


var _told := {}  # session: the last line after a duel's peace, heard once


## 구름문 (7장) waits: the gate is open (Cast.cloud_gate), 센리큐's spar is settled in peace and its last line
## is said (no _peace_talk left), and his summit meetings are not all heard.
func _cloud_due(c: Cast) -> bool:
	var t: CombatTurn = game.get("turn") if game != null else null
	var j: Dictionary = game.get("journey") if game != null else {}
	if t == null or c.finished("rikyu") or not c.cloud_gate(j):
		return false  # stage18: cloud_gate reads acts.json "cloud" (the spar won, the cup brewed again: the peace line resets truce to "")
	return _peace_talk(int(t.duels.get("rikyu", {}).get("island", 3))).is_empty()


## After 센리큐's spar and the cup brewed again (truce "peace"): his last line once, a talk at the guest spot.
func _peace_talk(home: int) -> Dictionary:
	var t: CombatTurn = game.get("turn") if game != null else null
	if t == null or str(t.j.get("truce", "")) != "peace" or _told.has("rikyu") or not t._won("rikyu") or int(t.duels.get("rikyu", {}).get("island", -1)) != home:
		return {}
	var g := Tour.guest_spot(t.j)
	return {"id": "talk.rikyu", "x": float(g.x), "z": float(g.z)}


## The button that opens a duel where its person waits: "cut" for a "drawn" one (센리큐), "" = it opens by itself.
func duel_key(id: String) -> String:
	var t: CombatTurn = game.get("turn") if game != null else null
	return "cut" if t != null and (t.duels.get(id.trim_prefix("duel."), {}) as Dictionary).has("drawn") else ""


func told(id: String) -> void:
	_told[id.trim_prefix("talk.")] = true


func duel_won(id: String) -> bool:
	var t: CombatTurn = game.get("turn") if game != null else null
	return t != null and t._won(id.trim_prefix("duel."))


func heard(id: String) -> int:
	return int(game.cast.progress.get(id, 0)) if game != null and game.cast != null else 0


func meet_near(p: Object) -> String:
	return game.cast.near(p) if game != null and game.cast != null else ""


func craft(j: Dictionary, home: int, label: String) -> Variant:
	if label.begins_with("물 긷기"):
		return WaterDraw.spot(j, home, label) if game != null else null  # issue 2: one press at the spout, the draw plays itself
	if label == "숯 · 나무":
		return CharcoalKiln.pine_spot(j, home, game.obstacles.pines) if game != null else null  # issue 4: one heavy stroke fells a pine for timber
	if label == "숯 · 굽기":
		return CharcoalKiln.spot(j, home) if game != null else null  # issue 4: one press at the kiln, the burn plays itself
	if label == "꾸미기 · 다실":
		return TearoomDecor.spot(j, home) if game != null else null  # issue 7: one press at the deck, the tour sets out the newest things
	if label == "밤 · 등롱":
		return game.night.spot(home) if game != null and game.get("night") != null else null  # issue 8: at the post, the hour turns to 저녁 and the lanterns go out and back
	if label.begins_with("묵념"):
		return WarTraces.spot(home) if game != null else null  # issue 12: behind the spears by the old bridgehead
	if label.begins_with("쉼"):
		return RestSpots.spot(home, game.player) if game != null else null  # issue 11: at the 평상 (round to its front), one sit a lap
	if label.begins_with("돌탑"):
		return PathProps.spot(j, home) if game != null else null  # issue 10: at the cairn, one stone a lap, up to the cap
	if label.begins_with("달맞이"):
		return VistaTea.moon_spot(j, home, label) if game != null else null  # issue 8: the same mat after dark, the cup under the moon
	if label.begins_with("찻자리"):
		return VistaTea.spot(j, home, label) if game != null else null  # issue 3: one press on the rim, the cup plays itself
	var kind := "clay" if label == "흙 · 흰 흙" else "tea" if label in ["다원 · 따기", "다원 · 따기 · 재래종", "제다 · 이어 하기", "제다 · 녹차"] \
			else "pot" if label.begins_with("흙") or label.begins_with("물레") or label.begins_with("가마") else ""
	if kind == "" or game == null or home != {"tea": 4, "pot": PotteryStage.ISLAND, "clay": PotteryStage.WHITE_ISLAND}[kind]:
		return null
	var w: Vector3 = PotteryStage.white_clay_spot() if kind == "clay" else PotteryStage.ground("wheel")
	var at: Vector2 = MakingStage.AT.bush if kind == "tea" else Vector2(w.x, w.z)
	var s := {"x": at.x, "z": at.y, "act": "use"}
	var g := GardenState.fill(j)
	var day := int(g.garden.day)
	if kind == "clay":
		for e: Variant in g.ware.levigating:
			if e is Dictionary and int(e.get("ready", 0)) == day + 1:
				return null  # today's clay is dug
		return s
	var open: Node = game.get("garden")
	if open != null and (open is GardenMaking if kind == "tea" else open is GardenPottery):
		_making = label
		var m: Object = open.get("making")
		var stage := str(m.call("kind")) if m != null else ""
		if stage != "":
			_seen[kind + ":" + stage] = day
		return s.merged({"open": true, "stage": stage})
	if _making == label:
		_making = ""
		_made[label] = day
		return s.merged({"done": true})
	if int(_made.get(label, -1)) == day or (STEPS.get(label, []) as Array).any(func(k: String) -> bool: return int(_seen.get(k, -1)) == day):
		return s.merged({"done": true})
	if kind == "tea" and not TeaMaking.can_pick(j):
		return null  # no flush on the bush today
	var piece := PotteryMaking.active_piece(j)
	if kind == "pot" and str(piece.get("state", "")) in ["drying", "cooling"] and day < int(piece.get("ready", 0)):
		return null  # the piece waits for a later garden day
	return s.merged({"open": false, "stage": ""})


## ride-giant: TourExt "운룡" (RidePlay.tour_step): {x, z} to walk, {} while it plays, null when over.
func ride_tour(p: Object, j: Dictionary, dt: float) -> Variant:
	return ride.call(&"tour_step", p, j, dt) if ride else null


## ride-giant: the 운룡 errand can run (the call is open, or its back is docked by the path).
func ride_ready() -> bool:
	return ride != null and bool(ride.call(&"tour_ready"))
