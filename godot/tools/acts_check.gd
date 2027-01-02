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
	_reach(d, steps)
	if fails.is_empty():
		print("ACTS OK ", steps.size(), " steps")
	for f in fails:
		print("ACTS FAIL ", f)
	quit(0 if fails.is_empty() else 1)


func _open(j: Dictionary, key: String) -> bool:
	var w := key.split(" ")
	if w.size() == 1:
		return Acts.ok(j, Acts.gate(w[0]) as Array, -2)
	if w[0] == "meet":
		return Acts.meet(j, w[1].get_slice(".", 0), int(w[1].get_slice(".", 1)), -2)
	if not Acts.has(w[0], w[1]):
		fails.append("표에 없는 열쇠: " + key)
		return false
	return Acts.open(j, w[0], w[1], -2)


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


const SPINE := "/Users/jwp/Developer-Previews/mungil-godot/reference/story/scenes/00-spine.md"


## The steps' main-line numbers (1-2, 빈-1, …) in the order 00-spine 9장 lists them.
func _spine(steps: Array) -> void:
	var path := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--spine="):
			path = a.substr(8)
	if path == "":  # stage20a: no --spine (the lead's folder): the studio copy beside godot/, then the studio itself
		for c: String in [ProjectSettings.globalize_path("res://").path_join("../reference/story/scenes/00-spine.md").simplify_path(), SPINE]:
			if FileAccess.file_exists(c):
				path = c
				break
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
		var found := (scenes as Dictionary).has(k.substr(6)) if k.begins_with("scene.") else k.begins_with("npc.") or (cut > 1 and code.contains('"%s"' % k.substr(cut + 1)) and code.contains('"%s"' % k.substr(1, cut - 1)))  # npc.x.n: the story room's (lines.json), not in code
		if not found:
			fails.append("없는 줄: " + k)
	for k: String in d.get("screen", {}):
		if k != "_" and not code.contains('"%s"' % k):
			fails.append("없는 화면 글: " + k)
	var drafts: Dictionary = d.get("new_lines", {})
	var says: Dictionary = d.get("say", {})
	for k: String in says:  # stage20: every caption's line is a draft id, a story-room id, or words the code has
		if k == "_":
			continue
		for it: String in says[k].lines:
			var cut := it.find("　")
			if not (drafts.has(it) or it.begins_with("npc.") or (cut > 0 and code.contains(it.substr(cut + 1)))):
				fails.append("자막 줄이 없음: %s %s" % [k, it])
	for k: String in d.get("titles", {}):
		if k != "_" and not (scenes as Dictionary).has(k):
			fails.append("제목 장면이 없음: " + k)
	print("ACTS 자막 %d · 장 제목 %d" % [says.size() - 1, (d.get("titles", {}) as Dictionary).size() - 1])
	var opens := {}
	for st: Array in ((d.get("order", {}) as Dictionary).get("steps", []) as Array):
		opens[str(st[1])] = true
	var words := {"저녁": 0, "밤": 0, "새벽": 0}
	for k: String in d.get("time", {}):  # stage21b: each time key is a step's opening key (or a place), each value a known time
		if k == "_":
			continue
		var w := str(d.time[k])
		if not words.has(w):
			fails.append("모르는 때: %s %s" % [k, w])
		else:
			words[w] += 1
		if not (opens.has(k) or k.begins_with("ground ")):
			fails.append("때의 열쇠가 순서에 없음: " + k)
	print("ACTS 때 저녁 %d · 밤 %d · 새벽 %d" % [words["저녁"], words["밤"], words["새벽"]])
	print("ACTS 줄 뺌 %d · 옮김 %d · 화면 글 %d · 새 줄 %d" % [(d.get("skip_lines", []) as Array).size(), keys.size() - (d.get("skip_lines", []) as Array).size() - 1, (d.get("screen", {}) as Dictionary).size() - 1, drafts.size() - 1])


