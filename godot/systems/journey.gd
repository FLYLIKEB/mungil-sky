# journey.js fresh() foes, fight(), strike(), tick(), enemyTurn(), canParry(), teas/choose/serve, line for line.
class_name Journey
extends RefCounted
## The fighting half of journey.js on the save's own `j` (a Dictionary from
## SaveStore, foes are Dictionaries). `p` is the walker (Player or the coop
## partner): x, y, z, vx, vz, ground, auto, stage, home. Places (den, fire)
## and near() come from systems/autoplay.gd (Tour.world, Tour.near).
## Numbers are the original's. JS truthiness of missing fields: Tour._t/_n.

const WAVES := [
	["늑대"],
	["호랑이", "멧돼지", "늑대"],
	["반달가슴곰", "표범", "호랑이"],
	[],
	["멧돼지", "호랑이", "표범"],
	["표범", "늑대", "반달가슴곰"],
]
const FIRST_HP := [3, 7, 9, 0, 10, 6]
const BEHAVIOUR := {
	"호랑이": {"alert": 3.65, "pace": 3.5, "flank": 1.45, "wait": 1.15, "wind": 1.05, "style": ["sweep", "rush", "slam"]},
	"반달가슴곰": {"alert": 2.22, "pace": 2.2, "flank": 0.23, "wait": 2.0, "wind": 1.48, "style": ["slam", "sweep", "slam"]},
	"멧돼지": {"alert": 2.93, "pace": 3.2, "flank": 0.05, "wait": 1.9, "wind": 1.18, "style": ["rush", "rush", "sweep"]},
	"표범": {"alert": 4.25, "pace": 4.7, "flank": 2.38, "wait": 0.76, "wind": 0.88, "style": ["rush", "sweep", "rush"]},
	"늑대": {"alert": 3.25, "pace": 3.4, "flank": 1.7, "wait": 1.25, "wind": 1.05, "style": ["rush", "sweep", "sweep"]},
}
## name, temperature, seconds, scent, effect
const TEAS := {
	"green": ["녹차", 75, 2, "젖은 풀잎", "바람 감지"],
	"white": ["백차", 85, 4, "마른 꽃과 꿀", "기력 회복"],
	"yellow": ["황차", 80, 3, "부드러운 밤 향", "충격 보호"],
	"oolong": ["청차 · 우롱", 95, 3, "난초와 볶은 곡물", "받아치기 연장"],
	"red": ["홍차", 90, 3, "잘 익은 자두", "검력 강화"],
	"dark": ["흑차", 100, 4, "비 온 뒤 숲", "회피 연장"],
	"matcha": ["말차 · 녹차", 78, 0, "고운 새싹과 크림", "기력과 보호"],
}
const TIMERS := ["slash", "chain", "counter", "impact", "dodge", "guard", "hurt", "rest", "drink", "harvest", "clear", "roast", "bright", "strong", "soothe"]


static func _t(v: Variant) -> bool:
	return Tour._t(v)


static func _n(v: Variant) -> float:
	return Tour._n(v)


static func den(i: int) -> Dictionary:
	Tour.load_world()
	return (Tour.world.places[i].den as Dictionary).duplicate()


## fresh().foes
static func fresh_foes() -> Array:
	var out := []
	for i in 6:
		var f := den(i)
		f.merge({"hp": float(FIRST_HP[i]), "type": WAVES[i][0] if not WAVES[i].is_empty() else null, "wave": 0.0, "wind": 0.0, "cycle": 0.0,
			"block": 0.0, "broken": 0.0, "reach": 2.6, "style": "sweep", "cool": 0.55, "hit": 0.0, "swing": 0.0, "active": false})
		out.append(f)
	return out


## Only the first resident returns, once every combat wave has left.
static func peaceful_species(i: int, f: Variant) -> String:
	if i < 0 or i >= WAVES.size() or WAVES[i].is_empty() or not f is Dictionary:
		return ""
	var list: Array = WAVES[i]
	return list[0] if _n(f.get("hp")) == 0.0 and f.get("hp") != null and _n(f.get("wave")) == list.size() - 1 and not _t(f.get("hit")) \
		and not _t(f.get("exit")) and not _t(f.get("active")) and not _t(f.get("wind")) and not _t(f.get("swing")) else ""


