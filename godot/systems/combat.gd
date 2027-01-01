# main.js combat glue: cut/heavy/roll onclick, the play tick's combatStep → tick → settle order, status() combat labels, hero heading, impact shake, battleView.
class_name Combat
extends RefCounted
## One fight controller for game/soljae.gd. Frame order (main.js tick, play):
##   combat.begin(dt)                    # combatStep, before the tour and the walker step
##   combat.tick(dt)                     # journey.js tick: foes act, messages
##   player.update(dt, move)             # the walker steps (flight.js)
##   combat.status()                     # HUD labels (#cut gold, #health, #objective)
##   combat.settle()                     # combat-space bodies slide apart
##   player.heading = combat.face(player.heading, dt)
##   player.place_camera(cam); combat.camera(cam, dt, t)
## combat.clock is main.js t (toasts last 2 s: notice_until).
## Buttons: press("cut" | "heavy" | "roll") from keys J/L/K or Hud.pressed.
## Hooks default to the original's behaviour with the system absent.

## fox-space.js createFoxSpace(): each island's obstacles for combat, in the
## original order: the rolling river stone (environment.js zone rock),
## world.js outcrops (systems/combat_world.json), the hearth, spring,
## resident, tea table, witness, the island's two pines (felled: 0.48 m) and
## the hall bay on 빈 다실. Heights are relative to the turf.
class Field:
	extends RefCounted
	const WORLD := "res://systems/combat_world.json"
	static var _outcrops: Array = []
	var obstacles: Object  # systems/obstacles.gd: zones (j.environment) and pines
	var fox: Object  # systems/fox_space.gd (B5) when present: view() with canopy boxes
	var _fixed: Array = []  # per island: outcrops + landmarks (before the pines)

	func _init(env: Object = null, fox_space: Object = null) -> void:
		obstacles = env
		fox = fox_space
		Tour.load_world()
		if _outcrops.is_empty():
			_outcrops = (JSON.parse_string(FileAccess.get_file_as_string(WORLD)) as Dictionary).outcrops
		for i in Terrain.ISLANDS.size():
			var list: Array = (_outcrops[i] as Array).duplicate(true)
			var a: Dictionary = Tour.world.places[i]
			var site: Variant = Tour.world.homes.get(str(i), Tour.world.homes.get(i))
			var add := func(q: Variant, r: float, height: float, dx := 0.0, dz := 0.0) -> void:
				if q != null:
					list.append({"x": float(q.x) + dx, "z": float(q.z) + dz, "r": r, "height": height})
			add.call(a.fire, 0.66, 1.28, -0.41)
			add.call(a.fire, 0.68, 0.42, 0.69)
			add.call(a.spring, 0.57, 1.1, -0.27, -0.19)
			add.call(a.resident, 0.43, 1.97)
			add.call(site.table if site != null else null, 0.45, 1.25)
			add.call(a.witness, 0.42, 2.0)
			_fixed.append(list)

	func solids(i: int) -> Array:
		var zone: Variant = obstacles.zones[i] if obstacles != null and i < (obstacles.zones as Array).size() else Obstacles.fresh_zone(i)
		var out: Array = [{"x": float(zone.rock.x), "z": float(zone.rock.z), "r": 0.65, "height": 1.24}]
		out.append_array(_fixed[i])
		var pines: Array = obstacles.pines if obstacles != null else []
		for t: Dictionary in pines.slice(i * 2, i * 2 + 2):
			out.append({"x": float(t.x), "z": float(t.z), "r": 0.39, "height": 0.48 if t.felled else 5.0})
		# The deck and roof occupy the same bay throughout reconstruction.
		if i == 3:
			var fire: Dictionary = Tour.world.places[3].fire
			var x := -2.0
			while x <= 2.0:
				var z := -4.6
				while z <= -0.6:
					out.append({"x": float(fire.x) + x, "z": float(fire.z) + z, "r": 1.44, "height": 4.6})
					z += 2.0
				x += 2.0
		return out

	## fox-space.js view(): neither fighter hidden from the eye. B5's FoxSpace
	## adds the canopy boxes; without it the canopy is left out.
	func view(i: int, a: Vector3, b: Vector3, eye: Vector3) -> bool:
		if fox != null:
			return fox.view(i, a, b, eye)
		return not _obstacle(i, a, eye, 0.15) and not _obstacle(i, b, eye, 0.16)

	func _obstacle(i: int, a: Vector3, b: Vector3, pad: float) -> bool:
		var dx := b.x - a.x
		var dz := b.z - a.z
		var length := dx * dx + dz * dz
		if length == 0.0:
			length = 1.0
		for o: Dictionary in solids(i):
			var x := float(o.x) - a.x
			var z := float(o.z) - a.z
			var r := float(o.r) + pad
			var u := maxf(0.0, minf(1.0, (x * dx + z * dz) / length))
			var d2 := (x - u * dx) ** 2 + (z - u * dz) ** 2
			if d2 >= r * r:
				continue
			var entry := maxf(0.0, u - sqrt((r * r - d2) / length))
			if a.y + entry * (b.y - a.y) > Terrain.height(i, o.x, o.z) + float(o.height) + pad:
				continue
			return true
		var n := ceili(sqrt(length) * 2.0)
		for k in range(1, n):
			var x := a.x + dx * k / n
			var z := a.z + dz * k / n
			if not Terrain.gap(i, x, z) > -0.27 and a.y + (b.y - a.y) * k / n < Terrain.height(i, x, z) + pad:
				return true
		return _scenery_hit(a, b, pad)

	## scenery.js sceneryHit(p, eye, pad, camera = true)
	static func _scenery_hit(p: Vector3, eye: Vector3, pad: float) -> bool:
		var dx := eye.x - p.x
		var dy := eye.y - p.y
		var dz := eye.z - p.z
		for o: Dictionary in CombatSpace.scenery:
			var x := p.x - float(o.x)
			var z := p.z - float(o.z)
			if absf(x) > absf(dx) + 6.0 or absf(z) > absf(dz) + 6.0:
				continue
			var c: float = o.c
			var s: float = o.s
			var span := Player._slab(Vector2(0.0, 1.0), x * c - z * s, dx * c - dz * s, -float(o.w) - pad, float(o.w) + pad)
			if span.x > span.y:
				continue
			span = Player._slab(span, x * s + z * c, dx * s + dz * c, -float(o.d) - pad, float(o.d) + pad)
			if span.x > span.y:
				continue
			span = Player._slab(span, p.y, dy, float(o.bottom), float(o.top) + 0.13)
			if span.x <= span.y and span.x > 0.0:
				return true
		return false


