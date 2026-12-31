# coop.js parseOrders(), describePlayer(), createCoop(): update/run/separate/save/restore.
class_name Coop
extends RefCounted
## 두 사람(문길 P1 · 지우 P2). Typed orders ("문길 앞으로 1초, 지우 점프"), the
## numpad keys for P2 (key()), following across islands, and the spacing that
## keeps two lilies apart. The #party HTML panel is B7's (ui/); it calls run(),
## set_enabled(), key() and reads result/enabled/describe_player().
##
## callbacks (all optional except act):
##   act(n, verb) -> String   main.js: the button a player presses
##   turn(n, angle)           camera turn
##   status(n, q) -> {near, hp, split}
##   constrain(q)             camp.js constrainHall() for spacing (B3)
##   step(q, dt, x, z)        move P2 one frame in world space; default
##                            q.update(dt, stick) on a Player
##   say(text)                panel line
## Body fields the walker lacks today (auto, dest, stage, swim, climb, wall,
## dive) are read by name and count as false until the walker has them.

const PLAYERS := "(?i)^((?:플레이어|player|p)\\s*[12](?!\\d)(?:\\s*번)?|[12]\\s*(?:번|p)|문길|지우|둘\\s*다|두\\s*사람|함께|모두)(?:이|가|는|은|야|아|에게)?\\s*[:：]?\\s*"
const DIRECTIONS := [
	["(?i)^(?:앞쪽?|전진|위|위쪽|forward)(?:으로|로)?$", 0, -1],
	["(?i)^(?:뒤쪽?|후진|아래|back)(?:으로|로)?$", 0, 1],
	["(?i)^(?:왼쪽?|좌측|left)(?:으로|로)?$", -1, 0],
	["(?i)^(?:오른쪽?|우측|right)(?:으로|로)?$", 1, 0],
]
const COMMANDS := [
	["^(밀기|잡기|던지기|협동)$", "team"],
	["^(환경|바위|물길|점화|소화)$", "earth"],
	["^(여우|여우교감|쓰다듬기|여우쓰다듬기)$", "pet"],
	["^(잠수|잠수하기)$", "dive"],
	["^(벽점프|벽차기)$", "kick"],
	["^(복귀|섬복귀|돌아가기)$", "back"],
	["^(강공|강공격|방패깨기)$", "heavy"],
	["^(모이기|모여|합류|불러|집결)$", "meet"],
	["^(멈춰|멈춤|정지|그만|취소)$", "stop"],
	["^(문길이?를?)?(따라가기|따라오기|따라와|따라가|동행)$", "follow"],
	["^(안내|자동)(비행)?$", "guide"],
	["^(백합을?)?(접기|접어)$", "fold"],
	["^(백합을?)?(활공|펼쳐|펼치기|전개)$|^백합$", "glide"],
	["(?i)^(점프|뛰어|도약|jump)$", "jump"],
	["^(채집|채취|줍기|주워|수집|따기)$", "gather"],
	["^(공격|베기|베어|검술|받아치기|받아쳐|쳐라)$", "attack"],
	["^(회피|피해|피하기)$", "dodge"],
	["^(살피기|상호작용|사용|대화|화로)$", "interact"],
	["^(대기|기다려|기다리기)$", "wait"],
	["^(포옹|안아|안기)$", "hug"],
	["^(뽀뽀|입맞춤|키스)$", "kiss"],
	["^(상태|위치|현황)(확인)?$", "status"],
]
const ACTIONS := {
	"team": "협동", "earth": "환경", "pet": "여우 교감", "dive": "잠수", "kick": "벽 점프", "back": "섬 복귀",
	"meet": "모이기", "stop": "멈춤", "follow": "따라오기", "guide": "안내 비행", "fold": "백합 접기",
	"glide": "활공", "jump": "점프", "gather": "채집", "attack": "베기", "heavy": "강공", "dodge": "회피",
	"interact": "상호작용", "wait": "대기", "hug": "포옹", "kiss": "뽀뽀", "status": "상태 확인",
	"turn": "시점 회전", "move": "이동",
}
const ACTORS := ["둘 다", "문길", "지우"]
const JOINT := ["hug", "kiss", "meet", "follow"]
const KEY_VERBS := {"0": "jump", "3": "back", "7": "interact", "9": "attack"}

