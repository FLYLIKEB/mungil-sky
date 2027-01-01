# main.js boundaries(), scenery.js resolveScenery(), environment.js streams/bank/act()/update() (rock, fire, stream).
class_name Obstacles
extends RefCounted
## What a walker bumps into besides the house walls: residents, witnesses and
## the merchants' table (repel), pines (repel 0.62), and each island's river
## stone (pushed by Y/earth, rolls, bounces off pines and the coast, hits the
## predator and the walker). State lives in the save (j.environment, j.felled),
## as in the original. Not ported: camp.js constrainHall (빈 다실 hall walls,
## build >= 2) and warnAnimals (B5 wildlife alarm).

var pines: Array = []  # world.js trees {id, x, z, felled} (bake manifest.obstacles.pines)
var solids: Array = []  # scenery.js oriented boxes (bake manifest.solids)
var far: Array = []  # issue 11: boxes away from the house (the kiln, issue 10's poles and cairn, the 평상): resolved anywhere on the islands
var streams: Array = []  # environment.js streams {spring, length, dx, dz}
var zones: Array = []  # j.environment
var _session: Dictionary = {}


func _init(boxes: Array = [], trees: Array = []) -> void:
	solids = boxes
	for t: Dictionary in trees:
		pines.append({"id": int(t.id), "x": float(t.x), "z": float(t.z), "felled": bool(t.get("felled", false))})
	Tour.load_world()
	for i in Terrain.ISLANDS.size():
		var a := Terrain.island(i)
		var spring: Dictionary = Tour.world.places[i].spring
		var x: float = a.x + (-1.0 if i == 2 else 1.0) * (a.w - 0.12) - float(spring.x)
		var z: float = a.z - float(spring.z)
		var length := sqrt(x * x + z * z)
		streams.append({"spring": spring, "length": length, "dx": x / length, "dz": z / length})


## main.js world.restoreTrees(j.felled)
func restore_trees(felled: Array) -> void:
	for t: Dictionary in pines:
		t.felled = felled.has(float(t.id)) or felled.has(t.id)


static func dist(a: Variant, b: Variant) -> float:
	var dx := float(a.x) - float(b.x)
	var dz := float(a.z) - float(b.z)
	return sqrt(dx * dx + dz * dz)


## scenery.js resolveScenery(): push out of each oriented box. q has x, y, z.
static func resolve_scenery(boxes: Array, q: Variant) -> void:
	for b: Dictionary in boxes:
		var y := float(q.y)
		if y > float(b.top) or y + 1.6 < float(b.bottom):
			continue
		var c: float = b.c
		var s: float = b.s
		var dx := float(q.x) - float(b.x)
		var dz := float(q.z) - float(b.z)
		var u := dx * c - dz * s
		var v := dx * s + dz * c
		var du := float(b.w) + 0.23 - absf(u)
		var dv := float(b.d) + 0.23 - absf(v)
		if du <= 0.0 or dv <= 0.0:
			continue
		var px := (signf(u) if u != 0.0 else 1.0) * du if du < dv else 0.0
		var pz := 0.0 if du < dv else (signf(v) if v != 0.0 else 1.0) * dv
		q.x = float(q.x) + px * c + pz * s
		q.z = float(q.z) + pz * c - px * s


## main.js boundaries(q), after every 1/120 s step.
func boundaries(q: Object) -> void:
	var g := int(q.ground)
	if g < 0:
		return
	var place: Dictionary = Tour.world.places[g]
	var site: Variant = Tour.world.homes.get(g)
	if place.witness != null:
		_repel(q, place.witness, 0.83)
	if place.resident != null:
		_repel(q, place.resident, 0.76)
		if site != null and site.table != null:
			_repel(q, site.table, 0.59)
	if site != null and dist(q, site) < 5.0:
		resolve_scenery(solids, q)
		q.y = Tour.walk_height(site, q, Terrain.height(g, q.x, q.z))
	resolve_scenery(far, q)  # issue 11: the same push-out as the house's, for what stands elsewhere
	for t: Dictionary in pines:
		if not t.felled and int(t.id) / 2 == g:
			_repel(q, t, 0.62)


