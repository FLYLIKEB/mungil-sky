# autoplay.js createTour(): toggle(), plan(), ready(), update(), line for line.
class_name Tour
extends RefCounted
## ▷ 자동 여행 (P). Uses the same movement and buttons as manual play:
## update() returns a world-space walk direction {x, z} (or null) and
## presses buttons through `click(id)`. No item grants, teleports, skipped
## damage or direct writes to progression.
##
## The itinerary is data: TEAS picks the cup, steps() lists every errand in
## the original order, KINDS maps an errand to the place it uses, and
## HANDLERS gives an errand its own behaviour. A new journey step (animals,
## sea quest, cliff climbing, tea garden) is one steps() row, plus a KINDS or
## HANDLERS row if it needs a new place or move.
##
## Systems not ported yet are reached through hooks that default to the
## original's "absent" behaviour: wildlife (fox spot/hint/space, null = no fox
## errands), can_parry (journey.js canParry), trees (world.js pines).
## Body fields the walker lacks today (auto, dest, stage, swim, climb, won)
## are read by name and count as false until the walker has them.

const CIRCUIT := [0, 4, 0, 1, 2, 3, 2, 5, 2, 1]
const WORLD_PATH := "res://systems/tour_world.json"
## autoplay.js: the place each generic errand walks to and uses.
const KINDS := {"샘물": "pick", "이야기": "villager", "찻길의 기억": "witness", "답례": "villager", "차 한 잔": "fire", "재건": "fire", "손님": "guest", "손님 차": "fire"}  # 손님 차: issue 1 (systems/guests)
## Errands with their own behaviour (method names on Tour).
const HANDLERS := {"바위 굴리기": "_rock", "여우와 친해지기": "_fox", "배 쓰다듬기": "_fox", "여우와 놀기": "_fox", "산길 탐방": "_trail", "길 열기": "_cleared", "출발": "_depart", "벌목": "_fell"}

static var world: Dictionary = {}
static var _steps_cache: Array = []

var click: Callable
var trees: Array
var wildlife: Object
## journey.js canParry(p, j, foe). Combat (B9) is not ported: never parries.
var can_parry: Callable = func(_p: Object, _j: Dictionary, _f: Dictionary) -> bool: return false

var running := false
var tasks: Array[String] = []
var home := -1
var wait := 0.0
var age := 0.0
var label := ""
var route := 0
var flying := false
var tea := ""
var clearing: Variant = null
var _row_t := 0.0
var dt_last := 0.0
var played := false
var pushed := false
var pending: Variant = null
var laps := 0
var flights: Array = []
## design/autoplay.md extension (systems/tour/tour_ext.gd). null = the original tour.
var ext: TourExt = null
var _stall_hp := -1.0  # ext only: a fight whose foe hp has not moved for STALL seconds is left
var _stall_age := 0.0
var _skip_fight := -1  # island whose fight was left (until the next landing)
var _still := Vector2.INF  # ext only: where the walker stood when it last moved indoors
var _still_age := 0.0
const STALL := 60.0  # coordinator: original stops with no progress for 60 s are skipped
## main.js bond gate (design #1): the tour lets bond.update run only while it bonds.
var bonding: bool:
	get: return ext != null and ext.bonding(label)


func _init(on_click: Callable, pines: Array = [], animals: Object = null) -> void:
	click = on_click
	trees = pines
	wildlife = animals
	load_world()


static func load_world() -> void:
	if not world.is_empty():
		return
	var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WORLD_PATH))
	var sites := {}
	for k: String in (w.homes as Dictionary):
		sites[int(k)] = w.homes[k]
	w.homes = sites
	world = w


