# New rules (tea-garden.md §6.1–6.3, tea_data.json clays/forms/trim/drying/glaze_dip/kiln). No pottery in the web game.
class_name PotteryMaking
extends RefCounted
## One piece (다완, 찻잔 or 개완) from the clay bank to the shelf, with no screen:
## dig → wedge → throw (개완: body, lid, saucer) → trim → dry … (days) … glaze → kiln … (a day) … open.
## Owner direction (2027-01-01): tea is healing. No fail state, no timing window, no mashing:
## wedging always gets the air out (it only takes its eight slow pushes), trimming never cuts through,
## stoking has no wrong moment. The kiln result is PotteryKiln.fire (seeded by the piece id: wabi-sabi, not a score).
## Work per second is capped, so fast is never better than gentle. auto = watch only.

signal step_started(kind: String, index: int)
signal pushed(n: int)               # one wedging push (hands and sound)
signal stoked                       # one log into the fire mouth
signal waiting(kind: String, ready_day: int)  # drying or cooling: come back on that garden day
signal finished(piece: Dictionary)  # opened from the kiln (the j.ware.pieces entry)
signal save_requested               # the piece changed (saved per step, like garden.batch)

## kind -> [work to finish, max work per second, auto work per second]
## dig = taps, wedge = pushes, throw = seconds of shaping, trim/glaze = seconds held, kiln = seconds of fire.
const WORK := {
	"dig": [1.0, 2.0, 1.0],
	"wedge": [8.0, 2.0, 2.0],
	"throw": [6.0, 1.0, 1.0],
	"trim": [1.4, 1.0, 1.0],
	"dry": [1.0, 2.0, 1.0],
	"glaze": [1.2, 1.0, 1.0],
	"kiln": [15.0, 1.0, 1.0],
	"open": [1.0, 2.0, 1.0],
}
const ACTIVE := ["wet", "drying", "bisqued", "glazed", "cooling"]
const THROW_MIN := 1.5  # seconds before lifting the thumb ends a throw (a slip at the start is ignored)
## auto throws: [height, wall, flare, warp] per form part (a calm, ordinary bowl; every shape is fine).
const AUTO_SHAPE := {
	"chawan": [0.5, 0.7, 0.3, 0.45], "cup": [0.35, 0.35, 0.45, 0.1],
	"body": [0.42, 0.2, 0.55, 0.05], "lid": [0.1, 0.2, 0.9, 0.0], "saucer": [0.0, 0.25, 1.0, 0.0],
}

var j: Dictionary
var piece: Dictionary = {}
var form := "chawan"
var steps: Array[String] = []
var parts: Array[String] = []  # throw parts: ["chawan"] or ["body", "lid", "saucer"]
var index := 0
var progress := 0.0
var auto := false
var done := false
var wait_day := -1  # >= 0 while drying or cooling
## throw: the live shape of the part on the wheel (PotteryWheel measures)
var shape := {"height": 0.0, "wall": 1.0, "flare": 0.0, "warp": 0.0}
var pressing := false  # thumb on the clay / on the trim tool / bowl in the glaze
var held := 0.0
var glow := 0.6  # kiln: fire mouth brightness 0..1
var coal := false  # issue 4: this firing burns a piece of charcoal: the glow fades half as fast
var in_band := 0.0
var choice := ""  # dry: shade|sun, glaze: glaze id, kiln: chamber id (the last thing tapped)
var _pushes := 0


static func data() -> Dictionary:
	return GardenState.data()


## The piece being made (first one still in ACTIVE), or {}.
static func active_piece(journey: Dictionary) -> Dictionary:
	for p: Variant in GardenState.fill(journey).ware.pieces:
		if p is Dictionary and str(p.get("state", "")) in ACTIVE:
			return p
	return {}


## 돌샘 white clay: one dig is a bowl's worth (2 handfuls), once a garden day; the potter levigates it and it is ready
## the next garden day (tea_data clay_prep.levigate). j.ware.levigating entries: {"clay", "n", "ready"}.
## Returns false (nothing changes) when today's clay is already dug.
static func dig_white_once(journey: Dictionary) -> bool:
	var j := GardenState.fill(journey)
	var ready := int(j.garden.day) + 1
	for e: Variant in j.ware.levigating:
		if e is Dictionary and int(e.get("ready", 0)) == ready:
			return false
	(j.ware.levigating as Array).append({"clay": "white", "n": 2, "ready": ready})
	return true


