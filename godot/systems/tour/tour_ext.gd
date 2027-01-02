# design/autoplay.md §1–§6: the tour's new labels on top of autoplay.js createTour() (no original).
class_name TourExt
extends RefCounted
## Plugs into Tour (systems/autoplay.gd) through `tour.ext`. With ext null the
## tour is the original, tick for tick. Same principle as the original: only
## walk vectors and the buttons a player presses. No item grants, no
## teleports, no writes to progression.
##
## Every branch reaches the game through `systems`, one object whose methods
## the owning bundles fill in (B5 animals, B6/S1 sea and cliffs, G garden,
## pottery, kiln, tea making). A missing method reads as "nothing there", so
## the branch skips with a record and the tour goes on.
##   animal(j, home, species) -> {x, z, alarm, trust} | null   (residents too; brook fish = the bank spot)
##   farewell(species) -> bool          spring-flight.js farewell still playing
##   sea_open(j, quest) -> bool         sea quest open ('찻짐', '오리베', '도공')
##   cliff_edge(home, n, high) -> {x, z, ox, oz} | null   n-th edge, outward direction
##   (autoplay-story) the free swim "바다 헤엄" needs only cliff_edge
##   sea_items(j, quest) -> [{x, z, deep}]               what is still on the sand
##   school(j) -> {x, z, rest} | null   fish school around the buoy
##   wall(p, n) -> {dx, dz} | null      n-th nearest wall (n = 0 is the original waterTarget)
##   sea_reward(j, home) -> {x, z} | null
##   craft(j, home, label) -> {x, z, act, open?, stage?, done?} | null   garden, tea making, clay, wheel, kiln
##   caddy(j, tea) -> bool              that tea is in the caddy (§1 #9)

const RESIDENT_WAIT := 10.0  # coordinator: at most 10 s at an empty den (the table's 20-90 s was idle time)
const PREFIXES := ["교감", "바다로", "바다 헤엄", "바다 의뢰", "물고기 떼", "벼랑 오르기", "다원", "제다", "흙", "물레", "가마", "물 긷기", "찻자리", "숯", "꾸미기", "밤", "달맞이", "돌탑", "쉼", "운룡", "묵념"]  # 물 긷기: issue 2; 찻자리: issue 3; 숯: issue 4; 꾸미기: issue 7; 밤 · 달맞이: issue 8; 돌탑: issue 10; 쉼: issue 11; 운룡: ride-giant; 묵념: issue 12

var systems: Object
var coop := false  # main.js coop.enabled: sea and cliff rows are left out
var plunging := false
var bonded := {}  # species → lap it was bonded on
var greeted := {}  # species → lap it only got a hello (already trusted)
var sea := {"stage": "", "picked": 0}
var climbs := 0
var garden: Array[String] = []
var skipped: Array = []
var tries := {}
var sea_off := ""  # "lap/island" the sea was dropped on (stage20a: per island: 솔재's failed free swim dropped 이슬터's shard errand for every lap)
var _lap := 0
var _sub := 0
var _left := 0
var _timer := 0.0
var _edge := 0
var _wall := 0
var _item := 0
var _items := -1
var _stage := ""
var _wet := false
var _missing := ""
var landings := 0  # autoplay-story: plan() calls, for the free swim's turn
var ride_lap := -1  # ride-giant: the lap the 운룡 errand was planned on
var _swim_dir := Vector2.ZERO

const FREE_SWIM := 5  # every 5th landing (5 and 6 islands share no factor: every island gets its turn)
const SWIM_EVEN := 9.0  # s of even surface swimming: fish_ring.gd needs 8 s at 4..7 m/s
const SWIM_PACE := 0.8  # stick length: swim_step 7 m/s × 0.8 = 5.6 m/s


func _init(game: Object = null) -> void:
	systems = game


func reset() -> void:
	plunging = false
	bonded = {}
	greeted = {}
	sea = {"stage": "", "picked": 0}
	climbs = 0
	garden = []
	skipped = []
	tries = {}
	sea_off = ""
	_lap = 0
	_wet = false
	era_kinds = {}
	era_count = {}
	_rush_dead = {}
	_fresh()


func _fresh() -> void:
	_sub = 0
	_left = 0
	_timer = 0.0
	_item = 0
	_items = -1
	_stage = ""
	_swim_dir = Vector2.ZERO
	_path.clear()
	_roaded = false
	_who = ""
	_leaving = false


func handles(label: String) -> bool:
	if label.begins_with("만남"):
		return true  # autoplay-story (2): the 안개산 people (TourCast)
	for k: String in PREFIXES:
		if label.begins_with(k):
			return true
	return false


## Sea legs may start past the island rim, so the "back to the village" walk stays off.
func roams(label: String) -> bool:
	return TourTable.sea(label) or label in ["만남 · 안개산", "물 긷기 · 안개산", "만남 · 숲의 다실", "만남 · 돌샘", "운룡", "찻자리 · 안개산 다원"] or label.begins_with("묵념")  # autoplay-story: the 다원 and its creek are past 솔재's rim  # ride-giant: the summit and the ride are past the rim; 묵념: the 나루터 is on the NW rim (issue 12)


func bonding(label: String) -> bool:
	return label.begins_with("교감") or label == "물고기 떼" or label in Tour.HANDLERS and Tour.HANDLERS[label] == "_fox"  # night-gfx: 솔재's first fox rows too (else petting stops each frame and he only stands)


func fights(j: Dictionary) -> Array:
	return TourTable.FIGHTS_AFTER if Tour._t(j.get("finished")) else [0, 1, 4]


func caddy(j: Dictionary, tea: String) -> bool:
	return Tour._t(_ask("caddy", [j, tea]))