# ---- the itinerary as data ------------------------------------------------------
## Cups, in the original order. The last matching row wins.
static func teas() -> Array:
	return [
		["matcha", func(c: Dictionary) -> bool: return c.home == 1 and c.quest and not _flag(c.j, "questTea", 1)],
		["oolong", func(c: Dictionary) -> bool: return c.home == 2 and c.quest and _t(c.j.get("spring")) and not _flag(c.j, "questTea", 2)],
		["green", func(c: Dictionary) -> bool: return c.home == 4 and c.quest and not _flag(c.j, "questTea", "firstGreen")],
		["green", func(c: Dictionary) -> bool: return c.home == 0 and _flag(c.j, "questTea", "firstGreen") and not _flag(c.j, "questTea", 4)],
		["green", func(c: Dictionary) -> bool: return c.home == 0 and c.first and not _t(c.j.get("cups"))],
		["red", func(c: Dictionary) -> bool: return c.home == 3 and c.won and c.first],
		["white", func(c: Dictionary) -> bool: return c.home == 3 and c.won and not c.first and c.j.get("promise") != null and not _t(c.j.get("sharedTea"))],
	]


## Errands, in the original order: [tasks, when(c)]. c holds home, j, p, quest,
## first, won, fox, tea, tasks (the list so far) and tour.
static func steps() -> Array:
	if not _steps_cache.is_empty():
		return _steps_cache
	_steps_cache = [
		# Each visit has a reason. Do not spend quest supplies on an idle cup.
		[["샘물"], func(c: Dictionary) -> bool: return c.home == 0 and not _t(c.j.get("cups")) and not _t(c.j.get("water"))],
		[["바위 굴리기"], func(c: Dictionary) -> bool: return c.home == 0 and not c.tour.pushed and not _t(c.j.get("kills"))],
		[["길 열기"], func(c: Dictionary) -> bool: return _t(_foe(c.j, c.home).get("hp")) and c.home in c.fights],
		[["여우와 친해지기", "배 쓰다듬기", "여우와 놀기"], func(c: Dictionary) -> bool: return c.fox != null and (int(c.fox.island) == c.home or _t(c.fox.get("tamed"))) and not c.tour.played and (c.home == 0 or not c.first)],
		[["이야기"], func(c: Dictionary) -> bool: return c.quest and not _flag(c.j, "questStarted", c.home)],
		[["벌목"], func(c: Dictionary) -> bool: return c.home == 0 and (c.j.get("felled", []) as Array).is_empty()],
		[["재건"], func(c: Dictionary) -> bool: return c.home == 3 and c.won and _n(c.j.get("build")) < 3],
		[["샘물"], func(c: Dictionary) -> bool: return not c.tasks.has("샘물") and ((c.home == 4 and not _t(c.j.get("herbs"))) or (c.home == 5 and not _t(c.j.get("spring"))) or (c.tea != "" and (not _t(c.j.get("water")) or not _t(c.j.get("leaves")))) or (c.home == 0 and c.quest and _n(c.j.get("leaves")) < 2))],
		[["답례"], func(c: Dictionary) -> bool: return c.quest and c.home == 0],
		[["차 한 잔"], func(c: Dictionary) -> bool: return c.tea != ""],
		[["답례"], func(c: Dictionary) -> bool: return c.quest and c.home != 0 and (c.tour.ready(c.j) or c.tea == "oolong" or c.tea == "matcha")],
		[["손님 차"], func(c: Dictionary) -> bool: return c.home == 3 and TearoomGuests.waiting(c.j) and TearoomGuests.can_brew(c.j)],  # issue 1
		[["손님"], func(c: Dictionary) -> bool: return c.home == 3 and c.won and not _t(c.j.get("introduced"))],
		[["찻길의 기억"], func(c: Dictionary) -> bool: return not c.first and world.places[c.home].witness != null and not _flag(c.j, "memories", c.home) and not c.quest],
		[["산길 탐방"], func(c: Dictionary) -> bool: return not c.first and (c.tasks.is_empty() or c.tasks == ["손님 차"])],  # issue 1: a guest's cup comes first, the walk still follows
		[["출발"], func(_c: Dictionary) -> bool: return true],
	]
	return _steps_cache


func toggle(p: Object, on: bool) -> void:
	running = on
	p.set("auto", false)
	tasks = []
	pending = null
	flights.clear()
	wait = 0.0
	age = 0.0
	home = -1
	route = 0
	flying = false
	clearing = null
	played = false
	pushed = false
	laps = 0
	tea = ""
	label = "산책"
	if ext:
		ext.reset()