static var _re: Dictionary = {}

var p: Object
var p2: Object
var callbacks: Dictionary
var keys: Dictionary = {}
var enabled := false
var follow := true
var playing := false
var orders: Array = []
var active: Variant = null
var remaining := 0.0
var selected := 1
var result := ""
var frame := 1.0 / 60.0


func _init(leader: Object, hooks: Dictionary, partner: Object = null) -> void:
	p = leader
	callbacks = hooks
	p2 = partner if partner != null else Player.new()
	reset()


static func _rx(pattern: String) -> RegEx:
	if not _re.has(pattern):
		_re[pattern] = RegEx.create_from_string(pattern)
	return _re[pattern]


static func _test(pattern: String, text: String) -> bool:
	return _rx(pattern).search(text) != null


static func _sub(pattern: String, text: String, with: String, all := false) -> String:
	return _rx(pattern).sub(text, with, all)


## JS String.split(regex) without captures.
static func _split(pattern: String, text: String) -> Array[String]:
	var parts: Array[String] = []
	var from := 0
	for m: RegExMatch in _rx(pattern).search_all(text):
		parts.append(text.substr(from, m.get_start() - from))
		from = m.get_end()
	parts.append(text.substr(from))
	return parts


## Accept only complete clauses. A typo or a negation cancels the whole submission.
static func parse_orders(text: String, who: int = 1) -> Array:
	var whole := _sub("문길이?와\\s*지우|문길과\\s*지우|지우와\\s*문길", text.strip_edges(), "둘 다", true)
	var clauses := _split("[,，;；\\n→]+|(?:그리고|그다음|그 다음|이어서)|(?<=하고|가고|한 뒤|한 다음)\\s+", whole)
	var out: Array = []
	for raw: String in clauses:
		var clause := _sub("한 (뒤|다음)$", raw.strip_edges(), "")
		if clause == "":
			continue
		var subject := _rx(PLAYERS).search(clause)
		if subject:
			var s := subject.get_string(1)
			who = 0 if _test("둘|두|함께|모두", s) else (2 if _test("2|지우", s) else 1)
			clause = clause.substr(subject.get_string(0).length())
		clause = _sub("\\s+", clause, "", true)
		clause = _sub("[.!。]+$", clause, "")
		clause = _sub("(?:해주세요|해줘|하세요|하고|해요|(?<!피|향)해|하기|줘|요)$", clause, "")
		var time := _rx("(?i)\\d+(?:\\.\\d+)?(초|s|미터|m|걸음)(?:동안)?").search(clause)
		var seconds := time != null and _test("(?i)초|s", time.get_string(1))
		var duration := 0.5
		if time:
			duration = _rx("^\\d+(?:\\.\\d+)?").search(time.get_string(0)).get_string(0).to_float() / (1.0 if seconds else 9.0)
			clause = clause.substr(0, time.get_start()) + clause.substr(time.get_end())  # first occurrence is the match
		var turn := _rx("^(?:시점|카메라)?(왼쪽|오른쪽|좌|우|뒤)(?:으?로)?(?:(\\d{1,3})도)?(?:돌아|돌려|회전|보기|봐|향해|향하기)$").search(clause)
		var bare := _sub("(?:이동|걸어|걷기|가고|가|가기|수영|등반)$", clause, "")
		var direction: Array = []
		for d: Array in DIRECTIONS:
			if _test(d[0], bare):
				direction = d
				break
		var pair := _rx("^(문길|지우)(?:이?에게|한테|와|과|을|를)(포옹|안아|뽀뽀|입맞춤|키스)$").search(clause)
		if pair and who == (2 if pair.get_string(1) == "지우" else 1):
			return []
		var verb := ""
		if turn:
			verb = "turn"
		elif not direction.is_empty():
			verb = "move"
		else:
			var word := pair.get_string(2) if pair else clause
			for c: Array in COMMANDS:
				if _test(c[0], word):
					verb = c[1]
					break
		if verb == "" or out.size() >= 24 or duration <= 0.0 or duration > 30.0:
			return []
		if time and verb != "move" and not (verb == "wait" and seconds):
			return []
		var order := {"who": float(who), "verb": verb, "duration": duration, "x": float(direction[1]) if direction else 0.0, "z": float(direction[2]) if direction else 0.0}
		if turn:
			var deg_text := turn.get_string(2)
			var degrees := deg_text.to_float() if deg_text != "" else (180.0 if turn.get_string(1) == "뒤" else 90.0)
			if not degrees or degrees > 360.0:
				return []
			order.angle = degrees * PI / 180.0 * (-1.0 if _test("우|오른", turn.get_string(1)) else 1.0)
		out.append(order)
	return out


