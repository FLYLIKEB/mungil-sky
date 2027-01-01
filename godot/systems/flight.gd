# flight.js reset()/action()/step() with manoeuvre, winds, rescue, swimStep, climbStep, waterTarget, downhill; homes.js homeSites/inside/porch/walkHeight/visitAim; beaches.js beachFloor; terrain.js routes
class_name Flight
extends RefCounted
## Everything flight.js step() does to the pilot, with the original numbers.
## Static on purpose: autoplay/coop (B11) and sea quests call the same
## step()/action()/swim_step()/climb_step() on any Player, as the JS does.
## Events returned like the original: "", "rescue", "splash", "summit", "seal".

const PATHS := [[1, 4], [2, 0], [3, 5, 1], [2], [0], [2]]
const SEAL_SHIFT := [[3, 1], [-4, -2], [2, 1]]  # flight.js seals: islands 1..3 offset
const WIND_PAIRS := [[0, 1], [1, 2], [2, 3], [0, 4], [2, 5]]
# homes.js plots: island, kind, title, route line, sample k, side
const PLOTS := [[0, "merchant", "솔재 찻집", 0, 42, 1], [1, "oribe", "오리베의 정자", 1, 46, -1], [2, "potter", "도공의 공방", 0, 50, -1], [4, "master", "숲의 다실", 0, 46, 1], [5, "monk", "설원 산사", 0, 40, -1]]

static var _winds: Array[Dictionary] = []
static var _homes: Dictionary = {}
static var _trails: Array = []


static func isle(i: int) -> Vector3:
	var a := Terrain.island(i)
	return Vector3(a.x, a.y, a.z)


static func seal(i: int) -> Vector3:
	var a := isle(i + 1)
	return Vector3(a.x + SEAL_SHIFT[i][0], a.y, a.z + SEAL_SHIFT[i][1])


static func dist(ax: float, az: float, bx: float, bz: float) -> float:
	return Vector2(ax - bx, az - bz).length()


## flight.js winds: a 6 m column halfway between two islands, 9 m above the higher.
static func winds() -> Array[Dictionary]:
	if _winds.is_empty():
		for w: Array in WIND_PAIRS:
			var a := isle(w[0])
			var b := isle(w[1])
			_winds.append({"x": (a.x + b.x) / 2.0, "z": (a.z + b.z) / 2.0, "y": maxf(a.y, b.y) + 9.0, "r": 6.0, "from": w[0], "to": w[1]})
	return _winds


# --- terrain.js routes() -------------------------------------------------

static func _sample(f: Callable) -> Array[Vector2]:
	var out: Array[Vector2] = [f.call(0.0)]
	for k in range(1, 81):
		var v: Vector2 = f.call(k / 80.0)
		var u: Vector2 = out[out.size() - 1]
		var count := ceili(u.distance_to(v))
		for j in range(1, count + 1):
			out.append(u + (v - u) * j / count)
	return out


static func _pt(i: int, angle: float, r: float) -> Vector2:
	var a := Terrain.island(i)
	return Vector2(a.x + r * cos(angle), a.z + r * sin(angle))


## [main, lower, shortcut] trails, x/z as Vector2.
static func routes(i: int) -> Array:
	var l: Dictionary = Terrain._layout(i)
	var a := Terrain.island(i)
	var m: float = l.m
	var s: float = l.s
	var summit: Vector2 = l.summit
	var shelf: Vector2 = l.shelf
	var c := Vector2(a.x, a.z)
	var angle := atan2(sin(s - m), cos(s - m))
	var start := _pt(i, m + angle * 0.21, a.w * 0.58)
	var main := _sample(func(t: float) -> Vector2:
		var d := a.w * 0.58 + (summit.distance_to(c) - a.w * 0.58) * t
		return _pt(i, m + angle * (0.21 * (1.0 - t) + 0.095 * sin(3.0 * PI * t)), d))
	var lower := _sample(func(t: float) -> Vector2:
		var d := a.w * 0.58 + (shelf.distance_to(c) - a.w * 0.58) * t
		var b := s - angle * (0.79 * pow(1.0 - t, 3.0) + 0.065 * sin(2.0 * PI * t))
		return _pt(i, b, minf(d, Terrain.radius0(i, b) - 1.9)))  # gd-cast: 솔재's own rim, not the 안개산 spur
	var shortcut := _sample(func(t: float) -> Vector2:
		var b := m + angle * t
		var d := (1.0 - t) * summit.distance_to(c) + t * shelf.distance_to(c)
		return _pt(i, b, minf(d, Terrain.radius0(i, b) - 2.8)))  # gd-cast: 솔재's own rim
	main[0] = start
	lower[0] = start
	return [main, lower, shortcut]