## A head-on approach to a resident can cancel every step towards a seal.
## Spend that blocked motion following the obstacle's arc (guided only).
static func _repel(q: Object, a: Variant, r: float) -> void:
	var d := dist(q, a)
	if d >= r:
		return
	var nx: float = (q.x - float(a.x)) / d if d else 1.0
	var nz: float = (q.z - float(a.z)) / d if d else 0.0
	var across: float = nz * q.vx - nx * q.vz
	var arc := (signf(across) if across != 0.0 else 1.0) * minf(0.08, r - d) / r if q.get("auto") else 0.0
	q.x = float(a.x) + (nx * cos(arc) + nz * sin(arc)) * r
	q.z = float(a.z) + (nz * cos(arc) - nx * sin(arc)) * r


## environment.js bank(): distance from the stream bed.
static func bank(q: Variant, s: Dictionary) -> float:
	var x := float(q.x) - float(s.spring.x)
	var z := float(q.z) - float(s.spring.z)
	var u := clampf(x * float(s.dx) + z * float(s.dz), 0.0, float(s.length))
	var ex := x - float(s.dx) * u
	var ez := z - float(s.dz) * u
	return sqrt(ex * ex + ez * ez)


## environment.js patch(): one island's zone.
static func fresh_zone(i: int) -> Dictionary:
	var a := Terrain.island(i)
	return {"rock": {"x": a.x - 1.93, "z": a.z + (2.4 if i == 4 else -0.44), "vx": 0.0, "vz": 0.0, "spin": 0.0},
		"charge": 0.0, "recharge": 0.0, "fire": 0.0, "tree": -1.0, "wet": 0.0, "blocked": false, "prizes": [], "cooldown": 0.0, "contact": 0.0}


func _load(j: Dictionary) -> void:
	if is_same(_session, j):
		return
	_session = j
	if not j.get("environment") is Array:
		var z: Array = []
		for i in Terrain.ISLANDS.size():
			z.append(fresh_zone(i))
		j.environment = z
	zones = j.environment


func _tree(id: Variant) -> Variant:
	var k := int(id)
	return pines[k] if k >= 0 and k < pines.size() else null


func _target(q: Object, j: Dictionary) -> Dictionary:
	_load(j)
	var g := int(q.ground)
	if g < 0 or str(j.get("phase", "")) != "" or g >= zones.size():
		return {}
	var zone: Dictionary = zones[g]
	var tree: Variant = null
	for t: Dictionary in pines:
		if not t.felled and int(t.id) / 2 == g and dist(t, q) < 2.2:
			tree = t
			break
	var burning: Variant = _tree(zone.tree)
	if float(zone.fire) > 0.0 and burning != null and dist(q, burning) < 2.85:
		return {"kind": "out", "zone": zone}
	if dist(q, zone.rock) < 2.18:
		return {"kind": "push", "zone": zone}
	if tree != null and not Tour._t(zone.fire) and not Tour._t(zone.wet):
		return {"kind": "fire", "zone": zone, "tree": tree}
	if bank(q, streams[g]) < 1.6:
		return {"kind": "spark", "zone": zone}
	return {}


## environment.js hint()
func hint(q: Object, j: Dictionary) -> String:
	var a := _target(q, j)
	if a.is_empty():
		return ""
	var z: Dictionary = a.zone
	match str(a.kind):
		"push": return "바위 굴리기"
		"out": return "샘물로 끄기" if Tour._t(j.get("water")) else "불 끄기 · 샘물 필요"
		"fire": return "솔잎에 불 붙이기"
	if z.blocked:
		return "물길 막힘 · 돌을 밀기"
	if Tour._t(z.charge):
		return "감전 주의 · 물 밖으로"
	return "벼락돌 충전 중" if Tour._t(z.recharge) else "개울에 벼락 흘리기"


func _reward(z: Dictionary, j: Dictionary, key: String) -> String:
	if (z.prizes as Array).has(key):
		return ""
	(z.prizes as Array).append(key)
	j.leaves = Tour._n(j.get("leaves")) + 1
	return " · 찻잎 +1"


