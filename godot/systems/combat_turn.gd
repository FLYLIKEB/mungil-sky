# Turn-based combat draft (owner 2027-01-01, no original function): one wolf, fought where it is met.
class_name CombatTurn
extends RefCounted
## tune combat.turn = 1 (Probe --turn=1 on desktop) swaps the real-time fight
## with Soljae's wolf for turns: Mungil picks one skill, then the wolf shows
## its move (crouch and red mark on the ground, gold when a tap now softens the
## blow) and acts. The real-time fight stays as it is and runs with 0.
## The wolf is drawn by Combat.dress from `stage` (pose fields of journey.js
## foes); Mungil's pose comes from the journey timers (slash, dodge, hurt).
## Winning gives experience and, the first time, level 2 and 여우불. Level and
## experience live in a draft file outside the mungil.* save.
## Tea: a drunk tea would change one number here (e.g. 녹차 a longer gold
## window, 황차 less damage, 백차 more 숨 고르기). Not made in this draft.

static var on := false
const SAVE := "user://draft_combat_turn.json"
## id, button id, level it opens at, the one-word name shown while picking
const SKILLS := [["cut", "tbCut", 1, "베기"], ["parry", "tbParry", 1, "받아넘기기"], ["breath", "tbBreath", 1, "숨 고르기"], ["fire", "tbFire", 2, "여우불"]]
const MOVES := {"bite": "물기", "circle": "돌며 노리기", "howl": "울부짖기"}
const PLAN := ["bite", "howl", "bite", "circle", "bite", "circle"]  # the wolf's turns in order
const GAP := 2.1      # m between the two while facing off
const WIND := 1.05    # s the wolf winds up (BEHAVIOUR 늑대 wind)
const FOE_HP := 20.0

var p: Player
var j: Dictionary
var combat: Combat
var cue: Callable = func(_name: String) -> void: pass  # Audio.cue
var phase := ""   # "" | meet | pick | hero | foe | win | lost
var stage: Dictionary = {}
var level := 1
var xp := 0
var hp := 0.0
var hp_max := 0.0
var foe_hp := FOE_HP
var _island := -1
var _t := 0.0
var _act := ""
var _turn := 0
var _stance := false
var _rage := false
var _guard := ""   # "" | good | early
var _done := false # this step's one-off has happened
var _struck := false  # this turn's bite has landed
var _fire_cool := 0
var _home := Vector2.ZERO  # Mungil's spot
var _wolf := Vector2.ZERO  # the wolf's spot
var _from := Vector2.ZERO
var _side := Vector3.ZERO
var _cam := 0.0
var _rearm := true
var _leveled := false


func _init(walker: Player, journey: Dictionary, fight: Combat) -> void:
	p = walker
	j = journey
	combat = fight
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE)) if FileAccess.file_exists(SAVE) else null
	if d is Dictionary:
		level = int(d.get("level", 1))
		xp = int(d.get("xp", 0))


static func need(lv: int) -> int:
	return 10 * lv


func _save() -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"level": level, "xp": xp}))


## One frame. True while the battle owns the frame (no stick, no real-time fight).
func update(dt: float) -> bool:
	if not on:
		if phase != "":
			_finish()
		return false
	if phase == "" and not _start():
		return false
	_t += dt
	for k: String in ["slash", "dodge", "hurt", "impact", "counter", "combo"]:
		j[k] = maxf(0.0, Journey._n(j.get(k)) - dt)
	for k: String in ["hit", "swing", "block"]:
		stage[k] = maxf(0.0, Journey._n(stage.get(k)) - dt)
	match phase:
		"meet":
			_move_wolf(_from.lerp(_wolf, smoothstep(0.0, 0.9, _t)))
			if _t > 1.2:
				_pick()
		"hero":
			_hero_step()
		"foe":
			_foe_step()
		"win":
			if _t > 0.9 and _leveled and not _done:
				_done = true
				cue.call("build")
			if _t > 4.2:
				_finish()
		"lost":
			if _t > 2.2:
				_finish()
	p.heading = atan2(_wolf.x - p.x, _wolf.y - p.z)
	_ui()
	return phase != ""


