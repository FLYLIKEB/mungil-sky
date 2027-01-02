# autoplay-story stage18: the story's order and conditions, read from acts.json (00-spine 9-1). No original function.
class_name Acts
extends RefCounted
## Every gate is a list of words (acts.json "_"), all must hold. Only the save is read (j), plus the
## island 문길 stands on for "ground g". Era: the highest era whose close holds (an old save infers it).

const DATA := "res://systems/story/acts.json"
static var data: Dictionary = {}


static func _load() -> Dictionary:
	if data.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		data = d if d is Dictionary else {"_broken": true}
	return data


## acts.json section[key] as a condition list, or null when the file does not gate it.
static func gate(section: String, key: String = "") -> Variant:
	var s: Variant = _load().get(section)
	if key == "":
		return s if s is Array else null  # a top-level gate (letter, cloud)
	if s is Dictionary and (s as Dictionary).get(key) is Array:
		return s[key]
	return null


static func has(section: String, key: String) -> bool:
	return gate(section, key) != null


## section[key] holds (true when the file does not gate it).
static func open(j: Dictionary, section: String, key: String, ground := -99) -> bool:
	var g: Variant = gate(section, key)
	return g == null or ok(j, g as Array, ground)


## stage21b (91-time-of-day): the time a story step plays at, by its opening key ("meet yeoni.3", "letter",
## "scene crossing", "cloud") or a place ("ground 3", the 빈 다실): "저녁", "밤", "새벽", or "" (the day).
static func time(key: String) -> String:
	return str((_load().get("time", {}) as Dictionary).get(key, ""))


## The n-th meeting (1-based) of cast person id may be heard now.
static func meet(j: Dictionary, id: String, n: int, ground := -99) -> bool:
	return open(j, "meet", "%s.%d" % [id, n], ground)


## A talk line ("=화자　원문", the lines.json key) or a scene ("scene.<id>") the story leaves out:
## acts.json skip_lines (cut), or moved_from (it now plays at another time, not here).
static func skip(key: String) -> bool:
	var d := _load()
	return (d.get("skip_lines", []) as Array).has(key) or (d.get("moved_from", {}) as Dictionary).has(key)


## Screen text the story hides ("") or renames (acts.json screen, keyed by what the code wrote).
static func screen(text: String) -> String:
	var s: Variant = (_load().get("screen", {}) as Dictionary).get(text)
	return s if s is String else text


## The button the autoplay presses in id's choice (0 = the first).
static func choose(id: String) -> int:
	var c: Variant = _load().get("choose", {})
	return int((c as Dictionary).get(id, 0)) if c is Dictionary else 0


static func era(j: Dictionary) -> int:
	var e := maxi(1, int(j.get("era", 1)) if j.get("era") is float or j.get("era") is int else 1)
	var eras: Variant = _load().get("eras", {})
	if eras is Dictionary:
		for k: String in eras:
			if k.is_valid_int() and int(k) > e and ok(j, eras[k] as Array, -99, false):
				e = int(k)
	return e


static func ok(j: Dictionary, conds: Array, ground := -99, with_era := true) -> bool:
	for c: Variant in conds:
		if not holds(j, str(c), ground, with_era):
			return false
	return true


static func holds(j: Dictionary, cond: String, ground := -99, with_era := true) -> bool:
	if cond.begins_with("not "):
		return not holds(j, cond.substr(4), ground, with_era)
	var w := cond.split(" ")
	var a := w[1] if w.size() > 1 else ""
	var n := int(w[2]) if w.size() > 2 and w[2].is_valid_int() else 1
	match w[0]:
		"era":
			return with_era and era(j) >= int(a)
		"heard":
			var h: Variant = j.get("castHeard")
			return h is Dictionary and int((h as Dictionary).get(a, 0)) >= n
		"seen":
			return _in(j, "storySeen", a)
		"duel":
			return _in(j, "duels", a)
		"memory":
			return _in(j, "memories", a)
		"quest":
			return _in(j, "questStarted", a)
		"quest_done":
			return _in(j, "questDone", a)
		"build":
			return int(j.get("build", 0)) >= int(a)
		"cups":
			return float(j.get("cups", 0)) >= float(a)
		"truce":
			return str(j.get("truce", "")) == a
		"flag":
			return Tour._t(j.get(a))
		"ride":
			return j.get("ride") is Dictionary and bool((j.ride as Dictionary).get("opened", false))
		"ground":
			return ground == -2 or ground == int(a)  # -2: any island (tools/acts_check.gd). stage20: -1 is the air, not any
		"air":
			return ground == -2 or ground == -1  # stage20: on the wing between islands (묵-2's pages)
		"has":
			return Tour._flag(j, a, w[2] if w.size() > 2 else "")  # stage20: a dict flag, "has questTea 1"
		"sea":
			var s: Variant = j.get("sea")
			var q: Variant = (s.get("quests", {}) as Dictionary).get(a) if s is Dictionary and s.get("quests") is Dictionary else null
			if not q is Dictionary:
				return false
			if w.size() > 2 and w[2] == "done":
				return bool(q.get("done", false))
			return q.get("got") is Array and (q.got as Array).size() >= (int(w[3]) if w.size() > 3 else 1)
	push_warning("Acts: unknown condition " + cond)
	return false


static func _in(j: Dictionary, key: String, id: String) -> bool:
	var d: Variant = j.get(key)
	return d is Dictionary and Tour._t((d as Dictionary).get(id))


## stage20a: how far the save is along order.steps (00-spine 9장) and what it waits on: [closed steps, scene, close,
## what its key still lacks]. The step named is the first open one not yet closed (the autoplay's next job); when none
## is open, the first unclosed one and its key's missing words. [closed, "", "", []] when all are closed.
static func waiting(j: Dictionary, ground := -99) -> Array:
	var o: Variant = _load().get("order", {})
	var steps: Array = (o as Dictionary).get("steps", []) if o is Dictionary else []
	var closed := 0
	var first: Array = []
	var ready: Array = []
	for s: Array in steps:
		var close := str(s[2]) if s.size() > 2 else ""
		if close == "" or holds(j, close, ground):
			closed += 1 if close != "" else 0
			continue
		var key := str(s[1])
		var w := key.split(" ")
		var g: Variant = null if key == "-" else (gate(w[0]) if w.size() == 1 else gate(w[0], w[1]))
		var unmet: Array = []
		for c: Variant in (g as Array if g is Array else []):
			if not holds(j, str(c), ground):
				unmet.append(str(c))
		if first.is_empty():
			first = [str(s[0]), close, unmet]
		if ready.is_empty() and unmet.is_empty():
			ready = [str(s[0]), close, unmet]
	var pick := ready if not ready.is_empty() else first
	return [closed] + (pick if not pick.is_empty() else ["", "", []])