## environment.js act(): the Y/earth button.
func act(q: Object, j: Dictionary) -> String:
	var a := _target(q, j)
	if a.is_empty():
		return ""
	var z: Dictionary = a.zone
	var r: Dictionary = z.rock
	match str(a.kind):
		"push":
			var d := dist(q, r)
			if float(z.contact) > 0.0:
				return "바위가 구르고 있다"
			r.vx = (float(r.x) - q.x) * 11.0 / d if d else -11.0
			r.vz = (float(r.z) - q.z) * 11.0 / d if d else 0.0
			q.vx = -float(r.vx) * 0.28
			q.vz = -float(r.vz) * 0.28
			z.contact = 0.35
			return "바위를 밀었다 · 되튀는 돌을 피하세요"
		"out":
			if not Tour._t(j.get("water")):
				return "샘물이 필요합니다 · 돌샘에서 E"
			j.water = Tour._n(j.water) - 1
			z.fire = 0.0
			z.wet = 9.0
			return "불을 껐다 · 샘물 −1" + _reward(z, j, "rescue")
		"fire":
			z.tree = float(a.tree.id)
			z.fire = 9.0
			return "마른 솔잎에 불이 붙었다 · 샘물로 끄기 Y"
	if z.blocked or float(z.recharge) > 0.0:
		return hint(q, j)
	z.charge = 3.7
	z.recharge = 9.0
	return "1초 뒤 방전 · 개울에서 벗어나세요"


