# new (design/sea.md §3·§5 S3), shaped like quests.js questTalk()/questHint()/questPages()
class_name SeaQuests
extends Node3D
## The three sea errands (data/sea_quests.json): which villager gives them,
## when they open (the original questDone), the talk lines, the notebook pages,
## and the SeaItems of every errand in progress. State lives in j.sea (design
## §5) so it rides the save; got ids survive a reload, a thing in hand does not.
##   sea.bind(j)                    # after the journey loads
##   var id := sea.near(p)          # a giver within talk reach, or ""
##   var lines := sea.talk(id, p)   # [[speaker, line], ...] like questTalk
##   sea.update(p, dt)              # every play frame, after Player.update
## When an errand's net is full and the swimmer is back on land, the giver
## pulls the float in (design §2 오르기) and the next talk ends the errand.
## ponytail: rewards (seeds, 금 이음, 맑은 유약) are only named here; S4 hands them to the garden.

signal cue(name: String)          # Audio.cue names
signal announced(text: String)    # main.js announce()

const TALK := 1.88  # journey.js near(): villager within 1.88 m

var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sea_quests.json"))
var j: Dictionary = {}
var items: Dictionary = {}  # quest id → SeaItems


## design §5 j.sea, filled in without touching what a save already has.
static func ensure(journey: Dictionary) -> Dictionary:
	if not journey.get("sea") is Dictionary:
		journey.sea = {}
	var s: Dictionary = journey.sea
	for k: String in ["v", "ring", "carry", "quests"]:
		if not s.has(k):
			s[k] = {"v": 1, "ring": false, "carry": "", "quests": {}}[k]
	var extra := {"cargo": "float", "shards": "mending", "shells": "lime"}
	for id: String in extra:
		if not s.quests.get(id) is Dictionary:
			s.quests[id] = {"started": false, "done": false, "got": []}
			s.quests[id][extra[id]] = [0, -15, 0] if id == "cargo" else 0
		var q: Dictionary = s.quests[id]
		for k: String in ["started", "done"]:
			if not q.get(k) is bool:
				q[k] = false
		if not q.get("got") is Array:
			q.got = []
	return s


func bind(journey: Dictionary) -> void:
	j = journey
	ensure(j)
	for id: String in items:
		(items[id] as Node).queue_free()
	items.clear()
	for id: String in data.quests:
		if _wants_items(id):
			_spawn(id)


func quest(id: String) -> Dictionary:
	return j.sea.quests[id]


func opened(id: String) -> bool:
	var done: Variant = j.get("questDone")
	var k := str(int(data.quests[id].opens))
	if not done is Dictionary:
		return false
	var v: Variant = (done as Dictionary).get(k, (done as Dictionary).get(int(k)))
	return v == true or (v is float or v is int) and float(v) != 0.0


func full_net(id: String) -> bool:
	return quest(id).got.size() >= int(data.quests[id].need)


func _wants_items(id: String) -> bool:
	var q := quest(id)
	if not q.started:
		return false
	if not q.get("pulled", false):
		return true
	return data.quests[id].get("keep", false) and q.got.size() < (data.quests[id].items as Array).size()


func _spawn(id: String) -> void:
	var d: Dictionary = data.quests[id]
	var q := quest(id)
	var at := Vector2.INF
	var f: Variant = q.get("float")
	if id == "cargo" and f is Array and (f as Array).size() == 3 and float(f[0]) != 0.0:
		at = Vector2(float(f[0]), float(f[2]))
	var s := SeaItems.new(id, d.items, int(d.need), at, str(d.model))
	add_child(s)
	if at == Vector2.INF and q.has("float"):  # first time: keep the open-water spot SeaItems chose
		q.float = [snappedf(s.buoy.position.x, 0.001), SeaFloat.SEA, snappedf(s.buoy.position.z, 0.001)]
	var saved := q.duplicate()
	if not saved.has("float"):
		saved.float = [s.buoy.position.x, SeaFloat.SEA, s.buoy.position.z]
	s.load_save(saved)
	if d.get("gild", false) and full_net(id):
		s.buoy.gild()
	items[id] = s


