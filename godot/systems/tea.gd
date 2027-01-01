# journey.js teas/choose()/serve(), quests.js questBrew(), main.js tea glue (interact fire, brew(), serve/leave/autoTea, keys, whisk drag, tea camera), tea-ui.js renderTeaUI() state, teaware.js createTeaware() motion, camp.js hearth.
class_name Tea
extends RefCounted
## Tea rules and the camp tea service. Data tables are the extension point:
## add a tea to TEAS/INFUSION/CUPS (and ORDER for its menu slot), or a ware
## to WARES, and the rules, menu and motion pick it up.
## `j` is the journey dictionary from the save (same keys as the web game).

# journey.js:422 [name, water ℃, steep seconds (0 = whisked), scent, effect]
const TEAS := {
	"green": ["녹차", 75, 2, "젖은 풀잎", "바람 감지"],
	"white": ["백차", 85, 4, "마른 꽃과 꿀", "기력 회복"],
	"yellow": ["황차", 80, 3, "부드러운 밤 향", "충격 보호"],
	"oolong": ["청차 · 우롱", 95, 3, "난초와 볶은 곡물", "받아치기 연장"],
	"red": ["홍차", 90, 3, "잘 익은 자두", "검력 강화"],
	"dark": ["흑차", 100, 4, "비 온 뒤 숲", "회피 연장"],
	"matcha": ["말차 · 녹차", 78, 0, "고운 새싹과 크림", "기력과 보호"],
}
const ORDER: Array[String] = ["green", "white", "yellow", "oolong", "red", "dark", "matcha"]  # keys 1..7, shell.html #choices
const SHORT := {"green": "녹차", "white": "백차", "yellow": "황차", "oolong": "청차", "red": "홍차", "dark": "흑차", "matcha": "말차"}  # shell.html button labels
# teaware.js:6 liquor colour in the 3D ware
const INFUSION := {"green": 0xb6b94b, "white": 0xe8c87c, "yellow": 0xdba33f, "oolong": 0xb96823, "red": 0x9c3b17, "dark": 0x502215, "matcha": 0x799a29}
# tea-ui.js:21 menu cup art: [shade, rim light, effect icon path]
const CUPS := {
	"green": ["#879d36", "#e1e983", "M2 9h13a3 3 0 1 0-3-3M2 13h17a3 3 0 1 1-3 3M5 17h5a2 2 0 1 1-2 2"],
	"white": ["#dcc18a", "#fff7d8", "M12 21 4 13C-2 6 7 1 12 7c5-6 14-1 8 6ZM12 10v6m-3-3h6"],
	"yellow": ["#dc9221", "#ffdf74", "M12 2 3 6q0 12 9 16 9-4 9-16ZM8 12l3 3 5-6"],
	"oolong": ["#af5516", "#ffc268", "m4 4 16 16M4 20 20 4M3 9V3h6m6 0h6v6M3 15l6 6m6 0 6-6"],
	"red": ["#902813", "#ef7134", "M7 14 17 4l5-2-2 6L10 17ZM4 12l8 8m-5-3-5 5M5 2v6M2 5h6"],
	"dark": ["#391a15", "#954732", "M2 7h8M1 12h6m-5 5h8m2-13 8 8-8 8m-4-4 4-4-4-4"],
	"matcha": ["#397334", "#a7c556", "M12 2 3 6q0 12 9 16 9-4 9-16ZM12 16l-4-4c-3-4 2-6 4-3 2-3 7-1 4 3Z"],
}
# Which vessel each tea is made in (teaware.js china = gaiwan set, japan = chawan set).
const WARES := {"green": "gaiwan", "white": "gaiwan", "yellow": "gaiwan", "oolong": "gaiwan", "red": "gaiwan", "dark": "gaiwan", "matcha": "chawan"}
# tea-ui.js:4 serve button per phase: [label, icon path]
const ACTIONS := {
	"heat": ["물 붓기", "M3 10h13c0 6-2 8-6 8s-7-2-7-8Zm2 0C5 3 14 3 14 10m2 3 4-5 2 1m-14-6v2m-3 15h10"],
	"steep": ["개완 기울이기", "M3 9 16 5M5 10c3 9 12 6 12-4M7 6l3-1m8 4q4 3 2 7m-6 2h8q-1 4-4 4t-4-4Z"],
	"whisk": ["격불하기", "M5 4 2 7l3 3M2 7h7m9-3 3 3-3 3m3-3h-7M11 3l-1 9-3 7q5 3 10 0l-3-7-1-9Zm-1 9h4m-2 0v8"],
	"pour": ["잔 들기", "M3 12h18q-1 8-9 8t-9-8Zm5 10h8M12 2v7M8 6l4-4 4 4"],
	"sip": ["차 마시기", "M3 11h18q-1 8-9 8t-9-8Zm5 10h8M8 8c-3-3 2-3 0-6m5 6c-3-3 2-3 0-6m5 6c-3-3 2-3 0-6"],
}
const CUES := {"heat": "pour", "steep": "pour", "whisk": "whisk", "pour": "ceramic", "sip": "drink"}  # main.js serve click sound