static func restore_animals(j: Dictionary) -> void:
	var foes: Array = j.foes
	for i in foes.size():
		var list: Array = WAVES[i]
		var w := int(_n(foes[i].get("wave")))
		foes[i].type = list[w] if w < list.size() else null


static func distance(a: Variant, b: Variant) -> float:
	return Tour.distance(a, b)


static func parry_window(j: Dictionary) -> float:
	return 0.74 if _n(j.get("roast")) > 0.0 else 0.42


static func _finite(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))


## The attacking animal must be within the sword arc, not merely somewhere in
## the future path of a charge. The same contact test drives HUD, audio and AI.
static func in_arc(p: Object, f: Dictionary) -> bool:
	if f.get("style") == "slam" or not _finite(f.get("angle")):
		return true
	var dx: float = p.x - float(f.x)
	var dz: float = p.z - float(f.z)
	var angle: float = f.angle
	var along := dx * sin(angle) + dz * cos(angle)
	if f.get("style") == "rush":
		return along >= 0.0 and absf(dx * cos(angle) - dz * sin(angle)) <= 0.87
	return along >= distance(p, f) * 0.27


static func can_parry(p: Object, j: Dictionary, f: Variant) -> bool:
	if not f is Dictionary or (f as Dictionary).is_empty():
		return false
	var w := _n(f.get("wind"))
	return w > 0.0 and w <= parry_window(j) and distance(p, f) <= 2.24 and in_arc(p, f) and not CombatSpace.blocked(p, f)


static func foe(j: Dictionary, i: int) -> Dictionary:
	return Tour._foe(j, i)


## fight(p, j, kind): kind slash | heavy | dodge. Returns the toast.
static func fight(p: Object, j: Dictionary, kind: String) -> String:
	if int(p.ground) < 0 or _t(j.get("phase")):
		return ""
	var f := foe(j, int(p.ground))
	var timed := can_parry(p, j, f)
	if _n(j.get("rest")) > 0.0 and not (timed and _n(j.get("slash")) > 0.0):
		return ""
	var expert := int(p.ground) != 0
	var d := distance(p, f)
	if d == 0.0:
		d = 0.001
	if kind != "dodge" and calm(j):
		return _calm(j, f, d)
	if kind == "dodge":
		if _t(f.get("active")) and d < 4.0:
			var dir := 1.0 if p.x > float(f.x) else -1.0
			p.vx = ((dir * (p.z - float(f.z))) / d) * 13.0
			p.vz = ((-dir * (p.x - float(f.x))) / d) * 13.0
			if timed:
				j.counter = 0.92
		j.dodge = 0.79 if _t(j.get("bright")) else 0.42
		j.rest = 0.55
		return "회피"
	var wind := _n(f.get("wind"))
	if wind > 0.0 and wind <= parry_window(j) and not timed:
		return "아직 멀어요 · 다가올 때 받아치기" if d > 2.24 else "공격선 밖 · 회피 유지"
	var heavy := kind == "heavy"
	j.combo = 3.0 if heavy else (float(int(_n(j.get("combo"))) % 3) + 1.0 if _n(j.get("chain")) > 0.0 else 1.0)
	j.chain = 0.95
	j.slash = 0.38
	j.rest = 0.78 if heavy else 0.42
	j.guard = 0.0
	if not _t(f.get("hp")) or CombatSpace.blocked(p, f) or d > (2.67 if heavy else 2.49):
		return ""
	f.active = true
	var nx: float = (float(f.x) - p.x) / d
	var nz: float = (float(f.z) - p.z) / d
	j.impact = 0.23 if heavy else 0.13
	if expert and _n(f.get("block")) > 0.0 and not timed:
		if not heavy and _n(j.combo) != 3.0:
			j.chain = 0.0
			return "경계 · L 강공으로 깨기"
		f.block = 0.0
		f.broken = 1.6
		f.cool = 1.8
		return _strike(j, f, 2, "균형 무너짐")
	if timed:
		f.broken = 1.25
		f.block = 0.0
		j.counter = 0.58
		j.impact = 0.27
		f.recoilX = nx
		f.recoilZ = nz
		f.contact = 0.24
		f.wind = 0.0
		f.cool = 1.9
		return _strike(j, f, 2, "받아치기")
	var stagger := expert and _n(f.get("broken")) > 0.0
	if expert and not _t(f.get("wind")) and not stagger and not heavy:
		f.block = 1.15
		f.cool = 1.2
	if expert and heavy and not _t(f.get("wind")):
		f.x = float(f.x) + nx * 0.32
		f.z = float(f.z) + nz * 0.32
	if expert and _n(f.get("wind")) > 0.0 and not timed and heavy:
		return "공격 예고 · 피하거나 금빛에 받아치세요"
	var label := "강공" if heavy else ("마무리 베기" if _n(j.combo) == 3.0 else "베기")
	return _strike(j, f, 2 if _t(j.get("strong")) or heavy or stagger else 1, label)


