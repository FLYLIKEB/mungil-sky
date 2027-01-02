class_name Narrative
extends RefCounted
## narrative.js: chapter captions (#teaStory) read aloud through Audio, and the
## objective line under them. Scene text: data/scenes.json (narrative.js scenes).

var scenes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/scenes.json"))
var journey: Variant = null
var seen: Dictionary = {}
var queue: Array[String] = []
var current := ""
var reading: Dictionary = {}
var left := 0.0
var target := ""
var chapter := ""
var built := 0
var _shown := false
var _screen := ""  # a freshly mounted page snapshot shows #teaStory with its own (old) text until narrative speaks


func _add(id: String, by_acts := false) -> void:
	if Acts.skip("scene." + id):
		return  # autoplay-story stage18: lines-polish CHANGES 4-1, a cut scene line
	if Acts.has("scene", id) and not by_acts:
		return  # autoplay-story stage18: a moved scene comes only at its acts.json time
	if not seen.has(id) and id != current and not queue.has(id):
		queue.append(id)


func _hide() -> void:
	if not reading.is_empty():
		Audio.pause(reading)
	if _shown:
		_shown = false
		Hud.put("teaStory", "hidden", true)


## narrative.js objective(). ponytail: questHint (quests.js) is not ported, a
## started quest shows "" until the quests bundle lands.
static func objective(p: Player, j: Dictionary) -> String:
	var done: Dictionary = j.get("questDone", {}) if j.get("questDone") is Dictionary else {}
	var started: Dictionary = j.get("questStarted", {}) if j.get("questStarted") is Dictionary else {}
	var g := str(p.ground)
	if p.ground < 0:
		return "바람을 타고 섬 위의 금빛 표식으로" if p.glide else "백합을 펴고 섬으로 활공하기"
	if j.get("truce") == "drawn":
		return "손님과 대화해 칼 거두기"
	if j.get("truce") == "waiting":
		return "빈 다실 화로에서 차 다시 우리기"
	if j.get("finished", false) and j.get("style") == "open" and not j.get("introduced", false):
		if not j.has("promise"):
			return "긴 평상의 노인에게 이름 묻기"
		return "빈 사발을 들고 노인에게 돌아가기" if j.get("sharedTea", false) else "빈 다실 화로에서 노인에게 한 잔 더 내기"
	if started.get(g, false) and not done.get(g, false):
		return ""
	if j.get("finished", false):
		for i: int in [0, 1, 2, 4]:
			if not done.get(str(i), false):
				return ["솔재 · 차 상인의 장부 살피기", "이슬터 · 오리베의 잔 찾기", "솔바람뜰 · 도공의 사연 듣기", "", "약초섬 · 찻물에 비친 잔영 찾기"][i]
		return "기록에서 문길의 마지막 한 잔 읽기"
	if p.stage >= 3:
		return "다실 화로에서 첫 손님에게 차 내기" if int(j.get("build", 0)) == 3 else ["빈 다실 화로에서 마루 잇기", "빈 다실 화로에서 지붕 올리기", "화로에서 손님을 맞을 자리 고르기"][int(j.get("build", 0))]
	if p.ground == 4 or p.ground == 5:
		return "샘에서 찻잎을 따고 잔영과 대화하기" if p.ground == 4 else "돌샘에서 물을 떠서 솔바람뜰로 돌아가기"
	if p.ground == p.stage + 1:
		return ["이슬터의 나룻배 널빤지 찾기", "솔바람뜰의 그을린 문짝 찾기", "빈 다실의 마지막 들보 찾기"][p.stage]
	if p.stage == 0 and p.ground == 0 and not j.get("cups", 0) and not done.get("0", false):
		return "솔재 · 화로에서 첫 차 우리기" if j.get("leaves", 0) and j.get("water", 0) else "솔재 · 샘에서 찻잎과 물 얻기"
	return ["백합을 펴고 이슬터로", "솔바람뜰에서 도공의 흔적 찾기", "빈 다실에서 마지막 들보 찾기"][p.stage]