# ---- rules (journey.js) -------------------------------------------------

## journey.js choose(): '' or a shortage warning.
static func choose(j: Dictionary, tea: String) -> String:
	if j.get("phase", "") != "choose" or not TEAS.has(tea):
		return ""
	var leaves := int(j.get("leaves", 0))
	var water := int(j.get("water", 0))
	# G2 (tea-garden.md §5.5): a can of my own tea of this kind stands in for gathered leaves.
	var mine := TeaMaking.pantry_id(j, tea)
	if mine != "":
		leaves = maxi(leaves, 1)
	if leaves == 0 or water == 0:
		var lack: Array[String] = []
		if leaves == 0:
			lack.append("찻잎")
		if water == 0:
			lack.append("샘물")
		return "부족한 재료 · " + " · ".join(lack) + "\n돌샘 옆에서 채집하세요."
	if j.has("brewWith") and j.brewWith is Dictionary:
		j.brewWith.tea = mine
		j.brewWith.ware = PotteryMaking.ware_for(j, tea)  # G2: the newest bowl I made for this tea, if any
	j.tea = tea
	j.phase = "heat"
	j.clock = 0.0
	j.strokes = 0
	j.heat = 48.0
	j.steep = 0.0
	if CharcoalKiln.spend(j):
		j.coal = true  # issue 4: this cup heats on a piece of charcoal
	else:
		j.erase("coal")
	return ""


static func _quest_done(j: Dictionary, i: int) -> bool:
	var q: Variant = j.get("questDone")
	return q is Dictionary and bool((q as Dictionary).get(str(i), (q as Dictionary).get(i, false)))


## Steep target (seconds), shortened by the tea master's lesson (quest 2).
static func steep_target(j: Dictionary) -> float:
	return float(TEAS[j.tea][2]) * (0.85 if _quest_done(j, 2) else 1.0)


## journey.js serve(): advances one step; returns the flavour line when drunk.
static func serve(j: Dictionary, ground: int) -> String:
	var matcha: bool = j.tea == "matcha"
	var row: Array = TEAS[j.tea]
	var phase: String = j.get("phase", "")
	if phase == "heat":
		j.phase = "whisk" if matcha else "steep"
		j.clock = 0.0
		return ""
	if phase == "whisk":
		j.strokes = int(j.strokes) + 1
		if int(j.strokes) >= 7:
			j.phase = "sip"
			j.clock = 0.0
		return ""
	if phase == "steep":
		j.steep = j.clock
		j.phase = "pour"
		j.clock = 0.0
		return ""
	if phase == "pour":
		j.phase = "sip"
		j.clock = 0.0
		return ""
	if phase != "sip":
		return ""
	var temp := float(row[1])
	var seconds := float(row[2])
	var mine := ""
	if j.get("brewWith") is Dictionary:
		mine = str(j.brewWith.get("tea", ""))
	var leaf := ""  # issue 5: the season's leaf in my can (TeaSeason): a phrase after the flavour, longer when it suits the tea
	for t: Variant in j.get("pantry", []):
		if mine != "" and t is Dictionary and str(t.get("id", "")) == mine:
			leaf = str(t.get("season", ""))
	if mine != "" and GardenState.use_one(j, mine):
		j.brewWith.tea = ""  # G2: one brew from my can instead of a gathered leaf
	else:
		j.leaves = int(j.leaves) - 1
		leaf = ""
	var wt := WaterDraw.taste(WaterDraw.take(j))  # issue 2: the jar's best water (spring water = the original numbers)
	j.water = int(j.water) - 1
	j.drink = 1.6
	if j.get("ware") is Dictionary:
		j.ware.ash = int(j.ware.get("ash", 0)) + 1  # G2 (tea_data byproducts.ash): a handful of hearth ash per brew
	j.cups = int(j.get("cups", 0)) + 1
	quest_brew(j, ground)
	var heat := float(j.heat)
	var steep := float(j.steep)
	var good := absf(heat - temp) <= float(wt[0]) and (matcha or absf(steep - steep_target(j)) <= float(wt[1]))
	var duration := (120.0 if good else 45.0) * (1.1 if _quest_done(j, 1) else 1.0) * float(wt[2]) * (1.1 if TeaSeason.suits(leaf, str(j.tea)) else 1.0)
	if j.tea == "green":
		j.clear = duration
	if j.tea == "oolong":
		j.roast = duration
	if j.tea == "yellow" or matcha:
		j.armor = int(j.get("armor", 0)) + (2 if good else 1)
	if j.tea == "red":
		j.strong = duration
	if j.tea == "dark":
		j.bright = duration
	if j.tea == "white" or matcha:
		j.hp = minf(6.0, float(j.get("hp", 6)) + (4.0 if good else 2.0))
	if float(wt[3]) > 0.0:
		j.hp = minf(6.0, float(j.get("hp", 6)) + float(wt[3]))  # issue 2: snowmelt restores a little with any tea
	var tail := "의 긴 여운" if good else ("에 섞인 떫은맛" if heat > temp + float(wt[0]) or steep > seconds + float(wt[1]) else "이 옅게 남는다")
	j.flavor = str(row[0]) + " · " + str(row[3]) + tail + (" · " + TeaSeason.note(leaf) if TeaSeason.note(leaf) != "" else "")
	j.finished = bool(j.get("finished", false)) or (ground == 3 and int(j.get("build", 0)) == 3)
	j.phase = ""
	return str(j.flavor) + " · " + str(row[4])