func plan(p: Object, j: Dictionary) -> void:
	home = int(p.ground)
	_skip_fight = -1
	_row_t = 0.0
	clearing = null
	var next := CIRCUIT.find(home)
	if CIRCUIT[route] != home:
		route = maxi(0, next)
	tasks = []
	var c := {
		"tour": self, "p": p, "j": j, "home": home, "tasks": tasks, "tea": "",
		"quest": world.places[home].resident != null and not _flag(j, "questDone", home) and (_flag(j, "questStarted", home) or Acts.open(j, "quest", str(home))),  # autoplay-story stage18: a quest waits for its era (acts.json)
		"first": not _t(j.get("finished")), "won": _t(p.get("won")),
		"fox": wildlife.call("spot", j) if wildlife else null,
		"fights": ext.fights(j) if ext else [0, 1, 4],
	}
	for row: Array in teas():
		if (row[1] as Callable).call(c):
			c.tea = row[0]
	tea = c.tea
	for row: Array in steps():
		if (row[1] as Callable).call(c):
			for t: String in row[0]:
				tasks.append(t)
	if ext:
		ext.plan(self, p, j)


func ready(j: Dictionary) -> bool:
	if not _flag(j, "questStarted", home) or _flag(j, "questDone", home):
		return false
	return _n(j.get("leaves")) >= 2 if home == 0 else _flag(j, "questTea", home)


func _act(id: String, delay: float = 0.4) -> void:
	wait = delay
	click.call(id)


func _done() -> void:
	_row_t = 0.0
	clearing = null
	tasks.pop_front()
	age = 0.0
	wait = 0.22


static func walk(p: Object, a: Variant) -> Dictionary:
	var d := maxf(1.8, distance(p, a))
	return {"x": (float(a.x) - p.x) / d, "z": (float(a.z) - p.z) / d}


## The walker's stick input for a world-space direction (inverse of main.js's
## camera rotation, which Player.update() applies).
static func stick(v: Dictionary, yaw: float) -> Vector2:
	var c := cos(yaw)
	var s := sin(yaw)
	return Vector2(v.x * c - v.z * s, -(v.x * s + v.z * c))


