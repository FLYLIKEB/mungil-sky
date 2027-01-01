# New rules (tea-garden.md §4.5, §5; tea_data.json teas/processing_steps). The web game has no tea making.
class_name TeaMaking
extends RefCounted
## One batch of tea from the bush to the can, with no screen: pick → spread → (fix → roll)×3 → dry → can.
## Owner direction (2027-01-01, SKILL.md 차): tea is healing. No fail state, no timing window, no mashing.
## Slow hand movement feeds `work`; colour, steam and sound follow `progress`. auto = watch only.
## Work per second is capped (RATE), so moving fast is never better than moving gently.

signal step_started(kind: String, index: int)
signal plucked(n: int)            # one shoot picked (pick step), for hands and sound
signal finished(entry: Dictionary)  # the new pantry entry (already stored)
signal save_requested             # garden.batch changed (tea-garden.md §9: saved per step)

## kind -> [work to finish, max work per second, auto work per second]
## Units: pick = shoots, spread/roll = screen widths of hand travel, fix = turns around the pan, dry = seconds.
const WORK := {
	"pick": [6.0, 2.2, 1.6],
	"spread": [1.2, 0.6, 0.45],
	"fix": [3.0, 0.8, 0.6],
	"roll": [2.0, 0.8, 0.6],
	"dry": [3.5, 1.0, 1.0],
	"steam": [2.0, 1.0, 1.0],
}
const FIX_COOLING: Array[float] = [1.0, 0.85, 0.7]  # the pan cools each round: fewer turns, softer steam

var j: Dictionary
var tea := "green"
var steps: Array[String] = []
var index := 0
var progress := 0.0  # 0..1 in the current step
var auto := false
var cultivar := "native"
var grade := ""
var handfuls := 0
var season := "plain"  # issue 5: the leaf the season and weather gave at the pick (TeaSeason.KINDS)
var holding := false  # dry: the leaves are spread in the pan (one tap), then it runs by itself
var _picked := 0
var done := false


## The wild 약초섬 bush (tea-garden.md §4.1: "처음부터 있다"). Plot-shaped so GardenState.pick reads it.
## Lives at j.garden.wild.native (new key, filled only when missing). A new flush comes `regrow_days` after a pick.
static func wild_bush(journey: Dictionary) -> Dictionary:
	var g: Dictionary = GardenState.fill(journey).garden
	if not g.has("wild"):
		g.wild = {}
	var w: Dictionary = g.wild
	if not w.has("native"):
		w.native = {"id": "wild4", "island": 4, "slot": -1, "cultivar": "native", "stage": "mature",
			"planted": 0, "grown": 3, "watered": 0, "weeds": 0, "picks": 0, "pruned": true,
			"shade": 0, "windbreak": false, "flush": int(g.day), "regrow": 0, "compost": 0}
	var b: Dictionary = w.native
	if int(b.flush) < 0 and int(g.day) >= int(b.regrow):
		b.flush = int(b.regrow)
	b.picks = 0  # ponytail: wild bushes are never pruned, so prune_due must not coarsen them
	return b


static func can_pick(journey: Dictionary) -> bool:
	var b := wild_bush(journey)
	return GardenState.leaf_grade(b, int(journey.garden.day)) != ""


## The pantry entry b10's choose() can brew for `tea_key`, or "".
static func pantry_id(journey: Dictionary, tea_key: String) -> String:
	for t: Variant in journey.get("pantry", []):
		if t is Dictionary and str(t.get("tea", "")) == tea_key and int(t.get("left", 0)) > 0:
			return str(t.id)
	return ""


func _init(journey: Dictionary, tea_key: String = "green") -> void:
	j = GardenState.fill(journey)
	tea = tea_key
	for s: String in GardenState.data().teas[tea].steps:
		if not (GardenState.data().processing_steps[s] as Dictionary).get("optional", false):
			steps.append(s)  # ponytail: optional 맛내기(finish) skipped; add it back as one more pan step if wanted


## Starts (or resumes a saved batch at its step start). False when there is nothing to pick.
func start() -> bool:
	var batch: Variant = j.garden.get("batch")
	if batch is Dictionary and str(batch.get("tea", "")) == tea and int(batch.get("step", 0)) > 0:
		index = int(batch.step)
		grade = str(batch.get("leaf", ""))
		cultivar = str(batch.get("cultivar", "native"))
		handfuls = int(batch.get("handfuls", 2))
		season = str(batch.get("season", "plain"))
	elif not can_pick(j):
		return false
	_begin()
	return true


func kind() -> String:
	return "" if done else steps[index]


## Which fix/roll round this is (0, 1, 2).
func round_of() -> int:
	var n := 0
	for i: int in index:
		if steps[i] == kind():
			n += 1
	return n