## quests.js questBrew(): tea quests progress on the cup that is drunk.
static func quest_brew(j: Dictionary, ground: int) -> void:
	var started: Variant = j.get("questStarted")
	if ground < 0 or not started is Dictionary or (started as Dictionary).is_empty():
		return
	var s: Dictionary = started
	if not j.get("questTea") is Dictionary:
		j.questTea = {}
	var progress: Dictionary = j.questTea
	var has := func(i: int) -> bool: return bool(s.get(str(i), s.get(i, false)))
	if has.call(1) and j.tea == "matcha" and int(j.strokes) >= 7:
		progress["1"] = true
	if has.call(2) and bool(j.get("spring", false)) and ground == 2 and j.tea == "oolong":
		progress["2"] = true
	if has.call(4) and j.tea == "green":
		if ground == 4:
			progress["firstGreen"] = true
		elif progress.get("firstGreen", false):
			progress["4"] = true


## journey.js tick() countdowns the tea effects set. ponytail: the journey port owns
## its whole tick later; until then the scene calls tick_timers before tick_phase.
const TIMERS: Array[String] = ["drink", "harvest", "clear", "roast", "bright", "strong"]


static func tick_timers(j: Dictionary, dt: float) -> void:
	for key: String in TIMERS:
		j[key] = maxf(0.0, float(j.get(key, 0)) - dt)


## journey.js tick() while a tea is being made: the clock runs, water heats.
static func tick_phase(j: Dictionary, dt: float) -> void:
	if j.get("phase", "") == "":
		return
	j.clock = float(j.clock) + dt
	if j.phase == "heat":
		j.heat = minf(100.0, 48.0 + float(j.clock) * (15.0 if j.get("coal", false) else 10.0))  # issue 4: charcoal heats faster


# ---- service (main.js) ---------------------------------------------------

signal cue(name: String)           # sound.cue (B8)
signal announced(text: String)     # announce() toast
signal save_requested
signal ended(style: String)        # the hall's first shared tea (mode 'end')

var j: Dictionary
## main.js `autoTea`: one flag for the whole session. It is never reset when
## the panel opens or closes; only A / the 감상·직접 button and starting the
## tour (which forces it back on) change it.
var auto_tea := true
var lesson := false
var warning := ""
var finish_sip := false
var finish_pour := false
var stroke_x := 0.0


func _init(journey: Dictionary = {}) -> void:
	j = journey


## main.js interact() for 'fire'.
func open_fire(ground: int, won: bool) -> void:
	lesson = false
	warning = ""
	j.phase = "build" if ground == 3 and int(j.get("build", 0)) < 3 and won else "choose"
	j.clock = 0.0
	cue.emit("ceramic")


## main.js $('lesson').onclick (after the talk closes): the matcha lesson.
func start_lesson() -> String:
	if int(j.get("water", 0)) == 0 or int(j.get("leaves", 0)) == 0:
		return "찻잎과 샘물을 가져오세요"
	lesson = true
	j.phase = "choose"
	warning = choose(j, "matcha")
	return ""


func pick(tea: String) -> void:
	warning = choose(j, tea)
	cue.emit("lid")


func toggle_auto() -> void:
	auto_tea = not auto_tea


func leave() -> void:
	finish_sip = false
	finish_pour = false
	lesson = false
	j.phase = ""


## main.js $('serve').onclick
func serve_click(ground: int) -> String:
	var phase: String = j.get("phase", "")
	if phase == "pour" and float(j.clock) < 1.85:
		finish_pour = true
		return ""
	finish_pour = false
	if phase == "whisk" and float(j.clock) < (1.88 if lesson else 0.94):
		return ""
	if phase == "sip" and j.tea == "matcha" and float(j.clock) < 2.6:
		finish_sip = true
		return ""
	var before := bool(j.get("finished", false))
	if CUES.has(phase):
		cue.emit(CUES[phase])
	var msg := serve(j, ground)
	if msg != "" and lesson:
		j.learnedTea = true
		lesson = false
	if msg != "":
		if ground == 3 and j.get("truce", "") == "waiting":
			j.truce = "peace"
		if ground == 3 and j.has("promise"):
			j.sharedTea = true
		announced.emit(msg)
		save_requested.emit()
	if not before and bool(j.get("finished", false)):
		cue.emit("end")
		ended.emit(str(j.get("style", "")))
	return msg