static func describe_player(n: int, q: Variant, info: Dictionary = {}) -> String:
	var names: Array = Terrain.NAMES
	var air := _n(q.get("ground")) < 0.0
	var place: String
	if _t(q.get("swim")):
		place = "물속"
	elif _t(q.get("climb")):
		place = names[int(_n(q.get("wall")))]
	elif air:
		place = names[int(_n(q.get("home")))] + "→" + names[int(_n(q.get("dest")))]
	else:
		place = names[int(_n(q.get("ground")))]
	var state: String
	if _t(q.get("swim")):
		state = "잠수" if _t(q.get("dive")) else "수영"
	elif _t(q.get("climb")):
		state = "등반" if _t(q.get("vy")) else "매달림"
	elif _t(q.get("auto")):
		state = "안내" + (" 활공" if _t(q.get("glide")) else "")
	elif _t(q.get("glide")):
		state = "활공"
	elif air:
		state = "상승" if _n(q.get("vy")) > 0.0 else "하강"
	else:
		state = "이동" if Vector2(_n(q.get("vx")), _n(q.get("vz"))).length() > 0.15 else "정지"
	var near: Variant = info.get("near")
	var nearby: String = {"pick": "채집 가능", "growing": "새싹 대기", "fire": "화로", "guest": "대화 가능"}.get(near, str(near) if _t(near) else "")
	return "P%d %s · %s %dm · %s%s" % [n, ACTORS[n], place, int(floorf(_n(q.get("y")) + 0.5)), state, (" · " + nearby) if nearby != "" else ""]


func _report(message: String) -> void:
	result = message
	if callbacks.has("say"):
		callbacks.say.call(message)


func _status(n: int, q: Object) -> Variant:
	return callbacks.status.call(n, q) if callbacks.has("status") else null


## Follow across multiple hops if the pair split up before following was enabled.
func next_island(from: int, to: int) -> int:
	var paths: Array = Tour.world.paths
	var seen := {from: true}
	var queue: Array = []
	for id: float in paths[from]:
		queue.append([int(id), int(id)])
	var k := 0
	while k < queue.size():
		var id: int = queue[k][0]
		var first: int = queue[k][1]
		k += 1
		if id == to:
			return first
		if seen.has(id):
			continue
		seen[id] = true
		for hop: float in paths[id]:
			if not seen.has(int(hop)):
				queue.append([int(hop), first])
	return -1


## flight.js reset(q, stage, home)
static func land(q: Object, stage: int, at: int) -> void:
	var a := Terrain.island(at)
	for kv: Array in [["x", a.x], ["y", a.y], ["z", a.z], ["stage", stage], ["vx", 0.0], ["vy", 0.0], ["vz", 0.0],
			["ground", at], ["home", at], ["dest", int(Tour.world.paths[at][0])], ["glide", false], ["auto", false],
			["boost", false], ["queued", false], ["leaving", false], ["rescueWind", false], ["lifting", false],
			["won", stage == 3], ["swim", false], ["climb", false], ["wall", -1], ["dive", 0.0], ["grip", 0.0], ["splashAge", -1.0]]:
		_put(q, kv[0], kv[1])


