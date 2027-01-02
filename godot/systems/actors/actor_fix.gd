# New (actor-studio, 2027-01-02): no original function. The 인물관's layer of the owner's corrections.
class_name ActorFix
extends RefCounted
## Every posable thing has one definition, data/actors/<id>.json: name, kind, model, joints (common name ->
## the model's node, its limits), states, moods. The pose is two layers: what the formula made (HeroRig.update,
## VistaTea.kettle_pose) + the owner's correction, which lives only in a data file:
##   {"states": {<state id>: {<joint>: [x, y, z degrees (, height m)]}}, "moods": {<mood id>: [6 values]}}
## No file or an empty one = the formula alone, exactly as before (apply() touches nothing then).
## Where the corrections come from (read every 0.5 s, like StoryLive and Tune):
##   web next to a studio server (serve_live.py): data/actors/<id>.json = studio-data/actors/<id>.json, saved by
##     the 인물관 (ETag, history); while the 인물관's stage is open, its unsaved draft (mgActors.draft) instead
##   desktop: --actors=<dir> (<dir>/<id>.json)
##   otherwise the build's copy, res://data/actors/fix/<id>.json (tools/web_export.sh copies the studio's in)

const DEFS := "res://data/actors/"
const BAKED := "res://data/actors/fix/"
const POLL := """
window.mgActors = window.mgActors || (() => {
  const s = { saved: {}, tags: {}, live: null, draft: null, rev: 0, cmd: '', out: '' }
  const pull = () => fetch('data/actors/?' + Date.now(), { cache: 'no-store' }).then((r) => (r.ok ? r.json() : null)).then(async (l) => {
    if (!Array.isArray(l)) { if (s.live !== false) { s.live = false; s.rev++ } return }
    let ch = s.live !== true; s.live = true
    for (const { name, etag } of l) { if (s.tags[name] === etag) continue
      const t = await fetch('data/actors/' + encodeURIComponent(name) + '.json?' + Date.now(), { cache: 'no-store' }).then((r) => (r.ok ? r.text() : null)).catch(() => null)
      if (t != null) { s.saved[name] = t; s.tags[name] = etag; ch = true } }
    for (const n of Object.keys(s.saved)) if (!l.some((x) => x.name === n)) { delete s.saved[n]; delete s.tags[n]; ch = true }
    if (ch) s.rev++
  }).catch(() => {})
  pull(); setInterval(pull, 500)
  s.text = () => JSON.stringify({ rev: s.rev, live: s.live, saved: s.saved, draft: s.draft })
  return s
})()
"""

static var enabled := true  # tools/actor_fix_check.gd: off = the formula alone (the before picture)
static var _defs: Dictionary = {}   # id -> definition
static var _fix: Dictionary = {}    # id -> {states, moods} in use now
static var _saved: Dictionary = {}  # id -> the saved layer (file), kept under a draft
static var _draft: Dictionary = {}  # id -> the stage's unsaved layer
static var _rev := -1
static var _next := 0
static var _dir := ""
static var _started := false
static var _stamp: Dictionary = {}  # desktop: path -> modified time


## Every definition in data/actors (a new file shows in the 인물관's list by itself).
static func defs() -> Dictionary:
	if _defs.is_empty():
		for f: String in DirAccess.get_files_at(DEFS):
			if f.ends_with(".json"):
				var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFS + f))
				if d is Dictionary and (d as Dictionary).has("id"):
					_defs[str(d.id)] = d
	return _defs


static func def(id: String) -> Dictionary:
	return defs().get(id, {})


## This state's corrections: {joint: [x, y, z(, h)]} (empty = none).
static func pose(id: String, state: String) -> Dictionary:
	if not enabled:
		return {}
	_pull()
	var s: Variant = (_fix.get(id, {}) as Dictionary).get("states", {})
	return (s as Dictionary).get(state, {}) if s is Dictionary else {}


## The mood's six values (definition, or the owner's); fallback when the definition has none.
static func mood(id: String, name: String, fallback: Array) -> Array:
	if enabled:
		_pull()
		var m: Variant = (_fix.get(id, {}) as Dictionary).get("moods", {})
		if m is Dictionary and (m as Dictionary).get(name) is Array and ((m as Dictionary)[name] as Array).size() == 6:
			return (m as Dictionary)[name]
	for d: Dictionary in def(id).get("moods", []):
		if str(d.id) == name:
			return d.v
	return fallback


## Joint key -> node, by the definition's paths resolved with `find` (path -> Node3D or null).
static func bind(id: String, find: Callable) -> Dictionary:
	var out := {}
	var joints: Dictionary = def(id).get("joints", {})
	for k: String in joints:
		var n: Variant = find.call(str((joints[k] as Dictionary).node))
		if n is Node3D:
			out[k] = n
	return out