# --- homes.js ------------------------------------------------------------

## homeSites(): {} for islands without a house (빈 다실).
static func home(i: int) -> Dictionary:
	if _homes.is_empty():
		for pl: Array in PLOTS:
			var k: int = pl[4]
			var side: float = pl[5]
			var n: int = pl[0]
			var road: Array = (routes(n)[pl[3]] as Array).slice(0, k + 2)
			var ahead: Vector2 = road[k + 1]
			var behind: Vector2 = road[k - 1]
			var angle := atan2(ahead.x - behind.x, ahead.y - behind.y) - side * PI / 2.0
			var gate: Vector2 = road[k]
			var room := n != 1
			var site := {"i": n, "kind": pl[1], "title": pl[2], "c": cos(angle), "s": sin(angle), "angle": angle, "room": room, "gate": gate, "road": road.slice(0, -1)}
			site.x = gate.x - 4.12 * float(site.s)
			site.z = gate.y - 4.12 * float(site.c)
			site.y = Terrain.height(n, site.x, site.z) + 1.04
			var resident := site_at(site, 0.25 if (n == 0 or n == 2) else 0.0, -0.78 if room else 1.88)
			var spot := Vector3(resident.x, float(site.y) if room else Terrain.height(n, resident.x, resident.y), resident.y)
			site.spot = spot
			site.table = Vector2(spot.x - 0.83 * float(site.c), spot.z + 0.83 * float(site.s)) if n < 3 else null
			_homes[n] = site
	return _homes.get(i, {})


static func site_at(site: Dictionary, u: float, v: float) -> Vector2:
	var c: float = site.c
	var s: float = site.s
	return Vector2(float(site.x) + c * u + s * v, float(site.z) + c * v - s * u)


static func site_local(site: Dictionary, x: float, z: float) -> Vector2:
	var c: float = site.c
	var s: float = site.s
	var dx := x - float(site.x)
	var dz := z - float(site.z)
	return Vector2(dx * c - dz * s, dx * s + dz * c)


static func inside(site: Dictionary, p: Player) -> bool:
	if site.is_empty() or not site.room or p.ground != int(site.i):
		return false
	var l := site_local(site, p.x, p.z)
	return absf(l.x) < 2.4 and absf(l.y) < 2.1 and absf(p.y - float(site.y)) < 0.4


static func porch(site: Dictionary, p: Player) -> bool:
	if site.is_empty() or not site.room or p.ground != int(site.i) or absf(p.x - float(site.x)) > 5.0 or absf(p.z - float(site.z)) > 5.0:
		return false
	var l := site_local(site, p.x, p.z)
	return (absf(l.x) < 2.4 and absf(l.y) < 2.1) or (absf(l.x) < 1.1 and l.y >= 2.1 and l.y < 4.0)


static func walk_height(site: Dictionary, p: Player, ground_y: float) -> float:
	if not porch(site, p):
		return ground_y
	var v := site_local(site, p.x, p.z).y
	return ground_y + (float(site.y) - ground_y) * minf(1.0, (4.0 - v) / 1.8)