## environment.js update(): every island's stone and hazards, once per frame
## after the walker's steps. `players` are the walkers (P1, P2). Returns the
## announcement, like the original.
func update(dt: float, players: Array, j: Dictionary, active: bool, p1: Object = null) -> String:
	_load(j)
	var message := ""
	var foes: Array = j.get("foes", [])
	for i in zones.size():
		var z: Dictionary = zones[i]
		var a := Terrain.island(i)
		var s: Dictionary = streams[i]
		var r: Dictionary = z.rock
		var f: Variant = foes[i] if i < foes.size() else null
		var tree: Variant = _tree(z.tree)
		if tree == null or tree.felled:
			z.fire = 0.0
		if not active or str(j.get("phase", "")) != "":
			continue
		for key: String in ["fire", "wet", "charge", "recharge", "cooldown", "contact"]:
			z[key] = maxf(0.0, Tour._n(z.get(key)) - dt)
		var left := dt
		while left > 0.0:
			var h := minf(left, 1.0 / 60.0)
			var speed := sqrt(float(r.vx) ** 2 + float(r.vz) ** 2)
			if speed < 0.075:
				r.vx = 0.0
				r.vz = 0.0
				break
			r.x = float(r.x) + float(r.vx) * h
			r.z = float(r.z) + float(r.vz) * h
			r.spin = Tour._n(r.get("spin")) + speed * h / 0.65
			var damping := exp(-h * (2.2 if bank(r, s) < 0.8 else 0.93))
			r.vx = float(r.vx) * damping
			r.vz = float(r.vz) * damping
			r.y = Terrain.height(i, r.x, r.z) + 0.57
			resolve_scenery(solids, r)
			var rim := dist(r, a)
			var edge := Terrain.radius(i, atan2(float(r.z) - a.z, float(r.x) - a.x))
			if rim > edge - 0.7:
				var nx: float = (float(r.x) - a.x) / rim
				var nz: float = (float(r.z) - a.z) / rim
				r.x = a.x + nx * (edge - 0.7)
				r.z = a.z + nz * (edge - 0.7)
				var kick := maxf(0.0, float(r.vx) * nx + float(r.vz) * nz) * 1.72
				r.vx = float(r.vx) - nx * kick
				r.vz = float(r.vz) - nz * kick
			for pine: Dictionary in pines:
				if pine.felled or int(pine.id) / 2 != i:
					continue
				var d := dist(r, pine)
				if d >= 0.89 or not d:
					continue
				var nx: float = (float(r.x) - float(pine.x)) / d
				var nz: float = (float(r.z) - float(pine.z)) / d
				var impulse := 1.55 * minf(0.0, float(r.vx) * nx + float(r.vz) * nz)
				r.x = float(pine.x) + nx * 0.89
				r.z = float(pine.z) + nz * 0.89
				r.vx = float(r.vx) - nx * impulse
				r.vz = float(r.vz) - nz * impulse
			if f is Dictionary and Tour._t(f.get("hp")) and speed > 2.5 and dist(r, f) < 1.21 and float(z.contact) < 0.34:
				f.contact = 0.25
				f.recoilX = float(r.vx) / speed
				f.recoilZ = float(r.vz) / speed
				f.broken = 2.0
				f.cool = 2.0
				f.wind = 0.0
				f.hit = 0.31
				f.block = 0.0
				# Defeat and wave progression still belong to the combat system.
				f.hp = maxf(1.0, float(f.hp) - 2.0)
				r.vx = float(r.vx) * -0.6
				r.vz = float(r.vz) * -0.6
				z.contact = 0.6
				message = "바위에 맞아 " + str(f.get("type", "")) + "의 균형이 무너졌다" + _reward(z, j, "rock")
			left -= 1.0 / 60.0
		z.blocked = bank(r, s) < 0.7
		if z.blocked:
			z.charge = 0.0
		var live: bool = float(z.charge) > 0.0 and float(z.charge) <= 2.7
		var burning: bool = float(z.fire) > 0.0 and float(z.fire) < 7.0
		if f is Dictionary and Tour._t(f.get("hp")) and ((live and bank(f, s) < 0.79) or (burning and dist(f, tree) < 1.9)):
			f.wind = 0.0
			f.cool = 1.9
			f.broken = 1.8
			f.block = 0.0
			f.hit = 0.14
			var key := "shock" if live else "heat"
			if not (z.prizes as Array).has(key):
				message = str(f.get("type", "")) + "의 발이 묶였다" + _reward(z, j, key)
		for q: Object in players:
			if int(q.ground) != i or q.get("auto"):
				continue
			var wet := bank(q, s) < 0.77
			if wet and not z.blocked and dist(q, a) < a.w - 1.0:
				q.vx += float(s.dx) * dt * 4.1
				q.vz += float(s.dz) * dt * 4.1
			var d := dist(q, r)
			var speed := sqrt(float(r.vx) ** 2 + float(r.vz) ** 2)
			var impact := d < 0.95 and speed > 2.5 and not Tour._t(z.contact)
			if d < 0.94:
				var nx: float = (q.x - float(r.x)) / d if d else 1.0
				var nz: float = (q.z - float(r.z)) / d if d else 0.0
				# Walking into a resting stone slides it slowly. Only a deliberate
				# throw builds enough speed to stagger an opponent.
				if not impact and speed < 2.5 and dist(r, a) < Terrain.radius(i, atan2(float(r.z) - a.z, float(r.x) - a.x)) - 1.1:
					var push := minf(1.8, maxf(0.0, -(q.vx * nx + q.vz * nz)))
					r.vx = -nx * push
					r.vz = -nz * push
				q.x = float(r.x) + 0.94 * nx
				q.z = float(r.z) + 0.94 * nz
				if impact:
					q.vx = nx * 7.0
					q.vz = nz * 7.0
					r.vx = float(r.vx) * -0.43
					r.vz = float(r.vz) * -0.43
					z.contact = 0.55
			var dodging: bool = Tour._t(j.get("dodge")) if q == p1 else Tour._t(q.get("dodge"))
			if not Tour._t(z.cooldown) and not Tour._t(j.get("hurt")) and not dodging \
					and ((wet and live) or (burning and dist(tree, q) < 1.29) or impact):
				z.cooldown = 2.9
				j.hurt = 0.44
				j.impact = 0.16
				if Tour._t(j.get("armor")):
					j.armor = Tour._n(j.armor) - 1
					message = "차의 온기가 충격을 막았다"
				else:
					j.hp = maxf(2.0, Tour._n(j.get("hp")) - 2.0)
					message = "바위에 부딪혔다" if impact else ("감전 · 물에서 벗어나세요" if wet and live else "뜨거운 불길 · 샘물로 끄기 Y")
	return message