## autoplay-story (stage16, 8장 소유자 결정 2027-01-02): the sword melted. No blow and no harm any more.
const CALM_NEED := 3  # hands held out (outside a wind-up) and dodges, together, before the animal goes home


static func calm(j: Dictionary) -> bool:
	return str(j.get("sword", "")) == "melted"


## The cut / heavy press holds out a hand (the harvest pose). It settles the animal one step only outside its
## wind-up and within reach; a wind-up is met by a dodge (enemy_turn counts those too). No toast.
static func _calm(j: Dictionary, f: Dictionary, d: float) -> String:
	if _n(f.get("wind")) > 0.0 or _n(j.get("rest")) > 0.0:
		return ""
	j.soothe = 1.3  # stage17: the low crouch, one hand held out long toward the animal (hero_rig "calm")
	j.rest = 0.6
	if not _t(f.get("hp")) or d > 2.7:
		return ""
	f.active = true
	f.cool = maxf(_n(f.get("cool")), 1.3)  # it pauses at the offered hand
	f.calm = _n(f.get("calm")) + 1.0
	if _n(f.calm) >= CALM_NEED:
		_home(f)
	return ""


## The animal turns and walks out into the mist (the same walk-out as 물러남), unhurt.
static func _home(f: Dictionary) -> void:
	f.hp = 0.0
	f.calm = 0.0
	f.soothed = true  # stage17: the walk-out keeps its head and tail low (combat _pose)
	f.wind = 0.0
	f.active = false
	f.wait = 5.0
	f.exit = 2.5
	f.erase("exitYaw")
	f.contact = 0.0
	f.swing = 0.0
	f.broken = 0.0
	f.block = 0.0


static func _strike(j: Dictionary, f: Dictionary, damage: int, label: String) -> String:
	f.hp = maxf(0.0, _n(f.hp) - damage)
	f.hit = 0.24
	if _t(f.hp):
		return label + "  ·  " + str(int(f.hp)) + " 남음"
	j.kills = _n(j.get("kills")) + 1.0
	j.leaves = _n(j.get("leaves")) + 2.0
	f.wind = 0.0
	f.active = false
	f.wait = 5.0
	f.exit = 2.5
	f.erase("exitYaw")
	f.contact = 0.0
	f.swing = 0.0
	f.broken = 0.0
	f.block = 0.0
	return (str(f.type) if _t(f.get("type")) else "야생동물") + " 물러남 · 찻잎 +2"


## A departing animal must not freeze on the old island during flight.
static func update_exits(p: Object, j: Dictionary, dt: float, partner: Object = null) -> void:
	var foes: Array = j.foes
	for i in foes.size():
		var f: Dictionary = foes[i]
		if _t(f.get("hp")) or not _n(f.get("exit")) > 0.0:
			continue
		var leader: Object = partner if partner != null and int(partner.ground) == i else p
		CombatSpace.leave_field(leader, f, dt, i, partner if leader == p else p)