## plan() tail: new labels after the original errands, before '출발'.
func plan(tour: Tour, p: Object, j: Dictionary) -> void:
	if tour.laps != _lap:
		_lap = tour.laps
		climbs = 0
		garden = []
	tries = {}
	_edge = 0
	_wall = 0
	_again = 0
	_fresh()
	var hurry := _hurry(j)
	var add: Array[String] = []
	if int(Tour._n(p.get("stage"))) >= 3:
		for r: Array in TourTable.ROWS:
			if r[2] != tour.route or r[1] != tour.home or (r[3] as Array).is_empty():
				continue
			var need: String = r[6]
			if need.begins_with("sea:") and not Tour._t(_ask("sea_open", [j, need.substr(4)])):
				continue
			for l: String in r[3]:
				if _wanted(tour, l, add):
					add.append(l)
		if tour.home == 0 and _ask("meeting", [0]) != null and _wanted(tour, "만남 · 안개산", add):
			add.push_front("만남 · 안개산")  # autoplay-story: 솔재's other visit a lap meets too when someone is due (the story before the chores)
	else:
		for sp: String in TourTable.SMALL.get(tour.home, []):
			if _wanted(tour, "교감 · " + sp, add):
				add.append("교감 · " + sp)
				break
		if tour.home == 0 and _ask("meeting", [0]) != null and _wanted(tour, "만남 · 안개산", add):  # autoplay-story: the 안개산 people from the first visit, right after the visit's own story errand
			var after := tour.tasks.find("이야기")
			tour.tasks.insert(after + 1 if after >= 0 else maxi(0, tour.tasks.find("출발")), "만남 · 안개산")
			tour.tasks.insert(tour.tasks.find("만남 · 안개산") + 1, "찻자리 · 안개산 다원")  # systems/taste: 맑음's cup right after 산하's water (skips at once otherwise)
		if tour.home == 4:
			var at := tour.tasks.find("차 한 잔")
			for l: String in ["제다 · 녹차", "다원 · 따기 · 재래종"]:
				tour.tasks.insert(at if at >= 0 else maxi(0, tour.tasks.find("출발")), l)
	# autoplay-story: now and then a swim with no errand — off the rim, along the shore
	# beside the school, one dive, then the cliff (the quest rows bring their own 바다로).
	landings += 1
	if landings % FREE_SWIM == 0 and not hurry and not coop and sea_off != _sea_key(tour) and not tour.tasks.has("바다로") and not add.has("바다로") and int(Tour._n(p.get("ground"))) >= 0:
		add.append_array(["바다로", "바다 헤엄", "벼랑 오르기"])
	# autoplay-story: a sea errand waits to be asked for (or handed over) here: the original 이야기 visit talks.
	var due: Variant = _ask("sea_reward", [j, tour.home])
	if not tour.tasks.has("이야기") and (Tour._t(_ask("sea_ask", [tour.home])) or (due is Dictionary and Tour._t(due.get("talk")))):
		add.push_front("이야기")
	var after: Variant = _ask("cast_due", [j, tour.home])  # autoplay-story: the potter, the monk, the merchant's own meetings after the quest
	if after is String and after != "" and not tour.tasks.has(after) and not add.has(after):
		add.push_front(after)
	# ride-giant: once a lap at 솔재, last before leaving: up to the 안개산 summit, the ride, the leap home
	if tour.home == 0 and ride_lap != tour.laps and int(Tour._n(p.get("ground"))) == 0 and Tour._t(_ask("ride_ready", [])):
		ride_lap = tour.laps
		add.append("운룡")
	if hurry:  # stage20c: the story has waited (stage22: HURRY_S): leave the chores done many times over, go on to the one it waits for
		var cut := _cuts(add, false, tour.tasks)
		if not cut.is_empty():
			_record(tour, cut[0], "이야기 기다림: 잡일 %d개 건너뜀" % cut.size())
		add = add.filter(func(l: String) -> bool: return not cut.has(l))
	_missing = ""
	var end := tour.tasks.find("출발")
	for l: String in add:
		tour.tasks.insert(end if end >= 0 else tour.tasks.size(), l)
		if end >= 0:
			end += 1
	_acts(tour, j)
	var to := rush(j)
	if to >= 0 and to != tour.home and tour.tasks.has("출발"):  # stage20f: on the way, only the departure (stage22: and this era's first bond, sea, climb, tea)
		var cut := _cuts(tour.tasks, true, [])
		for l: String in cut:
			_record(tour, l, "곧장 %s로" % str(Tour.world.names[to]))
		tour.tasks.assign(tour.tasks.filter(func(l: String) -> bool: return not cut.has(l)))
	var at := _rush_entry(j)
	if not at.is_empty() and int(at[1]) == tour.home:
		_arrived(tour, at)


var _calm_t := 0.0  # stage22: clock when the story last closed a step (Acts.waiting); was a count of plans
var _calm_closed := -1
var _calm_ride := false  # the step waited for is the ride's (2-13): 운룡 stays
const HURRY_S := 120.0  # stage22: s the story waits before chores are left out and RUSH flies (was 3 planned visits)
var clock := 0.0  # stage22: s of tour time (Tour.update adds dt)
const CHORES := ["다원", "쉼 · ", "묵념 · ", "밤 · ", "달맞이 · ", "돌탑 · ", "숯 · ", "찻자리 · ", "물 긷기 · ", "꾸미기 · ", "제다 · 이어"]


## stage20c: true once the same story step has waited HURRY_S (stage22; not after the last step;
## only with the story's systems connected, cast_due: the fakes of tools/tour_ext_check.gd run the full lap).
func _hurry(j: Dictionary) -> bool:
	if systems == null or not systems.has_method("cast_due"):
		return false
	var w := Acts.waiting(j)
	if int(w[0]) != _calm_closed or str(w[1]) == "":
		_calm_closed = int(w[0])
		_calm_t = clock
		return false
	_calm_ride = str(w[2]).contains("ride")
	return clock - _calm_t > HURRY_S