var p: Player
var j: Dictionary
var partner: Object = null
var space: Field
## Hooks (main.js systems owned by other bundles).
var announce: Callable = func(msg: String) -> void: _hud("toast", "text", msg)
var cue: Callable = func(_name: String) -> void: pass        # sound.cue
var chop: Callable = func(_p: Object, _kind: String) -> bool: return false  # world.js pines
var interact: Callable = func() -> void: pass                # main.js interact() (guest talk)
var duel: Callable = func() -> bool: return false              # CombatTurn.drawn(): after his name, 센리큐 spars instead of the instant truce
var fox_spot: Callable = func() -> Variant: return null      # wildlife.spot(j): {island, x, z}
var touch: Callable = func() -> bool: return _autoload("GameInput") != null and _autoload("GameInput").touch_mode
var notice_until := -INF
var clock := 0.0  # main.js t (the caller sets it each frame)
var _animals: Array = []  # per camp: {island, fx, models: {species: rig}, current}
var _templates: Dictionary = {}  # species -> hidden baked template root
static var _spawned: Array[Node] = []  # CombatFx and model clones of the last attach (a reload attaches again)
var _settle: Callable = Callable()
var _eye := {}


func _init(walker: Player, journey: Dictionary, field: Field = null) -> void:
	p = walker
	j = journey
	space = field if field != null else Field.new()
	if not j.get("foes") is Array or (j.foes as Array).size() != 6:
		j.foes = Journey.fresh_foes()