## tick(p, j, dt, partner, spawnWave). spawn_wave(i, den, type) → site or null.
static func tick(p: Object, j: Dictionary, dt: float, partner: Object = null, spawn_wave: Callable = Callable()) -> String:
	for key: String in TIMERS:
		j[key] = maxf(0.0, _n(j.get(key)) - dt)
	var regrow: Array = j.get("regrow", [])
	for i in regrow.size():
		regrow[i] = maxf(0.0, _n(regrow[i]) - dt)
	update_exits(p, j, dt, partner)
	if _t(j.get("phase")):
		j.clock = _n(j.get("clock")) + dt
		if j.phase == "heat":
			j.heat = minf(100.0, 48.0 + j.clock * 10.0)
		return ""
	if not spawn_wave.is_valid():
		spawn_wave = func(_i: int, site: Dictionary, _type: String) -> Variant: return site
	if partner != null and int(partner.ground) >= 0 and (int(partner.ground) != int(p.ground) \
			or distance(partner, foe(j, int(p.ground))) < distance(p, foe(j, int(p.ground)))):
		var msg := enemy_turn(partner, j, dt, _n(partner.get("dodge")), spawn_wave)
		if int(partner.ground) == int(p.ground):
			return msg
		var mine := enemy_turn(p, j, dt, _n(j.get("dodge")), spawn_wave)
		return mine if mine != "" else msg
	return enemy_turn(p, j, dt, _n(j.get("dodge")), spawn_wave)


static func _assign(f: Dictionary, site: Variant) -> void:
	if site is Dictionary:
		f.merge(site, true)