## stage22: the play kinds the tour keeps once an era however long the story waits.
func kind(l: String) -> String:
	if bonding(l):
		return "교감"
	if l == "바다로" or l == "바다 헤엄" or TourTable.sea(l):
		return "바다"
	if l.begins_with("벼랑 오르기"):
		return "오르기"
	if l == "차 한 잔" or l.begins_with("찻자리") or l.begins_with("제다") or l.begins_with("다원"):
		return "차"
	return ""


var era_kinds := {}  # stage22: kind → the era it was last done in
var era_count := {}  # kind → times this era (the 놀이 line)
var _era := -1
var _saw := ""
var _saw_closed := -1


## stage22 (Tour.update, each frame with the label in force): a bond or a tea begun counts for the era
## (the sea once in the water, the climb once up: _did in water and 벼랑 오르기); one 놀이 line as an era ends.
func saw(tour: Tour, label: String, j: Dictionary) -> void:
	if systems != null and systems.has_method("cast_due"):
		var w := Acts.waiting(j)
		if int(w[0]) != _saw_closed:  # stage22: a RUSH step opened while here (its errand was planned away, 답례 at 솔재)
			_saw_closed = int(w[0])
			var at := _rush_entry(j)
			if not at.is_empty() and int(at[1]) == tour.home:
				_arrived(tour, at, true)
	var e := Acts.era(j)
	if e != _era:
		if _era >= 0 and systems != null and systems.has_method("cast_due"):
			print("놀이 시대 %d: 교감 %d · 바다 %d · 오르기 %d · 차 %d" % [_era, era_count.get("교감", 0), era_count.get("바다", 0), era_count.get("오르기", 0), era_count.get("차", 0)])
		_era = e
		era_count = {}
	if label != _saw:
		_saw = label
		var k := kind(label)
		if k == "교감" or k == "차":
			_did(k)


func _did(k: String) -> void:
	era_kinds[k] = _era
	era_count[k] = int(era_count.get(k, 0)) + 1


## stage22: which of labels to leave out while the story waits: the chores (rushing: all but 출발), save the
## first of each kind not done this era nor in have (바다로 keeps its swim up to the climb back).
func _cuts(labels: Array, rushing: bool, have: Array) -> Array[String]:
	var kept := {}
	for l: Variant in have:
		if kind(str(l)) != "":
			kept[kind(str(l))] = true
	var cut: Array[String] = []
	var sea_run := false
	for l: String in labels:
		if l == "출발":
			sea_run = false
			continue
		if sea_run:
			sea_run = not l.begins_with("벼랑 오르기")
			continue
		if not (rushing or _chore(l)):
			continue
		var k := kind(l)
		if k != "" and int(era_kinds.get(k, -1)) != _era and not kept.has(k):
			kept[k] = true
			if l == "바다로":
				sea_run = true
				kept["오르기"] = true
			continue
		cut.append(l)
	return cut


## stage20c: an ext errand that only repeats (bonds, garden, rests, the ride unless the story waits for it).
func _chore(l: String) -> bool:
	if bonding(l) or l == "운룡" and not _calm_ride:
		return true
	for k: String in CHORES:
		if l.begins_with(k):
			return true
	return false


## stage20f: a story step whose next thing is on one island: the tour goes there hop by hop instead of round the
## lap. Keyed by what the step still lacks ("" = its keys all open) → [island, the errand there that closes it].
## 6-7 waits for the 손님 차 at the 빈 다실 (3), then 센리큐's last words at 솔재's 만남 (0). stage22: 2-13 the ride
## at 솔재 (ride open), the merchant's closing 답례 at 솔재, 5-4 the witness at 5 then 다인's quest at 4, 5-6 the
## witness at 4. Only after HURRY_S; an errand missing on arrival (_arrived) stops that step's rush for good.
const RUSH := {
	"2-13 끊긴 다리": {"": [0, "운룡", true]},
	"상인: 셈을 닫는 날": {"": [0, "답례", false]},
	"5-4 찻물에 비친 잔영": {"memory 5": [5, "찻길의 기억", true], "": [4, "이야기", false]},
	"5-6 차나무를 심다": {"": [4, "찻길의 기억", true]},
	"6-7": {"not truce waiting": [3, "", false], "": [0, "", false]},
}
var _rush_dead := {}  # stage22: steps whose errand was not there on arrival


## stage22: RUSH's [step, island, errand, first] for the step waited for now, or [] (story systems only, as _hurry).
func _rush_entry(j: Dictionary) -> Array:
	if systems == null or not systems.has_method("cast_due"):
		return []
	var w := Acts.waiting(j)
	var to: Dictionary = RUSH.get(str(w[1]), {})
	var r: Variant = to.get(", ".join(PackedStringArray(w[3] as Array)))
	return [str(w[1])] + (r as Array) if r is Array else []


## stage20f: the island RUSH sends the tour to now, or -1 (stage22: only once the story has waited HURRY_S).
func rush(j: Dictionary) -> int:
	var r := _rush_entry(j)
	if r.is_empty() or Acts.waiting(j)[0] != _calm_closed or clock - _calm_t <= HURRY_S or _rush_dead.has(str(r[0])):
		return -1
	return int(r[1])