## main.js advance(): a heavy blow slows the whole frame (hit-stop).
func frame_dt(raw_dt: float, playing := true) -> float:
	return clampf(raw_dt, 0.0, 0.1) * (0.55 if _n(j.get("impact")) > 0.17 and playing else 1.0)


func foe() -> Dictionary:
	return Journey.foe(j, p.ground)


## main.js $(id).onclick for cut / heavy / roll.
func press(id: String) -> String:
	var kind: String = {"cut": "slash", "heavy": "heavy", "roll": "dodge"}.get(id, "")
	if kind == "":
		return ""
	if kind != "dodge" and Tour.near(p, j) == "guest" and j.get("style") == "open" and not Journey.calm(j):
		if duel.call():
			return ""
		j.truce = "drawn"
		cue.call("parry")
		interact.call()
		return ""
	if chop.call(p, kind):
		return ""
	if kind != "dodge" and Journey.calm(j):  # autoplay-story (stage16): the sword melted: a hand held out, never a blow (felling above still works)
		var f := foe()
		var was := Tour._t(f.get("hp"))
		var before := _n(f.get("calm"))
		Journey.fight(p, j, kind)
		if was and not Tour._t(f.get("hp")):
			cue.call("rescue")  # it turns and goes home
		elif _n(f.get("calm")) > before:
			cue.call("pair")
		return ""
	var msg := Journey.fight(p, j, kind)
	if msg != "":
		cue.call("parry" if msg.begins_with("받아치기") else ("kill" if msg.contains("물러남") else ("dodge" if kind == "dodge" else "hit")))
		say(msg)
	return msg


func say(msg: String) -> void:
	announce.call(msg)
	notice_until = clock + 2.0


## combatStep() before the frame (mode play, no tea phase, no pair pose).
func begin(dt: float, active := true) -> void:
	_settle = CombatSpace.combat_step(space, p, partner, j, dt) if active and not Tour._t(j.get("phase")) else Callable()


## journey.js tick() with waveSite() spawns, as main.js calls it in play.
func tick(dt: float) -> String:
	var spawn := func(i: int, site: Dictionary, type: String) -> Variant:
		return CombatSpace.wave_site(space, i, site, type, [p, partner], fox_spot.call())
	var msg := Journey.tick(p, j, dt, partner, spawn)
	if msg != "":
		say(msg)
		cue.call("dodge" if msg.begins_with("피했다") else "hit")
	return msg


func settle() -> void:
	if _settle.is_valid():
		_settle.call()
	_settle = Callable()


## combat-space.js guardFox(space, i, pos, goal, yaw, p, q, f), for
## Wildlife.guard_fox: the companion fox steps through the same bodies as the
## fight (walkers, the predator or its walk out), never into them.
func guard_fox(_fox_space: Object, i: int, pos: Vector3, goal: Vector3, yaw: float, walker: Object, other: Object, f: Dictionary) -> Vector3:
	var actors: Array = []
	for a: Object in [walker, other]:
		if a != null and int(a.ground) == i:
			actors.append(CombatSpace.shape(a, "player", 0.0))
	if _n(f.get("exit")) > 0.0:
		actors.append(CombatSpace.shape(f, f.get("type"), float(f.exitYaw) if CombatSpace._finite(f.get("exitYaw")) else 0.0))
	elif Tour._t(f.get("hp")):
		actors.append(CombatSpace._predator(f, walker))
	var body := {"x": pos.x, "y": pos.y, "z": pos.z}
	CombatSpace.move_body(i, CombatSpace.shape(body, "fox", yaw), {"x": goal.x, "z": goal.z}, space.solids(i), actors)
	return Vector3(body.x, float(body.y) + 0.015, body.z)