func update(dt: float, p: Object, j: Dictionary, mode: String, narrating := false, companion: Object = null) -> Variant:
	if not running:
		return null
	if ext:
		ext.clock += dt  # stage22: the story's wait clock (TourExt.HURRY_S; soljae sets it to its elapsed)
	wait -= dt
	dt_last = dt
	_row_t += dt  # wall time on this row (age only counts frames without a button wait)
	var g := int(p.ground)
	var threat := _foe(j, g)
	if wait > 0.0 and not (mode == "play" and _t(threat.get("active")) and can_parry.call(p, j, threat)):
		return null
	if mode == "end":
		_act("continue", 1.0)
		return null
	if mode == "talk":
		_act("nextLine", 0.25)
		return null
	if mode != "play":
		return null
	var phase := str(j.get("phase", ""))
	if phase != "":
		if phase == "build":
			if _t(j.get("timber")) and (ext == null or Acts.open(j, "build", str(int(_n(j.get("build"))) + 1))):  # stage20a: the next stage not open yet (acts.json build, one an era) → leave; pressing on never ended. stage20c: with ext only, as its _acts (ext off = the original, tools/tour_check.gd)
				_act("openHall", 1.35)
			else:
				_act("leave")
		elif phase == "choose":
			# A rejected selection stays on the chooser. Never retry it indefinitely.
			if tea != "" and _leaves(j) and _t(j.get("water")):
				_act(tea)
			else:
				_act("leave")
			tea = ""
		return null
	if _t(p.get("swim")) or _t(p.get("climb")):
		var swim: Variant = ext.water(self, p, j, dt) if ext else null
		if swim != null or (ext and wait > 0.0):
			return swim
		label = "물가에서 등반"
		var w := water_target(p)
		return {"x": w.dx, "z": w.dz}
	if g < 0 and ext and ext.plunging:
		return {"x": 0.0, "z": 0.0}  # design #3: fall into the sea, no lily, no rescue
	if g < 0:
		p.set("auto", true)
		flying = true
		return null
	# Arrival, not departure, commits an itinerary step. A gust that puts
	# us back on the departure island never repeats that island's errands.
	if pending != null and g == pending.from and not _t(p.get("auto")):
		pending.retries += 1
		label = "다시 이륙 · " + str(world.names[pending.to])
		p.set("dest", pending.to)
		_act("guide", 0.1)
		return null
	if _t(p.get("auto")):
		if ext and g >= 0 and _stuck(p, dt):  # stage20a: the take-off walks straight at the next island and stalled on 솔재's well for good → a step aside
			var to := Terrain.island(int(p.dest))
			var side := Vector2(to.z - p.z, p.x - to.x).normalized() * (2.0 if _still_side else -2.0)
			_still_side = not _still_side
			p.x = float(p.x) + side.x
			p.z = float(p.z) + side.y
			_still_age = 0.0
			ext.skipped.append({"lap": laps, "route": route, "home": home, "label": label, "why": "take-off stuck", "age": 3.0})
		return null
	if pending != null:
		var flown: Dictionary = (pending as Dictionary).duplicate()
		flown.landed = g
		flights.append(flown)
		if flights.size() > 24:
			flights.pop_front()
		if g == pending.to:
			route = pending.next
			if route == 0:
				laps += 1
				played = false
		pending = null
	if flying and g == home:
		flying = false
		tasks = ["출발"]
	if home != g or flying:
		plan(p, j)
		flying = false
		age = 0.0
	var f := _foe(j, home)
	label = tasks[0] if not tasks.is_empty() else "출발"
	if ext:
		ext.saw(self, label, j)  # stage22: the era's bonds and teas (TourExt._cuts keeps one of each)
	var site: Variant = world.homes.get(home)
	if ext and inside(site, p):  # coordinator: stuck on indoor furniture for 3 s → step out of the door
		if _stuck(p, dt) and not visiting_now(site, j):
			p.x = float(site.gate.x)
			p.z = float(site.gate.z)
			_still_age = 0.0
			ext.skipped.append({"lap": laps, "route": route, "home": home, "label": label, "why": "indoor stuck", "age": 3.0})
			return null
	var visiting: bool = site != null and (label == "찻길의 기억" if site.role == "witness" else (label == "이야기" or (label == "답례" and ready(j))))
	var island := Terrain.island(home)
	if site != null and not visiting and distance(p, island) > island.w + 0.6 and not _t(f.get("active")) and not (ext and ext.roams(label)):
		label = "마을로 돌아가기"
		var aim: Variant = visit_aim(site, p, false)
		if ext and _stuck(p, dt):  # coordinator: pottery house gate, no progress for 3 s → step onto the road
			p.x = float(aim.x)
			p.z = float(aim.z)
			_still_age = 0.0
			ext.skipped.append({"lap": laps, "route": route, "home": home, "label": label, "why": "return stuck", "age": 3.0})
			return null
		return walk(p, aim)
	if _t(f.get("hp")) and (label == "길 열기" or _t(f.get("active"))) and _skip_fight != home:
		if ext:  # a fight with no foe-hp progress for STALL s is skipped
			if _n(f.hp) != _stall_hp:
				_stall_hp = _n(f.hp)
				_stall_age = 0.0
			_stall_age += dt
			if _stall_age > STALL:
				_skip_fight = home
				_stall_age = 0.0
				ext.skipped.append({"lap": laps, "route": route, "home": home, "label": "길 열기", "why": "stall", "age": STALL})
				if label == "길 열기":
					_done()
				return null
		return _fight(p, j, f)
	age += dt
	if age > (ext.limit(self, label, visiting) if ext else (24.0 if visiting else 9.0)) and label != "출발":
		if not (ext and ext.expire(self, label)):
			_done()
		return null
	if ext and ext.handles(label):
		return ext.step(self, p, j, dt, narrating)
	if HANDLERS.has(label):
		return call(HANDLERS[label], p, j, narrating)
	return _visit(p, j, site, visiting, narrating, companion)