func meet() -> void:
	var at := int(p.home)
	land(p2, 3, at)
	var a := Terrain.island(at)
	var offset := -1.3 if p.x > a.x else 1.3
	_put(p2, "x", p.x + offset)
	for k: String in ["y", "z", "ground", "glide", "swim", "climb", "wall", "dive", "splashAge", "vy", "dest"]:
		if p.get(k) != null:
			_put(p2, k, p.get(k))
	if int(p.ground) >= 0 and Terrain.gap(at, p2.x, p2.z) > -0.2:
		p2.x = a.x + (p.x - a.x) * 0.83
		p2.z = a.z + (p.z - a.z) * 0.83
	if int(p.ground) >= 0:
		p2.y = Tour.walk_height(Tour.world.homes.get(int(p.ground)), p2, Terrain.height(at, p2.x, p2.z))
	follow = true


func stop() -> void:
	orders = []
	active = null
	remaining = 0.0
	keys.clear()


func set_enabled(value: bool) -> void:
	enabled = value
	stop()
	if enabled:
		meet()
	else:
		selected = 1


func reset() -> void:
	result = ""
	set_enabled(false)
	follow = true
	land(p2, 3, 0)
	for k: String in ["slash", "harvest", "dodge"]:
		_put(p2, k, 0.0)


func run(text: String) -> bool:
	var next := parse_orders(text, selected)
	if next.is_empty():
		_report("해석 실패 · 예시　문길 앞으로 1초, 지우 점프")
		return false
	if not enabled:
		for o: Dictionary in next:
			if int(o.who) != 1 or o.verb in JOINT:
				set_enabled(true)
				break
	stop()
	orders = next
	_report("%d개 지시 대기" % next.size())
	return true


func dispatch(n: int, verb: String) -> Variant:
	if verb == "turn":
		if callbacks.has("turn"):
			callbacks.turn.call(n, active.angle)
		return ("왼쪽 " if active.angle > 0 else "오른쪽 ") + str(roundi(absf(active.angle) * 180.0 / PI)) + "° 회전"
	var target: Object = p if n == 1 else p2
	if verb == "status":
		var info: Variant = _status(n, target)
		return describe_player(n, target, info if info is Dictionary else {})
	if verb == "hug" or verb == "kiss":
		return callbacks.act.call(n, verb)
	if verb == "back" or (verb == "guide" and (_t(target.get("swim")) or _t(target.get("climb")))):
		if n == 2:
			follow = false
		land(target, int(_n(target.get("stage"))), int(target.home))
		return "마지막 섬 복귀"
	if verb == "dive" and not _t(target.get("swim")):
		return "물속에서만 잠수 가능"
	if verb == "kick" and not _t(target.get("climb")):
		return "등반 중에만 벽 점프 가능"
	if verb == "dive" or verb == "kick":
		verb = "jump"
	if verb == "meet":
		meet()
		return null
	if verb == "follow":
		follow = true
		_put(p2, "auto", false)
		return null
	if verb == "stop" or verb == "move":
		_put(target, "auto", false)
		if n == 2:
			follow = false
		return null
	if verb == "glide" or verb == "fold":
		if _t(target.get("swim")) or _t(target.get("climb")) or int(target.ground) >= 0:
			return "공중에서만 가능 · 점프 후 활공"
		if _t(target.get("glide")) == (verb == "glide"):
			return "이미 활공 중" if _t(target.get("glide")) else "이미 접음"
		verb = "jump"
	if verb == "wait":
		return null
	if verb == "interact":
		var info: Variant = _status(n, target)
		if info is Dictionary and n == 2 and info.get("near") in ["fire", "guest"]:
			return "화로·대화는 문길 상호작용"
		if info is Dictionary and not _t(info.get("near")):
			return "돌샘이나 화로에 더 가까이 가세요"
	if n == 1:
		return callbacks.act.call(1, verb)
	if verb == "guide":
		follow = false
		_put(p2, "auto", not _t(p2.get("auto")))
		return null
	if verb == "jump":
		follow = false
		_put(p2, "auto", false)
		if p2.has_method("action"):
			p2.call("action")
		return null
	if verb == "attack" or verb == "heavy":
		_put(p2, "slash", 0.38)
	if verb == "dodge":
		_put(p2, "dodge", 0.42)
	if verb == "gather":
		_put(p2, "harvest", 0.65)
	return callbacks.act.call(2, verb)


