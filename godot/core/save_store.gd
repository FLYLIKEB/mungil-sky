extends Node
## SaveStore: the web game's save, same JSON (main.js save(), save-guard.js).
## Key "mungil.tea.v2", version 2. Never overwrites a save that changed on
## disk since we last read or wrote it (main.js `writable`).

const SLOT := "mungil.tea.v2"
const PATH := "user://mungil.tea.v2.json"
const IMPORT_PATH := "user://import/mungil.tea.v2.json"

var writable: Variant = null  # the raw text we expect on disk; null = autosave stopped
signal stopped(reason: String)


## save-guard.js inspectSave: {raw, data} or {} when the save is damaged.
static func inspect(raw: Variant) -> Dictionary:
	if raw == null:
		return {"raw": null, "data": null}
	var d: Variant = JSON.parse_string(str(raw))
	if not d is Dictionary:
		return {}
	var j: Variant = d.get("j")
	if not j is Dictionary:
		return {}
	var island := func(i: Variant) -> bool: return (i is float or i is int) and float(i) == floorf(float(i)) and float(i) >= 0.0 and float(i) < 6.0
	var finite := func(v: Variant) -> bool: return (v is float or v is int) and is_finite(float(v))
	var foes: Variant = j.get("foes")
	var felled: Variant = j.get("felled")
	var regrow: Variant = j.get("regrow")
	if float(d.get("version", 0)) != 2.0 or not island.call(d.get("home")) or not island.call(d.get("stage")) or float(d.get("stage")) > 3.0:
		return {}
	if not finite.call(d.get("elapsed")) or float(d.get("elapsed")) < 0.0 or not finite.call(d.get("hour")):
		return {}
	if not foes is Array or (foes as Array).size() != 6 or not felled is Array or not regrow is Array or (regrow as Array).size() != 6:
		return {}
	for f: Variant in foes:
		if not f is Dictionary or not (finite.call(f.get("x")) and finite.call(f.get("z")) and finite.call(f.get("hp"))):
			return {}
	for v: Variant in felled:
		if not ((v is float or v is int) and float(v) == floorf(float(v))):
			return {}
	for v: Variant in regrow:
		if not finite.call(v):
			return {}
	for k: String in ["hp", "cups", "build", "leaves", "water", "timber", "kills"]:
		if not finite.call(j.get(k)):
			return {}
	var party: Variant = d.get("party")
	if d.has("party") and not (party is Dictionary and party.get("enabled") is bool):
		return {}
	if d.has("split") and not d.get("split") is bool:
		return {}
	return {"raw": raw, "data": d}


func read_raw() -> Variant:
	if FileAccess.file_exists(PATH):
		return FileAccess.get_file_as_string(PATH)
	return _adopt_web_save()


## First run only: bring over the browser save without ever writing to it.
func _adopt_web_save() -> Variant:
	var raw: Variant = null
	if OS.has_feature("web"):
		raw = JavaScriptBridge.eval("localStorage.getItem('%s')" % SLOT, true)
	elif FileAccess.file_exists(IMPORT_PATH):
		raw = FileAccess.get_file_as_string(IMPORT_PATH)
	if raw == null or inspect(raw).get("data") == null:
		return null
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(str(raw))
	return raw


func read() -> Dictionary:
	var raw: Variant = read_raw()
	var r := inspect(raw)
	if not r.is_empty():
		writable = raw
		if r.data is Dictionary:
			GardenState.fill(r.data.j)  # garden fields: only missing keys are added (tea-garden.md §9)
	return r


## Same rule as main.js: if the file changed under us, stop autosaving.
func write(data: Dictionary) -> bool:
	if writable == null:
		return false
	var now: String = FileAccess.get_file_as_string(PATH) if FileAccess.file_exists(PATH) else ""  # begin_fresh() expects "" for no file
	if now != str(writable):
		writable = null
		stopped.emit("저장 내용이 바뀌어 자동 저장을 멈췄습니다")
		return false
	var raw := JSON.stringify(data, "", false, true)  # full precision: keeps original floats (elapsed, foes) as the web wrote them
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		stopped.emit("저장할 수 없습니다. 기존 저장을 확인해 주세요")
		return false
	f.store_string(raw)
	f.close()
	writable = raw
	return true


## A fresh game with no save on disk may start writing.
func begin_fresh() -> void:
	writable = FileAccess.get_file_as_string(PATH) if FileAccess.file_exists(PATH) else null
	if writable == null:
		writable = ""