func _start() -> bool:
	var i := p.ground
	var real := Journey.foe(j, i)
	if i < 0 or p.auto or real.is_empty() or real.get("type") != "늑대" or Journey._n(real.get("hp")) <= 0.0 or Journey._n(real.get("exit")) > 0.0:
		return false
	var d := Vector2(float(real.x) - p.x, float(real.z) - p.z)
	if not _rearm:
		_rearm = d.length() > 7.0
		return false
	if d.length() > 4.6:
		return false
	_island = i
	_home = Vector2(p.x, p.z)
	_from = Vector2(real.x, real.z)
	_wolf = _home + d.normalized() * GAP
	stage = real.duplicate()
	stage.merge({"hp": 1.0, "active": true, "wind": 0.0, "swing": 0.0, "hit": 0.0, "block": 0.0, "broken": 0.0, "contact": 0.0, "style": "sweep", "reach": 2.24}, true)
	stage.erase("exitYaw")
	var u := d.normalized()
	_side = Vector3(-u.y, 0.0, u.x)
	hp_max = 24.0 + 4.0 * (level - 1)
	hp = hp_max
	foe_hp = FOE_HP
	_turn = 0
	_stance = false
	_rage = false
	_fire_cool = 0
	_leveled = false
	combat.stage = stage
	combat.stage_island = i
	_go("meet")
	cue.call("select")
	_hud("act", "hidden", true)
	_hud("stick", "hidden", true)
	_hud("tb", "hidden", false)
	_hud("tbWin", "hidden", true)
	_hud("tbUp", "hidden", true)
	return true


func _go(next: String) -> void:
	phase = next
	_t = 0.0
	_done = false


func _move_wolf(at: Vector2) -> void:
	stage.x = at.x
	stage.z = at.y
	stage.y = Terrain.height(_island, at.x, at.y)


func _pick() -> void:
	_go("pick")
	_act = ""


## Hud.pressed ids of the draft (tb*).
func press(id: String) -> void:
	if phase == "pick":
		for s: Array in SKILLS:
			if s[1] == id and level >= int(s[2]) and not (s[0] == "fire" and _fire_cool > 0):
				_act = s[0]
				_go("hero")
				cue.call("select")
				_hud("tbName", "text", s[3])
	elif phase == "foe" and id == "tbGuard" and _act != "howl" and _guard == "" and Journey._n(stage.get("wind")) > 0.0:
		_guard = "good" if _window() else "early"


func _window() -> bool:
	return Journey.can_parry(p, j, stage)


func _walk(at: Vector2) -> void:
	p.x = at.x
	p.z = at.y


func _hero_step() -> void:
	var toward := _home.lerp(_wolf, 0.26)
	match _act:
		"cut", "fire":
			var out := smoothstep(0.0, 0.22, _t) * (1.0 - smoothstep(0.55, 0.85, _t))
			_walk(_home.lerp(toward, out if _act == "cut" else out * 0.3))
			if _t > 0.18 and Journey._n(j.get("slash")) <= 0.0 and not _done:
				j.slash = 0.38
				j.combo = 0.5
			if _t > 0.32 and not _done:
				_done = true
				var dmg := 6.0 + (level - 1) if _act == "cut" else 10.0
				if _act == "fire":
					_fire_cool = 2
					cue.call("splash")
				_damage_foe(dmg)
		"parry":
			if not _done:
				_done = true
				_stance = true
				j.dodge = 0.42
				cue.call("seal")
		"breath":
			if not _done:
				_done = true
				hp = minf(hp_max, hp + 8.0)
				cue.call("drink")
	if _t > 1.0:
		_walk(_home)
		if foe_hp <= 0.0:
			_win()
		else:
			_foe_turn()


func _damage_foe(dmg: float) -> void:
	foe_hp = maxf(0.0, foe_hp - dmg)
	stage.hit = 0.24
	cue.call("hit")


func _foe_turn() -> void:
	_fire_cool = maxi(0, _fire_cool - 1)
	_act = PLAN[_turn % PLAN.size()]
	_turn += 1
	_guard = ""
	_struck = false
	_go("foe")
	_hud("tbName", "text", MOVES[_act])


## The wolf's turn: each move is read from its body and the mark on the ground.
func _foe_step() -> void:
	var face := atan2(p.x - float(stage.x), p.z - float(stage.z))
	match _act:
		"howl":
			# Rears up (the slam pose) and roars a ring out; its next blow is stronger.
			stage.style = "slam"
			stage.reach = 0.9
			stage.angle = face
			stage.wind = 0.25 if _t > 0.25 and _t < 1.1 else 0.0
			# a step back while it roars (out of sword reach: no gold, nothing to meet)
			_move_wolf(_home.lerp(_wolf, 1.0 + 0.25 * sin(PI * clampf(_t / 1.6, 0.0, 1.0))))
			if _t > 0.6 and not _done:
				_done = true
				stage.swing = 0.35
				_rage = true
				cue.call("end")
			if _t > 1.6:
				_pick()
			return
		"circle":
			# Slips round to Mungil's side, then runs in along a lane.
			if _t < 1.0:
				if not _done:
					_done = true
					_from = _wolf
					cue.call("dodge")
				var a0 := atan2(_from.y - _home.y, _from.x - _home.x)
				var a := a0 + 1.15 * smoothstep(0.0, 1.0, _t)
				_wolf = _home + Vector2(cos(a), sin(a)) * GAP
				_move_wolf(_wolf)
				return
			_bite(_t - 1.0, "rush", 3.65, 8.0)
		"bite":
			_bite(_t, "sweep", 2.24, 6.0)


