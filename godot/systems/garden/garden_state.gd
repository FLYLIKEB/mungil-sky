# New rules (tea-garden.md §4, §5.4, §9). The web game has no garden, so the only source is main.js load() `j = {...fresh(), ...data.j}`.
class_name GardenState
extends RefCounted
## Garden save fields under j (garden, pantry, ware, brewWith) and the rules that need no screen.
## Every function works on the plain save Dictionary j that SaveStore reads, so web and Godot keep one JSON.
## Numbers come back from JSON as floats, so every read goes through float()/int().

const DATA_PATH := "res://data/tea_data.json"
const FLIGHTS_PER_DAY := 4  # tea_data.json time.garden_day
const MAX_PLOTS := 6  # tea-garden.md §4.2 (+2 on 약초섬 when the boar lives there)
const CAN_SLOTS := 6  # storage.can.slots
const BREWS_PER_CAN := 2  # storage.can.note
const SEED_DRY_DAYS := 3  # propagation.seed.game
const WEED_EVERY := 2  # care weed.when
const PRUNE_AFTER := 3  # care prune.when
const SHADE_DAYS := 2  # cultivars shade.needs

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	return _data


## §9 defaults. A fresh garden: only the 약초섬 native bush is known, nothing planted yet.
static func defaults() -> Dictionary:
	return {
		"garden": {
			"v": 1, "day": 0, "flights": 0, "seeds": [], "plots": [],
			"found": {"native": true, "shade": false, "broad": false, "rock": false},
			"mastery": {}, "batch": null,
		},
		"pantry": [],
		"ware": {
			"ash": 0, "clay": {"red": 0, "white": 0}, "levigating": [], "glazes": ["none"],
			"pieces": [], "kiln": {"loaded": [], "fired": 0},
		},
		"brewWith": {"tea": "", "ware": ""},
	}


## Adds only missing keys. Never changes or removes a value that is already there,
## so the web game reads the same original fields back.
static func fill(j: Dictionary) -> Dictionary:
	_fill(j, defaults())
	return j


static func _fill(into: Dictionary, from: Dictionary) -> void:
	for k: String in from:
		if not into.has(k):
			into[k] = from[k]
		elif into[k] is Dictionary and from[k] is Dictionary:
			_fill(into[k], from[k])


# --- garden day ---------------------------------------------------------

## Call once when a flight between islands lands (B6 flight). Returns true when a garden day passed.
static func on_flight_finished(j: Dictionary) -> bool:
	var g: Dictionary = fill(j).garden
	g.flights = int(g.flights) + 1
	if int(g.flights) < FLIGHTS_PER_DAY:
		return false
	g.flights = 0
	end_day(j)
	return true


## Closes today and opens the next day: growth, weeds, new flush. Then day += 1.
static func end_day(j: Dictionary) -> void:
	var g: Dictionary = fill(j).garden
	var today := int(g.day)
	var tomorrow := today + 1
	for p: Dictionary in g.plots:
		if not is_mature(p) and grows_today(p, today):
			p.grown = int(p.get("grown", 0)) + 1
			p.stage = stage_of(p)
			if is_mature(p):
				p.flush = tomorrow
		elif is_mature(p) and int(p.get("flush", -1)) < 0 and tomorrow >= int(p.get("regrow", 0)):
			p.flush = tomorrow
		if tomorrow % WEED_EVERY == 0:
			p.weeds = 1
	g.day = tomorrow


# --- tea bush (§4) ------------------------------------------------------

static func cultivar(id: String) -> Dictionary:
	for c: Dictionary in data().cultivars:
		if c.id == id:
			return c
	return data().cultivars[0]


## A day only counts when the bush was watered that day (care water.skip_effect),
## and 큰잎 needs its windbreak first.
static func grows_today(p: Dictionary, today: int) -> bool:
	if int(p.get("watered", -1)) != today:
		return false
	return cultivar(str(p.cultivar)).hardy or p.get("windbreak", false)


static func is_mature(p: Dictionary) -> bool:
	return int(p.get("grown", 0)) >= int(cultivar(str(p.cultivar)).days_to_first_pick)


## growth: seed → sprout → young → mature. The young stage stretches to days_to_first_pick
## (3 for native, 4 for the rest).
static func stage_of(p: Dictionary) -> String:
	if is_mature(p):
		return "mature"
	var stages: Array = data().growth
	return stages[mini(int(p.get("grown", 0)), stages.size() - 2)].id


static func new_plot(id: String, island: int, slot: int, cultivar_id: String, day: int) -> Dictionary:
	return {
		"id": id, "island": island, "slot": slot, "cultivar": cultivar_id, "stage": "seed",
		"planted": day, "grown": 0, "watered": day, "weeds": 0, "picks": 0, "pruned": false,
		"shade": 0, "windbreak": false, "flush": -1, "regrow": 0, "compost": 0,
	}