## P1's typed move order, added to the keyboard/stick (world-space x, z).
func movement() -> Dictionary:
	if playing and active != null and active.verb == "move" and int(active.who) != 2:
		return {"x": float(active.x), "z": float(active.z)}
	return {"x": 0.0, "z": 0.0}


## P2's numpad (coop.js keydown/keyup): 8/4/5/6 move, 0 jump·dive, 3 back,
## 7 gather·talk, 9 cut. The caller drops repeats and key presses while typing.
func key(digit: String, down: bool) -> void:
	if not down:
		keys.erase(digit)
		return
	if not playing or not enabled or not (digit in ["0", "3", "4", "5", "6", "7", "8", "9"]):
		return
	if digit == "0":
		keys[digit] = true
	if digit in ["4", "5", "6", "8"]:
		follow = false
		_put(p2, "auto", false)
		keys[digit] = true
	else:
		dispatch(2, KEY_VERBS[digit])


func update(dt: float, yaw: float, can_play: bool) -> void:
	frame = dt
	playing = can_play
	if not playing:
		keys.clear()
		return
	remaining -= dt
	if remaining < 1e-8:
		active = orders.pop_front() if not orders.is_empty() else null
		if active != null:
			var verb: String = active.verb
			var who := int(active.who)
			remaining = float(active.duration) if verb in ["move", "wait"] else 0.46
			if who:
				selected = who
			var targets: Array = [who]
			if not who:
				var info: Variant = _status(1, p)
				targets = [1] if verb in JOINT or (verb == "turn" and not (info is Dictionary and _t(info.get("split")))) else [1, 2]
			var details: Array[String] = []
			for n: int in targets:
				var v: Variant = dispatch(n, verb)
				if v is String and v != "":
					details.append(v)
			var x := float(active.x)
			var z := float(active.z)
			var direction := "왼쪽 " if x < 0 else "오른쪽 " if x > 0 else "앞으로 " if z < 0 else "뒤로 " if z > 0 else ""
			var message := " · ".join(details) if not details.is_empty() else direction + str(ACTIONS[verb])
			_report(("" if verb == "status" else ACTORS[who] + " · ") + message + (" · 남은 지시 %d" % orders.size() if not orders.is_empty() else ""))
	if not enabled:
		return
	for k: String in ["slash", "dodge", "harvest"]:
		_put(p2, k, maxf(0.0, _n(p2.get(k)) - dt))
	if _t(p2.get("swim")) and _n(p2.get("dive")) > 0.0 and keys.has("0"):
		_put(p2, "dive", maxf(0.58, _n(p2.get("dive"))))
	var v := steer(yaw)
	if callbacks.has("step"):
		callbacks.step.call(p2, dt, v.x, v.z)
	elif p2.has_method("update"):
		p2.call("update", dt, Tour.stick(v, float(p2.get("yaw"))))