## main.js tick: while slashing the hero turns to the foe (same 14/s ease).
## ponytail: Player.update has already eased towards the run direction this
## frame; slashes are mostly made standing, so the two rarely meet.
func face(current: float, dt: float) -> float:
	var f := foe()
	if (_n(j.get("slash")) <= 0.0 and _n(j.get("soothe")) <= 0.0) or f.is_empty():  # stage17: the held-out hand faces the animal too
		return current
	var angle := atan2(float(f.x) - p.x, float(f.z) - p.z)
	return current + atan2(sin(angle - current), cos(angle - current)) * (1.0 - exp(-14.0 * dt))


## main.js status(): the combat buttons and the combat objective.
## Returns the objective line ("" when the fight does not own it).
func status() -> String:
	var f := foe()
	var ready := Journey.can_parry(p, j, f)
	var calm := Journey.calm(j)  # stage16: after 8장's melted sword the same buttons hold out a hand (the 교감 words)
	_hud("cut", "class:gold", ready and not calm)
	_hud("cut", "text", "손 내밀기" if calm else "지금! 받아치기" if ready else "베기")
	_hud("heavy", "text", "손 내밀기" if calm else "균형 깨기" if _n(f.get("block")) > 0.0 else "강공")
	for key: String in ["cut", "roll"]:
		_hud(key, "hidden", p.ground < 0)
	var hp := int(_n(j.get("hp")))
	_hud("health", "text", "기력 " + "●".repeat(hp / 2) + "○".repeat(3 - hp / 2))
	if p.ground < 0 or p.auto or not Tour._t(f.get("active")) or not Tour._t(f.get("hp")) or calm:
		return ""  # stage16: no fight objective line once the sword is melted
	var t: bool = touch.call()
	var name: String = str(f.type) if Tour._t(f.get("type")) else "야생동물"
	var hint := ""
	if _n(f.get("wind")) > 0.0:
		if ready:
			hint = "지금 받아치기" if t else "지금 J · 받아치기"
		elif f.get("style") == "rush":
			hint = "돌진 · 옆으로 회피"
		elif f.get("style") == "slam":
			hint = "내려찍기 · 밖으로 회피"
		else:
			hint = "앞발 휘두르기 · 금빛을 기다리세요"
	elif _n(f.get("block")) > 0.0:
		hint = "경계 · 강공" if t else "경계 · L 강공"
	elif _n(f.get("broken")) > 0.0:
		hint = "빈틈 · 연격" if t else "빈틈 · J 연격"
	else:
		hint = "베기 · 회피" if t else "J 베기 · K 회피"
	var goal := name + " " + str(int(f.hp)) + "  ·  " + hint
	_hud("objective", "text", goal)
	return goal


## main.js: impact shake, then battleView over the orbit camera.
func camera(cam: Camera3D, dt: float, t: float, active := true) -> void:
	var impact := _n(j.get("impact"))
	if impact > 0.0 and not Tour._t(j.get("phase")):
		cam.global_position += Vector3(impact * 0.24 * sin(t * 141.0), impact * 0.17 * cos(t * 117.0), 0.0)
	if active:
		CombatSpace.battle_view(cam, _eye, p, foe(), space, dt, Journey.calm(j))


static func _n(v: Variant) -> float:
	return Tour._n(v)