## Moved less than 0.2 m for 3 s (ext safety nets).
var _still_side := true  # stage20a: which way the take-off steps aside next


func _stuck(p: Object, dt: float) -> bool:
	var at_now := Vector2(p.x, p.z)
	if at_now.distance_to(_still) > 0.2:
		_still = at_now
		_still_age = 0.0
	_still_age += dt
	return _still_age > 3.0


## The tour stands still on purpose while it talks or serves tea inside.
func visiting_now(site: Variant, j: Dictionary) -> bool:
	var l := tasks[0] if not tasks.is_empty() else "출발"
	return l == "이야기" or l == "찻길의 기억" or (l == "답례" and ready(j)) or l == "차 한 잔" or (ext != null and ext.handles(l))


func _fight(p: Object, j: Dictionary, f: Dictionary) -> Variant:
	label = "길 열기"
	var range_ := distance(p, f)
	if Journey.calm(j):  # autoplay-story (stage16): the sword melted: dodge each wind-up, hold out a hand between them
		if _n(f.get("wind")) > 0.0:
			if not _t(j.get("rest")) and _n(f.wind) <= 0.058 and range_ < 4.0:
				_act("roll", 0.48)
			return null
		if not _t(f.get("active")) or range_ > 2.4:
			return walk(p, f)
		if not _t(j.get("rest")) and not _t(f.get("swing")):
			_act("cut", 0.68)
		return null
	if _n(f.get("wind")) > 0.0:
		# Let a charge close the gap. Sidestep the first rush and heavy
		# ground strikes, then meet the next attack inside the sword arc.
		var evade: bool = f.get("style") == "slam" or (f.get("style") == "rush" and fmod(_n(f.get("cycle")), 2.0) == 1.0)
		if not _t(j.get("rest")) and not evade and _n(f.wind) <= 0.24 and can_parry.call(p, j, f):
			_act("cut", 0.68)
		elif not _t(j.get("rest")) and _n(f.wind) <= 0.058 and range_ < 4.0:
			_act("roll", 0.48)
		return null
	if not _t(f.get("active")) or range_ > (2.15 if _t(f.get("broken")) else 3.25):
		return walk(p, f)
	if _t(j.get("rest")) or _t(f.get("swing")) or _t(f.get("hit")):
		return null
	if _t(f.get("block")) or _t(f.get("broken")):
		_act("heavy" if _t(f.get("block")) or f.get("type") == "멧돼지" else "cut", 0.93)
	return null


func _rock(p: Object, j: Dictionary, _narrating: bool) -> Variant:
	var env: Variant = j.get("environment")
	var rock: Variant = env[home].get("rock") if env is Array and home < (env as Array).size() and env[home] is Dictionary else null
	if rock == null:
		_done()
		return null
	if distance(p, rock) > 2.04:
		return walk(p, rock)
	pushed = true
	_done()
	_act("earth", 0.35)
	return null


## wildlife.js spot()/hint() and fox-space.js safe/clear/clearing/waypoint (B5).
func _fox(p: Object, j: Dictionary, _narrating: bool) -> Variant:
	var fox: Variant = wildlife.call("spot", j)
	if int(fox.island) != home:
		return null
	var d := distance(p, fox)
	# A companion comes to us. Never chase it through a wall or off a ledge.
	var space: Variant = wildlife.get("space")
	var at := Vector3(_n(p.get("x")), _n(p.get("y")), _n(p.get("z")))  # FoxSpace takes Vector3, not the body
	var fat := Vector3(_n(fox.get("x")), _n(fox.get("y")), _n(fox.get("z")))
	if space != null and (not space.safe(home, at) or (_t(fox.get("tamed")) and age > 1.5 and not space.clear(home, at, fat))):
		if clearing == null:
			clearing = space.clearing(home, at)
		if clearing == null or age > 4.0:
			_done()
			return null
	if clearing != null and distance(p, clearing) > 0.32:
		return walk(p, clearing)
	if d > 2.15 or (space != null and not space.clear(home, at, fat)):
		if _t(fox.get("tamed")):
			return null
		var via: Variant = space.waypoint(home, at, fat) if space != null else fox
		if via == null:
			_done()
			return null
		return walk(p, via)
	if not _t(wildlife.call("hint", p, j)) or Vector2(p.vx, p.vz).length() > 0.55:
		return null
	if not _t(fox.get("tamed")):
		_act("pet", 1.32)
		return null
	var was := label
	_done()
	if was == "배 쓰다듬기":
		_act("belly", 2.9)
	if was == "여우와 놀기":
		played = true
		_act("playFox", 3.05)
	return null