## narrative.js update(dt, p, j, mode, automatic).
func update(dt: float, p: Player, j: Dictionary, mode: String, automatic: bool) -> void:
	if Hud.current != _screen:
		_screen = Hud.current
		_shown = false
		Hud.put("teaStory", "hidden", true)
	if mode == "intro" or mode == "closet":
		_hide()
		return
	if not is_same(journey, j):
		var replay: bool = journey is Dictionary and journey.get("finished", false) and not j.get("storySeen") and p.stage == 0
		if not reading.is_empty():
			Audio.pause(reading)
		reading = {}
		journey = j
		var resumed: bool = j.get("storySeen") != null or p.stage > 0 or float(j.get("cups", 0)) > 0.0 or j.get("finished", false)
		if not j.get("storySeen") is Dictionary:
			j.storySeen = {}
		seen = j.storySeen
		queue.clear()
		current = ""
		chapter = ""
		built = int(j.get("build", 0))
		if not resumed:
			_add("repeat" if replay else "kettle")
	var i := p.ground
	var done: Dictionary = j.get("questDone", {}) if j.get("questDone") is Dictionary else {}
	var started: Dictionary = j.get("questStarted", {}) if j.get("questStarted") is Dictionary else {}
	var cups := float(j.get("cups", 0))
	if i != 0 and queue.has("map"):
		queue.erase("map")
	if i == 0 and p.stage == 0 and j.get("harvest", 0) and j.get("leaves", 0) and cups == 0.0:
		_add("map")
	if j.get("bridgeLily", false) and cups > 0.0 and i == 0:
		_add("lily")
	if cups > 0.0 and p.stage == 0 and i == 0:
		_add("border")
	if started.get("0", false) and i == 0:
		_add("road")
	if p.glide and p.stage == 0 and p.dest == 1 and cups == 0.0:
		_add("crossing")
	if i == 1 and not done.get("1", false): _add("oribe")
	if i == 1 and done.get("1", false): _add("green")
	if i == 1 and p.stage == 1: _add("war")
	if i == 2 and not done.get("2", false): _add("potter")
	if i == 2 and done.get("2", false): _add("clay")
	if i == 2 and p.stage == 2: _add("hands")
	if i == 5 and j.get("spring", false): _add("forest")
	if i == 4: _add("echo" if done.get("4", false) else "dream")
	if float(j.get("kills", 0)) == 1.0 and not j.get("finished", false): _add("sword")
	if i == 3 and not j.get("build", 0): _add("ruins")
	if built != int(j.get("build", 0)):
		built = int(j.get("build", 0))
		for k: String in ["floor", "roof", "ruins"]:
			queue.erase(k)
		_add(["ruins", "floor", "roof", "seat"][built])
	if j.get("finished", false) and j.has("promise") and queue.has("host"):
		queue.erase("host")
	if j.get("finished", false) and not j.get("introduced", false) and j.get("style") == "open" and not j.has("promise"):
		_add("host")
	if j.get("truce") == "drawn" or j.get("truce") == "waiting":
		_add("challenge")
	if j.get("introduced", false) and j.get("sharedTea", false) and not seen.has("challenge") and done.values().any(func(v: Variant) -> bool: return bool(v)):
		_add("shared")
	if j.get("introduced", false) or (j.get("finished", false) and j.get("style") == "quiet"):
		for k: String in ["name", "truth", "offer", "refusal"]:
			_add(k)
		if [0, 1, 2, 4].all(func(n: int) -> bool: return done.get(str(n), false)):
			_add("together")
	for k: String in Acts._load().get("scene", {}):  # stage18: the moved scenes (crossing, green, ruins, floor, sword)
		if k != "_" and Acts.open(j, "scene", k, i):
			_add(k, true)
	target = objective(p, j)
	var foes: Array = j.get("foes", []) if j.get("foes") is Array else []
	var fighting: bool = i >= 0 and i < foes.size() and foes[i] is Dictionary and foes[i].get("active", false)
	if mode != "play" or str(j.get("phase", "")) != "" or fighting or p.climb or p.swim or (i < 0 and not p.glide):
		_hide()
		return
	if current == "" or reading.get("finished", false) or (left <= 0.0 and not Audio.dialogue_busy()):
		current = queue.pop_front() if not queue.is_empty() else ""
		if current == "":
			_hide()
			return
		seen[current] = true
		var sc: Array = scenes[current]
		chapter = sc[0]
		var line: String = StoryLive.t("scene." + current, sc[2])
		left = minf(8.0, maxf(3.8, 2.2 + line.length() * 0.095)) * (0.88 if automatic else 1.0)
		reading = Sound.make_line(sc[1], line, left)
		Hud.put("teaStoryTitle", "text", str(sc[0]) + "　·　" + str(sc[1]))
		Hud.put("teaStoryLine", "text", line)
	var live := StoryLive.t("scene." + current, scenes[current][2])
	if live != str(reading.get("text", live)):  # edited in story.html while it shows
		Audio.pause(reading)
		reading = Sound.make_line(scenes[current][1], live, left)
		Hud.put("teaStoryLine", "text", live)
	Hud.put("teaStoryGoal", "text", target)
	if not _shown:
		_shown = true
		Hud.put("teaStory", "hidden", false)
	if Audio.enabled and not reading.done and not Audio.dialogue_busy():
		Audio.speak(reading)
	left -= dt