## coop.js update(): P2's world-space direction this frame (keys, orders, following).
func steer(yaw: float) -> Dictionary:
	var order: Variant = active if active != null and active.verb == "move" and int(active.who) != 1 else {"x": 0.0, "z": 0.0}
	var x := float(keys.has("6")) - float(keys.has("4")) + float(order.x)
	var z := float(keys.has("5")) - float(keys.has("8")) + float(order.z)
	var ground := int(p2.ground)
	var site: Variant = Tour.world.homes.get(ground)
	if Tour.porch(site, p2):
		yaw = float(site.angle)
	var norm := maxf(1.0, sqrt(x * x + z * z))
	var dx := (x * cos(yaw) + z * sin(yaw)) / norm
	var dz := (z * cos(yaw) - x * sin(yaw)) / norm
	if follow:
		var paths: Array = Tour.world.paths
		var p_home := int(p.home)
		var q_home := int(p2.home)
		var p_dest := int(_n(p.get("dest")))
		var heading_out := _t(p.get("auto")) and not (_n(p.get("stage")) < 3 and int(p.ground) == _n(p.get("stage")) + 1)
		var waiting := heading_out and q_home == p_dest and p_home != q_home
		var dest := -1 if waiting else (next_island(q_home, p_home) if p_home != q_home else (p_dest if heading_out else -1))
		if not _t(p2.get("auto")) and (paths[q_home] as Array).has(float(dest)):
			_put(p2, "dest", dest)
			_put(p2, "auto", true)
		if not _t(p2.get("auto")) and not waiting:
			var d := Tour.distance(p, p2)
			var speed := minf(1.0, maxf(0.0, (d - 1.15) / 1.35))
			dx = (p.x - p2.x) * speed / (d if d else 1.0)
			dz = (p.z - p2.z) * speed / (d if d else 1.0)
			# Turn at the threshold instead of chasing the leader through a jamb.
			var lead_site: Variant = Tour.world.homes.get(int(p.ground))
			if lead_site != null and lead_site.room and ground == int(p.ground):
				var entering := Tour.inside(lead_site, p) and not Tour.inside(lead_site, p2)
				var leaving := not Tour.porch(lead_site, p) and Tour.porch(lead_site, p2)
				if entering or leaving:
					var aim: Variant = Tour.visit_aim(lead_site, p2, entering)
					var range_ := maxf(1.8, Tour.distance(p2, aim))
					dx = (float(aim.x) - p2.x) / range_
					dz = (float(aim.z) - p2.z) / range_
			if _t(p2.get("swim")) or _t(p2.get("climb")):
				if _t(p.get("climb")) or int(p.ground) >= 0 or _t(p2.get("climb")):
					var i := int(p2.get("wall")) if _t(p2.get("climb")) else (int(p.get("wall")) if _t(p.get("climb")) else int(p.ground))
					var island := Terrain.island(i)
					var length := Tour.distance(p2, island)
					length = length if length else 1.0
					dx = (island.x - p2.x) / length
					dz = (island.z - p2.z) / length
			elif ground < 0:
				_put(p2, "glide", _t(p.get("glide")) or int(p.ground) >= 0)
	return {"x": dx, "z": dz}