## The baked predators (bake.cjs rigs of kind "predator"): the camps that had
## met their animal at bake time (each on the island of the nearest den, first
## wave species), plus one hidden template per species (rig.species) that later
## waves clone (enemy-skins.js equip()). Each camp also gets its CombatFx.
func attach(baked: BakedScene) -> void:
	_animals.clear()
	_templates.clear()
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	var found: Array[Node3D] = []
	for r: Dictionary in baked.manifest.get("rigs", []):
		if r.get("kind") != "predator":
			continue
		var root: Node3D = baked.rig_nodes[int(r.root)]
		if r.get("species") is String:
			_templates[r.species] = root
			root.visible = false
		else:
			found.append(root)
	for i in 6:
		if (Journey.WAVES[i] as Array).is_empty():
			continue
		var fx := CombatFx.new()
		fx.name = "CombatFx%d" % i
		baked.add_child(fx)
		_spawned.append(fx)
		_animals.append({"island": i, "fx": fx, "models": {}, "current": ""})
	for root in found:
		var best := 0
		for i in 6:
			var d := Journey.den(i)
			var b := Journey.den(best)
			if root.position.distance_to(Vector3(d.x, d.y, d.z)) < root.position.distance_to(Vector3(b.x, b.y, b.z)):
				best = i
		for c: Dictionary in _animals:
			if c.island == best:
				var type: String = Journey.WAVES[best][0]
				c.models[type] = _rig(root)
				c.current = type
				root.visible = false


## enemy-skins.js equip(): the bones dress() poses on one model.
func _rig(root: Node3D) -> Dictionary:
	var trunk := root.find_child("trunk", false, false) as Node3D
	var head := trunk.find_child("head", false, false) as Node3D
	var jaw := head.find_child("jaw", false, false) as Node3D
	var legs: Array = []
	for hip: Node in root.get_children():
		var knee := hip.find_child("knee", false, false) as Node3D
		if knee != null:
			legs.append({"hip": hip, "knee": knee, "paw": knee.find_child("paw", false, false), "side": signf((hip as Node3D).position.x), "front": (hip as Node3D).position.z > 0.0})
	var tail: Array = []
	var bone := trunk.find_child("tail0", false, false)
	while bone != null:
		tail.append(bone)
		bone = bone.find_child("tail%d" % tail.size(), false, false)
	var posed: Array = [root, trunk, head, jaw]
	for l: Dictionary in legs:
		posed.append_array([l.hip, l.knee, l.paw])
	posed.append_array(tail)
	for n: Node3D in posed:
		n.rotation_order = EULER_ORDER_XYZ  # three's Euler order
	return {"root": root, "trunk": trunk, "head": head, "jaw": jaw, "eyes": head.find_child("eyes", false, false), "legs": legs, "tail": tail,
		"meshes": root.find_children("*", "GeometryInstance3D", true, false), "fade": 0.0, "last": -1.0, "x": 0.0, "z": 0.0, "phase": 0.0}


## The model of `type` on camp c, cloned from the species template on first use.
func _model(c: Dictionary, type: String) -> Variant:
	if not c.models.has(type):
		var template: Node3D = _templates.get(type)
		if template == null:
			return null  # an older bake without species templates
		var copy := template.duplicate() as Node3D
		template.get_parent().add_child(copy)
		_spawned.append(copy)
		c.models[type] = _rig(copy)
	return c.models[type]


## enemy-skins.js coats: blink phase [3], height [4], length [5] (colours are baked).
const COATS := {"호랑이": [1, 1, 1], "표범": [0.87, 0.94, 0.92], "반달가슴곰": [1.34, 1.1, 1.03], "멧돼지": [1.12, 0.84, 0.9], "늑대": [0.78, 1, 0.89]}


## camp.js camps(): each camp's encounter (CombatFx) and its animal,
## enemy-skins.js createAnimal() update(t, p, j, f, y) on the baked bones.
func dress(t: float) -> void:
	for c: Dictionary in _animals:
		var i: int = c.island
		var f := Journey.foe(j, i)
		if f.is_empty():
			continue
		(c.fx as CombatFx).update(t, p, j, f, Terrain.height(i, f.x, f.z))
		var shown := _n(f.get("hp")) > 0.0 or _n(f.get("hit")) > 0.0 or _n(f.get("exit")) > 0.0
		var type: String = (str(f.type) if COATS.has(f.get("type")) else "늑대") if shown else ""
		if type != c.current:
			var old: Variant = c.models.get(c.current)
			if old is Dictionary:
				(old.root as Node3D).visible = false
			c.current = type
			var next: Variant = _model(c, type) if shown else null
			if next is Dictionary:
				next.last = -1.0
		var a: Variant = c.models.get(type)
		if a is Dictionary:
			(a.root as Node3D).visible = true
			_pose(a, t, f, i, type)