static func visit_aim(site: Dictionary, p: Player, enter: bool) -> Vector2:
	var l := site_local(site, p.x, p.z)
	var u := l.x
	var v := l.y
	var here := Vector2(p.x, p.z)
	if site.room and (inside(site, p) or (absf(u) < 0.76 and v > 1.6 and v < 4.4)):
		if site.table != null and v < -1.2 and u < 0.98:
			return site_at(site, 1.16, -1.72)
		if site.table != null and v < -0.12 and u > 0.75:
			return site_at(site, 1.13, 0.45)
		if enter:
			return site_at(site, 0.0, 0.45)
		if v < 2.1 and absf(u) > 0.55:
			return site_at(site, 0.0, 1.15)
		if v < 3.78:
			return site.gate
	var road: Array = site.road
	var k := 0
	for n in range(1, road.size()):
		if here.distance_to(road[n]) < here.distance_to(road[k]):
			k = n
	if not enter:
		return road[maxi(0, k - 6)]
	var spot: Vector3 = site.spot
	if here.distance_to(site.gate) < 0.44 or (not site.room and here.distance_to(Vector2(spot.x, spot.z)) < 2.35):
		return site_at(site, 0.0, 0.45 if site.room else 2.7)
	return road[mini(k + 6, road.size() - 1)]


## beaches.js beachFloor(): the sand under a swimmer's feet.
static func beach_floor(i: int, x: float, z: float) -> float:
	var a := Terrain.island(i)
	var angle := atan2(z - a.z, x - a.x)
	var d := Vector2(x - a.x, z - a.z).length() - Terrain.radius(i, angle)
	var exposure := cos(3.0 * angle + a.z * 0.12 + a.x * 0.31)
	var shelter := smoothstep(-0.25, 0.85, exposure) * smoothstep(3.0, 13.0, Terrain.radius(i, angle) - a.w)
	if shelter == 0.0:
		return -20.0
	var width := shelter * (4.4 + 0.85 * sin(angle * 13.0 + a.y))
	return -20.0 + 5.33 * shelter - 0.11 * d - 0.33 * pow(maxf(0.0, d - width * 0.54), 2.0)


# --- flight.js -----------------------------------------------------------

static func clear_tricks(p: Player) -> void:
	p.folded = false
	p.can_bank = false
	p.caught_jet = false
	p.plunge = 0.0
	p.surge = 0.0
	p.bank = 0.0
	p.trick_time = 0.0
	p.trick_chain = 0
	p.trick = ""


static func _trick(p: Player, name: String) -> void:
	p.trick = name
	p.trick_chain += 1
	p.trick_time = 2.4


static func _manoeuvre(p: Player, dt: float, x: float, z: float) -> void:
	p.surge = maxf(0.0, p.surge - dt)
	p.trick_time = maxf(0.0, p.trick_time - dt)
	p.bank *= exp(-5.0 * dt)
	if p.trick_time == 0.0:
		p.trick = ""
		p.trick_chain = 0
	var input := Vector2(x, z).length()
	if not p.glide:
		if p.folded and input >= 0.7 and p.vy < 0.0:
			p.plunge = minf(1.0, p.plunge + dt * 2.0)
		else:
			p.plunge = maxf(0.0, p.plunge - dt * 4.0)
		return
	if p.surge == 0.0 or not p.can_bank or input < 0.7:
		return
	var spd := Vector2(p.vx, p.vz).length()
	var cross := (p.vx * z - p.vz * x) / input
	var dot := (p.vx * x + p.vz * z) / input
	if spd > 9.0 and dot < 0.44 * spd and absf(cross) > 0.7 * spd:
		p.bank = signf(cross)
		p.can_bank = false
		var carry := minf(spd, 18.0) * 0.83 / input
		p.vx = x * carry + p.vx * 0.17
		p.vz = z * carry + p.vz * 0.17
		p.surge = minf(1.35, p.surge + 0.35)
		_trick(p, "꽃잎 선회")


static func reset(p: Player, stage: int = 0, home_i: int = -1) -> void:
	if home_i < 0:
		home_i = stage
	clear_tricks(p)
	var a := isle(home_i)
	p.x = a.x
	p.y = a.y
	p.z = a.z
	p.stage = stage
	p.vx = 0.0
	p.vy = 0.0
	p.vz = 0.0
	p.ground = home_i
	p.home = home_i
	p.dest = PATHS[home_i][0]
	p.glide = false
	p.auto = false
	p.boost = false
	p.queued = false
	p.leaving = false
	p.return_inland = -1
	p.rescue_wind = false
	p.lifting = false
	p.won = stage == 3
	p.swim = false
	p.climb = false
	p.wall = -1
	p.dive = 0.0
	p.grip = 0.0
	p.splash_age = -1.0