## Wind-up (crouch, red mark; gold for the last 0.42 s), the lunge, the bite.
func _bite(t: float, style: String, reach: float, dmg: float) -> void:
	stage.style = style
	stage.reach = reach
	stage.angle = atan2(p.x - float(stage.x), p.z - float(stage.z))
	if t < WIND:
		stage.wind = WIND - t
		return
	stage.wind = 0.0
	var lunge := smoothstep(WIND, WIND + 0.16, t) * (1.0 - smoothstep(WIND + 0.32, WIND + 0.7, t))
	_move_wolf(_wolf.lerp(_home, 0.2 * lunge))  # stops at its bite reach: the bodies never meet
	if not _struck:
		_struck = true
		stage.swing = 0.35
		var hit := dmg * (1.5 if _rage else 1.0) * (0.5 if _stance else 1.0) * (0.3 if _guard == "good" else 1.0)
		_rage = false
		hp = maxf(0.0, hp - hit)
		if _guard == "good" or _stance:
			stage.block = 0.2   # the ward ring and pale sparks: the blow was met
			j.slash = 0.38
			cue.call("parry")
		else:
			j.hurt = 0.5
			j.impact = 0.3
			cue.call("hit")
	if _stance and t > WIND + 0.3:
		_stance = false
		j.slash = 0.38
		_damage_foe(5.0)  # 받아넘기기: the answer
	if t > WIND + 1.0:
		if hp <= 0.0:
			_lose()
		elif foe_hp <= 0.0:
			_win()
		else:
			_pick()


func _win() -> void:
	_go("win")
	var real := Journey.foe(j, _island)
	real.x = stage.x
	real.z = stage.z
	Journey._strike(j, real, 999, "")  # the real-time defeat: exit walk, the fade, 찻잎 +2
	combat.stage = {}
	xp += 10
	_leveled = xp >= need(level)
	if _leveled:
		xp -= need(level)
		level += 1
	_save()
	cue.call("kill")
	_hud("tbName", "text", "")
	_hud("tbWin", "hidden", false)
	_hud("tbUp", "hidden", not _leveled)
	_hud("tbLvUp", "text", str(level))
	_hud("tbExp", "style:--v", "100%" if _leveled else "%d%%" % (100 * xp / need(level)))


func _lose() -> void:
	_go("lost")
	j.hurt = 1.0
	cue.call("end")
	combat.stage = {}


func _finish() -> void:
	phase = ""
	combat.stage = {}
	_rearm = false
	_hud("tb", "hidden", true)
	_hud("act", "hidden", false)
	_hud("stick", "hidden", false)


## Over the orbit camera: ease in behind Mungil's shoulder, the wolf up the screen.
func camera(cam: Camera3D, dt: float) -> void:
	_cam = move_toward(_cam, 1.0 if phase != "" and phase != "win" else 0.0, dt / 0.8)
	if _cam <= 0.0:
		return
	var k := smoothstep(0.0, 1.0, _cam)
	var me := Vector3(p.x, p.y, p.z)
	var wolf := Vector3(_wolf.x, p.y, _wolf.y)
	var u := (wolf - me).normalized()
	var eye := me - u * 4.3 + _side * 2.5 + Vector3.UP * 3.0
	var look := me.lerp(wolf, 0.55) + Vector3.UP * 0.55
	var ahead := cam.global_position - cam.global_basis.z * eye.distance_to(look)
	cam.global_position = cam.global_position.lerp(eye, k)
	cam.look_at(ahead.lerp(look, k), Vector3.UP)


func _ui() -> void:
	_hud("tbFoeHp", "style:--v", "%d%%" % roundi(100.0 * foe_hp / FOE_HP))
	_hud("tbMeHp", "style:--v", "%d%%" % roundi(100.0 * hp / maxf(1.0, hp_max)))
	_hud("tbLv", "text", str(level))
	_hud("tbRage", "hidden", not _rage)
	_hud("tbSkills", "class:off", phase != "pick")
	for s: Array in SKILLS:
		_hud(s[1], "class:locked", level < int(s[2]))
		_hud(s[1], "class:cool", s[0] == "fire" and _fire_cool > 0)
		_hud(s[1], "class:on", phase == "hero" and _act == s[0])
		_hud(s[1], "class:new", phase == "win" and _leveled and int(s[2]) == level)  # the skill this level opened
	if phase == "pick":
		_hud("tbName", "text", "")
	var winding := phase == "foe" and _act != "howl" and Journey._n(stage.get("wind")) > 0.0
	_hud("tbGuard", "hidden", not winding)
	_hud("tbGuard", "class:gold", winding and _window())
	_hud("tbGuard", "class:used", _guard != "")


static func _hud(id: String, prop: String, value: Variant) -> void:
	Combat._hud(id, prop, value)