## Leaf grade of the flush on day `day` (grade_rule), one step coarser when pruning is due.
## Returns "" when there is nothing to pick.
static func leaf_grade(p: Dictionary, day: int) -> String:
	var flush := int(p.get("flush", -1))
	if not is_mature(p) or flush < 0 or day < flush:
		return ""
	var grades: Array = data().leaf_grades
	var i := 0
	for n: int in grades.size():
		if day - flush >= int(grades[n].flush_day):
			i = n
	if prune_due(p):
		i = mini(i + 1, grades.size() - 1)
	return grades[i].id


static func prune_due(p: Dictionary) -> bool:
	return int(p.get("picks", 0)) >= PRUNE_AFTER and not p.get("pruned", false)


## Handfuls from a pick: grade yield, one less with weeds, one more from compost.
## ponytail: floor of 1 so a pick never gives nothing (principle 3); design does not say.
static func pick_yield(p: Dictionary, grade_id: String) -> int:
	var n := int(_find(data().leaf_grades, grade_id).get("yield", 0))
	if int(p.get("weeds", 0)) > 0:
		n -= 1
	if int(p.get("compost", 0)) > 0:
		n += 1
	return maxi(n, 1)


## 그늘 차나무 only gives 연차 leaf when covered the two days before picking.
## `shade` = days the straw cover has been on (G2 care sets it).
static func tencha(p: Dictionary) -> bool:
	return cultivar(str(p.cultivar)).id == "shade" and int(p.get("shade", 0)) >= SHADE_DAYS


## Picks the flush. Returns {"grade", "handfuls", "tencha"} or {} when there is no flush.
static func pick(j: Dictionary, p: Dictionary) -> Dictionary:
	var day := int(fill(j).garden.day)
	var grade := leaf_grade(p, day)
	if grade == "":
		return {}
	var got := {"grade": grade, "handfuls": pick_yield(p, grade), "tencha": tencha(p)}
	p.picks = int(p.get("picks", 0)) + 1
	p.compost = maxi(int(p.get("compost", 0)) - 1, 0)
	p.flush = -1
	p.regrow = day + int(cultivar(str(p.cultivar)).regrow_days)
	return got


## Seeds dry after three garden days in the pocket; dry seeds sprout half as often.
static func seed_dry(s: Dictionary, day: int) -> bool:
	return day - int(s.get("got", 0)) >= SEED_DRY_DAYS


# --- quality and storage (§5.3, §5.4) -----------------------------------

## quality.score: mean of minigame scores (no minigame = 1), +0.1 cultivar fit, +0.1 grade fit,
## -0.2 when the grade suits the tea neither as best_for nor also. Clamped 0..1.
static func quality(scores: Array, cultivar_id: String, grade_id: String, tea: String) -> float:
	var q := 1.0
	if not scores.is_empty():
		q = 0.0
		for s: Variant in scores:
			q += float(s)
		q /= scores.size()
	if cultivar(cultivar_id).best_for.has(tea):
		q += 0.1
	var g := _find(data().leaf_grades, grade_id)
	if g.get("best_for", []).has(tea):
		q += 0.1
	elif not g.get("also", []).has(tea):
		q -= 0.2
	return clampf(q, 0.0, 1.0)


## quality.bands: rough / even / clear.
static func band(q: float) -> String:
	var id := ""
	for b: Dictionary in data().quality.bands:
		if q >= float(b.min):
			id = b.id
	return id


## storage.aging as numbers. Returns {"quality", "note", "reroast"} for a pantry entry on `day`.
## The rules live as sentences in tea_data.json; their numbers are copied here.
static func aged(t: Dictionary, day: int) -> Dictionary:
	var q := float(t.get("quality", 0.0))
	var days := day - int(t.get("made", day))
	var note := ""
	var reroast := false
	match str(t.get("tea", "")):
		"green":
			if days >= 6:
				q -= 0.1
				note = "묵은 향"
		"white", "dark":
			var every := 5.0 if t.tea == "white" else 4.0
			var gain := minf(0.05 * floorf(days / every), 0.15 if t.tea == "white" else 0.2)
			q += gain
			if gain > 0.0:
				note = data().quality.flavor_notes.long_age
		"oolong":
			reroast = days >= 6
		"matcha":
			if t.get("ground", false) and days > 3:
				q -= 0.1
	return {"quality": clampf(q, 0.0, 1.0), "note": note, "reroast": reroast}


## Puts a finished tea in the can. False when all six slots are full (give it to someone instead).
static func store(j: Dictionary, t: Dictionary) -> bool:
	var pantry: Array = fill(j).pantry
	if pantry.size() >= CAN_SLOTS:
		return false
	t.merge({"made": int(j.garden.day), "left": BREWS_PER_CAN}, false)
	pantry.append(t)
	return true


## Takes one brew from a can; an empty can leaves its slot.
static func use_one(j: Dictionary, tea_id: String) -> bool:
	var pantry: Array = fill(j).pantry
	for t: Dictionary in pantry:
		if t.id == tea_id and int(t.left) > 0:
			t.left = int(t.left) - 1
			if int(t.left) == 0:
				pantry.erase(t)
			return true
	return false


static func _find(list: Array, id: String) -> Dictionary:
	for d: Dictionary in list:
		if d.id == id:
			return d
	return {}