func _trail(p: Object, _j: Dictionary, _narrating: bool) -> Variant:
	var island := Terrain.island(home)
	var mark := {"x": island.x + (-1.0 if laps % 2 else 1.0) * island.w * 0.47, "z": island.z - island.w * 0.45}
	if distance(p, mark) > 1.1 and age < 3.0:
		return walk(p, mark)
	_done()
	wait = 0.8
	return null


func _cleared(_p: Object, _j: Dictionary, _narrating: bool) -> Variant:
	_done()
	return null


func _depart(p: Object, j: Dictionary, narrating: bool) -> Variant:
	if narrating:
		return null
	if ext and ext.holds(self, p, j):  # autoplay-story stage18: the era's story is not done on this island yet
		return null
	# Return the second infusion to the herbalist before leaving the east branch.
	var gift := home == 0 and _flag(j, "questTea", 4) and not _flag(j, "questDone", 4)
	var stage := int(_n(p.get("stage")))
	var dest: int
	if gift:
		dest = 4
	elif stage < 3:
		dest = int(world.paths[home][0]) if home > 3 else (home - 1 if home > stage else home + 1)
	else:
		dest = CIRCUIT[(route + 1) % CIRCUIT.size()]
	var next := 1 if gift else (route + 1) % CIRCUIT.size()
	if ext and not gift and stage >= 3 and Taste.heading(j) >= 0 and Taste.heading(j) != home and (world.paths[home] as Array).has(float(Taste.heading(j))):
		dest = Taste.heading(j)  # systems/taste: the place the clear cup showed, once this landing's errands (and meetings) are done
		next = CIRCUIT.find(dest)
	var rush := ext.rush(j) if ext and not gift and stage >= 3 else -1
	if rush >= 0 and rush != home and TourExt.hop(home, rush) >= 0:  # stage20f: straight to the story's last words (TourExt.RUSH)
		dest = TourExt.hop(home, rush)
		next = CIRCUIT.find(dest)
	var hops: Array = world.paths[home]
	var to: int = dest if hops.has(float(dest)) else int(hops[0])
	p.set("dest", to)
	pending = {"from": home, "to": to, "next": next, "retries": 0}
	label = "비행 · " + str(world.names[to])
	flying = true
	_act("guide", 0.1)
	return null


func _fell(p: Object, _j: Dictionary, _narrating: bool) -> Variant:
	# ponytail: no pine table yet (world.js trees, B3) → skip the errand; pass trees to Tour.new.
	var tree: Variant = trees[home * 2 + 1] if home * 2 + 1 < trees.size() else {"felled": true}
	if _t(tree.felled):
		_done()
		return null
	if ext and _row_t > 20.0:  # coordinator: no felling in 20 s → move on with a record
		ext.skipped.append({"lap": laps, "route": route, "home": home, "label": label, "why": "no progress", "age": _row_t})
		_done()
		return null
	if distance(p, tree) > 1.9:
		var island := Terrain.island(home)
		if p.z > 1.0 and p.x < island.x + 5.6:
			return walk(p, {"x": tree.x, "z": island.z + 0.3})
		return walk(p, tree)
	_act("cut", 0.68)
	return null