## 5. stage20a: each step's close against what the autoplay's lap can do to make it (TourTable.ROWS, after the
## chapter): the island it is made on has a row that does it, and a sea errand's row is open by then (its giver's
## quest done first). Names each step no row can reach. Static: a row dropped while running (a failed dive, a
## timeout) is not seen here; the run's "막힘" line (soljae _stuck_watch) shows those.
func _reach(d: Dictionary, steps: Array) -> void:
	var sea: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/sea_quests.json")) as Dictionary).quests
	var duels: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://systems/duels.json"))  # CombatTurn.DATA (the class needs the game's autoloads)
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Cast.DATA))
	var lap := {}  # island -> labels the lap has there ("" = the original errands: 이야기, 답례, 찻길의 기억, 재건)
	for r: Array in TourTable.ROWS:
		var on: Array = lap.get_or_add(int(r[1]), [])
		on.append_array(r[3] if not (r[3] as Array).is_empty() else [""])
	var home := {}  # cast id -> island (nearest island centre to where they stand)
	for p: Dictionary in cast.people:
		if home.has(p.id) or not p.has("x"):
			continue
		var best := 0
		for i in Terrain.ISLANDS.size():
			var c := Terrain.island(i)
			if Vector2(float(p.x) - c.x, float(p.z) - c.z).length() < Vector2(float(p.x) - Terrain.island(best).x, float(p.z) - Terrain.island(best).z).length():
				best = i
		home[p.id] = best
	var after := {}
	var after_at: Dictionary = _const("res://systems/tour/tour_animals.gd", "AFTER")
	for g: int in after_at:
		after[after_at[g][0]] = g
	var sea_ids: Dictionary = _const("res://systems/tour/tour_animals.gd", "SEA_IDS")
	var order: Array = _const("res://systems/tour/tour_cast.gd", "ORDER")
	var j := {}
	var n := 0
	for s: Array in steps:
		var close := str(s[2])
		var w := close.split(" ")
		var why := ""
		match w[0] if close != "" else "":
			"sea":
				var key := ""
				for k: String in sea_ids:
					if sea_ids[k] == w[1] and (key == "" or sea[w[1]].name == k):
						key = k
				var q: Dictionary = sea[w[1]]
				var row := TourTable.ROWS.filter(func(r: Array) -> bool: return r[6] == "sea:" + key and int(r[1]) == int(q.giver))
				if row.is_empty():
					why = "섬 %d에 바다 의뢰 줄(sea:%s) 없음" % [int(q.giver), key]
				elif not Acts.holds(j, "quest_done %d" % int(q.opens), -2):
					why = "바다 의뢰를 여는 섬 %d의 의뢰가 이때 아직 안 끝남" % int(q.opens)
			"heard":
				var who := w[1]
				if not (who in order or after.has(who) or who in ["rower", "letter", "sixth"]):
					why = "%s(섬 %d)의 만남을 여는 투어 줄 없음" % [who, int(home.get(who, -1))]
			"quest", "quest_done", "memory":
				if not lap.has(int(w[1])):
					why = "섬 %s에 들르는 줄 없음" % w[1]
			"build":
				if not lap.has(3):
					why = "빈 다실에 들르는 줄 없음"
			"duel":
				var g := int((duels.get(w[1], {}) as Dictionary).get("island", -1))
				if not lap.has(g):
					why = "대련 %s의 섬 %d에 들르는 줄 없음" % [w[1], g]
			"seen":
				for c: Variant in (Acts.gate("scene", w[1]) if Acts.has("scene", w[1]) else []):
					if str(c).begins_with("ground ") and not lap.has(int(str(c).substr(7))):
						why = "장면 %s의 섬 %s에 들르는 줄 없음" % [w[1], str(c).substr(7)]
		if why != "":
			fails.append("길 없음: %s (%s): %s" % [s[0], close, why])
		elif close != "":
			n += 1
		_apply(j, close)
	print("ACTS 길 %d 단계 (투어 줄로 닿음)" % n)


## A one-line const of a game script, read from its text (TourAnimals and TourCast need the game's autoloads to load).
func _const(path: String, name: String) -> Variant:
	var src := FileAccess.get_file_as_string(path)
	var at := src.find("const %s := " % name)
	if at < 0:
		fails.append("%s 에 %s 없음" % [path, name])
		return {}
	var start := at + ("const %s := " % name).length()
	var v: Variant = str_to_var(src.substr(start, src.find("\n", start) - start))
	if v == null:
		fails.append("%s 의 %s 를 읽지 못함" % [path, name])
		return {}
	return v