## Day-driven bookkeeping, safe to call any time: levigated clay that is ready goes into j.ware.clay, and three
## handfuls of hearth ash become the ash glaze once (tea_data glazes.ash.source). Returns true when anything changed.
static func settle(journey: Dictionary) -> bool:
	var j := GardenState.fill(journey)
	var day := int(j.garden.day)
	var left: Array = []
	for e: Variant in j.ware.levigating:
		if e is Dictionary and int(e.get("ready", 0)) <= day:
			var c := str(e.get("clay", "white"))
			j.ware.clay[c] = int(j.ware.clay.get(c, 0)) + int(e.get("n", 2))
		else:
			left.append(e)
	var changed: bool = left.size() != (j.ware.levigating as Array).size()
	j.ware.levigating = left
	if int(j.ware.ash) >= 3 and not (j.ware.glazes as Array).has("ash"):
		j.ware.ash = int(j.ware.ash) - 3
		(j.ware.glazes as Array).append("ash")
		changed = true
	return changed


## The newest finished piece whose form is for this tea (tea_data forms[].for), or "" (then brewing looks as before).
static func ware_for(journey: Dictionary, tea: String) -> String:
	var pieces: Array = GardenState.fill(journey).ware.pieces
	for i in range(pieces.size() - 1, -1, -1):
		var p: Variant = pieces[i]
		if p is Dictionary and str(p.get("state", "")) == "on_shelf" and str(p.get("given", "")) == "" \
				and (form_data(str(p.get("form", ""))).get("for", []) as Array).has(tea):
			return str(p.id)
	return ""


static func form_data(id: String) -> Dictionary:
	for f: Dictionary in data().forms:
		if f.id == id:
			return f
	return {}


func _init(journey: Dictionary, form_id: String = "chawan", clay_id: String = "red") -> void:
	j = GardenState.fill(journey)
	settle(j)
	piece = active_piece(j)
	form = str(piece.get("form", form_id))
	parts.assign(["body", "lid", "saucer"] if form == "gaiwan" else [form])
	steps.assign(["dig", "wedge"])
	for p: String in parts:
		steps.append("throw")
	steps.append_array(["trim", "dry", "glaze", "kiln", "open"])
	if piece.is_empty():
		piece = {"id": "", "form": form, "clay": clay_id, "shape": {}, "parts": {}, "air": 0.0, "foot": 0.0,
			"dry": "", "glaze": "none", "dip": 0.0, "kiln": {"chamber": "", "stoke": 0.0}, "state": "",
			"ready": 0, "result": "", "marks": [], "mended": false, "uses": {}, "given": "", "step": 0}
	if str(piece.clay) != "red":
		steps.remove_at(0)  # only the red bank at 솔바람뜰 is dug in the session; white clay is dug at 돌샘 (dig_white_once)


## Starts or resumes. Returns "" when it can go on now, "wait" when the piece is drying/cooling, "clay" when
## there is nothing to throw with (white clay not gathered).
func start() -> String:
	if str(piece.id) != "":
		index = int(piece.get("step", 0))
		if _waiting():
			return "wait"
		if str(piece.state) == "drying":
			piece.state = "bisqued"  # the potter bisque-fires it while it dries (tea_data drying.bisque)
	elif steps[0] != "dig" and int(j.ware.clay.get(str(piece.clay), 0)) < _handfuls():
		return "clay"
	_begin()
	return ""


func _waiting() -> bool:
	var st := str(piece.state)
	if (st == "drying" or st == "cooling") and int(j.garden.day) < int(piece.ready):
		wait_day = int(piece.ready)
		return true
	wait_day = -1
	return false


func kind() -> String:
	return "" if done or index >= steps.size() else steps[index]


## Which throw part is on the wheel now ("chawan", "body", "lid", "saucer").
func part() -> String:
	var n := 0
	for i: int in index:
		if steps[i] == "throw":
			n += 1
	return parts[mini(n, parts.size() - 1)]