func _visit(p: Object, j: Dictionary, site: Variant, visiting: bool, narrating: bool, companion: Object) -> Variant:
	var a: Dictionary = world.places[home]
	var kind := str(KINDS.get(label, "?"))
	var regrow: Array = j.get("regrow", [])
	if (kind == "guest" and not _t(j.get("finished"))) \
			or (label == "차 한 잔" and (not _leaves(j) or not _t(j.get("water")) or (home == 3 and _n(j.get("build")) < 3))) \
			or (kind == "pick" and _t(regrow[home])) \
			or (kind == "pick" and home == 1 and _t(j.get("leaves")) and _t(j.get("water"))) \
			or (label == "답례" and not ready(j)):
		_done()
		return null
	var target: Variant
	match kind:
		"witness": target = a.witness
		"pick": target = a.spring
		"villager": target = a.resident
		"guest": target = guest_spot(j)
		_: target = a.fire
	if near(p, j) != kind:
		if ext and visiting and site.room and not inside(site, p) and _stuck(p, dt_last):  # coordinator: 이야기 stuck at the door → step inside
			var door: Variant = at(site, 0.0, 0.45)
			p.x = float(door.x)
			p.z = float(door.z)
			_still_age = 0.0
			ext.skipped.append({"lap": laps, "route": route, "home": home, "label": label, "why": "door stuck", "age": 3.0})
			return null
		return walk(p, visit_aim(site, p, true) if visiting else target)
	if visiting and site.room and companion != null and int(companion.ground) == home and age < 12.0 and not inside(site, companion):
		return walk(p, at(site, 0.0, 0.16))
	if narrating and kind != "pick":
		age = 0.0
		return null
	_done()
	_act("use", 0.55 if kind == "pick" or kind == "fire" else 0.25)
	return null


func itinerary() -> Dictionary:
	return {"pending": pending, "flights": flights}


## main.js gameState tour fields; design §6 adds the extension's.
func state() -> Dictionary:
	var s := {"tour": running, "task": label, "itinerary": itinerary()}
	if ext:
		s.merge(ext.state())
	return s


## Leaves for the chosen cup: the caddy's own tea counts too (design #9).
func _leaves(j: Dictionary) -> bool:
	return _t(j.get("leaves")) or (ext != null and tea != "" and ext.caddy(j, tea))


# ---- small ports the tour reads (owners: homes.js B3, journey.js B9, flight.js B6) ----
static func distance(a: Variant, b: Variant) -> float:
	var dx := float(a.x) - float(b.x)
	var dz := float(a.z) - float(b.z)
	return sqrt(dx * dx + dz * dz)  # float64; Vector2 is single precision


## homes.js site.local(p) → {u, v}
static func local(site: Variant, p: Variant) -> Dictionary:
	var c := cos(float(site.angle))
	var s := sin(float(site.angle))
	var dx := float(p.x) - float(site.x)
	var dz := float(p.z) - float(site.z)
	return {"u": dx * c - dz * s, "v": dx * s + dz * c}


## homes.js site.at(u, v)
static func at(site: Variant, u: float, v: float) -> Dictionary:
	var c := cos(float(site.angle))
	var s := sin(float(site.angle))
	return {"x": float(site.x) + c * u + s * v, "z": float(site.z) + c * v - s * u}


## homes.js inside()
static func inside(site: Variant, p: Object) -> bool:
	if site == null or not site.room or int(p.ground) != int(site.i):
		return false
	var l := local(site, p)
	return absf(l.u) < 2.4 and absf(l.v) < 2.1 and absf(p.y - float(site.y)) < 0.4


## homes.js porch()
static func porch(site: Variant, p: Object) -> bool:
	if site == null or not site.room or int(p.ground) != int(site.i) or absf(p.x - float(site.x)) > 5.0 or absf(p.z - float(site.z)) > 5.0:
		return false
	var l := local(site, p)
	return (absf(l.u) < 2.4 and absf(l.v) < 2.1) or (absf(l.u) < 1.1 and l.v >= 2.1 and l.v < 4.0)


## homes.js walkHeight()
static func walk_height(site: Variant, p: Object, floor_y: float) -> float:
	if not porch(site, p):
		return floor_y
	var v: float = local(site, p).v
	return floor_y + (float(site.y) - floor_y) * minf(1.0, (4.0 - v) / 1.8)