func _pose(a: Dictionary, t: float, f: Dictionary, i: int, type: String) -> void:
	var root: Node3D = a.root
	# The last steps into the mist fade the coat out (enemy-skins.js departing).
	var exit := _n(f.get("exit"))
	var fade := 1.0 - smoothstep(0.0, 0.65, exit) if exit > 0.0 and exit < 0.65 else 0.0
	if fade != float(a.fade):
		a.fade = fade
		for m: GeometryInstance3D in a.meshes:
			m.transparency = fade
	var coat: Array = COATS[type]
	var h := float(coat[1])
	var dt: float = t - float(a.last)
	var facing := atan2(p.x - float(f.x), p.z - float(f.z))
	if _n(f.get("exit")) > 0.0 and CombatSpace._finite(f.get("exitYaw")):
		facing = f.exitYaw
	elif (_n(f.get("wind")) > 0.0 or _n(f.get("swing")) > 0.0) and CombatSpace._finite(f.get("angle")):
		facing = f.angle
	var dx: float = float(f.x) - float(a.x)
	var dz: float = float(f.z) - float(a.z)
	var moving := dt > 0.0 and dt < 0.2
	var speed := clampf(sqrt(dx * dx + dz * dz) / dt * 0.49, 0.0, 1.0) if moving else 0.0
	var side := dx * cos(facing) - dz * sin(facing)
	var forward := dx * sin(facing) + dz * cos(facing)
	var travel := maxf(0.00001, sqrt(side * side + forward * forward))
	if moving:
		a.phase = float(a.phase) + dt * speed * 9.0
	a.x = float(f.x)
	a.z = float(f.z)
	a.last = t
	var phase: float = a.phase
	var rush: bool = f.get("style") == "rush"
	var contact := _n(f.get("contact"))
	var recoil := (0.0 if contact > 0.155 else contact / 0.155) if rush and contact > 0.0 else clampf(_n(f.get("hit")) / 0.24, 0.0, 1.0)
	var stun := clampf(_n(f.get("broken")) * 4.0, 0.0, 1.0)
	var guard := clampf(_n(f.get("block")) * 5.0, 0.0, 1.0)
	var w := _n(f.get("wind"))
	var wind := clampf(1.47 - w, 0.0, 1.0) if w > 0.0 else 0.0
	# The wolf holds its guard for several seconds. Load the planted forepaws
	# just before the bite, keeping the muzzle aimed up at the traveller.
	var brace := smoothstep(0.0, 0.022, w) * (1.0 - smoothstep(0.032, 0.11, w)) if type == "늑대" and w > 0.0 else 0.0
	var rock_back := 0.14 * brace
	var leap := sin(PI * clampf(_n(f.get("swing")) / 0.35, 0.0, 1.0))
	var rear := wind * 0.39 if f.get("style") == "slam" else 0.0
	var bob := 0.012 * sin(3.0 * t) + 0.031 * speed * absf(sin(phase))
	var low := 1.0 - smoothstep(2.1, 2.5, exit) if f.get("soothed") == true and exit > 0.0 else 0.0  # stage17: settled, head and tail low on the way out
	var crouch := 0.09 * guard + 0.192 * stun + 0.125 * wind + 0.086 * recoil + 0.05 * low
	root.position = Vector3(f.x, Terrain.height(i, f.x, f.z), f.z)
	root.rotation = Vector3(0.0, facing, 0.0)
	var surge := leap * (0.62 if rush else 0.31) - recoil * 0.21 - wind * 0.081 - rock_back
	var trunk: Node3D = a.trunk
	var head: Node3D = a.head
	trunk.position = Vector3(0.025 * speed * sin(phase), 0.811 * h + bob - crouch + rear * 0.51 + leap * 0.12 - 0.086 * brace, surge)
	trunk.rotation = Vector3(-rear + 0.14 * wind + 0.18 * stun - 0.16 * recoil + 0.095 * leap + 0.125 * brace, leap * (0.0 if rush else 0.29), 0.18 * recoil + 0.065 * guard)
	head.rotation = Vector3(0.2 * wind - 0.51 * brace - 0.28 * leap + 0.26 * stun - 0.29 * recoil + 0.021 * sin(t * 2.5), -0.38 * leap + 0.066 * sin(t * 1.65), 0.23 * recoil)
	(a.jaw as Node3D).rotation.x = 0.015 + wind * 0.12 + leap * 0.29 + 0.015 * sin(t * 3.0)
	var blink := maxf(0.0, 1.0 - absf(fmod(t + float(coat[0]), 4.71) - 2.54) * 10.0)
	(a.eyes as Node3D).scale.y = maxf(0.08, 1.0 - maxf(blink, maxf(0.87 * recoil, 0.38 * stun)))
	head.rotation.z += 0.072 * sin(t * 1.63) * (1.0 - speed) * (1.0 - wind)
	head.rotation.x += 0.42 * low
	head.position.y = (0.093 if type == "멧돼지" else (0.29 if type == "반달가슴곰" else 0.244)) + 0.011 * sin(t * 2.3) + 0.014 * speed * sin(phase)
	var tail: Array = a.tail
	for k in tail.size():
		var bone: Node3D = tail[k]
		bone.rotation.y = sin(t * 1.85 - 0.41 * k) * 0.122 + 0.069 * wind
		bone.rotation.x = ((-0.23 if k == 0 else 0.81) if type == "멧돼지" else (-0.69 + wind * 0.45 if k == 0 else (0.162 if k > 4 else 0.039)))
		if low > 0.0 and type != "멧돼지":
			bone.rotation.x -= (0.55 if k == 0 else 0.06) * low
	# Solve a two-link leg to each paw target; fore elbows and rear knees bend opposite ways.
	for l: Dictionary in a.legs:
		var front: bool = l.front
		var s: float = l.side
		var hip: Node3D = l.hip
		var ang := phase + (0.0 if front else PI) + (PI if s < 0.0 else 0.0)
		var step := sin(ang) * speed
		var lift := maxf(0.0, cos(ang)) * speed * 0.097 + (rear + 0.22 * leap if front else 0.0)
		var az := rock_back + step * 0.169 * forward / travel + (0.19 * leap if front else -0.13 * leap)
		var ax := step * 0.108 * side / travel + s * 0.028 * guard
		hip.position.y = trunk.position.y + (1.0 if front else -1.0) * (0.51 * rear - 0.072 * wind - 0.065 * stun - 0.056 * brace)
		hip.position.z = (0.494 if front else -0.536) * float(coat[2]) + surge
		var a_len := 0.413 * h
		var b_len := 0.445 * h
		var dy := minf(a_len + b_len - 0.01, hip.position.y - lift)
		var d := clampf(sqrt(dy * dy + az * az), 0.1, a_len + b_len - 0.001)
		var angle := acos(clampf((d * d - a_len * a_len - b_len * b_len) / (2.0 * a_len * b_len), -1.0, 1.0)) * (-1.0 if front else 1.0)
		hip.rotation.x = atan2(-az, dy) - atan2(b_len * sin(angle), a_len + b_len * cos(angle))
		hip.rotation.z = atan2(ax, dy)
		(l.knee as Node3D).rotation.x = angle
		(l.paw as Node3D).rotation.x = -hip.rotation.x - angle
		(l.paw as Node3D).rotation.z = -hip.rotation.z


## Autoloads looked up at run time so headless checks (--script) compile without them.
static func _autoload(name: String) -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(name) if tree != null else null


static func _hud(id: String, prop: String, value: Variant) -> void:
	var hud := _autoload("Hud")
	if hud != null:
		hud.put(id, prop, value)