## stage22: on the step's island, the check: the errand that closes it is in this visit's plan (the ride put back
## when it already went this lap); first = it goes before the chores (the ride and the witness came last of 20-odd
## and the story waited on them), after the meetings. Missing = that step is not flown to again (no back and forth).
func _arrived(tour: Tour, e: Array, late := false) -> void:
	var l := str(e[2])
	if l == "" or late and tour.label == l:
		return
	var how := "있음"
	if not tour.tasks.has(l) and l == "운룡" and Tour._t(_ask("ride_ready", [])):
		ride_lap = tour.laps
		tour.tasks.insert(maxi(0, tour.tasks.find("출발")), l)
		how = "넣음"
	elif not tour.tasks.has(l) and late and l != "운룡":
		tour.tasks.insert(maxi(0, tour.tasks.find("출발")), l)
		how = "넣음(머무는 중 열림)"
	elif not tour.tasks.has(l):
		if late:
			return
		how = "없음"
		_rush_dead[str(e[0])] = true
		_record(tour, "출발", "%s에 %s 없음" % [str(Tour.world.names[tour.home]), l])
	if how != "없음" and bool(e[3]):
		tour.tasks.erase(l)
		var at := 0
		while at < tour.tasks.size() and (tour.tasks[at].begins_with("만남") or tour.tasks[at] == "이야기"):
			at += 1
		tour.tasks.insert(at, l)
		how += ", 앞으로"
	print("RUSH %.1f %s: %s에서 %s %s" % [clock, str(e[0]), str(Tour.world.names[tour.home]), l, how])


## stage20f: the first hop from home towards to on Tour.world.paths (breadth first).
static func hop(home: int, to: int) -> int:
	var from := {home: home}
	var q: Array[int] = [home]
	while not q.is_empty():
		var i: int = q.pop_front()
		if i == to:
			while int(from[i]) != home:
				i = int(from[i])
			return i
		for n: Variant in Tour.world.paths[i]:
			if not from.has(int(n)):
				from[int(n)] = i
				q.append(int(n))
	return -1


## stage18: the original errands that move the story wait for their time in acts.json (00-spine 9장):
## the 빈 다실's next stage (one per era's end), the merchant's closing, and a witness's memory (the
## original waits for the finished hall; the story hears 다이묘, the monk and 다인 in eras 3 and 5).
func _acts(tour: Tour, j: Dictionary) -> void:
	if tour.tasks.has("재건") and not Acts.open(j, "build", str(int(Tour._n(j.get("build"))) + 1)):
		tour.tasks.erase("재건")
	if tour.home == 0 and tour.tasks.has("답례") and not Acts.open(j, "quest_done", "0"):
		tour.tasks.erase("답례")
	if tour.tasks.has("손님") and int(Tour._n(j.get("build"))) < 3:
		tour.tasks.erase("손님")  # the bench's guest talk is the hall's (era 6); before it, 연이's lines there would come early
	var g := str(tour.home)
	if Tour.world.places[tour.home].witness == null or Tour._flag(j, "memories", tour.home) or not Acts.has("memory", g):
		return
	if not Acts.open(j, "memory", g):
		tour.tasks.erase("찻길의 기억")
	elif not tour.tasks.has("찻길의 기억"):
		var end := tour.tasks.find("출발")
		tour.tasks.insert(end if end >= 0 else tour.tasks.size(), "찻길의 기억")


var _held := 0  # stage18: departures held on this island (acts.json hold)
const HOLD_MAX := 40


## stage18 (acts.json hold): before the old chapter moves on, 솔재 is not left while its era lasts (the
## 안개산 story is all there). The visit is planned again after a short wait; HOLD_MAX holds at most.
func holds(tour: Tour, p: Object, j: Dictionary) -> bool:
	var g: Variant = Acts.gate("hold", str(tour.home))
	if g == null or int(Tour._n(p.get("stage"))) >= 3 or not Acts.ok(j, g as Array, tour.home):
		_held = 0
		return false
	if _held > HOLD_MAX:
		if _held == HOLD_MAX + 1:
			_held += 1
			_record(tour, "출발", "시대 %d에 묶였으나 %d번 기다려도 안 풀림" % [Acts.era(j), HOLD_MAX])
		return false
	tour.plan(p, j)
	if not tour.tasks.has("만남 · 안개산"):
		_held += 1  # only the idle holds count (nobody due yet: a scene or the letter still to come)
	tour.wait = 2.5
	return true


func _wanted(tour: Tour, l: String, add: Array[String]) -> bool:
	if l == "길 열기" or tour.tasks.has(l) or add.has(l):
		return false  # fights come from the original plan row (fights() widens it)
	if TourTable.sea(l) and (coop or sea_off == _sea_key(tour)):
		return false
	var sp := TourTable.species(l)
	return sp == "" or bonded.get(sp, -1) != tour.laps


func _row(tour: Tour, label: String) -> Array:
	var r := TourTable.row(tour.route, label)
	if r.is_empty():  # §4 labels before the chapter ends
		return [0, tour.home, tour.route, [label], 15.0 if label.begins_with("교감") else 20.0, "again" if label.begins_with("교감") else "stage", ""]
	return r


func limit(tour: Tour, label: String, visiting: bool) -> float:
	if not handles(label):
		return 24.0 if visiting else 9.0
	var r := _row(tour, label)
	# A running minigame has its own per-stage clock; a finished bond only waits on its farewell.
	if ((TourTable.rule(r, label) == "stage" or _is_craft(label) or label.begins_with("만남")) and _sub >= 1) or (label.begins_with("교감") and _sub >= 3):
		return INF
	return TourTable.timeout(r, label)


## The tour's timeout hit. Returns true when ext already moved the itinerary on.
func expire(tour: Tour, label: String) -> bool:
	if not handles(label):
		_record(tour, label, "시간 초과")
		return false
	var r := _row(tour, label)
	var why := "시간 초과" if _missing == "" else "연결 전: " + _missing
	if TourTable.rule(r, label) == "resident" and _sub == 0:
		why = "상주 없음"
	if label == "바다로":
		_drop_sea(tour, "바다로 " + why)
		return true
	_record(tour, label, why)
	_fresh()
	return false


func _record(tour: Tour, label: String, why: String) -> void:
	skipped.append({"lap": tour.laps, "route": tour.route, "home": tour.home, "row": _row(tour, label)[0], "label": label, "why": why, "age": snappedf(tour.age, 0.01)})


func _finish(tour: Tour, why := "") -> void:
	if why != "":
		_record(tour, tour.label, why)
	_missing = ""
	_fresh()
	tour._done()