## Hand work from a gesture this frame (units of WORK for the step). Capped per second.
func feed(work: float, dt: float) -> void:
	if done or work <= 0.0:
		return
	var w: Array = WORK[kind()]
	work = minf(work, float(w[1]) * maxf(dt, 1e-4))
	_add(work / _need())


## Per frame: auto mode does the work at a calm pace; drying runs by itself once the leaves are spread.
func step(dt: float) -> void:
	if done:
		return
	var w: Array = WORK[kind()]
	if kind() == "dry" and holding:
		_add(dt * float(w[2]) / _need())
	elif auto:
		_add(dt * float(w[2]) / _need())
		holding = holding or kind() == "dry"


func _need() -> float:
	var n := float(WORK[kind()][0])
	return n * FIX_COOLING[mini(round_of(), 2)] if kind() == "fix" else n


func _add(dp: float) -> void:
	progress = minf(1.0, progress + dp)
	if kind() == "pick":
		var n := int(floorf(progress * WORK.pick[0] + 1e-6))
		while _picked < n:
			_picked += 1
			plucked.emit(_picked)
	if progress >= 1.0:
		_complete()


func _complete() -> void:
	if kind() == "pick":
		var bush := wild_bush(j)
		var day := int(j.garden.day)
		season = TeaSeason.leaf_kind(bush, day)  # issue 5: before the pick marks the bush
		var got := GardenState.pick(j, bush)
		bush.picked = day
		grade = str(got.get("grade", "bud"))
		handfuls = maxi(1, int(got.get("handfuls", 1)) + int(TeaSeason.kind(season).yield))
	index += 1
	if index >= steps.size():
		_finish()
		return
	_begin()


func _begin() -> void:
	progress = 0.0
	holding = false
	_picked = 0
	if index > 0:
		j.garden.batch = {"tea": tea, "leaf": grade, "cultivar": cultivar, "step": index, "handfuls": handfuls, "scores": [], "season": season}
		save_requested.emit()
	step_started.emit(kind(), index)


func _finish() -> void:
	done = true
	var q := GardenState.quality([], cultivar, grade, tea)  # no minigame scores: nothing can go wrong
	if TeaSeason.suits(season, tea):
		q = minf(1.0, q + 0.1)  # issue 5: the right leaf for this tea (a first flush for green, a post-rain leaf for oolong)
	var n := 1
	for t: Variant in j.pantry:
		if t is Dictionary:
			n = maxi(n, str(t.get("id", "t0")).trim_prefix("t").to_int() + 1)
	var entry := {"id": "t%d" % n, "tea": tea, "cultivar": cultivar, "grade": grade, "quality": q,
		"note": TeaSeason.note(season), "roast": "", "ground": false, "season": season,
		"left": maxi(1, GardenState.BREWS_PER_CAN + int(TeaSeason.kind(season).yield))}  # issue 5: a post-rain leaf fills the can for one more brew, a winter leaf for one less
	j.garden.batch = null
	if GardenState.band(q) == "clear":
		j.garden.mastery[tea] = int(j.garden.mastery.get(tea, 0)) + 1
	if not GardenState.store(j, entry):
		entry = {}  # ponytail: all six cans full; §5.4 says give it to someone (G-people bundle). Nothing lost: the batch is done.
	save_requested.emit()
	finished.emit(entry)


## Look of the leaves now (0..1 knobs the stage maps to Look colours): where the leaf colour is between
## fresh → wilted → fixed → rolled → dry, how much steam and how sweet (gold) it is, how curled the leaves are.
func look() -> Dictionary:
	var k := kind()
	var p := progress
	var r := round_of()
	var v := {"tone": 0.0, "steam": 0.0, "sweet": 0.0, "curl": 0.0, "where": k, "season": season if k != "pick" else TeaSeason.leaf_kind(wild_bush(j), int(j.garden.day))}
	match k:
		"pick":
			v.tone = 0.0
		"spread":
			v.tone = p  # fresh → wilted
		"fix":
			v.tone = 1.0 + (p if r == 0 else 1.0)
			v.steam = (0.35 + 0.65 * sin(p * PI * 0.85)) * FIX_COOLING[mini(r, 2)]
			v.sweet = clampf((p - 0.45) / 0.4, 0.0, 1.0)
			v.curl = 0.33 * r
		"roll":
			v.tone = 2.0 + (r + p) / 3.0
			v.curl = (r + p) / 3.0
		"dry":
			v.tone = 3.0 + p
			v.steam = 0.45 * (1.0 - p)
			v.sweet = 0.4 * (1.0 - p)
			v.curl = 1.0
		_:
			v.tone = 4.0
			v.curl = 1.0
	return v