## main.js brew(), once per frame after the journey tick.
func brew(ground: int) -> void:
	var phase: String = j.get("phase", "")
	if finish_pour and phase == "pour" and float(j.clock) >= 1.85:
		serve_click(ground)
		return
	if finish_sip and phase == "sip" and float(j.clock) >= 2.6:
		finish_sip = false
		serve_click(ground)
		return
	if not auto_tea or not TEAS.has(j.get("tea", "")):
		return
	var degrees := float(TEAS[j.tea][1])
	var c := float(j.get("clock", 0.0))
	var due := false
	match phase:
		"heat": due = float(j.heat) >= degrees
		"steep": due = c >= steep_target(j)
		"whisk": due = c >= (1.88 if lesson else 1.0) + int(j.strokes) * 0.48
		"pour": due = c > 2.0
		"sip": due = c > 2.6
	if due:
		serve_click(ground)


## main.js keydown while j.phase (no repeats). Returns true when consumed.
func key(code: Key, ground: int) -> bool:
	var phase: String = j.get("phase", "")
	if phase == "":
		return false
	if code == KEY_ESCAPE:
		leave()
	elif phase == "choose":
		if code == KEY_A:
			toggle_auto()
		var n := int(code) - int(KEY_1)
		if n >= 0 and n < ORDER.size():
			pick(ORDER[n])
	elif phase == "build":
		pass  # ponytail: hall repair (openHall/quietHall) belongs to the hall port; E/1/2 land there.
	elif not auto_tea and (code == KEY_E or code == KEY_SPACE):
		serve_click(ground)
	return true


## main.js canvas pointerdown / pointermove: a 24 px sideways drag is one whisk stroke.
func pointer_down(x: float) -> void:
	stroke_x = x


func pointer_move(x: float, ground: int) -> void:
	if j.get("phase", "") != "" and not auto_tea and j.phase == "whisk" and absf(x - stroke_x) > 24.0:
		stroke_x = x
		serve_click(ground)


# ---- panel state (tea-ui.js renderTeaUI) --------------------------------

## gauge(): [start %, width %, bar %, state] for the golden zone.
static func gauge(value: float, lo: float, hi: float, goal: float, tolerance: float) -> Array:
	var pct := func(n: float) -> float: return clampf((n - lo) / (hi - lo) * 100.0, 0.0, 100.0)
	var start: float = pct.call(goal - tolerance)
	var state := "early" if value < goal - tolerance else ("late" if value > goal + tolerance else "ready")
	return [start, float(pct.call(goal + tolerance)) - start, pct.call(value), state]


## Everything the panel shows, as data (no drawing).
func view() -> Dictionary:
	var phase: String = j.get("phase", "")
	var tea: String = j.get("tea", "green")
	var v := {"phase": phase, "tea": tea, "auto": auto_tea, "menu": phase == "choose", "timing": "none",
		"name": "", "value": "", "recipe": "", "warning": false, "meter": false, "target": false,
		"start": 0.0, "width": 0.0, "bar": 0.0, "leaves": int(j.get("leaves", 0)), "water": int(j.get("water", 0)),
		"action": "", "label": "", "icon": ""}
	if phase == "" or phase == "build":
		return v
	var row: Array = TEAS[tea]
	if phase == "choose":
		v.name = "차 고르기"
		v.recipe = warning
		v.warning = warning != ""
		return v
	v.action = phase
	v.label = ACTIONS[phase][0]
	v.icon = ACTIONS[phase][1]
	v.name = str(row[0]).split(" · ")[0]
	v.meter = phase != "pour" and phase != "sip"
	var hint := ""
	if phase == "heat" or phase == "steep":
		var heat := phase == "heat"
		var n := float(j.heat) if heat else float(j.clock)
		var target := float(row[1]) if heat else steep_target(j)
		var g := gauge(n, 48, 100, target, 6) if heat else gauge(n, 0, maxf(6.0, target + 3.0), target, 1.5)
		v.start = g[0]
		v.width = g[1]
		v.bar = g[2]
		v.target = true
		v.timing = g[3]
		v.value = (str(int(floorf(n + 0.5))) + " ℃") if heat else ("%.1f" % n + " 초")
		if v.timing == "ready":
			hint = "지금 붓기" if heat else "지금 따르기"
		elif v.timing == "late":
			hint = "너무 뜨거움" if heat else "떫어짐"
	elif phase == "whisk":
		var g := gauge(float(j.strokes), 0, 7, 7, 0)
		v.bar = g[2]
		v.value = str(int(j.strokes)) + "　/　7"
		hint = "좌우로 격불"
	elif phase == "sip":
		hint = str(row[4])
	else:
		hint = "기다리기"
	v.recipe = warning if warning != "" else hint
	return v


# ---- camera (main.js orbit for j.phase) ----------------------------------

static func _smooth(x: float, a: float, b: float) -> float:
	if x <= a:
		return 0.0
	if x >= b:
		return 1.0
	var u := (x - a) / (b - a)
	return u * u * (3.0 - 2.0 * u)