## The largest lily petal extends 2.18 m from the centre. Leave enough
## room for bank and sway; never displace the leader off a seal or a ledge.
func separate() -> void:
	if not enabled:
		return
	var both := _t(p.get("glide")) and _t(p2.get("glide"))
	if not both and absf(p.y - p2.y) > 2.85:
		return
	var d := Tour.distance(p, p2)
	var clearance := 4.6 if both else (2.65 if _t(p.get("glide")) or _t(p2.get("glide")) else 1.2)
	# Spread into the two lanes before the canopies open, not in a single jump.
	var formation := follow and _t(p.get("auto")) and _t(p2.get("auto")) and int(p.home) == int(p2.home) and _n(p.get("dest")) == _n(p2.get("dest"))
	var gap := maxf(clearance, minf(4.6, d + 5.0 * frame)) if formation else clearance
	if d >= gap:
		return
	if _t(p2.get("climb")):
		var w := int(p2.get("wall"))
		var a := Terrain.island(w)
		var reach := Tour.distance(p2, a)
		var side := -1.0 if (p.x - a.x) * (p2.z - a.z) - (p.z - a.z) * (p2.x - a.x) < 0 else 1.0
		var angle := atan2(p.z - a.z, p.x - a.x) + side * 2.0 * asin(gap / (2.0 * reach))
		var radius := Terrain.radius(w, angle) + reach - Terrain.radius(w, atan2(p2.z - a.z, p2.x - a.x))
		p2.x = a.x + radius * cos(angle)
		p2.z = a.z + radius * sin(angle)
		return
	var dx: float = p2.x - p.x
	var dz: float = p2.z - p.z
	var angle := atan2(dz, dx)
	if formation or (both and (follow or _t(p2.get("auto")))):
		var a := Terrain.island(int(p.home))
		var b := Terrain.island(int(_n(p.get("dest"))))
		var rx := a.z - b.z
		var rz := b.x - a.x
		var side := -1.0 if rx * dx + rz * dz < 0 else 1.0
		var turn := atan2(side * rz, side * rx) - angle
		angle += minf(3.0 * frame, maxf(-3.0 * frame, atan2(sin(turn), cos(turn))))
	# Try the closest free direction first, then turn along the cliff or wall.
	# Also sample between start and destination to avoid crossing thin fences.
	var ground := int(p2.ground)
	var q := {"x": p2.x, "y": p2.y, "z": p2.z, "ground": ground, "home": p2.home}
	for n in 32:
		var turn := angle + ceilf(n / 2.0) * (1.0 if n % 2 else -1.0) * PI / 16.0
		var nx := cos(turn)
		var nz := sin(turn)
		var x: float = p.x + nx * gap
		var z: float = p.z + nz * gap
		if ground >= 0:
			if Terrain.gap(ground, x, z) > -0.08:
				if d >= clearance:
					return
				continue
		else:
			var under := false
			for i in Terrain.ISLANDS.size():
				if Terrain.gap(i, x, z) < 0.55 and p2.y < Terrain.height(i, x, z) - 0.2:
					under = true
					break
			if under:
				continue
		if callbacks.has("constrain"):
			var count := ceili(sqrt((x - p2.x) ** 2 + (z - p2.z) ** 2) / 0.25)
			var blocked := false
			for i in range(1, count + 1):
				var tx: float = p2.x + (x - p2.x) * i / count
				var tz: float = p2.z + (z - p2.z) * i / count
				q.x = tx
				q.z = tz
				callbacks.constrain.call(q)
				if absf(q.x - tx) + absf(q.z - tz) > 1e-5:
					blocked = true
					break
			if blocked:
				continue
		p2.x = x
		p2.z = z
		if ground >= 0:
			p2.y = Tour.walk_height(Tour.world.homes.get(ground), p2, Terrain.height(ground, x, z))
		var inward := minf(0.0, p2.vx * nx + p2.vz * nz)
		p2.vx -= inward * nx
		p2.vz -= inward * nz
		return


func save() -> Dictionary:
	return {"enabled": enabled, "follow": follow, "home": p2.home, "x": p2.x, "z": p2.z, "ground": p2.ground, "dest": p2.get("dest")}


func restore(data: Variant) -> void:
	reset()
	if not (data is Dictionary and _t(data.get("enabled"))):
		return
	set_enabled(true)
	var h: Variant = data.get("home")
	var x: Variant = data.get("x")
	var z: Variant = data.get("z")
	if (h is float or h is int) and float(h) == floorf(float(h)) and float(h) >= 0.0 and float(h) < 6.0 \
			and data.get("ground") == h and (x is float or x is int) and is_finite(float(x)) and (z is float or z is int) and is_finite(float(z)) \
			and Terrain.gap(int(h), float(x), float(z)) <= -0.08:
		land(p2, 3, int(h))
		p2.x = float(x)
		p2.z = float(z)
		p2.y = Tour.walk_height(Tour.world.homes.get(int(h)), p2, Terrain.height(int(h), p2.x, p2.z))
		var dest: Variant = data.get("dest")
		if (dest is float or dest is int) and (Tour.world.paths[int(h)] as Array).has(float(dest)):
			_put(p2, "dest", int(dest))
	follow = not (data.get("follow") is bool and data.follow == false)


## Set a field if the body has it, keeping its type (JSON numbers are floats).
static func _put(q: Object, k: String, v: Variant) -> void:
	if not (k in q):
		return
	var now: Variant = q.get(k)
	q.set(k, int(v) if now is int and (v is float or v is bool) else v)


static func _t(v: Variant) -> bool:
	return Tour._t(v)


static func _n(v: Variant) -> float:
	return Tour._n(v)