static func enemy_turn(p: Object, j: Dictionary, dt: float, dodge: float, spawn_wave: Callable) -> String:
	var g := int(p.ground)
	var f := foe(j, g)
	if f.is_empty():
		return ""
	f.hit = maxf(0.0, _n(f.get("hit")) - dt)
	f.swing = maxf(0.0, _n(f.get("swing")) - dt)
	f.block = maxf(0.0, _n(f.get("block")) - dt)
	f.broken = maxf(0.0, _n(f.get("broken")) - dt)
	var next := int(_n(f.get("wave"))) + 1
	var list: Array = WAVES[g]
	var type: String = list[next] if next < list.size() else ""
	if not _t(f.get("hp")) and type != "" and _n(f.get("wait")) > 0.0:
		f.wait = _n(f.wait) - dt
		if f.wait <= 0.0:
			var site: Variant = spawn_wave.call(g, den(g), type)
			if site == null:
				f.wait = 0.75
				return ""
			_assign(f, site)
			f.merge({"calm": 0.0, "soothed": false, "exit": 0.0, "wave": float(next), "type": type, "hp": 5.0 + 2.0 * next, "cycle": float(next), "wind": 0.0,
				"block": 0.0, "broken": 0.0, "cool": 1.2, "active": false}, true)
			return type + " · 왼쪽 길에 나타났다"
	if not _t(f.get("hp")) or _t(p.get("auto")):
		return ""
	var d := distance(p, f)
	var animal: Dictionary = BEHAVIOUR.get(f.get("type"), BEHAVIOUR["늑대"])
	if _n(f.get("contact")) > 0.0:
		var contact: float = f.contact
		var push := maxf(0.0, minf(contact, 0.155) - maxf(0.0, contact - dt)) * (0.252 / 0.155) if f.get("style") == "rush" else minf(contact, dt) * 1.05
		f.x = float(f.x) + _n(f.get("recoilX")) * push
		f.z = float(f.z) + _n(f.get("recoilZ")) * push
		f.contact = contact - dt
	if d < float(animal.alert):
		f.active = true
	if not _t(f.get("active")):
		return ""
	if d > (4.6 if f.get("type") == "반달가슴곰" else 7.0) or Tour.near(p, j) == "fire":
		_assign(f, spawn_wave.call(g, den(g), str(f.get("type"))))
		f.merge({"active": false, "wind": 0.0, "cool": 0.55}, true)
		return ""
	var expert := g != 0
	if not _t(f.get("cycle")):
		f.cycle = 0.0
	if _n(f.get("wind")) > 0.0:
		if f.get("style") == "rush" and f.wind < 0.56 and _n(f.get("charge")) > 0.0 and d > 1.56:
			var step := minf(f.charge, dt * (6.2 if f.get("type") == "멧돼지" else 4.7))
			f.x = float(f.x) + sin(float(f.angle)) * step
			f.z = float(f.z) + cos(float(f.angle)) * step
			f.charge = f.charge - step
			f.reach = maxf(1.94, _n(f.get("reach")) - step)
		f.wind = maxf(0.0, f.wind - dt * (0.19 if f.wind <= parry_window(j) else 1.0))
		if not _t(f.wind):
			f.swing = 0.35
			f.cool = animal.wait
			var reach := _n(f.get("reach")) if _t(f.get("reach")) else 2.6
			if CombatSpace.blocked(p, f) or distance(p, f) > reach or (expert and not in_arc(p, f)) or dodge > 0.0:
				f.broken = 2.1 if f.get("type") == "멧돼지" else 1.25
				if calm(j):  # stage16: a dodge after the sword is melted settles it one step too
					f.calm = _n(f.get("calm")) + 1.0
					if _n(f.calm) >= CALM_NEED:
						_home(f)
				return "피했다"
			j.impact = 0.22
			if expert:
				p.vx = ((p.x - float(f.x)) / maxf(d, 0.1)) * 10.0
				p.vz = ((p.z - float(f.z)) / maxf(d, 0.1)) * 10.0
			if _t(j.get("armor")):
				j.armor = _n(j.armor) - 1.0
				return "차의 온기가 충격을 막았다"
			j.hp = _n(j.get("hp")) - 2.0
			j.hurt = 0.5
			if j.hp <= 0.0:
				j.hp = 6.0
				Flight.reset(p as Player, int(p.stage), int(p.home))
				_assign(f, spawn_wave.call(g, den(g), str(f.get("type"))))
				f.merge({"active": false, "wind": 0.0}, true)
				return "솔바람이 문길을 일으켰다 · 기력 회복"
			return "피격 · 금빛이 번쩍일 때 받아치기"
	elif expert:
		if _n(f.get("broken")) > 0.0 or _n(f.get("swing")) > 0.0:
			return ""
		var dx: float = (p.x - float(f.x)) / maxf(0.01, d)
		var dz: float = (p.z - float(f.z)) / maxf(0.01, d)
		var cycle := int(_n(f.cycle))
		var style: String = animal.style[cycle % 3]
		var target := 3.1 if style == "rush" else 1.76
		var stride := minf(animal.pace, maxf(-1.9, (d - target) * 3.0))
		var strafe := (-1.0 if cycle % 2 else 1.0) * (1.65 if _n(f.get("block")) > 0.0 else float(animal.flank))
		f.x = float(f.x) + (dx * stride - dz * strafe) * dt
		f.z = float(f.z) + (dz * stride + dx * strafe) * dt
		f.cool = _n(f.get("cool")) - dt
		# Let a rusher get back to launch distance after skirting cover.
		# A cornered animal can still attack after a short delay.
		var ready: bool = style != "rush" or d >= 2.85 or f.cool < -1.45
		if ready and f.cool <= 0.0 and not CombatSpace.blocked(p, f) and d < target + 0.65 and _n(f.get("block")) <= 0.0:
			f.style = style
			f.angle = atan2(dx, dz)
			f.reach = 3.65 if style == "rush" else (2.55 if style == "slam" else 2.24)
			f.wind = 1.45 if style == "slam" else float(animal.wind)
			f.charge = 1.9 if style == "rush" else 0.0
			f.cycle = float(cycle + 1)
	elif d > 1.65 + CombatSpace.head:  # the longer predator body (combat_space.gd head) must still reach its attack distance
		f.x = float(f.x) + ((p.x - float(f.x)) / d) * dt * 2.4
		f.z = float(f.z) + ((p.z - float(f.z)) / d) * dt * 2.4
	else:
		f.cool = _n(f.get("cool")) - dt
		if f.cool <= 0.0 and not CombatSpace.blocked(p, f):
			f.wind = 1.05
	return ""