func _handfuls() -> int:
	return int(form_data(form).get("clay_handfuls", 1))


# --- input (the UI turns gestures into these) -----------------------------

## Taps: dig, dry/glaze/kiln choices, a log for the fire, the kiln door. (Wedging is a slow push: feed().)
func tap(what: String = "") -> void:
	match kind():
		"dig", "open":
			_add(1.0)
		"dry":
			choice = what if what in ["shade", "sun"] else "shade"
			_add(1.0)
		"glaze":
			if what == "none":
				choice = "none"
				_add(1.0)  # no glaze: the bare clay goes into the kiln
			elif what != "" and what in j.ware.glazes:
				choice = what
		"kiln":
			if choice == "":
				choice = what if what in ["front", "middle", "back"] else "middle"
			else:
				_stoke()


## Gentle work from a gesture this frame, capped per second (wedge pushes).
func feed(work: float, dt: float) -> void:
	if done or work <= 0.0 or kind() == "":
		return
	var w: Array = WORK[kind()]
	_add(minf(work, float(w[1]) * maxf(dt, 1e-4)) / float(w[0]))


## throw: thumb on the clay. up/out = screen widths this frame (capped), wobble = sideways shake.
func shape_clay(up: float, out: float, wobble: float, dt: float) -> void:
	if kind() != "throw":
		return
	pressing = true
	held += dt
	var k := 1.2 * dt  # at most 1.2 per second: slow hands make the same bowl as fast ones
	shape.height = clampf(float(shape.height) + clampf(up * 2.5, -k, k), 0.0, 1.0)
	shape.flare = clampf(float(shape.flare) + clampf(out * 2.5, -k, k), 0.0, 1.0)
	shape.wall = clampf(float(shape.wall) - dt * 0.12, 0.0, 1.0)  # a long press thins the wall
	shape.warp = clampf(float(shape.warp) + clampf(absf(wobble) * 1.5, 0.0, k * 0.5), 0.0, 1.0)
	progress = minf(held / float(WORK.throw[0]), 0.99)


## Thumb / finger lifted: ends a throw (after THROW_MIN), sets the foot height, or lifts the bowl out of the glaze.
func release() -> void:
	if not pressing:
		return
	pressing = false
	match kind():
		"throw":
			if held >= THROW_MIN:
				_add(1.0)
		"trim", "glaze":
			_add(1.0)


## trim / glaze: finger held on the tool / bowl held in the tub.
func hold(dt: float) -> void:
	if kind() == "trim" or (kind() == "glaze" and choice != ""):
		pressing = true
		held = minf(held + dt, 3.0 if kind() == "glaze" else float(data().trim.minigame.safe_until))
		progress = minf(held / float(WORK[kind()][0]), 0.99)


func _stoke() -> void:
	if kind() == "kiln" and choice != "":
		glow = minf(1.0, glow + float(data().kiln.stoke.minigame.per_log))
		stoked.emit()


## Per frame: the fire, the auto hands, and the calm scripted shapes of auto mode.
func step(dt: float) -> void:
	if done or kind() == "":
		return
	match kind():
		"kiln":
			if choice == "":
				if auto:
					choice = "middle"
				return
			var st: Dictionary = data().kiln.stoke.minigame
			glow = maxf(0.0, glow - float(st.decay_per_second) * (0.5 if coal else 1.0) * dt)
			if glow >= float(st.band[0]) and glow <= float(st.band[1]):
				in_band += dt
			if auto and glow < 0.6:
				_stoke()
			_add(dt / float(WORK.kiln[0]))
			return
		"throw":
			if auto:
				var t: Array = AUTO_SHAPE[part()]
				var u := minf(1.0, dt / float(WORK.throw[0]) * 1.6)
				for i: int in 4:
					var key: String = ["height", "wall", "flare", "warp"][i]
					shape[key] = lerpf(float(shape[key]), float(t[i]), u)
				held += dt
				progress = minf(held / float(WORK.throw[0]), 1.0)
				if progress >= 1.0:
					_add(1.0)
			return
		"trim", "glaze":
			if auto:
				if kind() == "glaze" and choice == "":
					choice = _auto_glaze()
				hold(dt)
				if held >= float(WORK[kind()][0]):
					pressing = true
					release()
			return
	if auto:
		var w: Array = WORK[kind()]
		if kind() == "wedge":
			feed(dt * float(w[2]), dt)
		else:
			_add(dt * float(w[2]) / float(w[0]))