static func action(p: Player) -> void:
	if porch(home(p.ground), p):
		p.leaving = true
		return
	if p.swim:
		p.dive = 1.15
		return
	if p.climb:
		var a := isle(p.wall)
		var push := 12.0 / dist(p.x, p.z, a.x, a.z)
		p.vx = (p.x - a.x) * push
		p.vz = (p.z - a.z) * push
		p.vy = 9.0 * Tune.jump
		p.climb = false
		p.wall = -1
		p.splash_age = -1.0
		return
	if p.ground >= 0:
		p.queued = Terrain.gap(p.ground, p.x, p.z) > -1.7
		p.vy = 7.0 * Tune.jump
		p.ground = -1
	else:
		p.queued = false
		p.glide = not p.glide
		if not p.glide:
			p.folded = not p.auto
			p.plunge = 0.0
			p.surge = 0.0
			p.bank = 0.0
		else:
			if not p.auto and p.folded and p.plunge >= 0.78 and p.vy < -7.0:
				p.surge = 0.8 + 0.4 * p.plunge
				p.vy = maxf(p.vy, -2.4)
				p.can_bank = true
				p.caught_jet = false
				_trick(p, "백합 가속")
			p.folded = false
			p.plunge = 0.0


## waterTarget(): nearest shore, unit direction towards its island and the gap.
static func water_target(x: float, z: float) -> Dictionary:
	var index := 0
	var nearest := INF
	for i in Terrain.ISLANDS.size():
		var d := Terrain.gap(i, x, z) - 0.55
		if d < nearest:
			index = i
			nearest = d
	var a := isle(index)
	var d := dist(x, z, a.x, a.z)
	return {"index": index, "dx": (a.x - x) / d if d != 0.0 else 1.0, "dz": (a.z - z) / d if d != 0.0 else 0.0, "distance": maxf(0.0, nearest)}


static func swim_step(p: Player, dt: float, x: float, z: float) -> void:
	var blend := 1.0 - exp(-7.0 * dt)
	p.vx += (x * 7.0 - p.vx) * blend
	p.vz += (z * 7.0 - p.vz) * blend
	p.x += p.vx * dt
	p.z += p.vz * dt
	p._resolve_scenery()  # 끊긴 백합교: round the piers (the islands' scenery stands far above the water)
	p.dive = maxf(0.0, p.dive - dt)
	var level := -15.9 - (2.5 * sin(PI * p.dive / 1.15) if p.dive > 0.0 else 0.0)
	p.vy = (level - p.y) * blend / dt
	p.y += p.vy * dt
	var w := water_target(p.x, p.z)
	var index: int = w.index
	var dx: float = w.dx
	var dz: float = w.dz
	var g: float = w.distance
	var a := isle(index)
	if g == 0.0:
		var edge := Terrain.radius(index, atan2(-dz, -dx)) + 0.55
		p.x = a.x - dx * edge
		p.z = a.z - dz * edge
		var inward := maxf(0.0, p.vx * dx + p.vz * dz)
		p.vx -= inward * dx
		p.vz -= inward * dz
	p.y = maxf(p.y, beach_floor(index, p.x, p.z))
	p.grip = p.grip + dt if g <= 0.22 and x * dx + z * dz >= 0.3 and p.dive == 0.0 and p.y >= -16.15 else 0.0
	if p.grip >= 0.16:
		p.swim = false
		p.climb = true
		p.wall = index
		p.grip = 0.0
		p.vx = 0.0
		p.vy = 0.0
		p.vz = 0.0


static func climb_step(p: Player, dt: float, x: float, z: float) -> String:
	var a := isle(p.wall)
	var d := dist(p.x, p.z, a.x, a.z)
	var dx := (a.x - p.x) / d
	var dz := (a.z - p.z) / d
	var input := x * dx + z * dz
	p.vy = 6.5 * minf(1.0, input * 1.6) if input >= 0.3 else 0.0
	p.y += p.vy * dt
	var edge := Terrain.radius(p.wall, atan2(-dz, -dx))
	var top := Terrain.height(p.wall, a.x - dx * edge, a.z - dz * edge)
	var rim := edge + 0.55 - 1.35 * maxf(0.0, minf(1.0, p.y - top + 1.0))
	p.x = a.x - dx * rim
	p.z = a.z - dz * rim
	if p.y < top:
		return ""
	var index := p.wall
	if p.home != index:
		p.dest = PATHS[index][0]
	p.ground = index
	p.home = index
	p.y = Terrain.height(index, p.x, p.z)
	p.vy = 0.0
	p.wall = -1
	p.climb = false
	p.splash_age = -1.0
	return "summit"