func _fail(tour: Tour, why: String) -> Variant:
	var l := tour.label
	tries[l] = int(tries.get(l, 0)) + 1
	if TourTable.rule(_row(tour, l), l) == "again" and int(tries[l]) < TourTable.RETRIES:
		_fresh()
		tour.wait = TourTable.STARTLE_WAIT
		return null
	_finish(tour, why)
	return null


func _sea_key(tour: Tour) -> String:
	return "%d/%d" % [tour.laps, tour.home]


func _drop_sea(tour: Tour, why: String) -> void:
	_record(tour, tour.label, why)
	sea_off = _sea_key(tour)
	plunging = false
	var keep: Array[String] = []
	for l: String in tour.tasks:
		if not TourTable.sea(l):
			keep.append(l)
	tour.tasks = keep
	tour.age = 0.0
	tour.wait = 0.22
	_fresh()


func _ask(name: String, args: Array) -> Variant:
	if systems == null or not systems.has_method(name):
		_missing = name
		return null
	return systems.callv(name, args)


## Ground step for a new label (tour.update() after fights and timeouts).
func step(tour: Tour, p: Object, j: Dictionary, dt: float, _narrating: bool) -> Variant:
	_missing = ""
	var l := tour.label
	if l.begins_with("교감"):
		return _bond(tour, p, j)
	if l == "바다로":
		return _plunge(tour, p, dt)
	if l == "바다 의뢰 · 답례":
		var spot: Variant = _ask("sea_reward", [j, tour.home])
		if spot == null:
			_finish(tour, "대상 없음" if _missing == "" else "연결 전: " + _missing)
			return null
		if Tour._t(spot.get("talk")):  # autoplay-story: hand it over in the giver's room (the original 이야기 visit)
			_finish(tour)
			tour.tasks.insert(0, "이야기")
			return null
		if Tour.distance(p, spot) > 1.4:
			return Tour.walk(p, spot)
		_finish(tour)
		tour._act("use", 0.25)
		return null
	if l.begins_with("만남"):
		return _meet(tour, p, dt)
	if l == "운룡":  # ride-giant: RidePlay walks, calls, rides and leaps by itself
		_sub = 1  # no errand clock: it ends itself
		var r: Variant = _ask("ride_tour", [p, j, dt])
		if r == null:
			_finish(tour, "" if _missing == "" else "연결 전: " + _missing)
			return null
		return null if (r as Dictionary).is_empty() else r
	if l.begins_with("벼랑 오르기"):
		# On the ground again: the summit, or a rescue (§5: both end the errand).
		if _wet:
			climbs += 1
			_did("오르기")
			_wet = false
			sea.stage = ""
			_finish(tour)
		else:
			_finish(tour, "물에 안 들어감")
		return null
	if TourTable.sea(l):  # 바다 의뢰 · …, 물고기 떼 on land
		if _wet:  # rescue: back on the island, plan it again without the sea
			_wet = false
			_drop_sea(tour, "rescue")
			tour.plan(p, j)
		else:
			_finish(tour, "물 밖")
		return null
	return _craft(tour, p, j, dt)


func _bond(tour: Tour, p: Object, j: Dictionary) -> Variant:
	var sp := TourTable.species(tour.label)
	var spec: Array = TourTable.SPECIES.get(sp, [2.0, 1.0])
	var fish := sp.begins_with("물고기")
	var a: Variant = _ask("animal", [j, tour.home, sp])
	if a == null:
		if TourTable.rule(_row(tour, tour.label), tour.label) == "resident" and _missing == "" and tour.age <= RESIDENT_WAIT:
			return null  # wait for the resident a little (coordinator: not the table's 90 s)
		_finish(tour, ("상주 없음" if TourTable.rule(_row(tour, tour.label), tour.label) == "resident" else "대상 없음") if _missing == "" else "연결 전: " + _missing)
		return null
	if Tour._t(a.get("absent")) and tour.age > RESIDENT_WAIT:  # coordinator: no 90 s idle at an empty den
		_finish(tour, "상주 없음")
		return null
	match _sub:
		0:
			if Tour._t(a.get("alarm")):
				return _fail(tour, "놀라 달아남")
			# Walk to the animal's stand point when the game gives one (a spot with a hand pose).
			var goal: Variant = a.get("stand", a)
			var d := Tour.distance(p, goal)
			if d > (0.2 if a.has("stand") else float(spec[0]) - 0.1):  # bond.js picks a bird only within 2.6
				var v := Tour.walk(p, goal)
				if Tour.distance(p, a) < 5.0:
					var k := minf(1.0, float(spec[1]) / maxf(1e-9, Vector2(v.x, v.z).length()))
					v = {"x": v.x * k, "z": v.z * k}
				return v
			_sub = 1
			return null
		1:
			if Tour._t(a.get("alarm")):
				return _fail(tour, "놀라 달아남")
			if a.has("stand") and Tour.distance(p, a.stand) > 0.8:
				_sub = 0  # it wandered off: walk again
				return null
			if Vector2(Tour._n(p.get("vx")), Tour._n(p.get("vz"))).length() > TourTable.CAN_BOND or not Tour._t(a.get("ready", true)):
				return null  # bond.js has to have picked this animal
			if int(Tour._n(a.get("trust"))) >= 2:  # bonded before: a short hello only (§2.2, ~3 s)
				bonded[sp] = tour.laps
				greeted[sp] = tour.laps
				_sub = 3
				tour._act("bond", TourTable.BOND_HELLO)
				return null
			_left = maxi(1, 2 - int(Tour._n(a.get("trust")))) - 1
			_sub = 2
			tour._act("bond", TourTable.BOND_GAP)
		2:
			if _left > 0:
				_left -= 1
				tour._act("bond", TourTable.BOND_GAP)
			else:
				bonded[sp] = tour.laps
				_sub = 3
				tour._act("bondPlay", TourTable.BOND_LINGER)
		3:
			if fish:
				_finish(tour)
				return null
			_sub = 4
			tour._act("bondExit", 0.4)
		_:
			if not Tour._t(_ask("farewell", [sp])):
				_missing = ""
				_finish(tour)
	return null