## homes.js visitAim(): approach from the road, square up to the opening, and
## retrace the trail before resuming other errands.
static func visit_aim(site: Variant, p: Object, enter: bool) -> Variant:
	var l := local(site, p)
	var u: float = l.u
	var v: float = l.v
	if site.room and (inside(site, p) or (absf(u) < 0.76 and v > 1.6 and v < 4.4)):
		# The merchants' tea table and its owner share the back aisle. Go
		# around the free end before turning towards the door.
		if site.table != null and v < -1.2 and u < 0.98:
			return at(site, 1.16, -1.72)
		if site.table != null and v < -0.12 and u > 0.75:
			return at(site, 1.13, 0.45)
		if enter:
			return at(site, 0.0, 0.45)
		if v < 2.1 and absf(u) > 0.55:
			return at(site, 0.0, 1.15)
		if v < 3.78:
			return site.gate
	var road: Array = site.road
	var k := 0
	for n in range(1, road.size()):
		if distance(p, road[n]) < distance(p, road[k]):
			k = n
	if not enter:
		return road[maxi(0, k - 6)]
	if distance(p, site.gate) < 0.44 or (not site.room and distance(p, site.spot) < 2.35):
		return at(site, 0.0, 0.45 if site.room else 2.7)
	return road[mini(k + 6, road.size() - 1)]


## journey.js near()
static func near(p: Object, j: Dictionary) -> String:
	var g := int(p.ground)
	if g < 0:
		return ""
	var a: Dictionary = world.places[g]
	if g == 3 and _t(j.get("finished")) and distance(p, guest_spot(j)) < 1.72:
		return "guest"
	var site: Variant = world.homes.get(g)
	var room: bool = site != null and site.room
	if room and inside(site, p):
		return str(site.role) if distance(p, site.spot) < 1.85 else ""
	if a.witness != null and not (room and site.role == "witness") and distance(p, a.witness) < 1.85:
		return "witness"
	if a.resident != null and not (room and site.role == "villager") and distance(p, a.resident) < 1.88 \
			and (site == null or site.kind != "oribe" or local(site, p).v >= 1.5):
		return "villager"
	if distance(p, a.spring) < 2.35:
		return "growing" if _n((j.get("regrow", []) as Array)[g]) > 0.0 else "pick"
	if distance(p, a.fire) < 2.6:
		return "fire"
	return ""


## journey.js guestSpot()
static func guest_spot(j: Dictionary) -> Dictionary:
	var a: Dictionary = world.places[3].fire
	var open: bool = j.get("style") == "open"
	return {"x": float(a.x) - 1.08, "y": float(a.y) + (1.50 if open else 1.35), "z": float(a.z) - (1.76 if open else 2.18)}


## flight.js waterTarget()
static func water_target(p: Object) -> Dictionary:
	var index := 0
	var nearest := INF
	for i in Terrain.ISLANDS.size():
		var d := Terrain.gap(i, p.x, p.z) - 0.55
		if d < nearest:
			index = i
			nearest = d
	var a := Terrain.island(index)
	var dd := distance(p, a)
	return {"index": index, "dx": (a.x - p.x) / dd if dd else 1.0, "dz": (a.z - p.z) / dd if dd else 0.0, "distance": maxf(0.0, nearest)}


# ---- JS truthiness on save JSON -----------------------------------------------------
static func _t(v: Variant) -> bool:
	if v == null:
		return false
	if v is bool:
		return v
	if v is float or v is int:
		return v != 0
	if v is String:
		return v != ""
	return true


static func _n(v: Variant) -> float:
	return float(v) if v is float or v is int else 0.0


## j[key]?.[k] — saves keep object keys as strings ("0", "firstGreen").
static func _flag(j: Dictionary, key: String, k: Variant) -> bool:
	var d: Variant = j.get(key)
	return d is Dictionary and _t((d as Dictionary).get(str(k), (d as Dictionary).get(k)))


## j.foes[i] (an empty foe when off an island, like JS undefined).
static func _foe(j: Dictionary, i: int) -> Dictionary:
	var foes: Array = j.get("foes", [])
	return foes[i] if i >= 0 and i < foes.size() else {}