static func _downhill(p: Player) -> Vector2:
	var site := home(p.ground)
	if porch(site, p):
		return visit_aim(site, p, false)
	if _trails.is_empty():
		for i in Terrain.ISLANDS.size():
			_trails.append(routes(i).slice(0, 2))
	var closest := INF
	var h := isle(p.home)
	var aim := Vector2(h.x, h.z)
	var here := Vector2(p.x, p.z)
	for path: Array in _trails[p.home]:
		for i in path.size():
			var d := here.distance_to(path[i])
			if d >= closest:
				continue
			closest = d
			aim = path[maxi(0, i - 8)]
	return aim


static func _wind_between(a: int, b: int) -> Dictionary:
	for w: Dictionary in winds():
		if (w.from == a and w.to == b) or (w.to == a and w.from == b):
			return w
	return {}


static func step(p: Player, dt: float, x: float, z: float) -> String:
	if p.splash_age >= 0.0:
		p.splash_age += dt
	if p.swim or p.climb:
		if p.auto:
			reset(p, p.stage, p.home)
			return "rescue"
		if p.swim:
			if dt > 0.0:
				swim_step(p, dt, x, z)
			return ""
		return climb_step(p, dt, x, z)
	var target := isle(p.dest)
	var air := p.ground < 0
	if p.auto:
		var h := isle(p.home)
		var rear := (p.x - h.x) * (target.x - h.x) + (p.z - h.z) * (target.z - h.z) < 0.0
		if air and ((rear and p.y < h.y - 0.2) or p.y < 8.0):
			p.rescue_wind = true
		if not air or p.y > h.y + 12.0:
			p.rescue_wind = false
		var jet := _wind_between(p.home, p.dest)
		var tr := Terrain.island(p.dest).w
		if air and not jet.is_empty() and p.y < target.y + 2.0 and dist(p.x, p.z, target.x, target.z) > tr and (p.y < target.y or dist(p.x, p.z, jet.x, jet.z) < 6.0):
			p.lifting = true
		if not air or p.y >= target.y + 5.0:
			p.lifting = false
		if p.rescue_wind:
			p.glide = true
			p.lifting = true
		var hd := dist(p.x, p.z, h.x, h.z)
		var hr := Terrain.island(p.home).w
		if air:
			p.return_inland = -1
		elif hd < hr - 0.6:
			p.return_inland = 0
		elif p.return_inland < 0:
			p.return_inland = 1 if hd > hr + 1.5 else 0
		var aim := Vector2(target.x, target.z)
		if p.rescue_wind:
			aim = Vector2(p.x, p.z)
		elif p.return_inland == 1:
			aim = _downhill(p)
		elif p.lifting and not jet.is_empty():
			aim = Vector2(jet.x, jet.z)
		elif p.ground == p.stage + 1 and p.stage < 3:
			var sl := seal(p.stage)
			aim = Vector2(sl.x, sl.z)
		var k := maxf(5.0, dist(p.x, p.z, aim.x, aim.y))
		x = (aim.x - p.x) / k
		z = (aim.y - p.z) / k
		if air and p.vy < 0.0 and p.y < h.y - 1.4:
			p.glide = true
	if not p.auto:
		p.return_inland = -1
		p.rescue_wind = false
		p.lifting = false
	if p.leaving:
		var site := home(p.ground)
		if p.auto or x != 0.0 or z != 0.0 or not porch(site, p):
			p.leaving = false
		else:
			var aim := site_at(site, 0.0, 4.65) if site_local(site, p.x, p.z).y > 3.6 else visit_aim(site, p, false)
			var d := maxf(1.8, dist(p.x, p.z, aim.x, aim.y))
			x = (aim.x - p.x) / d
			z = (aim.y - p.z) / d
	if p.queued and p.vy < 0.0:
		p.queued = false
		p.glide = true
	if air and not p.auto:
		_manoeuvre(p, dt, x, z)
	elif p.folded or p.surge != 0.0 or p.trick_time != 0.0 or p.bank != 0.0:
		clear_tricks(p)
	var spd := ((12.0 + 7.0 * minf(1.0, p.surge * 2.0)) if p.glide else (14.0 + 4.0 * p.plunge)) if air else 9.0 * Tune.speed
	var blend := 1.0 - exp(-(5.0 if air else 12.0) * dt)
	p.vx += (x * spd - p.vx) * blend
	p.vz += (z * spd - p.vz) * blend
	var old_x := p.x
	var old_z := p.z
	p.x += dt * p.vx
	p.z += dt * p.vz
	p._resolve_scenery()
	if not air:
		if Terrain.gap(p.ground, p.x, p.z) > 0.0:
			p.ground = -1
		else:
			p.y = walk_height(home(p.ground), p, Terrain.height(p.ground, p.x, p.z))
	if p.ground < 0:
		var old := p.y
		var current := {}
		for w: Dictionary in winds():
			if dist(w.x, w.z, p.x, p.z) < float(w.r) and p.y > 0.0 and p.y < float(w.y):
				current = w
				break
		if (not current.is_empty() or p.rescue_wind) and p.glide:
			if p.surge != 0.0 and not current.is_empty() and not p.caught_jet:
				p.caught_jet = true
				p.surge = minf(1.35, p.surge + 0.45)
				_trick(p, "바람 타기")
			var riding := p.caught_jet and p.surge > 0.0
			p.vy = minf(17.0 if riding else 14.0, p.vy + dt * (84.0 if riding else 58.0))
			p.boost = true
		elif p.glide:
			p.vy += (-3.4 - p.vy) * (1.0 - exp(-4.0 * dt))
		else:
			p.vy = maxf(-29.0 - 8.0 * p.plunge, p.vy - (23.0 + 18.0 * p.plunge) * dt)
		p.y += dt * p.vy
		for i in Terrain.ISLANDS.size():
			if Terrain.gap(i, p.x, p.z) > 0.0:
				continue
			var floor_y := Terrain.height(i, p.x, p.z)
			if old >= Terrain.height(i, old_x, old_z) - 0.02 and p.y <= floor_y:
				clear_tricks(p)
				p.queued = false
				p.lifting = false
				var moved := i != p.home
				p.ground = i
				p.home = i
				p.y = floor_y
				p.vy = 0.0
				p.glide = false
				p.boost = false
				if moved:
					p.dest = PATHS[i][0]
					if i != p.stage + 1 or p.stage == 3:
						p.auto = false
				break
		if p.ground < 0:
			for i in Terrain.ISLANDS.size():
				var a := Terrain.island(i)
				var d := dist(p.x, p.z, a.x, a.z)
				var edge := Terrain.radius(i, atan2(p.z - a.z, p.x - a.x)) + 0.55
				var clearance := 0.2 if d >= edge - 0.55 else 0.0
				if d < edge and d > 0.0 and p.y < Terrain.height(i, p.x, p.z) - clearance:
					p.x = a.x + (p.x - a.x) * edge / d
					p.z = a.z + (p.z - a.z) * edge / d
		if p.y <= -15.0 and p.cinematic:
			clear_tricks(p)
			p.y = -15.0
			p.vy = 0.0
			p.swim = true
			p.splash_age = 0.0
			p.glide = false
			p.auto = false
			p.queued = false
			p.boost = false
			p.rescue_wind = false
			p.lifting = false
			return "splash"
		var far := true
		for i in Terrain.ISLANDS.size():
			var a := Terrain.island(i)
			if dist(p.x, p.z, a.x, a.z) <= 72.0:
				far = false
				break
		if p.y <= -15.0 or (far and not p.ride_glide):  # ride-giant: off the giant's back the glide carries on over the cloud sea
			reset(p, p.stage, p.home)
			return "rescue"
	if p.stage < 3 and p.ground == p.stage + 1:
		var sl := seal(p.stage)
		if dist(p.x, p.z, sl.x, sl.z) < 1.9:
			p.stage = p.ground
			p.auto = false
			p.won = p.stage == 3
			return "seal"
	return ""
