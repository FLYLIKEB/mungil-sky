# autoplay-story stage18: acts.json against the story's order (00-spine 9장). Headless, a second or two:
#   godot --headless --path . -s tools/acts_check.gd -- --spine=<00-spine.md>
# 1. Walks acts.json order.steps on an empty save: each step's gate is open when its turn comes, and no
#    step of a later era is open before its era. 2. Every cast.json meeting is in the meet table.
# 3. The main-line scene numbers run in the spine's order (9장 lists). Prints ACTS OK or the failures.
extends SceneTree

var fails: Array[String] = []


func _initialize() -> void:
	var d := Acts._load()
	var steps: Array = d.order.steps
	var j := {}
	# the era each step is reached in
	var at_era: Array[int] = []
	for s: Array in steps:
		at_era.append(Acts.era(j))
		_apply(j, str(s[2]))
	j = {}
	for i in steps.size():
		var s: Array = steps[i]
		if str(s[1]) != "-" and not _open(j, str(s[1])):
			fails.append("닫혀 있음: %s (%s), 시대 %d" % [s[0], s[1], Acts.era(j)])
		for k in range(i + 1, steps.size()):
			if at_era[k] > Acts.era(j) and str(steps[k][1]) != "-" and _open(j, str(steps[k][1])):
				fails.append("먼저 열림: %s (%s)가 시대 %d의 %s 때" % [steps[k][0], steps[k][1], Acts.era(j), s[0]])
		_apply(j, str(s[2]))
	print("ACTS 끝 시대 ", Acts.era(j))
	_meetings(d)
	_spine(steps)
	_lines(d)
	if fails.is_empty():
		print("ACTS OK ", steps.size(), " steps")
	for f in fails:
		print("ACTS FAIL ", f)
	quit(0 if fails.is_empty() else 1)


func _open(j: Dictionary, key: String) -> bool:
	var w := key.split(" ")
	if w.size() == 1:
		return Acts.ok(j, Acts.gate(w[0]) as Array, -1)
	if w[0] == "meet":
		return Acts.meet(j, w[1].get_slice(".", 0), int(w[1].get_slice(".", 1)), -1)
	if not Acts.has(w[0], w[1]):
		fails.append("표에 없는 열쇠: " + key)
		return false
	return Acts.open(j, w[0], w[1], -1)


func _apply(j: Dictionary, eff: String) -> void:
	if eff == "":
		return
	var w := eff.split(" ")
	match w[0]:
		"heard":
			if not j.get("castHeard") is Dictionary:
				j.castHeard = {}
			j.castHeard[w[1]] = int(w[2])
		"quest", "quest_done", "memory", "seen", "duel":
			var key: String = {"quest": "questStarted", "quest_done": "questDone", "memory": "memories", "seen": "storySeen", "duel": "duels"}[w[0]]
			if not j.get(key) is Dictionary:
				j[key] = {}
			j[key][w[1]] = true
		"build":
			j.build = int(w[1])
		"cups":
			j.cups = int(w[1])
		"truce":
			j.truce = w[1]
		"ride":
			j.ride = {"opened": true}
		"sea":
			j.sea = {"quests": {w[1]: {"got": range(int(w[3])), "done": false}}}
		_:
			fails.append("모르는 결과: " + eff)


func _meetings(d: Dictionary) -> void:
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Cast.DATA))
	var seen := {}
	for p: Dictionary in cast.people:
		if seen.has(p.id):
			continue
		seen[p.id] = true
		for n in range(1, (p.talk as Array).size() + 1):
			var k := "%s.%d" % [p.id, n]
			if not (d.meet as Dictionary).has(k) and not str(p.id) in ["potter", "monk", "merchant"]:  # these three follow their island's quest/memory
				fails.append("만남 표에 없음: " + k)


## The steps' main-line numbers (1-2, 빈-1, …) in the order 00-spine 9장 lists them.
func _spine(steps: Array) -> void:
	var path := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--spine="):
			path = a.substr(8)
	var text := FileAccess.get_file_as_string(path) if path != "" else ""
	var a0 := text.find("1. **불**", text.find("## 9. 정본 순서"))  # the six lists (the note above them names 2-2 early)
	var a1 := text.find("**곁줄기 파일**")
	if a0 < 0 or a1 < 0:
		print("ACTS 00-spine 없음: 순서 대조는 건너뜀")
		return
	var part := text.substr(a0, a1 - a0)
	var re := RegEx.create_from_string("(?<![0-9-])([1-6]|빈)-([0-9]+)")
	var pos := {}
	for m: RegExMatch in re.search_all(part):
		if not pos.has(m.get_string()):
			pos[m.get_string()] = m.get_start()
	var last := -1
	var last_name := ""
	for s: Array in steps:
		var m := re.search(str(s[0]))
		if m == null or m.get_start() != 0:
			continue
		if not pos.has(m.get_string()):
			fails.append("정본에 없는 장면: " + str(s[0]))
			continue
		if int(pos[m.get_string()]) < last:
			fails.append("순서가 정본과 다름: %s 가 %s 뒤" % [s[0], last_name])
		last = int(pos[m.get_string()])
		last_name = str(s[0])
	print("ACTS 정본 대조 ", pos.size(), " 장면 번호")


## 4. Every cut, moved or hidden line still names a line the game has (so a text change in the code shows here).
func _lines(d: Dictionary) -> void:
	var scenes: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenes.json"))
	var code := FileAccess.get_file_as_string("res://systems/story/quest_talk.gd")
	var keys: Array = (d.get("skip_lines", []) as Array).duplicate()
	keys.append_array((d.get("moved_from", {}) as Dictionary).keys())
	for k: String in keys:
		if k == "_":
			continue
		var cut := k.find("　")
		var found := (scenes as Dictionary).has(k.substr(6)) if k.begins_with("scene.") else cut > 1 and code.contains('"%s"' % k.substr(cut + 1)) and code.contains('"%s"' % k.substr(1, cut - 1))
		if not found:
			fails.append("없는 줄: " + k)
	for k: String in d.get("screen", {}):
		if k != "_" and not code.contains('"%s"' % k):
			fails.append("없는 화면 글: " + k)
	var drafts: Dictionary = d.get("new_lines", {})
	print("ACTS 줄 뺌 %d · 옮김 %d · 화면 글 %d · 새 줄 %d" % [(d.get("skip_lines", []) as Array).size(), keys.size() - (d.get("skip_lines", []) as Array).size() - 1, (d.get("screen", {}) as Dictionary).size() - 1, drafts.size() - 1])