## [eye, target] for the tea close-up at `fire`; phone = camera aspect < 0.85.
static func camera(fire: Vector3, j: Dictionary, aspect: float, lesson_on: bool) -> Array[Vector3]:
	var phone := aspect < 0.85
	var menu: bool = j.phase == "choose"
	var c := float(j.get("clock", 0.0))
	var matcha: bool = j.get("tea", "") == "matcha"
	var raise := _smooth(c, 0, 1.4) * (1.0 - _smooth(c, 2, 2.6)) if j.phase == "sip" else 0.0
	var size := ((2.68 if menu else 2.52 - 0.62 * raise) if phone else 1.54 - 0.27 * raise)
	var eye := Vector3(
		fire.x + 0.62 + size * (0.37 + raise * (0.65 if matcha else 0.2)),
		fire.y + 0.61 + size * (0.33 - 0.14 * raise),
		fire.z - 0.22 + size * (1.0 - (0.42 if matcha else 0.0) * raise))
	var target := Vector3(fire.x + 0.6 + (0.29 if menu and not phone else 0.0),
		fire.y + ((0.16 if menu else 0.38) if phone else 0.65) + raise * 0.14, fire.z - 0.21)
	if lesson_on and j.phase == "heat":
		var w := 1.0 - _smooth(c, 1.1, 2.75)
		eye = eye.lerp(Vector3(fire.x + 1.65, fire.y + 1.34, fire.z + (4.25 if phone else 2.04)), w)
		target = Vector3(fire.x + 0.6, fire.y + (0.38 if phone else 0.65), fire.z - 0.21).lerp(Vector3(fire.x - 0.31, fire.y + 0.89, fire.z - 0.89), w)
	return [eye, target]


# ---- camp hearth (camp.js createCamps update) ----------------------------

## Flame n's height scale (x/z stay 1.5); active = this camp is serving.
static func flame_scale_y(t: float, n: int, active: bool) -> float:
	return (1.1 if n % 2 else 1.45) * ((1.25 if active else 0.85) + 0.18 * sin(t * 9.0 + n * 1.7))


## Kettle steam puff n of 8: [position (camp space), opacity, scale.x].
static func mist(t: float, n: int) -> Array:
	var u := fposmod(n / 8.0 + t * 0.63, 1.0)
	return [Vector3(-0.41 + 0.12 * sin(t * 2.0 + n) + u * 0.13, 1.0 + u * 0.76, 0.11 * cos(n)), (1.0 - u) * 0.32, 0.045 + u * 0.05]


## Paper shades' emissive (linear rgb) and the kettle's ironNight, from world.js daylight.
static func night_glow(night: float, warmth: float) -> Color:
	var glow := minf(1.0, night + 0.35 * warmth)
	return Color(1.0, 0.62, 0.3) * (0.85 * glow)


## Spring herb: leaves show when regrown, swaying.
static func herb_sway(t: float) -> float:
	return 0.05 * sin(t * 2.0)


## villagers.js update(): the tea master (and every resident) steps out of the frame while tea is made.
static func resident_visible(distance: float, j: Dictionary) -> bool:
	return distance < 57.0 and j.get("phase", "") == ""


# ---- teaware motion (teaware.js) -----------------------------------------