## The correction on top of the formula's pose, which is already on the nodes. A joint turns by its
## offset, held inside its limits (a limit never pulls back what the formula did itself); a zero
## offset leaves the node untouched, so an empty layer is the formula alone, bit for bit.
## Returns [[node, its transform before]]: put them back before the next formula step, so a formula
## that eases from last frame's value (HeroRig's lean) eases from its own pose, not the corrected one.
static func apply(id: String, state: String, nodes: Dictionary) -> Array:
	var undo: Array = []
	var fix := pose(id, state)
	if fix.is_empty():
		return undo
	var joints: Dictionary = def(id).get("joints", {})
	for k: String in fix:
		var n: Node3D = nodes.get(k)
		var off: Variant = fix[k]
		if n == null or not off is Array or (off as Array).size() < 3 or not joints.has(k):
			continue
		undo.append([n, n.transform])
		turn(n, off, joints[k])
	return undo


## apply()'s undo list back on the nodes.
static func restore(undo: Array) -> void:
	for u: Array in undo:
		(u[0] as Node3D).transform = u[1]
	undo.clear()


static func turn(n: Node3D, off: Array, joint: Dictionary) -> void:
	var d := Vector3(float(off[0]), float(off[1]), float(off[2]))
	var h := float(off[3]) if off.size() > 3 else 0.0
	if d == Vector3.ZERO and h == 0.0:
		return
	var lim: Array = joint.get("limit", [])
	var before := n.transform
	if d != Vector3.ZERO:
		var e := n.rotation
		var want := e + d * (PI / 180.0)
		for a in 3:
			if lim.size() == 3:
				var lo := minf(deg_to_rad(float(lim[a][0])), e[a])
				var hi := maxf(deg_to_rad(float(lim[a][1])), e[a])
				want[a] = clampf(want[a], lo, hi)
		n.rotation = want
	var piv: Variant = joint.get("pivot")
	if piv is Array:  # a hinge off the node's origin (the kettle's bail turns on its lugs)
		var p := Vector3(float(piv[0]), float(piv[1]), float(piv[2]))
		n.position += before.basis * p - n.basis * p
	if h != 0.0:
		var mv: Array = joint.get("move", [-1.0, 1.0])
		n.position.y += clampf(h, float(mv[0]), float(mv[1]))


## Stage only (the 인물관): the unsaved layer for one actor ({} = none: the saved file again).
static func set_draft(id: String, layer: Variant) -> void:
	if layer is Dictionary and not (layer as Dictionary).is_empty():
		_draft[id] = layer
	else:
		_draft.erase(id)
	_mix(id)


static func _mix(id: String) -> void:
	if _draft.has(id):
		_fix[id] = _draft[id]
	elif _saved.has(id):
		_fix[id] = _saved[id]
	else:
		_fix.erase(id)


static func _pull() -> void:
	var now := Time.get_ticks_msec()
	if now < _next:
		return
	_next = now + 500
	if not _started:
		_started = true
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--actors="):
				_dir = a.substr(9)
		if OS.has_feature("web"):
			JavaScriptBridge.eval(POLL, true)
		_baked()
	if OS.has_feature("web"):
		var rev := int(JavaScriptBridge.eval("mgActors.rev", true))
		if rev == _rev:
			return
		_rev = rev
		var got: Variant = JSON.parse_string(str(JavaScriptBridge.eval("mgActors.text()", true)))
		if not got is Dictionary:
			return
		if got.live == true:  # a studio server: its files are the layer (a missing file = no corrections)
			_saved.clear()
			for k: String in (got.saved as Dictionary):
				var d: Variant = JSON.parse_string(str(got.saved[k]))
				if d is Dictionary:
					_saved[k] = d
		elif got.live == false:
			_baked()
		for k: String in defs():
			_mix(k)
	elif _dir != "":
		for k: String in defs():
			var p := _dir.path_join(k + ".json")
			var m := FileAccess.get_modified_time(p) if FileAccess.file_exists(p) else 0
			if m == int(_stamp.get(p, -1)):
				continue
			_stamp[p] = m
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p)) if m > 0 else null
			if d is Dictionary:
				_saved[k] = d
			else:
				_saved.erase(k)
			_mix(k)


static func _baked() -> void:
	_saved.clear()
	if _dir == "":
		for k: String in defs():
			var p := BAKED + k + ".json"
			if FileAccess.file_exists(p):
				var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
				if d is Dictionary:
					_saved[k] = d
	for k: String in defs():
		_mix(k)


## Tools: a layer straight in (tools/actor_fix_check.gd), or {} to clear it.
static func set_saved(id: String, layer: Dictionary) -> void:
	_pull()
	if layer.is_empty():
		_saved.erase(id)
	else:
		_saved[id] = layer
	_mix(id)