func _plunge(tour: Tour, p: Object, dt: float) -> Variant:
	var edge: Variant = _ask("cliff_edge", [tour.home, _edge, tour.home == 3])
	if edge == null:
		_drop_sea(tour, "벼랑 끝 없음" if _missing == "" else "연결 전: " + _missing)
		return null
	if not plunging:
		if Tour.distance(p, edge) > 0.5:
			return Tour.walk(p, edge)
		plunging = true
		_timer = 0.0
	_timer += dt
	if _timer > TourTable.EDGE_WAIT:  # a rail or a wall held us on the edge
		plunging = false
		_edge += 1
		if _edge >= TourTable.RETRIES:
			_drop_sea(tour, "벼랑에서 못 떨어짐")
			return null
		_record(tour, tour.label, "다른 벼랑 끝으로")
		return null
	return {"x": float(edge.ox), "z": float(edge.oz)}


## Swimming or climbing (before the original waterTarget). null = original behaviour.
func water(tour: Tour, p: Object, j: Dictionary, dt: float) -> Variant:
	_missing = ""
	if tour.tasks.is_empty():
		return null
	var l: String = tour.tasks[0]
	if not TourTable.sea(l):
		return null
	tour.label = l
	if l == "바다 헤엄":
		return _swim(tour, p, dt)
	if l == "바다로":
		plunging = false
		_wet = true
		_did("바다")  # stage22: in the sea this era
		sea.stage = "물속"
		_finish(tour)
		return null
	_wet = true
	tour.age += dt
	if l.begins_with("바다 의뢰 · ") and l != "바다 의뢰 · 답례":
		return _salvage(tour, p, j, l.substr(8), dt)
	if l == "물고기 떼":
		return _school(tour, p, j)
	if l.begins_with("벼랑 오르기"):
		if Tour._t(p.get("climb")):
			return null
		if tour.age > TourTable.timeout([], l):
			_wall += 1
			_record(tour, l, "다른 벽으로")
			tour.age = 0.0
		var w: Variant = _ask("wall", [p, _wall]) if _wall > 0 else null
		if w == null and int(Tour.water_target(p).index) != tour.home:
			# autoplay-story: in a strait the nearest wall is the other island's; climb this row's island
			# (the errand's giver waits there for 답례) instead of the original waterTarget's.
			var a := Terrain.island(tour.home)
			var d := Vector2(a.x - float(p.x), a.z - float(p.z)).normalized()
			return {"x": d.x, "z": d.y}
		return {"x": w.dx, "z": w.dz} if w != null else null
	if tour.age > 9.0:  # 답례 in the water: nothing to do until the climb
		_finish(tour, "물속")
	return null


## The free swim: a straight, even line along the shore (the school joins a
## new swimmer for 16 s), one dive, done; "벼랑 오르기" then climbs back.
func _swim(tour: Tour, p: Object, dt: float) -> Variant:
	_wet = true
	sea.stage = "헤엄"
	tour.age += dt
	if _swim_dir == Vector2.ZERO:
		var w := Tour.water_target(p)
		var side := 1.0 if (_lap + landings) % 2 == 0 else -1.0  # left or right along the shore, in turn
		_swim_dir = (Vector2(-float(w.dz), float(w.dx)) * side - Vector2(float(w.dx), float(w.dz)) * 0.3).normalized() * SWIM_PACE
	if _sub == 0 and tour.age >= SWIM_EVEN:
		_sub = 1
		tour._act("jump", 1.3)  # flight.js action(): a swimmer dives (1.15 s)
		return {"x": _swim_dir.x, "z": _swim_dir.y}
	if _sub >= 1:
		_swim_dir = Vector2.ZERO
		_finish(tour)
		return null
	return {"x": _swim_dir.x, "z": _swim_dir.y}


func _salvage(tour: Tour, p: Object, j: Dictionary, quest: String, dt: float) -> Variant:
	sea.stage = quest
	var items: Variant = _ask("sea_items", [j, quest])
	var left := (items as Array).size() if items != null else 0
	if _items >= 0 and left < _items:
		sea.picked += _items - left
		_timer = 0.0
	_items = left
	if left == 0:
		_finish(tour, "" if items != null else "연결 전: " + _missing)
		return null
	if tour.age > _row(tour, tour.label)[4]:
		_finish(tour, "다음 바퀴로 (%d 남음)" % left)
		return null
	_timer += dt
	if _timer > TourTable.ITEM:
		_timer = 0.0
		_item += 1
		_record(tour, tour.label, "물건 건너뜀")
	var it: Dictionary = items[_item % left]
	if Tour._t(it.get("deep")) and Tour.distance(p, it) < 0.45:  # autoplay-story: under SeaItems.REACH (0.6 m), so a dive from here can pick it
		tour._act("jump", 0.6)
		_timer += 0.6  # the item and errand clocks are real seconds; the tour skips ticks while a button waits
		tour.age += 0.6
		return null
	return _off_wall(p, Tour.walk(p, it))


## flight.js swimStep grips the wall when the stick pushes inward (>= 0.3) within
## 0.22 m of it: near a wall, keep the inward part under that so a swim stays a swim.
static func _off_wall(p: Object, v: Dictionary) -> Dictionary:
	var w := Tour.water_target(p)
	if float(w.distance) > 1.5:
		return v
	var inward := float(v.x) * float(w.dx) + float(v.z) * float(w.dz)
	if inward <= 0.15:
		return v
	var k := inward - 0.15
	return {"x": float(v.x) - k * float(w.dx), "z": float(v.z) - k * float(w.dz)}