## One camp's tea set. update() returns every moving part's local transform in
## the teaware.js tree (china/japan/root groups), so a baked rig can follow it.
class Ware:
	const TAU := PI * 2.0
	const ROWS := 18
	const SIDES := 12
	const GLINT := 0xffdfa2
	var previous := 0
	var last_stroke := -2.0
	var dipper_pos := Vector3.ZERO
	var dipper_rot := Vector3.ZERO
	var specks: Array = []   # [angle, r, size]
	var stream := PackedVector3Array()
	var disc := PackedVector3Array()
	var beads: Array[Transform3D] = []
	var bead_count := 0

	func _init() -> void:
		stream.resize((ROWS + 1) * SIDES)
		disc.resize(74)
		for i in 240:
			specks.append([i * 2.39996, sqrt(float((i * 157) % 241) / 241.0), 0.0026 + 0.0057 * pow(sin(i * 3.746), 4)])

	## teaware.js node order under each tea set root (bake.cjs pre-order traversal).
	const NODES := {"china": 1, "base": 2, "bowl_gaiwan": 5, "lid": 7, "tea": 9, "leaves": 10, "cup": 12, "serving": 14,
		"ripple0": 15, "ripple1": 16, "stream": 17, "japan": 18, "bowl_chawan": 19, "ceramic": 20, "powder": 21, "liquid": 23,
		"bubbles": 24, "whisk": 25, "scoop": 27, "dose": 29, "dust": 30, "dipper": 34, "water": 36}

	## Root index of the camp tea set in a bake's rig list (rig root at fire + (.15, .247, -.06)), or -1.
	static func find_root(rig_nodes: Array[Node3D], rigs: Array, fire: Vector3) -> int:
		for r: Dictionary in rigs:
			if rig_nodes[int(r.root)].global_position.distance_to(fire + Vector3(0.15, 0.247, -0.06)) < 1e-3:
				return int(r.root)
		return -1

	## Moves the baked tea set's nodes to update()'s parts (transform and visibility).
	## ponytail: stream/liquid/bubble vertices and tint colours are not pushed to the meshes yet.
	static func pose(nodes: Array[Node3D], root: int, w: Dictionary) -> void:
		var matcha: bool = (w.japan as Dictionary).visible
		for key: String in w:
			var part: Variant = w[key]
			if not part is Dictionary:
				continue
			var name := key
			if key == "bowl":
				name = "bowl_chawan" if matcha else "bowl_gaiwan"
			if not NODES.has(name):
				continue
			var n: Node3D = nodes[root + int(NODES[name])]
			var d: Dictionary = part
			if d.has("visible"):
				n.visible = d.visible
			var b := n.transform.basis.orthonormalized()
			if d.has("quaternion"):
				b = Basis(d.quaternion as Quaternion)
			elif d.has("rotation"):
				b = basis(d.rotation)
			var sc: Vector3 = d.get("scale", n.transform.basis.get_scale())
			n.transform = Transform3D(b * Basis.from_scale(sc), d.get("position", n.position))

	static func _e(x: float) -> float:
		return Tea._smooth(x, 0, 1)

	static func basis(e: Vector3) -> Basis:
		return Basis.from_euler(e, EULER_ORDER_XYZ)  # three Euler 'XYZ'

	static func fill_level(clock: float, lesson: bool) -> float:
		return _e((clock - 0.65) / 0.46) if lesson else _e((clock - 0.18) / 0.6)

	## createTeaware()(t, j, active) with parent.userData.teaching = teaching.
	func update(t: float, j: Dictionary, active: bool, teaching: bool) -> Dictionary:
		var phase: String = j.get("phase", "")
		var clock := float(j.get("clock", 0.0))
		var tea: String = j.get("tea", "green")
		var matcha: bool = active and Tea.WARES.get(tea, "gaiwan") == "chawan"
		var out := {"china": {"visible": not matcha}, "japan": {"visible": matcha}}
		var lesson: bool = matcha and teaching
		var time := clock if lesson and phase == "whisk" else 0.0
		out.ladleGrip = _e(time / 0.27) * (1.0 - _e((time - 1.59) / 0.29))
		var tip := _e((time - 0.51) / 0.21) * (1.0 - _e((time - 1.05) / 0.22))
		var filling := active and (phase == "whisk" or phase == "steep") and clock < 0.94
		var dipper := {"visible": lesson or filling}
		var water := {"visible": (time > 0.65 and time < 1.11) if lesson else (filling and clock > 0.18 and clock < 0.78)}
		if lesson or filling:
			var x := 0.583 if matcha else 0.482
			var z := 0.06 if matcha else -0.032
			if lesson:
				var raised := _e((time - 0.3) / 0.32) * (1.0 - _e((time - 1.17) / 0.39))
				var over := _e((time - 0.39) / 0.27) * (1.0 - _e((time - 1.13) / 0.28))
				dipper_pos = Vector3(0.90 - 0.18 * over, -0.0026 + 0.458 * raised, 0.48 * (1.0 - over))
				dipper_rot = Vector3(0, PI / 2.0 - 1.07 * over, 0.77 * tip)
			else:
				var lift := _e(clock / 0.23) * (1.0 - _e((clock - 0.74) / 0.2))
				dipper_pos = Vector3(x + 0.12 - 0.51 * (1.0 - lift), 0.68 + 0.04 * lift, z - 0.07)
				if matcha:
					dipper_pos.y = 0.447 + 0.034 * lift
					dipper_pos.x += 0.06
				dipper_rot.z = (0.83 if matcha else 1.1) * lift
				dipper_rot.y = 0.76
			var lip := basis(dipper_rot) * Vector3(-0.08, 0.112, 0) + dipper_pos
			var basin := Vector3(x, 0.72 * (0.123 + 0.103 * fill_level(clock, lesson)) if matcha else 0.18, z)
			var flow := lip - basin
			water.position = lip.lerp(basin, 0.5)
			water.scale = Vector3(1, flow.length(), 1)
			water.quaternion = Quaternion(Vector3.UP, flow.normalized())
		dipper.position = dipper_pos
		dipper.rotation = dipper_rot
		out.dipper = dipper
		out.water = water
		if matcha:
			_chawan(t, j, lesson, out)
		else:
			_gaiwan(t, j if active else {"phase": "", "clock": 0.0, "tea": "green", "drink": 0.0}, out)
		return out

	func _gaiwan(t: float, j: Dictionary, out: Dictionary) -> void:
		var phase: String = j.get("phase", "")
		var clock := float(j.get("clock", 0.0))
		var steep := phase == "steep"
		var pour := phase == "pour"
		var sip := phase == "sip"
		var raise := _e((clock - 0.08) / 0.38) * (1.0 - _e((clock - 1.48) / 0.42)) if pour else 0.0
		var tip := _e((clock - 0.21) / 0.36) * (1.0 - _e((clock - 1.38) / 0.33)) if pour else 0.0
		var fill := _e((clock - 0.555) / 0.96) if pour else (1.0 if sip or float(j.get("drink", 0.0)) > 0.0 else 0.0)
		var bowl_pos := Vector3(0.004 * raise, 0.029 + 0.487 * raise, 0.247 * raise)
		var bowl_rot := Vector3(0, 0, -(0.91 + 0.26 * fill) * tip)
		out.bowl = {"position": bowl_pos, "rotation": bowl_rot}
		var off := 1.0 - _e((clock - 0.8) / 0.38) if steep else 0.0
		out.lid = {"rotation": Vector3(0, 0, 0.19 * off if steep else 0.052 * tip),
			"position": Vector3(0.39 * off if steep else -0.021 * tip, 0.224 + (off * (0.135 + 0.01 * sin(t * 2.0)) if steep else 0.004 * tip), 0)}
		var wet := steep or pour
		out.tea = {"visible": wet, "position": Vector3(0, 0.19 - 0.105 * fill, 0), "scale": Vector3(0.173 - 0.043 * fill, 0.006, 0.173 - 0.043 * fill)}
		out.leaves = {"visible": wet, "position": Vector3(0, -0.105 * fill, 0), "rotation": Vector3(0, t * 0.36, 0)}
		var tint := Color.hex(int(Tea.INFUSION.get(j.get("tea", ""), Tea.INFUSION.green)) << 8 | 0xff).srgb_to_linear()
		var glow := tint.lerp(Color.hex(GLINT << 8 | 0xff).srgb_to_linear(), 0.29)
		out.tint = tint
		out.stream_color = glow
		out.stream_emissive = glow * 0.22
		var serving := {"visible": fill > 0.0, "position": Vector3(0, 0.035 + 0.087 * fill, 0)}
		var sx := 0.062 + 0.048 * sqrt(fill)
		serving.scale = Vector3(sx, 0.006, sx)
		out.serving = serving
		out.cup = {"position": Vector3(0.982, 0.004, 0.202), "rotation": Vector3.ZERO}
		_stream(t, clock if pour else 0.0, bowl_pos, bowl_rot, serving.position.y, sx, out)

	func _stream(t: float, clock: float, bowl_pos: Vector3, bowl_rot: Vector3, serving_y: float, serving_sx: float, out: Dictionary) -> void:
		var a := _e((clock - 0.435) / 0.135)
		var b := _e((clock - 1.37) / 0.145)
		var visible := a > 0.0 and b < 1.0
		if visible:
			var start := basis(bowl_rot) * Vector3(0.219, 0.245, 0) + bowl_pos + Vector3(0.542, 0, -0.064)
			var end := Vector3(0.982, 0.004 + serving_y - 0.001, 0.202)
			for i in ROWS + 1:
				var f := b + (1.0 - b) * a * i / ROWS
				var radius := (0.017 - 0.006 * f) * (0.18 + 0.82 * _e((clock - 0.435) / 0.10) * (1.0 - _e((clock - 1.32) / 0.24))) * (1.0 + 0.035 * sin(39.0 * t - 13.0 * f))
				var x := start.x + (end.x - start.x) * f
				var y := start.y + (end.y - start.y) * (0.19 * f + 0.81 * f * f)
				var z := start.z + (end.z - start.z) * f
				for k in SIDES:
					var angle := k * TAU / SIDES
					stream[i * SIDES + k] = Vector3(x + radius * cos(angle), y, z + radius * sin(angle))
		out.stream = {"visible": visible, "vertices": stream}
		for i in 2:
			var ring := {"visible": clock > 0.56 and clock < 1.71}
			if ring.visible:
				var f := fmod((clock - 0.56) * 3.08 + i * 0.5, 1.0)
				ring.position = Vector3(0, serving_y + 0.006 - 0.003 * f, 0)
				ring.scale = Vector3.ONE * (0.012 + 0.8 * serving_sx * f)
				ring.opacity = 0.8 * (1.0 - f) * (1.0 - _e((clock - 1.47) / 0.24))
			out["ripple%d" % i] = ring

	func _chawan(t: float, j: Dictionary, lesson: bool, out: Dictionary) -> void:
		var strokes := int(j.get("strokes", 0))
		if strokes != previous:
			previous = strokes
			last_stroke = t
		var phase: String = j.get("phase", "")
		var whisking := phase == "whisk"
		var sipping := phase == "sip"
		var heating := phase == "heat"
		var clock := float(j.get("clock", 0.0))
		var load := _e(clock / 0.38) if heating else 1.0
		var put := _e((clock - 0.72) / 0.52) if heating else 1.0
		var deposit := _e((clock - 0.48) / 0.26) if heating else 1.0
		out.scoop = {"position": Vector3(0.972 - 0.534 * load + 0.332 * put, 0.17 + 0.30 * load - 0.445 * put + 0.095 * sin(PI * put), 0.028 + 0.017 * load + 0.33 * put),
			"rotation": Vector3(2.23 * _e((clock - 0.36) / 0.19) * (1.0 - put), 0, 0.12 * sin(PI * load) if heating else 0.0)}
		out.dose = {"visible": heating and clock < 0.52}
		out.dust = {"visible": heating and clock >= 0.49 and clock < 0.74, "position": Vector3(0.615, 0.395 - 0.245 * deposit, 0.064), "scale": Vector3(1, 0.35 + 0.65 * sin(PI * deposit), 1)}
		var fill := fill_level(clock, lesson) if whisking else (0.0 if heating else 1.0)
		var strength := minf(1.0, strokes / 7.0) if whisking else fill
		var motion := 1.0 - _e((t - last_stroke) / 0.48) if whisking else 0.0
		var wave := t * 25.0
		var wet := fill > 0.001
		var swallowed := _e((clock - 1.36) / 0.56) if sipping else (1.0 if float(j.get("drink", 0.0)) > 0.0 else 0.0)
		var height := 0.117 + 0.103 * fill - 0.086 * swallowed
		out.powder = {"visible": deposit > 0.0 and fill < 0.81, "scale": Vector3.ONE * (deposit * (1.0 - 0.91 * fill))}
		var foam := Color.hex(0x527118ff).srgb_to_linear().lerp(Color.hex(0xb5cd60ff).srgb_to_linear(), strength * 0.82)
		var tilt := _e((clock - 1.13) / 0.45) * (1.0 - _e((clock - 1.84) / 0.31)) if sipping else 0.0
		var lift := _e((clock - 0.31) / 0.85) * (1.0 - _e((clock - 2.04) / 0.50)) if sipping else 0.0
		var bowl_x := -0.025 * lift - 0.075 * tilt if lesson else -0.07 * lift - 0.46 * tilt
		out.bowl = {"position": Vector3(0.602, 0.006, 0.046), "rotation": Vector3(bowl_x, 0, 0)}
		out.ceramic = {"rotation": Vector3(0, -0.77 * (_e((clock - 0.49) / 0.27) + _e((clock - 0.82) / 0.28)) * (1.0 - _e((clock - 1.98) / 0.48)) if sipping else 0.0, 0)}
		if wet:
			_surface(minf(height, 0.319 - 0.275 * absf(tan(bowl_x))), bowl_x, strength * (1.0 - 0.71 * swallowed), wave, motion)
		out.liquid = {"visible": wet, "color": foam, "vertices": disc}
		out.bubbles = {"visible": wet, "count": bead_count, "transforms": beads}
		var whisk_clock := clock - 0.45 if lesson else clock
		var reach := _e((whisk_clock - 0.52) / 0.53) if whisking else (1.0 - _e(clock / 0.31) if sipping else 0.0)
		var deep := _e((whisk_clock - 0.86) / 0.23) if whisking else (1.0 - _e(clock / 0.14) if sipping else 0.0)
		var swish := motion * deep
		out.whisk = {"position": Vector3(0.177 + 0.431 * reach + 0.05 * swish * sin(wave), 0.004 + 0.393 * reach - 0.246 * deep + 0.005 * swish * cos(wave * 2.0), 0.078 - 0.031 * reach + 0.024 * swish * sin(2.0 * wave + 0.46)),
			"rotation": Vector3(-0.06 * deep, 0, 0.08 + 0.029 * reach + 0.095 * swish * sin(wave))}

	## The tea surface stays level inside the tipped bowl: disc rim + foam beads.
	func _surface(height: float, angle: float, strength: float, wave: float, motion: float) -> void:
		var slope := -tan(angle)
		var reach := func(z: float) -> float: return minf(0.276, maxf(0.02, (0.101 + 0.9 * (height - 0.117)) / (1.0 + 0.90 * slope * z)))
		for i in 73:
			var a := TAU * i / 72.0
			var z := sin(a)
			var r: float = reach.call(z)
			disc[i + 1] = Vector3(0.009 + cos(a) * r, height - slope * r * z * 0.973, 0.973 * r * z)
		disc[0] = Vector3(0.009, height + 0.004 * motion * sin(wave), 0)
		bead_count = int(floorf(specks.size() * strength + 0.5))
		beads.resize(bead_count)
		for i in bead_count:
			var q: Array = specks[i]
			var a: float = q[0] + 0.53 * strength + 0.08 * motion * sin(wave + q[1] * 4.0)
			var z := sin(a)
			var r: float = reach.call(z) * q[1] * 0.94
			var s: float = q[2]
			beads[i] = Transform3D(Basis.from_scale(Vector3(s, 0.5 * s, s)), Vector3(0.009 + cos(a) * r, height - slope * r * z * 0.973 + 0.001 + 0.004 * motion * (1.0 - q[1]) * sin(wave), 0.973 * r * z))