## choose(j, tea)
static func choose(j: Dictionary, tea: String) -> String:
	if j.get("phase") != "choose" or not TEAS.has(tea):
		return ""
	if not _t(j.get("leaves")) or not _t(j.get("water")):
		var miss := PackedStringArray()
		if not _t(j.get("leaves")):
			miss.append("찻잎")
		if not _t(j.get("water")):
			miss.append("샘물")
		return "부족한 재료 · " + " · ".join(miss) + "\n돌샘 옆에서 채집하세요."
	j.tea = tea
	j.phase = "heat"
	j.clock = 0.0
	j.strokes = 0.0
	j.heat = 48.0
	j.steep = 0.0
	return ""


## serve(j, ground): each press advances the brew; the last one drinks.
static func serve(j: Dictionary, ground: int) -> String:
	var matcha: bool = j.get("tea") == "matcha"
	var t: Array = TEAS[j.get("tea", "green")]
	var name: String = t[0]
	var temp := float(t[1])
	var seconds := float(t[2])
	var phase: String = str(j.get("phase", ""))
	if phase == "heat":
		j.phase = "whisk" if matcha else "steep"
		j.clock = 0.0
		return ""
	if phase == "whisk":
		j.strokes = _n(j.get("strokes")) + 1.0
		if j.strokes >= 7.0:
			j.phase = "sip"
			j.clock = 0.0
		return ""
	if phase == "steep":
		j.steep = _n(j.get("clock"))
		j.phase = "pour"
		j.clock = 0.0
		return ""
	if phase == "pour":
		j.phase = "sip"
		j.clock = 0.0
		return ""
	if phase != "sip":
		return ""
	j.leaves = _n(j.get("leaves")) - 1.0
	j.water = _n(j.get("water")) - 1.0
	j.drink = 1.6
	j.cups = _n(j.get("cups")) + 1.0
	_quest_brew(j, ground)
	var good := absf(_n(j.get("heat")) - temp) <= 6.0 and (matcha or absf(_n(j.get("steep")) - seconds * (0.85 if Tour._flag(j, "questDone", 2) else 1.0)) <= 1.5)
	var duration := (120.0 if good else 45.0) * (1.1 if Tour._flag(j, "questDone", 1) else 1.0)
	match j.tea:
		"green":
			j.clear = duration
		"oolong":
			j.roast = duration
		"red":
			j.strong = duration
		"dark":
			j.bright = duration
	if j.tea == "yellow" or matcha:
		j.armor = _n(j.get("armor")) + (2.0 if good else 1.0)
	if j.tea == "white" or matcha:
		j.hp = minf(6.0, _n(j.get("hp")) + (4.0 if good else 2.0))
	j.flavor = name + " · " + str(t[3]) + ("의 긴 여운" if good else ("에 섞인 떫은맛" if _n(j.heat) > temp + 6.0 or _n(j.steep) > seconds + 1.5 else "이 옅게 남는다"))
	j.finished = _t(j.get("finished")) or (ground == 3 and _n(j.get("build")) == 3.0)
	j.phase = ""
	return str(j.flavor) + " · " + str(t[4])


## quests.js questBrew() (owner: quests, B7). ponytail: kept here until quests.gd exists.
static func _quest_brew(j: Dictionary, ground: int) -> void:
	if ground < 0 or not _t(j.get("questStarted")):
		return
	if not j.get("questTea") is Dictionary:
		j.questTea = {}
	var progress: Dictionary = j.questTea
	if Tour._flag(j, "questStarted", 1) and j.tea == "matcha" and _n(j.get("strokes")) >= 7.0:
		progress["1"] = true
	if Tour._flag(j, "questStarted", 2) and _t(j.get("spring")) and ground == 2 and j.tea == "oolong":
		progress["2"] = true
	if Tour._flag(j, "questStarted", 4) and j.tea == "green":
		if ground == 4:
			progress["firstGreen"] = true
		elif _t(progress.get("firstGreen")):
			progress["4"] = true