func _school(tour: Tour, p: Object, j: Dictionary) -> Variant:
	var s: Variant = _ask("school", [j])
	if s == null:
		_finish(tour, "떼 없음" if _missing == "" else "연결 전: " + _missing)
		return null
	if _sub == 0 and tour.age < 8.0 and not Tour._t(s.get("rest")):
		var ang := atan2(p.z - float(s.z), p.x - float(s.x)) + 0.6
		return _off_wall(p, Tour.walk(p, {"x": float(s.x) + 6.0 * cos(ang), "z": float(s.z) + 6.0 * sin(ang)}))
	match _sub:
		0, 1:
			_sub += 1
			tour._act("bond", TourTable.BOND_GAP)
		_:
			bonded["물고기(바다)"] = tour.laps
			_finish(tour)
			tour._act("bondPlay", TourTable.BOND_LINGER)
	return null


## autoplay-story (2): a 안개산 visit. Up to MEETS talks in script order (TourCast.ORDER, round by
## round), each walked along the cast_walk chain and opened with E; the talk itself runs on the
## tour's talk branch (nextLine = the first choice). Then back down the chain to the spur root.
## _sub: 1 pick, 2 walk, 3 talk, 4 down (never 0 after the start: the row clock stays off).
const MEETS := 6
const MEET_LEG := 40.0  # s per leg before it counts as stuck (cast_walk LIMIT)
var _path: Array[Vector2] = []
var _who := ""
var _met := 0
var _heard := -1
var _spot := Vector2.ZERO
var _leaving := false
var _missed: Array[String] = []  # this visit's people not reached (not asked again until the next visit)
var _roaded := false  # 물 긷기 · 안개산: the road leg is walked
var _again := 0  # this landing's 만남 re-queues (a full visit with people still due comes back after two chores)


func _meet(tour: Tour, p: Object, dt: float) -> Variant:
	if _sub == 0:
		_sub = 1
		_met = 0
		_missed.clear()
	match _sub:
		1:
			var m: Variant = _ask("meeting", [tour.home, _missed]) if _met < MEETS else null
			if m == null:
				_sub = 4
				_path.clear()
				if tour.home == 0 and (TourCast.on_chain(p) > 0 or TourCast.behind(p)):
					_path = TourCast.path(p, 0)
				_timer = 0.0
				return null
			_who = str(m.id)
			_spot = Vector2(float(m.x), float(m.z))
			_path = _meet_path(p, _who, _spot)
			_timer = 0.0
			_heard = -1
			_sub = 2
		2:
			var out := _out_of_room(tour, p)
			if not out.is_empty():
				return out
			var v := _walk_path(tour, p, dt, 0.12 if TourCast.stop(_who) >= 0 and _path.size() > 0 and not TourCast.in_back(_path[-1]) and int(Tour._n(p.get("ground"))) == 0 else 0.9)  # stage18: off the 다원 (연이 at the hall) a seated body is not stood on
			if not v.is_empty():
				return v
			_sub = 3
		3:
			if _who.begins_with("talk."):  # 센리큐's line after the peace: E once, the talk branch reads it
				if _heard < 0:
					_heard = 0
					tour._act("use", 0.6)
					return null
				_ask("told", [_who])
				_met += 1
				_sub = 1
				return null
			if _who.begins_with("duel."):  # the bout opens by itself near him (센리큐: one sword press); the tour waits (soljae: not stepped while it runs)
				if _heard < 0:
					_heard = 0
					var key := str(_ask("duel_key", [_who]))
					if key != "":
						tour._act(key, 0.3)
						return null
				_timer += dt
				if _ask("duel_won", [_who]) == true:
					_met += 1
					_sub = 1
				elif _timer > 8.0:
					_record(tour, tour.label, "대련 안 열림 · " + _who)
					_missed.append(_who)
					_met = MEETS
					_sub = 1
				return null
			var n := int(_ask("heard", [_who]))
			if _heard < 0:
				if str(_ask("meet_near", [p])) != _who:
					_record(tour, tour.label, "말 걸기 닿지 않음 · " + _who)
					_missed.append(_who)
					_met += 1
					_sub = 1
					return null
				_heard = n
				tour._act("use", 0.6)
				return null
			_met += 1
			if n == _heard:
				_record(tour, tour.label, "이야기 안 열림 · " + _who)
			_sub = 1
		4:
			var v := _walk_path(tour, p, dt, 0.35)
			if not v.is_empty():
				return v
			if _met == MEETS and _missed.is_empty() and _again < 3 and tour.home == 0 and _ask("meeting", [0]) != null:
				_again += 1  # autoplay-story: the rest of the due people this landing, not a whole lap later
				var end := tour.tasks.find("출발")
				tour.tasks.insert(mini(3, end if end > 0 else tour.tasks.size()), tour.label)
			_finish(tour)
	return null


## Chain stops up to the person's room, or for one off the chain: its leaving stop, the extra
## spur points and the person's own spot (the elder on 솔재: down the chain, then straight).
func _meet_path(p: Object, who: String, spot: Vector2) -> Array[Vector2]:
	var s := TourCast.stop(who)
	if s >= 0 and int(Tour._n(p.get("ground"))) != 0:  # stage18: a 다원 person met elsewhere (연이 at the hall, 4-7): straight there
		var there: Array[Vector2] = [spot]
		return there
	if s >= 0 and TourCast.in_back(spot) and int(Tour._n(p.get("ground"))) == 0:  # moved to the back yard after the first talk (cast later)
		var out_back := TourCast.path(p, TourCast.YARD)
		out_back.append_array(TourCast.back_path(spot))
		return out_back
	if s >= 0:
		return TourCast.path(p, s)
	var off: Array = TourCast.OFF.get(who, [-1, []])
	var out: Array[Vector2] = []
	if TourCast.stop(who) < 0 and not TourCast.OFF.has(who) and int(Tour._n(p.get("ground"))) != 0:
		out = TourCast.road(p, int(Tour._n(p.get("ground"))))  # 요괴 다인: the tour road up to the forest 다실's gate
	if int(off[0]) >= 0:
		out = TourCast.path(p, int(off[0]))
	elif TourCast.on_chain(p) > 0 or TourCast.behind(p):  # autoplay-story: from the 구름문 or the pass, down to the yard first
		out = TourCast.path(p, 0)
	var g := int(Tour._n(p.get("ground")))
	if (who == "elder" and g == 0) or (who == "rower" and g == 5):  # along the island's road first (the elder from its side, not through his wall; the rower from 돌샘's west spout)
		out.append_array(TourCast.road_to(out[-1] if not out.is_empty() else Vector2(float(p.x), float(p.z)), g, spot))
	for w: Variant in off[1]:
		out.append(TourCast.point(w))
	out.append(spot)
	return out