## The giver of an open errand within talk reach (journey.js near 'villager').
func near(p: Object) -> String:
	if j.is_empty() or int(p.ground) < 0:
		return ""
	Tour.load_world()
	for id: String in data.quests:
		var d: Dictionary = data.quests[id]
		if int(d.giver) != int(p.ground) or not opened(id):
			continue
		var r: Variant = Tour.world.places[int(d.giver)].get("resident")
		if r is Dictionary and Vector2(float(p.x) - float(r.x), float(p.z) - float(r.z)).length() < TALK:
			return id
	return ""


## quests.js questHint() for a sea errand.
func hint(id: String, p: Object = null) -> String:
	var d: Dictionary = data.quests[id]
	var q := quest(id)
	if q.done:
		return str(d.title) + " · 완료"
	if not q.started:
		return str(d.name) + " · 대화"
	if not full_net(id):
		return str(d.hint)
	if not q.get("pulled", false):
		return str(d.hint_ready)
	return ("" if p != null and int(p.ground) == int(d.giver) else str(d.place) + " · ") + str(d.name) + "에게 돌아가기"


## quests.js questTalk() for a sea errand: start it, remind, or end it.
func talk(id: String, p: Object = null) -> Array:
	if id == "":
		return []
	var d: Dictionary = data.quests[id]
	var q := quest(id)
	var who := str(d.name)
	var book := str(data.notebook)
	if q.done:
		return [[who, d.memory]]
	if not q.started:
		q.started = true
		_spawn(id)
		cue.emit("splash")  # the float lands on the water
		var lines: Array = []
		for line: String in d.first:
			lines.append([who, line])
		lines.append([book, hint(id, p)])
		return lines
	if not q.get("pulled", false):
		return [[who, d.first[1]], [book, hint(id, p)]]
	q.done = true
	cue.emit("ready")
	return [[who, d.end], [book, d.reward]]


## quests.js questPages() rows for the sea errands that have begun.
func pages(p: Object = null) -> Array:
	var out: Array = []
	for id: String in data.quests:
		var d: Dictionary = data.quests[id]
		var q := quest(id)
		if not q.started:
			continue
		var note: String = str(d.memory) if q.done else "\n".join(d.first) + "\n\n" + hint(id, p)
		out.append([str(d.title) + (" · 완료" if q.done else ""), str(d.place) + "　" + str(d.name) + "\n\n" + note + "\n\n" + ("받은 것　" if q.done else "답례　") + str(d.reward)])
	return out


## One play frame. Returns the last SeaItems event ("pick", "surface", "stow", "ready") or "pulled".
func update(p: Player, dt: float) -> String:
	if j.is_empty():
		return ""
	var out := ""
	for id: String in items.keys():
		var s: SeaItems = items[id]
		var d: Dictionary = data.quests[id]
		var q := quest(id)
		var ev := s.update(p, dt)
		if ev != "":
			out = ev
			q.got = s.got.duplicate()
			cue.emit({"pick": "pick", "surface": "drip", "stow": "ripple", "ready": "ready"}[ev])
			if ev == "ready" and d.get("gild", false):
				s.buoy.gild()
		if id == "cargo":
			q.float = [snappedf(s.buoy.position.x, 0.001), SeaFloat.SEA, snappedf(s.buoy.position.z, 0.001)]
		if full_net(id) and not q.get("pulled", false) and p.ground >= 0 and not p.swim:
			q.pulled = true
			cue.emit("pick")
			announced.emit(str(d.name) + " · 부표 줄을 끌어올렸다")
			out = "pulled"
		if not _wants_items(id):
			s.queue_free()
			items.erase(id)
	j.sea.carry = ""
	for s: SeaItems in items.values():
		if s.carry != "":
			j.sea.carry = s.carry
	return out