func _auto_glaze() -> String:
	var g: Array = j.ware.glazes
	for id: Variant in g:
		if str(id) != "none":
			return str(id)
	return "none"


func _add(dp: float) -> void:
	progress = minf(1.0, progress + dp)
	if kind() == "wedge":
		var n := int(floorf(progress * float(WORK.wedge[0]) + 1e-6))
		while _pushes < n:
			_pushes += 1
			pushed.emit(_pushes)
	if progress >= 1.0:
		_complete()


func _complete() -> void:
	var d := data()
	match kind():
		"dig":
			j.ware.clay.red = int(j.ware.clay.get("red", 0)) + _handfuls()
		"wedge":
			j.ware.clay[str(piece.clay)] = maxi(0, int(j.ware.clay.get(str(piece.clay), 0)) - _handfuls())
			piece.air = 0.0  # eight slow pushes always get the air out
			piece.id = _new_id()
			piece.state = "wet"
			(j.ware.pieces as Array).append(piece)
		"throw":
			var s := shape.duplicate()
			if form == "gaiwan":
				piece.parts[part()] = s
				if part() == "body":
					piece.shape = s
			else:
				piece.shape = s
		"trim":
			piece.foot = clampf(held / float(d.trim.minigame.safe_until), 0.15, 1.0)
		"dry":
			piece.dry = choice if choice != "" else "shade"
			piece.state = "drying"
			for c: Dictionary in d.drying.choices:
				if c.id == piece.dry:
					piece.ready = int(j.garden.day) + int(c.days)
		"glaze":
			piece.glaze = choice if choice != "" else "none"
			piece.dip = held if piece.glaze != "none" else 0.0
			piece.state = "glazed"
		"kiln":
			piece.kiln = {"chamber": choice, "stoke": snappedf(in_band / float(WORK.kiln[0]), 0.01)}
			piece.state = "cooling"
			piece.ready = int(j.garden.day) + int(d.kiln.cool.days)
			(j.ware.kiln.loaded as Array).append(piece.id)
		"open":
			var r := PotteryKiln.fire(piece)
			if r.result == "burst":
				r.result = "crack"  # owner 2027-01-01 (차는 힐링, 실패 벌칙 없음): a burst draw comes out as a fine crack, still a bowl. tea_data says burst → shards; lead to confirm
			piece.result = r.result
			piece.marks = r.marks
			piece.shape.warp = r.warp
			piece.state = "shards" if r.result == "burst" else "on_shelf"
			j.ware.kiln.loaded = (j.ware.kiln.loaded as Array).filter(func(id: Variant) -> bool: return id != piece.id)
			j.ware.kiln.fired = int(j.ware.kiln.fired) + 1
	index += 1
	piece.step = index
	if index >= steps.size():
		done = true
		save_requested.emit()
		finished.emit(piece)
		return
	save_requested.emit()
	if _waiting():
		waiting.emit(str(piece.state), wait_day)
		return
	_begin()


func _begin() -> void:
	progress = 0.0
	held = 0.0
	pressing = false
	_pushes = 0
	in_band = 0.0
	glow = 0.6
	choice = ""
	coal = kind() == "kiln" and CharcoalKiln.spend(j)  # issue 4
	if kind() == "throw":
		shape = {"height": 0.0, "wall": 1.0, "flare": 0.0, "warp": 0.0}
	if kind() == "glaze" and (j.ware.glazes as Array).size() <= 1:
		choice = "none"
		_add(1.0)  # ponytail: nothing to dip into yet (only 'none'); the glaze step passes by itself
		return
	step_started.emit(kind(), index)


func _new_id() -> String:
	var n := 1
	for p: Variant in j.ware.pieces:
		if p is Dictionary:
			n = maxi(n, str(p.get("id", "w0")).trim_prefix("w").to_int() + 1)
	return "w%d" % n


## After the wait: the garden day this piece can go on (drying 1–2 days, cooling 1 day).
func ready_day() -> int:
	return wait_day