## Out of the visit's own room first (솔재's merchant shop after its 이야기): the tour's door path
## (homes.js visitAim), then the meeting's path again from outside. {} = not in a room.
func _out_of_room(tour: Tour, p: Object) -> Dictionary:
	var site: Variant = Tour.world.get("homes", {}).get(tour.home)
	if site == null or not site.room or int(Tour._n(p.get("ground"))) != tour.home:
		return {}
	var l := Tour.local(site, p)
	if not (Tour.inside(site, p) or (absf(float(l.u)) < 0.76 and float(l.v) > 1.6 and float(l.v) < 3.78)):
		if _leaving:
			_leaving = false
			_path = _meet_path(p, _who, _spot)
			_timer = 0.0
		return {}
	_leaving = true
	var aim: Variant = Tour.visit_aim(site, p, false)
	var d := Vector2(float(aim.x) - float(p.x), float(aim.z) - float(p.z))
	var v := d.normalized() * (1.0 if d.length() > 1.2 else 0.45)
	return {"x": v.x, "z": v.y}


## One leg at a time (cast_walk: full stick, 0.45 within 1.2 m). {} once the last point is reached.
func _walk_path(tour: Tour, p: Object, dt: float, last_near: float) -> Dictionary:
	while not _path.is_empty():
		var d := _path[0] - Vector2(float(p.x), float(p.z))
		if d.length() >= (last_near if _path.size() == 1 else 0.35):
			_timer += dt
			if _timer > MEET_LEG:
				_record(tour, tour.label, "길 막힘" + ("" if _who == "" else " · " + _who))
				_path.clear()
				return {}
			var v := d.normalized() * (1.0 if d.length() > 1.2 else 0.45)
			return {"x": v.x, "z": v.y}
		_path.pop_front()
		_timer = 0.0
	return {}


static func _is_craft(label: String) -> bool:
	return PREFIXES.slice(6).any(func(x: String) -> bool: return label.begins_with(x))  # 다원 제다 흙 물레 가마: an open making keeps its per-stage clock only


## 다원 · 제다 · 흙 · 물레 · 가마: walk to the spot, press its button; a
## minigame plays itself (its own auto judge, §1 #7) while we watch the clock.
func _craft(tour: Tour, p: Object, j: Dictionary, dt: float) -> Variant:
	var s: Variant = _ask("craft", [j, tour.home, tour.label])
	if s == null:
		_finish(tour, "할 일 없음" if _missing == "" else "연결 전: " + _missing)
		return null
	if Tour._t(s.get("done")):
		if tour.label.begins_with("다원"):
			garden.append(tour.label)
		_finish(tour)
		return null
	if _sub == 0:
		if tour.label in ["물 긷기 · 안개산", "찻자리 · 안개산 다원"] and not _roaded:  # autoplay-story: off 솔재 by the road, not into the elder's broken wall; systems/taste: up to the 다원's 찻자리 the same way
			if _path.is_empty():
				_path = TourCast.approach(p)
				if tour.label != "찻자리 · 안개산 다원":
					_path.append(TourCast.at(0))
				elif not _path.is_empty():
					_path.append_array([TourCast.at(0), TourCast.at(1), TourCast.at(2)])
				else:
					_path.append(TourCast.at(2))  # already out on the spur (after the 다원's meetings): down to its foot
			var v := _walk_path(tour, p, dt, 0.35)
			if not v.is_empty():
				return v
			_roaded = true
			_timer = 0.0
		if Tour.distance(p, s) > 1.2:
			return Tour.walk(p, s)
		_sub = 1
		_timer = 0.0
		tour._act(str(s.act), 0.5)
		if not s.has("open"):  # a plain use spot is done with one press
			if tour.label.begins_with("다원"):
				garden.append(tour.label)
			_sub = 0
			_finish(tour)
			tour.wait = 0.5
		return null
	_timer += dt
	if not Tour._t(s.get("open")):
		if _timer > TourTable.UI:
			_finish(tour, "UI 안 뜸")
		return null
	if str(s.get("stage", "")) != _stage:
		_stage = str(s.get("stage", ""))
		_timer = 0.0
	if _timer > TourTable.ITEM:  # 제다 한 단계 20초 → 고름으로 맡긴다
		_timer = 0.0
		_record(tour, tour.label, "단계 고름: " + _stage)
		tour._act("settle", 0.4)
	return null


## §6: added to gameState next to tour/task/itinerary.
func state() -> Dictionary:
	var now: Array[String] = []
	for sp: String in bonded:
		if bonded[sp] == _lap:
			now.append(sp)
	var hello: Array[String] = []
	for sp: String in greeted:
		if greeted[sp] == _lap:
			hello.append(sp)
	return {"bonded": now, "greeted": hello, "sea": sea.duplicate(), "climbs": climbs, "garden": garden.duplicate(), "skipped": skipped.duplicate(true), "plunging": plunging}
